extends "res://tests/cas.gd"

# La compagnie branchée dans la partie : créée à Amiens, elle prend un contrat,
# marche, le remplit et touche sa prime ; paie, recrues, officiers, rupture, reprise.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "j1") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _partie() -> Array:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens"}), "", "Création :")
	return [p, Compagnie.de_joueur(p.monde, "j1")]

func test_creation() -> void:
	var x := _partie()
	verifier(Compagnie.ici(x[0].monde, x[1]) == "amiens", "En halte à Amiens dès la levée")
	var c := Compagnie.fiche(x[0].monde, x[1])
	egal(Troupes.vue_compagnie(x[0].monde, x[1]).hommes, 36, "Hommes au départ :")
	egal([Economie.caisse(x[0].monde, x[1]), c.renom, c.lieu], [85.0, 0, "amiens"], "Caisse, renom, lieu :")
	egal(_ordre(x[0], "creer_compagnie", {"nom": "Autre", "couleurs": ["#000000", "#ffffff"], "lieu": "amiens"}),
		"Ce joueur a déjà une compagnie", "")
	egal(_ordre(x[0], "creer_compagnie", {"nom": "Autre", "couleurs": ["#000000", "#ffffff"], "lieu": "atlantide"}, "j2"),
		"Lieu inconnu : atlantide", "")

func test_contrat_rempli() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var id: String = x[1]
	var c := Compagnie.fiche(p.monde, id)
	var tresor := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "signer_contrat", {"offre": "blé-dieppe"}), "", "Signature :")
	egal(c.contrat.get("cle", ""), "blé-dieppe", "Contrat en cours :")
	egal(Economie.caisse(p.monde, "fra"), tresor - c.contrat.prime, "Prime réservée sur le trésor de la France :")
	egal(_ordre(p, "signer_contrat", {"offre": "liaison-a1"}), "Un seul contrat à la fois", "")
	egal(_ordre(p, "marcher", {"armee": c.armee, "vers": "dieppe"}), "", "Marche :")
	var prime: int = c.contrat.prime
	var avant := Economie.caisse(p.monde, id)
	for i in 20:
		p.jouer(JOUR)
		if c.contrat.is_empty():
			break
	verifier(c.contrat.is_empty(), "Le convoi est livré en moins de 20 jours")
	egal(c.lieu, "dieppe", "Arrivée :")
	egal(c.renom, 2, "Renom :")
	var apres := Economie.caisse(p.monde, id)
	verifier(apres >= avant + prime - 3 * 6, "Prime touchée, moins la solde (%s)" % apres)
	egal(c.appuis.get("fra", 0), 1, "Appui de la France :")
	egal(p.monde.DOMAINES.diplomatie.faveur(p.monde.etat.diplomatie, id, "fra"), 1, "Faveur de la cour :")

func test_paie_recrues_officier_rupture() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var id: String = x[1]
	var c := Compagnie.fiche(p.monde, id)
	egal(_ordre(p, "engager_officier", {"officier": "lieutenant"}), "", "Lieutenant :")
	egal(_ordre(p, "engager_officier", {"officier": "quartier"}), "Aucun poste libre : le renom en ouvre d'autres", "")
	egal(_ordre(p, "recruter", {}), "", "Recrues :")
	egal(Troupes.vue_compagnie(p.monde, id).hommes, 54, "Dix-huit volontaires :")
	egal(Economie.caisse(p.monde, id), 55.0, "Caisse après l'officier et les recrues :")
	p.jouer(8 * JOUR)
	egal(Economie.caisse(p.monde, id), 44.0, "Une semaine de solde (54 hommes, lieutenant) :")
	egal(_ordre(p, "signer_contrat", {"offre": "liaison-a1"}), "", "Signature :")
	egal(_ordre(p, "rompre_contrat", {}), "", "Rupture :")
	egal([c.renom, c.officiers[0][1]], [0, 53.0 + 3.0], "Renom et fidélité après rupture :")
	egal(_ordre(p, "rompre_contrat", {}), "Aucun contrat en cours", "")

func test_impaye() -> void:
	var x := _partie()
	var p: Partie = x[0]
	Economie.payer(p.monde, x[1], 83)
	p.jouer(8 * JOUR)
	egal(Economie.caisse(p.monde, x[1]), 0.0, "Caisse vidée :")
	var h: int = Troupes.vue_compagnie(p.monde, x[1]).hommes
	verifier(h <= 31 and h >= 28, "Désertions (36 × 0,85, plus celles des troupes) : %d" % h)

func test_reprise_exacte() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	_ordre(p, "signer_contrat", {"offre": "blé-dieppe"})
	_ordre(p, "marcher", {"armee": c.armee, "vers": "dieppe"})
	p.jouer(2 * JOUR)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	p.jouer(10 * JOUR)
	r.partie.jouer(10 * JOUR)
	egal(r.partie.vers_dict(), p.vers_dict(), "Même partie après reprise :")

func test_dispersion_puis_ralliement() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	_ordre(p, "signer_contrat", {"offre": "blé-dieppe"})
	c.renom = 5
	Troupes.armees(p.monde).erase(c.armee)
	p.jouer(2 * JOUR)
	verifier(Compagnie.dispersee(p.monde, x[1]), "Dispersée tant que le joueur ne rallie pas")
	egal([c.renom, c.contrat], [0, {}], "Sans renom ni contrat :")
	egal(_ordre(p, "recruter", {}), "Faites halte dans une ville pour recruter", "Recruter dispersé :")
	egal(_ordre(p, "rallier", {}), "", "Rallier :")
	egal(Troupes.vue_compagnie(p.monde, x[1]).get("hommes", 0), 18, "Dix-huit fidèles :")
	egal(c.lieu, "amiens", "Au lieu de levée :")
	egal(_ordre(p, "rallier", {}), "La compagnie n'est pas dispersée", "Rallier deux fois :")
	var armee: String = c.armee
	p.jouer(3 * JOUR)
	egal(c.armee, armee, "La compagnie ralliée tient :")

func test_capitaine_et_age() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"capitaine": "Jean de Gassion", "age": 17}), "Le capitaine doit avoir de 18 à 60 ans", "Trop jeune :")
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"capitaine": "Jean de Gassion", "age": 42}), "", "Création :")
	var id := Compagnie.de_joueur(p.monde, "j1")
	egal(Compagnie.vue_compagnie(p.monde, id).capitaine, "Jean de Gassion, 42 ans", "Capitaine :")
	p.jouer(Compagnie.ANNEE * JOUR)
	egal(Compagnie.age_capitaine(p.monde, id), 43, "Un an plus tard :")

func test_acheter_des_vivres() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	egal(_ordre(p, "acheter_vivres", {}), "Les bagages sont pleins", "Bagages pleins au départ :")
	Compagnie.Ravitaillement._fiche(p.monde, c.armee)["vivres"] = 10.0
	var or_avant := Economie.caisse(p.monde, x[1])
	var prix := Compagnie.prix_vivres(p.monde, x[1])
	egal(prix, Compagnie.prix_marche(p.monde, "amiens"), "Prix plein (place pour 7 jours) :")
	verifier(prix >= 3 and prix <= 12, "Prix du grain à Amiens : %d" % prix)
	egal(_ordre(p, "acheter_vivres", {}), "", "Achat :")
	verifier(Compagnie.Ravitaillement.vivres(p.monde, c.armee) >= 16.0, "Sept jours de vivres en plus")
	egal(Economie.caisse(p.monde, x[1]), or_avant - prix, "Or :")
	egal(Compagnie.prix_marche(p.monde, "quebec"), Compagnie.VIVRES_PRIX, "Hors des marchés d'Europe : provisions locales :")

func test_objectif_du_contrat() -> void:
	var x := _partie()
	var p: Partie = x[0]
	egal(Compagnie.objectif(p.monde, x[1]), "", "Sans contrat :")
	_ordre(p, "signer_contrat", {"offre": "blé-dieppe"})
	egal(Compagnie.objectif(p.monde, x[1]), "dieppe", "Convoi vers Dieppe :")
