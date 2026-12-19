extends "res://tests/cas.gd"

# Intendance des armées d'une couronne (simulation/intendance.gd) : train lu par
# les vivres, frais de campagne à la clôture, « Préparer un ravitaillement ».

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Intendance = preload("res://simulation/intendance.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")

func _sully(p: Partie) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == "Sully":
			return id
	return ""

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "ia:fra") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _jusqu_a_la_cloture(p: Partie) -> void:
	for i in 40 * Temps.PAS_PAR_JOUR:
		p.pas()
		if Temps.nouveau_mois(p.monde):
			return

func test_train_lu_par_les_vivres() -> void:
	var p := Partie.new(1)
	egal(Ravitaillement._train(p.monde, "fra"), "normal", "Train ordinaire au départ :")
	Couronne.royaume(p.monde, "fra").train = "reserve"
	egal(Ravitaillement._train(p.monde, "fra"), "reserve", "Magasins mobiles :")
	egal(Ravitaillement._train(p.monde, "c1"), "", "Une compagnie n'a pas de train :")

func test_regiments_dehors() -> void:
	var p := Partie.new(1)
	egal(Intendance.dehors(p.monde, "fra"), [0, 0], "Tout le monde chez soi :")
	var e := Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 3})
	p.pas()
	egal(int(Intendance.dehors(p.monde, "fra")[0]), 3, "Trois régiments à Lille :")
	verifier(Troupes.armee(p.monde, e).size() > 0, "")

func test_livraison() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	var n: int = Troupes.armee(p.monde, s).regiments.size()
	Ravitaillement._fiche(p.monde, s)["vivres"] = 0.0
	var tresor := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "livraison", {"armee": s}), "", "Préparer un ravitaillement :")
	egal(Economie.caisse(p.monde, "fra"), tresor - float(8 + 2 * n), "8 + 2 or par régiment :")
	egal(_ordre(p, "livraison", {"armee": s}), Intendance.TEXTES.en_cours, "Une à la fois :")
	_jusqu_a_la_cloture(p)
	verifier(Intendance.livraison(p.monde, "fra").is_empty(), "Livrée à la clôture")
	verifier(Ravitaillement.vivres(p.monde, s) >= 9.0 * n, "Dix jours de vivres reçus (moins ceux du jour)")
	egal(_ordre(p, "livraison", {"armee": s}, "ia:esp"), "Cette armée n'est pas la vôtre", "Pas pour un autre :")

func test_livraison_perdue_en_siege() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	egal(_ordre(p, "livraison", {"armee": s}), "", "Préparer :")
	p.monde.etat["sieges"]["places"]["paris"] = {"camp": "esp", "jours": 0.0, "besoin": 60, "travaux": {}, "breche": false,
		"bombardement": 0.0, "negocie": -10, "sort": "epargner"}
	verifier(Intendance._perdue(p.monde, s), "Perdue si la place est assiégée")
