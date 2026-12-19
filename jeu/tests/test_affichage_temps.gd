extends "res://tests/cas.gd"

# Arrêts du temps de la V250 (calques/85_temps.gd) : arrivée d'une armée,
# début du mois, date choisie dans le Journal ; 1, 2, 3 relancent le temps.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Reglages = preload("res://affichage/reglages.gd")
const Calque = preload("res://affichage/calques/85_temps.gd")

func _preparer() -> Array:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://reglages_temps.cfg"))
	Reglages.oublier("user://reglages_temps.cfg")
	var p := Pilote.new(1607)
	p.demarrer()
	var c = Calque.new()
	c.pilote = p
	return [p, c]

func _camp(p) -> String:
	return Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)

func test_arrivee_arrete() -> void:
	var pc := _preparer()
	var p = pc[0]
	var c = pc[1]
	var a: Array = Lecture.armees_du_camp(p.partie.monde, _camp(p))
	verifier(not a.is_empty(), "La compagnie a une armée")
	egal(p.envoyer("marcher", {"armee": a[0].id, "vers": "abbeville"}), "", "Ordre de marche :")
	egal(c.arrets(p.partie.monde, _camp(p)), [], "Le premier relevé ne fait que noter :")
	var vu := []
	for i in 30 * 64:
		p.partie.pas()
		if i % 16 == 0:
			vu += c.arrets(p.partie.monde, _camp(p))
		if vu.any(func(x): return x.texte.begins_with("Arrivée")):
			break
	var arrivee := vu.filter(func(x): return x.texte.begins_with("Arrivée"))
	egal(arrivee.size(), 1, "Une arrivée annoncée : %s" % [vu])
	verifier(arrivee[0].pause, "L'arrivée arrête le temps par défaut")

func test_mois_et_date() -> void:
	var pc := _preparer()
	var p = pc[0]
	var c = pc[1]
	c.arrets(p.partie.monde, _camp(p))
	Calque.avancer_de(p, 1)
	verifier(not p.horloge.en_pause, "« Jusqu'à demain » relance le temps")
	p.partie.jouer(64)
	var l: Array = c.arrets(p.partie.monde, _camp(p))
	verifier(l.any(func(x): return x.texte.begins_with("Date atteinte") and x.pause), "Date atteinte : %s" % [l])
	p.partie.jouer(64 * 30)
	l = c.arrets(p.partie.monde, _camp(p))
	var m := l.filter(func(x): return x.get("mois", false))
	egal(m.size(), 1, "Un début de mois relevé :")
	verifier(not m[0].pause, "Le début du mois n'arrête pas par défaut")
	Reglages.basculer_pause("mois")
	p.partie.jouer(64 * 30)
	l = c.arrets(p.partie.monde, _camp(p))
	verifier(l.any(func(x): return x.get("mois", false) and x.pause), "Coché, le début du mois arrête")

func test_vitesse_relance() -> void:
	var pc := _preparer()
	var p = pc[0]
	var c = pc[1]
	Engine.get_main_loop().root.add_child(c)
	verifier(p.horloge.en_pause, "Départ en pause")
	var e := InputEventKey.new()
	e.keycode = KEY_2
	e.pressed = true
	c._unhandled_input(e)
	egal([p.horloge.en_pause, p.vitesse()], [false, 2], "La touche 2 relance à la vitesse 2 :")
	c.free()
	Reglages.oublier()
