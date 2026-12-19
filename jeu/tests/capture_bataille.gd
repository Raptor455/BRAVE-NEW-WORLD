extends SceneTree

# Capture réelle de l'écran de bataille dans la scène de partie (sans écran : xvfb-run).
# Une armée de la compagnie du joueur et une armée espagnole, en guerre, à Reims (loin de la compagnie, à Amiens) :
# la marche signale la rencontre, la bataille s'ouvre et l'écran s'affiche seul.
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 \
#   --path jeu --resolution 1600x900 -s res://tests/capture_bataille.gd -- \
#   --sortie=/tmp/b.png [--apres=12] [--vitesse=3] [--conseil] [--commander]
# --conseil : capture le conseil de combat ; --commander : prend le commandement,
# choisit trois régiments et les envoie au nord-est (sinon l'IA mène la bataille).
# La campagne file à --vitesse jusqu'à la bataille, puis la bataille se regarde
# à la vitesse 1 ; la capture est prise --apres secondes après l'ouverture de l'écran.

const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Lecture = preload("res://affichage/lecture.gd")

var _sortie := ""
var _apres := 12.0
var _ouverte := -1.0
var _vitesse := 1
var _debut := 0
var _scene: Node
var _pret := false
var _mode := ""
var _ordre := false
var _zoom := 0    # crans de molette donnés au centre du champ juste avant la capture
var _suivre := false
var _forme := ""      # formation donnée à toute l'armée (placement si la bataille n'est pas lancée)
var _groupe := false   # enregistre la sélection en groupe 1 et met les piquiers en hérisson

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--sortie": _sortie = v
			"--apres": _apres = float(v)
			"--vitesse": _vitesse = int(v)
			"--conseil": _mode = "conseil"
			"--commander": _mode = "commander"
			"--zoom": _zoom = int(v)
			"--suivre": _suivre = true
			"--groupe": _groupe = true
			"--forme": _forme = v
	_scene = load("res://affichage/partie.tscn").instantiate()
	root.add_child(_scene)
	_debut = Time.get_ticks_msec()

func _process(_dt: float) -> bool:
	var t := (Time.get_ticks_msec() - _debut) / 1000.0
	if not _pret and t > 2.0:
		_pret = true
		var p = _scene.pilote
		var m = p.partie.monde
		_scene.fermer_ecran()
		if Lecture.compagnie_du_joueur(m, p.joueur).is_empty():
			p.lever_compagnie(p.COMPAGNIE_DE_DEPART)
		var c := Lecture.compagnie_du_joueur(m, p.joueur)
		var camp := str(c.get("id", ""))
		m.etat.diplomatie.relations[Diplomatie.cle(camp, "esp")] = "guerre"
		Troupes.creer_armee(m, camp, "Essai", "reims", {"mousquet": 2, "piquiers": 2, "cuirass": 1, "canleg": 1})
		Troupes.creer_armee(m, "esp", "Essai", "reims", {"tercio": 2, "chevleg": 1, "arquebuse": 1})
		p.choisir_vitesse(_vitesse)
		p.horloge.en_pause = false
	if _ouverte < 0.0 and is_instance_valid(_scene.ecran) and _scene.ecran.scene_file_path.ends_with("bataille.tscn"):
		_ouverte = t
		_scene.pilote.choisir_vitesse(1)
	if _ouverte >= 0.0 and _mode != "conseil" and is_instance_valid(_scene.ecran) and _scene.ecran.conseil != null:
		_scene.ecran._choix_conseil(_mode == "commander")
	if _mode == "commander" and not _ordre and _ouverte >= 0.0 and t > _ouverte + 2.0:
		_ordre = true
		var e = _scene.ecran
		e.cmd.choisir(e.regs.slice(0, 3).map(func(f): return f.reg), false)
		var but: Vector2 = e.metres(e._zone().get_center()) + Vector2(260, -220)
		e.cmd.marque = but
		e.cmd.marque_t = 0.0
		if _forme == "":
			e.cmd.envoyer("marche", {"x": but.x, "y": but.y})
		if _forme != "":
			e.cmd.tous()
			e.cmd.envoyer("formation", {"forme": _forme})
			e.cmd.choisir(e.regs.slice(0, 3).map(func(f): return f.reg), false)
		if _suivre:
			e.basculer_suivre()
		if _groupe:
			e.cmd.groupe(1, true, false)
			e.cmd.choisir(e.regs.slice(3, 5).map(func(f): return f.reg), false)
			e.cmd.envoyer("herisson")
			e.cmd.groupe(2, true, false)
		for i in absi(_zoom):
			e.zoomer(e._zone().get_center() + Vector2(150, -80), 1.26 if _zoom > 0 else 1.0 / 1.26)
	if t > 120.0:
		printerr("Aucune bataille ouverte")
		quit(1)
		return false
	if _ouverte < 0.0 or t < _ouverte + _apres:
		return false
	var e = _scene.ecran
	var m = _scene.pilote.partie.monde
	print("Jour %s, en cours %d, journal %d, rencontres %s" % [m.etat.temps.get("jour", "?") if m.etat.has("temps") else "?",
		Lecture.Bataille.en_cours(m).size(), Lecture.Bataille.journal(m).size(), str(m.etat.marche.rencontres)])
	print("Écran ouvert : %s, ralenti : %s" % [e.scene_file_path if is_instance_valid(e) else "aucun",
		_scene.pilote.ralenti])
	var image := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
	var erreur := image.save_png(_sortie)
	print("CAPTURE %s" % _sortie if erreur == OK else "ÉCHEC capture %d" % erreur)
	quit(0 if erreur == OK else 1)
	return false
