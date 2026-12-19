extends SceneTree

# Capture du combat naval dans la scène de partie (sans écran : xvfb-run).
# Une flotte de la compagnie du joueur et une escadre espagnole, en guerre, au large de Brest ;
# la flotte du joueur donne la chasse (ordre mer_poursuivre), la rencontre ouvre le conseil.
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 \
#   --path jeu --resolution 1600x900 -s res://tests/capture_mer.gd -- \
#   --sortie=/tmp/m.png --etape=poursuite|conseil|resultat|chantier [--choix=abord] [--zoom=6]
# chantier : fiche de Dieppe ouverte, chantier déplié, une commande de flûtes en cours.

const Mer = preload("res://simulation/mer.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Lecture = preload("res://affichage/lecture.gd")

var _sortie := ""
var _etape := "conseil"
var _choix := "abord"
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
			"--choix": _choix = v
			"--zoom": _zoom = float(v)
	_scene = load("res://affichage/partie.tscn").instantiate()
	root.add_child(_scene)
	_debut = Time.get_ticks_msec()

func _calque():
	for c in _scene.calques:
		if str(c.get_script().resource_path).ends_with("85_mer_combat.gd"):
			return c
	return null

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
		m.etat.diplomatie.relations[Diplomatie.cle(camp, "esp")] = "guerre"
		var a := Grille.mouillage("brest")
		var b := Grille.mouillage("plymouth")
		var ch := Grille.trajet(a[0], a[1], b[0], b[1])
		var c: Array = ch[ch.size() / 2]
		var moi := Mer.creer_flotte(m, camp, "Flotte de la compagnie", "brest", {"galion": 3, "fregate": 4, "sloop": 2})
		var eux := Mer.creer_flotte(m, "esp", "Escadre de Biscaye", "brest", {"galion": 4, "fregate": 2, "flute": 3})
		for id in [moi, eux]:
			Mer.flotte(m, id).port = ""
		Mer.flotte(m, moi).x = c[0] - 35.0
		Mer.flotte(m, moi).y = c[1] + 10.0
		Mer.flotte(m, eux).x = c[0]
		Mer.flotte(m, eux).y = c[1]
		_scene.terrain.situer(Lecture.depuis_km(c[0] - 15.0, c[1]), _zoom)
		_scene.pions.choisir(moi)
		print("Poursuite : ", p.envoyer("mer_poursuivre", {"flotte": moi, "cible": eux}))
		if _etape not in ["poursuite", "chantier"]:
			p.choisir_vitesse(1)
			p.horloge.en_pause = false
		_fin = t + 3.0
		set_meta("centre", Lecture.depuis_km(c[0] - 15.0, c[1]))
	if _pret and t < 3.0 and has_meta("centre"):
		_scene.terrain.situer(get_meta("centre"), _zoom)
	if _etape == "chantier" and _pret and t > 3.0 and not has_meta("fiche"):
		set_meta("fiche", true)
		p.envoyer("mer_acheter", {"port": "dieppe", "navires": {"flute": 5}})
		for c in _scene.calques:
			if str(c.get_script().resource_path).ends_with("50_lieu.gd"):
				var f = c.ouvrir("dieppe")
				f.agir({"cle": "chantier", "choix": []})
		_scene.terrain.situer(Lecture.lieu("dieppe").p, 5.0)
		_fin = t + 2.0
	var k = _calque()
	if _etape not in ["poursuite", "chantier"] and k != null:
		if k.panneau == null:
			_fin = t + 3.0
		elif _etape == "resultat" and k.rencontre != "":
			k.decider(_choix)
			_fin = t + 1.5
	if t > 90.0:
		printerr("Pas de rencontre")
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
