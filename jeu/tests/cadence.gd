extends SceneTree

# Cadence de la carte (CA-86, comme la mesure temps_us de la V250, pilote180.gd) :
# la partie tourne à ×10 pendant un panoramique de Paris à Vienne à l'échelle de
# l'Europe ; on relève la durée de chaque image (calques, pions, noms, interface).
# Avec écran (rendu réel) :
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path jeu \
#     --resolution 1600x900 -s res://tests/cadence.gd -- [--images=300] [--sortie=cadence.json]
# Sous xvfb, le rendu passe par Mesa en logiciel : la mesure y compte le dessin du processeur.
# Sans écran (calcul seul : simulation, calques, pions, noms, interface, sans le dessin GPU) :
#   godot --headless --path jeu -s res://tests/cadence.gd
# Sort en erreur si l'image moyenne dépasse 1/60 s (option --limite=ms pour une autre limite).

const PARIS := Vector2(2.35, 48.86)
const VIENNE := Vector2(16.37, 48.21)
const ZOOM := 0.5          # cadrage « Europe » de la scène (ZOOM_EUROPE)
const ATTENTE := 90        # images de mise en route (chargement de la carte), non comptées

var _scene: Node
var _images := 300
var _limite_ms := 1000.0 / 60.0
var _sortie := ""
var _n := -ATTENTE
var _avant := 0
var _durees: Array[float] = []
var _tick0 := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--images="):
			_images = int(a.get_slice("=", 1))
		elif a.begins_with("--limite="):
			_limite_ms = float(a.get_slice("=", 1))
		elif a.begins_with("--sortie="):
			_sortie = a.get_slice("=", 1)
	# Sans plafond d'images ni synchronisation : la durée mesurée est celle du calcul.
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0   # sans écran, Godot dort entre deux images
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_scene = load("res://affichage/partie.tscn").instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	var maintenant := Time.get_ticks_usec()
	if _n == 0:
		# La partie tourne, à la vitesse la plus rapide, sans écran ouvert par-dessus la carte.
		if _scene.has_method("fermer_ecran"):
			_scene.fermer_ecran()
		if _scene.pilote.horloge.en_pause:
			_scene.pilote.basculer_pause()
		_scene.pilote.choisir_vitesse(3)   # ×10 : la simulation pèse le plus
		_tick0 = _scene.pilote.partie.monde.tick
	if _n > 0:
		_durees.append((maintenant - _avant) / 1000.0)
	if _n >= 0 and _n < _images:
		var t := float(_n) / maxf(1.0, _images - 1.0)
		var lonlat := PARIS.lerp(VIENNE, t)
		_scene.terrain.situer(_scene.Lecture.vers_carte(lonlat.x, lonlat.y), ZOOM)
	_avant = maintenant
	_n += 1
	if _n > _images:
		_conclure()
	return false

func _conclure() -> void:
	if _durees.is_empty():
		printerr("Aucune image mesurée (--images=0 ?)")
		quit(1)
		return
	var tri := _durees.duplicate()
	tri.sort()
	var moyenne := 0.0
	for d in _durees:
		moyenne += d
	moyenne /= maxf(1.0, _durees.size())
	var r := {"images": _durees.size(), "moyenne_ms": snappedf(moyenne, 0.01),
		"p95_ms": snappedf(tri[int(tri.size() * 0.95)], 0.01), "max_ms": snappedf(tri[-1], 0.01),
		"images_par_seconde": snappedf(1000.0 / moyenne, 0.1), "limite_ms": snappedf(_limite_ms, 0.01),
		"pas_joues": _scene.pilote.partie.monde.tick - _tick0, "carte": _scene.terrain.geo.disponibles,
		"rendu": RenderingServer.get_current_rendering_driver_name()}
	print("CADENCE ", JSON.stringify(r))
	if _sortie != "":
		var f := FileAccess.open(_sortie, FileAccess.WRITE)
		f.store_string(JSON.stringify(r, " "))
	quit(0 if moyenne <= _limite_ms else 1)
