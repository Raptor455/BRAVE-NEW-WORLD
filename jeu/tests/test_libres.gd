extends "res://tests/cas.gd"

# Compagnies libres et commissions des couronnes (bloc 186) : marché ouvert à la
# demande, une commission à la fois, prime réservée, présence 10 jours sur 15,
# quinzaines versées, rupture, engagements de l'ordinateur ; tout se sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Libres = preload("res://simulation/libres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Marche = preload("res://simulation/marche.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _ordre(p: Partie, type: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, "j1", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _pays(puissance := "fra") -> Partie:
	var p := Partie.new(1607)
	egal(_ordre(p, "prendre_couronne", {"puissance": puissance}), "", "Couronne :")
	return p

func _general(p: Partie, pays: String) -> String:
	for aid in Troupes.armees(p.monde):
		if Libres.est_general(p.monde, aid) and Troupes.armee(p.monde, aid).camp == pays:
			return aid
	return ""

func test_profils_sur_la_carte() -> void:
	for pr in Libres.PROFILS:
		verifier(not Libres.Carte.lieu(pr[1]).is_empty() and not Libres.Carte.lieu(pr[2]).is_empty(), "Lieux de " + pr[0])

func test_marche_ferme_puis_ouvert() -> void:
	var p := _pays()
	verifier(not Libres.ouvert(p.monde), "Fermé au départ")
	var g := _general(p, "fra")
	verifier(g != "", "Un général français")
	egal(_ordre(p, "engager_bande", {"bande": "bande2", "general": g, "duree": 30}), Libres.TEXTES.ferme, "Fermé :")
	egal(_ordre(p, "ouvrir_compagnies", {}), "", "Ouverture :")
	egal(Libres.bandes(p.monde).size(), Libres.PROFILS.size(), "Vingt bandes :")
	egal(Libres.hommes(p.monde, "bande2"), 68, "La Maison du Lys :")
	egal(_ordre(p, "ouvrir_compagnies", {}), "Le marché est déjà ouvert", "Une fois :")

func test_prix_et_prime() -> void:
	var p := _pays()
	Libres.ouvrir(p.monde)
	# 68 hommes : ceil(68/6) = 12 → 24 + 11 = 35 par quinzaine sur 30 jours, 24 + 16 = 40 sur 90.
	egal([Libres.prix(p.monde, "bande2", 30), Libres.prime(p.monde, "bande2", 30)], [35, 70], "30 jours :")
	egal([Libres.prix(p.monde, "bande2", 90), Libres.prime(p.monde, "bande2", 90)], [40, 240], "90 jours :")

func test_commission_complete() -> void:
	var p := _pays()
	Libres.ouvrir(p.monde)
	p.pas()
	var g := _general(p, "fra")
	var offres := Libres.offres(p.monde, "fra")
	verifier(not offres.is_empty(), "Des offres près des généraux français")
	if offres.is_empty():
		return
	var o: Dictionary = offres[0]
	g = o.general
	# La bande est amenée près du général pour l'essai.
	Marche.placer(p.monde, Libres.bande(p.monde, o.bande).armee, Marche.lieu(p.monde, g))
	var tresor := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "engager_bande", {"bande": o.bande, "general": g, "duree": 90}), "", "Signature :")
	var j := Libres.commission_de(p.monde, "fra")
	egal(j.bande, o.bande, "Commission :")
	verifier(Economie.caisse(p.monde, "fra") <= tresor - j.prime + 0.01, "Prime réservée")
	egal(_ordre(p, "engager_bande", {"bande": o.bande, "general": g, "duree": 30}), Libres.TEXTES.occupee, "Déjà en service :")
	var moral := float(Troupes.armee(p.monde, g).moral)
	var caisse := Economie.caisse(p.monde, o.bande)
	p.jouer(16 * JOUR)
	j = Libres.commission_de(p.monde, "fra")
	egal(int(j.get("verse", -1)), int(j.get("quinzaine", 0)), "Première quinzaine versée :")
	var soldes := 3 * Libres.solde(p.monde, o.bande)
	verifier(Economie.caisse(p.monde, o.bande) >= caisse + int(j.get("quinzaine", 0)) - soldes - 0.01, "La bande touche sa quinzaine")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement")
	if r.has("partie"):
		p.jouer(5 * JOUR)
		r.partie.jouer(5 * JOUR)
		egal(r.partie.vers_dict(), p.vers_dict(), "Même partie après reprise :")
	var avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "rompre_commission", {}), "", "Rupture :")
	verifier(Libres.commission_de(p.monde, "fra").is_empty(), "Plus de commission")
	verifier(Economie.caisse(p.monde, "fra") > avant + 100, "Le reste revient au trésor")
	verifier(not Libres.bulletin(p.monde).is_empty(), "Mouvements notés")

func test_absence_interrompt() -> void:
	var p := _pays()
	Libres.ouvrir(p.monde)
	p.pas()
	var o: Dictionary = Libres.offres(p.monde, "fra")[0]
	var aid: String = Libres.bande(p.monde, o.bande).armee
	Libres.signer(p.monde, o.bande, o.general, 30)
	# La bande est renvoyée chaque matin à Lisbonne, loin du général.
	for i in 16:
		Marche.placer(p.monde, aid, "lisbonne")
		p.jouer(JOUR)
	verifier(Libres.commission_de(p.monde, "fra").is_empty(), "Service interrompu sans présence")
	verifier(String(Libres.bulletin(p.monde)[0][1]).contains("Service interrompu"), "Motif au bulletin")

func test_ordinateur_engage() -> void:
	var p := Partie.new(1607)
	Libres.ouvrir(p.monde)
	p.jouer(45 * JOUR)
	verifier(Libres.bulletin(p.monde).any(func(l): return String(l[1]).contains("Engagement")), "Les couronnes de l'ordinateur signent")
	for j in Libres.commissions(p.monde):
		verifier(Troupes.ordinateur(p.monde, j.pays), "Signée par l'ordinateur")

func test_guerres_de_l_employeur() -> void:
	var p := _pays()
	Libres.ouvrir(p.monde)
	p.pas()
	var o: Dictionary = Libres.offres(p.monde, "fra")[0]
	var D = p.monde.DOMAINES["diplomatie"]
	D.declarer(p.monde.etat["diplomatie"], "fra", "esp", "essai")
	verifier(not D.en_guerre_de(p.monde, o.bande, "esp"), "Neutre sans commission")
	Libres.signer(p.monde, o.bande, o.general, 30)
	verifier(D.en_guerre_de(p.monde, o.bande, "esp"), "En guerre contre l'ennemi de l'employeur")
	verifier(not D.en_guerre_de(p.monde, o.bande, "fra"), "En paix avec l'employeur")
	Libres.fin(p.monde, o.bande, false, Libres.TEXTES.rompu)
	verifier(not D.en_guerre_de(p.monde, o.bande, "esp"), "Neutre après la commission")
