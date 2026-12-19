extends "res://tests/cas.gd"

# Écran Compagnies (C, mode pays) : marché fermé puis ouvert, offres des bandes
# auprès des généraux, engagement par commande, suivi de la commission et rupture
# en deux clics, bulletin des mouvements ; la lecture ne change pas l'état.
# En capitaine, C mène au volet Compagnie (Contrats · C).

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Libres = preload("res://simulation/libres.gd")
const Raccourcis = preload("res://affichage/raccourcis.gd")
const Troupes = preload("res://simulation/troupes.gd")

class FauxPilote:
	var partie
	var joueur := "j1"
	var mode := "couronne"
	func essayer(type: String, donnees: Dictionary) -> String:
		var r: String = partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)
		if r != "":
			return r
		partie.pas()
		return str(partie.journal.back()["refus"])

func _pilote():
	var p := FauxPilote.new()
	p.partie = Partie.new(1607)
	egal(p.essayer("prendre_couronne", {"puissance": "fra"}), "", "Couronne :")
	return p

func _ouvrir(pilote) -> Control:
	var e: Control = load("res://affichage/ecrans/compagnies.tscn").instantiate()
	e.pilote = pilote
	Engine.get_main_loop().root.add_child(e)
	return e

func _textes(e: Control) -> Array:
	e.rafraichir()
	return e.liste.get_children().map(func(n): return n.text)

func _bouton(e: Control, debut: String) -> Button:
	for n in e.liste.get_children():
		if n is Button and n.text.begins_with(debut):
			return n
	return null

func test_marche_et_engagement() -> void:
	var p = _pilote()
	var e := _ouvrir(p)
	egal(e.compte_boutons(), 5, "Boutons permanents (✕, deux onglets, deux durées) :")
	verifier(Libres.ouvert(p.partie.monde), "Ouvrir l'écran ouvre le marché (V250)")
	var avant: Dictionary = p.partie.monde.vers_dict()
	e.rafraichir()
	egal(p.partie.monde.vers_dict(), avant, "État changé par la lecture :")
	var t := _textes(e)
	verifier(t[0].begins_with("Auprès de"), "Général en tête : %s" % t[0])
	var b := _bouton(e, "Engager pour")
	verifier(b != null, "Une offre à la portée du trésor")
	if b == null:
		e.free()
		return
	b.pressed.emit()
	egal(e.refus, "", "Engagement :")
	var j := Libres.commission_de(p.partie.monde, "fra")
	verifier(not j.is_empty(), "Commission signée")
	t = _textes(e)
	egal(t[0], j.nom, "Suivi de la commission :")
	verifier(t.any(func(x): return x.begins_with("Présence auprès de")), "Présence affichée")
	_bouton(e, "Rompre le contrat").pressed.emit()
	verifier(_bouton(e, "Confirmer la rupture") != null, "Deuxième clic demandé")
	verifier(not Libres.commission_de(p.partie.monde, "fra").is_empty(), "Pas encore rompue")
	_bouton(e, "Confirmer la rupture").pressed.emit()
	verifier(Libres.commission_de(p.partie.monde, "fra").is_empty(), "Rompue")
	e._volet("mouvements")
	verifier(_textes(e).size() >= 2, "Deux mouvements au bulletin")
	e.free()

func test_entree_c() -> void:
	egal(Raccourcis.libelle("compagnies", "compagnie"), "Contrats · C", "Libellé capitaine :")
	egal(Raccourcis.libelle("compagnies", "couronne"), "Compagnies · C", "Libellé pays :")
	verifier(Raccourcis.disponible("compagnies", "couronne"), "C allumée en pays")

func test_fiche_d_armee() -> void:
	var p := Partie.new(1607)
	egal(p.soumettre(Commande.creer("prendre_couronne", "j1", 0, {"puissance": "fra"})), "", "Couronne :")
	p.pas()
	var Fiche = load("res://affichage/lecture_fiche_armee.gd")
	var sully := ""
	for aid in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, aid).camp == "fra" and Libres.Marche.lieu(p.monde, aid) == "paris":
			sully = aid
	var louer: Array = Fiche.fiche(p.monde, "j1", sully).actions.filter(func(x): return x.cle == "louer")
	egal(louer.size(), 1, "Engager une compagnie libre dans la fiche :")
	egal(louer[0].refus if not louer.is_empty() else "?", "", "Possible à Paris :")
	Libres.louer(p.monde, "fra", sully)
	for aid in Troupes.armees(p.monde):
		if bool(Troupes.armee(p.monde, aid).get("louee", false)):
			var x: Array = Fiche.fiche(p.monde, "j1", aid).actions.filter(func(y): return y.cle == "passation")
			egal(x.size(), 1, "Incarner son capitaine dans la fiche de la compagnie louée :")
