extends "res://tests/cas.gd"

# Lecture des pirates pour l'affichage : bandes en vue ou signalées, repaires connus, fiches,
# conseil contre une bande, groupes de l'écran Commerce.

const Partie = preload("res://simulation/partie.gd")
const Mer = preload("res://simulation/mer.gd")
const Pirates = preload("res://simulation/pirates.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const LP = preload("res://affichage/lecture_pirates.gd")
const LM = preload("res://affichage/lecture_mer_combat.gd")

func _partie() -> Partie:
	var p := Partie.new(5)
	p.monde.etat["diplomatie"].maitres["ang"] = "joueur"
	p.pas()
	return p

func _bande(p: Partie, n: int, x: float, y: float) -> String:
	var id: String = p.monde.nouvel_id("pb")
	Pirates.bandes(p.monde)[id] = {"id": id, "groupe": "sal", "chef": "Mourad Raïs", "nom": "Corsaires de Mourad Raïs",
		"camp": "pirates", "port": "", "x": x, "y": y, "chemin": [], "n": n, "mode": "rove", "cible": {},
		"butin": 0, "attente": 0, "cap": 0}
	return id

func _flotte(p: Partie, navires: Dictionary, x: float, y: float) -> String:
	var id := Mer.creer_flotte(p.monde, "ang", "Escadre anglaise", "plymouth", navires)
	var f := Mer.flotte(p.monde, id)
	f.port = ""
	f.x = x
	f.y = y
	return id

func test_bandes_en_vue_et_signalees() -> void:
	var p := _partie()
	var r: Dictionary = Pirates.repaires(p.monde)["sal"]
	var b := _bande(p, 12, r.ax, r.ay)
	egal(LP.bandes(p.monde, "ang").size(), 0, "Rien sans vigie :")
	var f := _flotte(p, {"fregate": 1}, r.ax + 30.0, r.ay)
	var l := LP.bandes(p.monde, "ang")
	egal(l.size(), 1, "Bande en vue :")
	if not l.is_empty():
		verifier(l[0].vue and l[0].n == 12, "En vue, 12 sloops")
	Pirates._vigies(p.monde)
	Mer.flotte(p.monde, f).x += 500.0
	l = LP.bandes(p.monde, "ang")
	egal(l.size(), 1, "Encore signalée après le départ de la vigie :")
	if not l.is_empty():
		verifier(not l[0].vue, "Signalée, plus en vue")
	var fiche := LP.fiche_bande(p.monde, "ang", b)
	verifier(fiche.size() >= 2 and fiche[1].contains("une dizaine"), "Fiche : %s" % [fiche])

func test_repaires_et_groupes() -> void:
	var p := _partie()
	var r: Dictionary = Pirates.repaires(p.monde)["ter"]
	egal(LP.repaires(p.monde, "ang").size(), 0, "Repaires inconnus :")
	var g := LP.groupes(p.monde, "ang")
	egal(g.size(), 3, "Trois groupes dans l'écran Commerce :")
	r.connu["ang"] = true
	var l := LP.repaires(p.monde, "ang")
	egal(l.size(), 1, "Repaire connu :")
	verifier(LP.fiche_repaire(p.monde, "ang", "ter")[0].contains(r.site), "Fiche du repaire")
	for x in LP.groupes(p.monde, "ang"):
		if x.nom.begins_with("Forbans"):
			verifier(x.p != null and x.etat.contains(r.site), "Groupe : %s" % x.etat)
	r.mort = true
	r.retour = 900.0
	verifier(LP.fiche_repaire(p.monde, "ang", "ter")[0].begins_with("Ruines"), "Ruines")

func test_conseil_contre_une_bande() -> void:
	var p := _partie()
	var r: Dictionary = Pirates.repaires(p.monde)["sal"]
	var x: float = r.ax + 30.0
	var y: float = r.ay
	for k in 16:
		var a := TAU * k / 16.0
		if Grille.en_mer(r.ax + cos(a) * 30.0, r.ay + sin(a) * 30.0):
			x = r.ax + cos(a) * 30.0
			y = r.ay + sin(a) * 30.0
			break
	_flotte(p, {"flute": 3}, x, y)
	_bande(p, 10, x + 1.0, y)
	for i in Pirates.TOUR:
		p.pas()
	var c := LM.conseil(p.monde, "ang")
	verifier(not c.is_empty(), "Conseil contre les pirates")
	if c.is_empty():
		return
	egal(c.eux.nom, "Corsaires de Mourad Raïs", "Les pirates :")
	verifier(c.eux.navires.contains("10 sloops"), "Sloops : %s" % c.eux.navires)
	verifier(not c.init, "Ce sont eux qui fondent sur nous")
