extends "res://tests/cas.gd"

# Écran Colonies (affichage/ecrans/) : la liste ne change pas l'état, un clic sur une armée
# arrêtée en Amérique propose les sites à fonder, le geste passe par une commande, et un
# geste impossible reste grisé avec la raison de refus de la commande.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Ecran = preload("res://affichage/ecrans/colonies.tscn")

func _ligne(e, debut: String) -> Control:
	for n in e.liste.get_children():
		if (n is Label or n is Button) and n.text.contains(debut):
			return n
	return null

func _cliquer(e, debut: String) -> bool:
	var b = _ligne(e, debut)
	if not b is Button:
		return false
	b.pressed.emit()
	return true

func test_fonder_depuis_l_ecran() -> void:
	var p := Pilote.new(6)
	p.demarrer(false)
	egal(p.lever_compagnie({"nom": "Compagnie de l'Hudson", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amsterdam"}), "", "Refus :")
	var m = p.partie.monde
	var camp: String = Lecture.camp_du_joueur(m, p.joueur, p.mode)
	Economie.encaisser(m, camp, 600.0)
	Troupes.creer_armee(m, camp, "Expédition", "monemin", {"mousquet": 1})
	p.partie.pas()
	var e = Ecran.instantiate()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	var avant: Dictionary = p.partie.vers_dict()
	e.rafraichir()
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	verifier(_cliquer(e, "Expédition"), "Armée absente de la liste")
	verifier(_cliquer(e, "Fonder Fort Orange"), "Fonder Fort Orange non proposé")
	verifier(_ligne(e, "Ordre donné") != null, "Confirmation absente")
	p.partie.pas()
	e.fermer_detail()
	egal(Colonisation.etablissements(m).size(), 1, "Établissement fondé :")
	# sans or, les gestes de la colonie sont grisés avec la raison de la commande
	Economie.payer(m, camp, Economie.caisse(m, camp))
	verifier(_cliquer(e, "Fort Orange"), "Colonie absente de la liste")
	var accueil = _ligne(e, "Accueillir")
	verifier(accueil is Label and accueil.tooltip_text != "", "Accueil non grisé avec sa raison")
	verifier(_ligne(e, "Livrer des vivres") != null, "Geste des vivres absent")
	verifier(_ligne(e, "palissade") != null, "Geste de la palissade absent")
	e.free()
