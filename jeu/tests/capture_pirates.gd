extends SceneTree

# Capture des pirates dans la scène de partie (sans écran : xvfb-run).
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 \
#   --path jeu --resolution 1600x900 -s res://tests/capture_pirates.gd -- \
#   --sortie=/tmp/p.png --etape=carte|fiche|conseil|commerce [--zoom=6]
# carte : une flotte de la compagnie devant le repaire de Salé (connu), une bande en vue.
# fiche : la même, avec la fiche du repaire ouverte et la fiche de la flotte (bouton d'assaut).
# conseil : la bande fond sur des flûtes de la compagnie, le conseil s'ouvre.
# commerce : l'écran Commerce, section « Pirates et corsaires ».

const Mer = preload("res://simulation/mer.gd")
const Pirates = preload("res://simulation/pirates.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Lecture = preload("res://affichage/lecture.gd")

var _sortie := ""
var _etape := "carte"
var _zoom := 6.0
var _debut := 0
var _scene: Node
var _pret := false
var _fin := -1.0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--sortie": _sortie = v
			"--etape": _etape = v
			"--zoom": _zoom = float(v)
	_scene = load("res://affichage/partie.tscn").instantiate()
	root.add_child(_scene)
	_debut = Time.get_ticks_msec()

func _calque(nom: String):
	for c in _scene.calques:
		if str(c.get_script().resource_path).ends_with(nom):
			return c
	return null

func _au_large(r: Dictionary, d: float) -> Array:
	for k in 32:
		var a := TAU * k / 32.0
		var x: float = r.ax + cos(a) * d
		var y: float = r.ay + sin(a) * d
		if Grille.en_mer(x, y) and Grille.en_mer(x + 3.0, y) and Grille.en_mer(x - 3.0, y):
			return [x, y]
	return [r.ax, r.ay]

func _process(_dt: float) -> bool:
	var t := (Time.get_ticks_msec() - _debut) / 1000.0
	var p = _scene.pilote
	if not _pret and t > 2.0:
		_pret = true
		var m = p.partie.monde
		_scene.fermer_ecran()
		if Lecture.compagnie_du_joueur(m, p.joueur).is_empty():
			p.lever_compagnie(p.COMPAGNIE_DE_DEPART)
		var camp := str(Lecture.compagnie_du_joueur(m, p.joueur).get("id", ""))
		Pirates.verifier(m)
		var r: Dictionary = Pirates.repaires(m)["sal"]
		r.connu[camp] = true
		var c := _au_large(r, 12.0 if _etape == "fiche" else 40.0)
		var navires := {"flute": 4} if _etape == "conseil" else {"galion": 3, "fregate": 5}
		var moi := Mer.creer_flotte(m, camp, "Flotte de la compagnie", "brest", navires)
		Mer.flotte(m, moi).port = ""
		Mer.flotte(m, moi).x = c[0]
		Mer.flotte(m, moi).y = c[1]
		for id in Pirates.bandes(m).keys():
			Pirates.retirer_bande(m, id)
		var id: String = m.nouvel_id("pb")
		var d := 1.0 if _etape == "conseil" else 25.0
		var b := _au_large({"ax": c[0], "ay": c[1]}, d)
		Pirates.bandes(m)[id] = {"id": id, "groupe": "sal", "chef": r.chef, "nom": "Corsaires " + Pirates._de(r.chef),
			"camp": "pirates", "port": "", "x": b[0], "y": b[1], "chemin": [], "n": 11, "mode": "rove", "cible": {},
			"butin": 20, "attente": 0, "cap": 0}
		Pirates._noter_proches(m)
		var centre := Lecture.depuis_km((c[0] + r.x) / 2.0, (c[1] + r.y) / 2.0)
		set_meta("centre", centre)
		_scene.terrain.situer(centre, _zoom)
		_scene.pions.choisir(moi)
		set_meta("flotte", moi)
		if _etape == "conseil":
			p.choisir_vitesse(1)
			p.horloge.en_pause = false
		_fin = t + 3.0
	if _pret and t < 5.0 and has_meta("centre"):
		_scene.terrain.situer(get_meta("centre"), _zoom)
	if _pret and t > 5.0 and not has_meta("fait"):
		set_meta("fait", true)
		var m = p.partie.monde
		if _etape == "fiche":
			var k = _calque("84_pirates.gd")
			var r: Dictionary = Pirates.repaires(m)["sal"]
			k.clic(_scene.terrain.ecran(Lecture.depuis_km(r.x, r.y)), false)
			_scene.ouvrir_ecran("armees")
			if _scene.ecran != null and _scene.ecran.has_method("_ouvrir_flotte"):
				_scene.ecran._ouvrir_flotte(get_meta("flotte"))
			_fin = t + 1.5
		elif _etape == "commerce":
			_scene.ouvrir_ecran("commerce")
			_fin = t + 1.5
		elif _etape == "carte":
			_fin = t + 1.0
	if _etape == "conseil":
		var k = _calque("85_mer_combat.gd")
		if k == null or k.panneau == null:
			_fin = t + 2.0
	if t > 60.0:
		printerr("Rien à capturer")
		quit(1)
		return false
	if _fin < 0.0 or t < _fin:
		return false
	var image := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
	var erreur := image.save_png(_sortie)
	print("CAPTURE %s" % _sortie if erreur == OK else "ÉCHEC capture %d" % erreur)
	quit(0 if erreur == OK else 1)
	return false
