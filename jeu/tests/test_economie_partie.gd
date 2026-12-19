extends "res://tests/cas.gd"

# Économie branchée dans la partie : trésors de 1607, clôture du mois, impôt,
# conquête, solde impayée, caisse, reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Economie = preload("res://simulation/economie.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Couronne = preload("res://simulation/couronne.gd")
const MOIS := Temps.PAS_PAR_JOUR * Temps.JOURS_PAR_MOIS

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

# Joue jusqu'à la clôture du prochain mois comprise.
func _jusqu_a_la_cloture(p: Partie) -> void:
	for i in MOIS + 1:
		p.pas()
		if Temps.nouveau_mois(p.monde):
			return

func test_depart_de_1607() -> void:
	var p := Partie.new(1)
	egal(Economie.caisse(p.monde, "fra"), 700.0, "Trésor de la France :")
	egal(Economie.caisse(p.monde, "esp"), 900.0, "Trésor de l'Espagne :")
	egal(Economie.impot(p.monde, "fra"), "norm", "Impôt de départ :")
	egal(Economie.ordre(p.monde, "paris"), 60, "Ordre de Paris (Sully y est) :")
	egal(Economie.ordre(p.monde, "amiens"), 50, "Ordre d'Amiens :")
	egal(Economie.caisse(p.monde, "hur"), 0.0, "Une nation n'a pas de trésor :")

func test_cloture_du_mois() -> void:
	var p := Partie.new(1)
	# Clôture sans dépense hors budget : on coupe pour ce test le comptoir que l'ordinateur
	# ouvrirait en Acadie le premier mois (80 or, commerce._ia_comptoirs).
	p.monde.etat.commerce["sans_ia_comptoirs"] = true
	var b := Economie.budget(p.monde, "fra")
	verifier(b["recettes"] > 0 and b["depenses"] > 0, "Budget de la France : %s" % str(b))
	_jusqu_a_la_cloture(p)
	egal(int(Temps.jour(p.monde)), 30, "Clôture au jour :")
	var c := Economie.comptes(p.monde, "fra")
	for k in b:
		egal(c[k], b[k], "Comptes du mois, %s :" % k)
	egal(c["entrees"], 0.0, "Rien hors budget :")
	var marches := Couronne.Marches.comptes(Couronne.marches(p.monde).pays.fra)
	egal(Economie.caisse(p.monde, "fra"), 700.0 + b["solde"] + marches.recettes - marches.charges, "Trésor après un mois (marchés compris) :")

func test_impot_par_commande() -> void:
	var p := Partie.new(1)
	egal(_ordre(p, "fixer_impot", "ia:fra", {"camp": "fra", "impot": "haut"}), "", "Impôt lourd :")
	egal(Economie.impot(p.monde, "fra"), "haut", "Impôt noté :")
	verifier(_ordre(p, "fixer_impot", "joueur1", {"camp": "fra", "impot": "bas"}) != "", "Un joueur sans la France est refusé")
	verifier(_ordre(p, "fixer_impot", "ia:fra", {"camp": "fra", "impot": "dime"}) != "", "Impôt inconnu refusé")
	verifier(_ordre(p, "fixer_impot", "ia:hur", {"camp": "hur", "impot": "haut"}) != "", "Une nation ne lève pas l'impôt")
	verifier(_ordre(p, "fixer_impot", "ia:fra", {"camp": 3}) != "", "Ordre mal formé refusé")
	var lourd: int = Economie.budget(p.monde, "fra")["recettes"]
	Economie.fixer_impot(p.monde, "fra", "norm")
	verifier(lourd > Economie.budget(p.monde, "fra")["recettes"], "L'impôt lourd rapporte plus")
	Economie.fixer_impot(p.monde, "fra", "haut")
	_jusqu_a_la_cloture(p)
	egal(Economie.ordre(p.monde, "amiens"), 47, "Amiens perd 3 points d'ordre sous l'impôt lourd :")

func test_caisse() -> void:
	var p := Partie.new(1)
	verifier(Economie.payer(p.monde, "fra", 200.0), "Payer 200")
	egal(Economie.caisse(p.monde, "fra"), 500.0, "Reste :")
	verifier(not Economie.payer(p.monde, "fra", 600.0), "Payer plus que la caisse est refusé")
	egal(Economie.caisse(p.monde, "fra"), 500.0, "Rien n'est pris :")
	Economie.encaisser(p.monde, "c1", 12.5)
	egal(Economie.caisse(p.monde, "c1"), 12.5, "Une compagnie reçoit une caisse :")
	egal(Economie.vue_compagnie(p.monde, "c1"), {"or": 12.5}, "Vue de l'écran Compagnie :")
	egal(Economie.budget(p.monde, "c1")["solde"], 0, "Pas de budget de puissance pour une compagnie :")
	_jusqu_a_la_cloture(p)
	egal(Economie.comptes(p.monde, "fra")["sorties"], 200.0, "Le paiement figure dans les comptes du mois :")

# Conquêtes et révoltes qui rendent une ville : il faut que la carte tienne les
# maîtres des lieux (fil K, temps 2). D'ici là ces tests ne vérifient que le refus.
func _carte_cede(p: Partie) -> bool:
	if Economie._carte_tient("ceder"):
		return true
	verifier(Economie._ceder(p.monde, "amiens", "esp") != "", "Sans la carte, une cession est refusée")
	return false

func test_conquete() -> void:
	var p := Partie.new(1)
	if not _carte_cede(p):
		return
	egal(Economie._ceder(p.monde, "amiens", "esp"), "", "Amiens cédée :")
	p.jouer(Temps.PAS_PAR_JOUR)
	egal(Economie.ordre(p.monde, "amiens"), 35, "Conquête vue au relevé du jour :")
	_jusqu_a_la_cloture(p)
	# 35 à la conquête, puis vers la cible : 50 − 25 (conquête) = 25, soit 32.
	egal(Economie.ordre(p.monde, "amiens"), 32, "Ordre d'Amiens conquise :")
	verifier("amiens" in Economie._lieux_de(p.monde, "esp"), "Amiens est espagnole")

# Une ville sous 12 sans troupes se révolte une fois sur deux : on la maintient
# au plus bas jusqu'à la révolte, dans une partie à graine fixe.
func _jusqu_a_la_revolte(p: Partie, lieu: String) -> bool:
	for mois in 24:
		p.monde.etat["economie"]["ordre"][lieu] = 3
		_jusqu_a_la_cloture(p)
		for a in p.monde.etat["economie"]["avis"]:
			if a["texte"].begins_with("Révolte"):
				return true
	return false

func test_revolte_d_une_ville_conquise() -> void:
	var p := Partie.new(5)
	if not _carte_cede(p):
		return
	Economie._ceder(p.monde, "amiens", "esp")
	verifier(_jusqu_a_la_revolte(p, "amiens"), "Amiens finit par se révolter")
	egal(Economie.maitre(p.monde, "amiens"), "fra", "Amiens revient à la France :")
	egal(Economie.ordre(p.monde, "amiens"), -1, "Ordre inconnu jusqu'à la clôture suivante :")

func test_revolte_d_une_ville_de_1607() -> void:
	var p := Partie.new(5)
	verifier(_jusqu_a_la_revolte(p, "amiens"), "Amiens finit par se révolter")
	egal(Economie.maitre(p.monde, "amiens"), "fra", "Amiens reste française :")
	verifier(Economie.ordre(p.monde, "amiens") < 12, "L'ordre ne remonte pas d'un coup")
	verifier(p.monde.etat["economie"]["revoltes"].has("amiens"), "Révolte notée")

func test_meme_graine_memes_revoltes() -> void:
	var a := Partie.new(9)
	var b := Partie.new(9)
	_jusqu_a_la_revolte(a, "amiens")
	_jusqu_a_la_revolte(b, "amiens")
	egal(a.monde.etat["economie"], b.monde.etat["economie"], "Même graine, même économie :")

func test_solde_impayee() -> void:
	var p := Partie.new(1)
	# Une grosse armée de tercios coûte plus que ce que rapportent les villes françaises.
	var regiments := []
	for i in 80:
		regiments.append({"type": "tercio", "hommes": 1500.0})
	p.monde.etat["troupes"]["armees"]["a_test"] = {"camp": "fra", "nom": "Essai", "general": "",
		"lieu": "paris", "place": false, "moral": 65.0, "mutinee": false, "regiments": regiments}
	verifier(Economie.payer(p.monde, "fra", 700.0), "Vider le trésor")
	_jusqu_a_la_cloture(p)
	var marches := Couronne.Marches.comptes(Couronne.marches(p.monde).pays.fra)
	egal(Economie.caisse(p.monde, "fra"), float(maxi(0, marches.recettes - marches.charges)), "Trésor vide (droits des marchés seuls) :")
	verifier(p.monde.etat["troupes"]["impayes"].has("fra"), "La solde des armées françaises est impayée")

func test_un_an_et_reprise() -> void:
	var a := Partie.new(7)
	a.jouer(6 * MOIS)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(a))
	a.jouer(6 * MOIS)
	verifier(not r.has("refus"), "Reprise : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var b: Partie = r.partie
	b.jouer(6 * MOIS)
	egal(Economie.caisse(b.monde, "fra"), Economie.caisse(a.monde, "fra"), "Même trésor après reprise :")
	egal(b.monde.etat["economie"], a.monde.etat["economie"], "Même état de l'économie :")
	for camp in ["fra", "esp", "ang", "hol", "por", "sue", "dan"]:
		verifier(Economie.caisse(a.monde, camp) >= 0.0, "Trésor positif : " + camp)

# Équilibre de départ : l'Espagne reste la plus riche, sans écraser les autres.
func test_equilibre_de_1607() -> void:
	var p := Partie.new(1)
	egal(Economie.part_versee("lahavane"), Economie.PART_OUTRE_MER, "La Havane verse le quart :")
	egal(Economie.part_versee("madrid"), 1.0, "Madrid verse tout :")
	var esp: int = Economie.budget(p.monde, "esp")["solde"]
	var fra: int = Economie.budget(p.monde, "fra")["solde"]
	verifier(esp > fra, "L'Espagne gagne plus que la France (%d contre %d)" % [esp, fra])
	verifier(esp < 3 * fra, "Mais moins du triple (%d contre %d)" % [esp, fra])
	# 750 : depuis 1607, les armées tenues dans leurs villes sont en garnison, à demi-solde (V250, garnison.gd)
	verifier(esp < 750, "Moins de 750 or par mois pour l'Espagne (%d)" % esp)
