extends "res://tests/cas.gd"

# Compagnie louée et passation (bloc 233) : la couronne engage une compagnie franche
# dans une de ses villes (68 or), puis le joueur en prend la tête : la couronne passe
# à l'ordinateur, la compagnie garde ses hommes et sa caisse vaut 68 or.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Libres = preload("res://simulation/libres.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Marche = preload("res://simulation/marche.gd")

func _ordre(p: Partie, type: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, "j1", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _sully(p: Partie) -> String:
	for aid in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, aid).camp == "fra" and Marche.lieu(p.monde, aid) == "paris":
			return aid
	return ""

func test_louer_puis_incarner() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "prendre_couronne", {"puissance": "fra"}), "", "Couronne :")
	var sully := _sully(p)
	verifier(sully != "", "Une armée française à Paris")
	var tresor := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "incarner_capitaine", {"armee": sully}), Libres.TEXTES.pas_louee, "Pas l'armée royale :")
	egal(_ordre(p, "louer_compagnie", {"armee": sully}), "", "Engager :")
	verifier(Economie.caisse(p.monde, "fra") <= tresor - 68 + 0.01, "68 or payés")
	var louee := ""
	for aid in Troupes.armees(p.monde):
		if bool(Troupes.armee(p.monde, aid).get("louee", false)):
			louee = aid
	verifier(louee != "", "Compagnie louée levée")
	egal(Troupes.armee(p.monde, louee).nom, "Les Francs de Paris", "Nom :")
	egal(Libres.hommes_armee(p.monde, louee), 120, "Compagnie franche pleine :")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement")
	egal(_ordre(p, "incarner_capitaine", {"armee": louee}), "", "Passation :")
	egal(Couronne.maitre(p.monde, "fra"), Couronne.IA, "La France passe à l'ordinateur :")
	var id := Compagnie.de_joueur(p.monde, "j1")
	verifier(id != "", "Le joueur a une compagnie")
	egal(Compagnie.fiche(p.monde, id).armee, louee, "Même armée :")
	egal(Troupes.armee(p.monde, louee).camp, id, "Armée passée à la compagnie :")
	egal(Economie.caisse(p.monde, id), 68.0, "Caisse de 68 or :")
	egal(Libres.hommes_armee(p.monde, louee), 120, "Hommes gardés :")
	verifier(Libres.ouvert(p.monde), "Le capitaine rencontre les bandes")
	p.jouer(3 * 64)
	verifier(not Troupes.armee(p.monde, louee).is_empty(), "La compagnie vit")

func test_refus() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "louer_compagnie", {"armee": "a1"}), Libres.TEXTES.pays, "Sans couronne :")
	egal(_ordre(p, "prendre_couronne", {"puissance": "fra"}), "", "Couronne :")
	var sully := _sully(p)
	Economie.payer(p.monde, "fra", Economie.caisse(p.monde, "fra") - 10)
	egal(_ordre(p, "louer_compagnie", {"armee": sully}), Libres.TEXTES.fonds, "Trésor vide :")

func test_fiche_d_armee() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "prendre_couronne", {"puissance": "fra"}), "", "Couronne :")
	var Fiche = load("res://affichage/lecture_fiche_armee.gd")
	var sully := _sully(p)
	var louer: Array = Fiche.fiche(p.monde, "j1", sully).actions.filter(func(x): return x.cle == "louer")
	egal(louer.size(), 1, "Engager une compagnie libre dans la fiche :")
	egal(louer[0].refus if not louer.is_empty() else "?", "", "Possible à Paris :")
	Libres.louer(p.monde, "fra", sully)
	for aid in Troupes.armees(p.monde):
		if bool(Troupes.armee(p.monde, aid).get("louee", false)):
			var x: Array = Fiche.fiche(p.monde, "j1", aid).actions.filter(func(y): return y.cle == "passation")
			egal(x.size(), 1, "Incarner son capitaine dans la fiche de la compagnie louée :")
