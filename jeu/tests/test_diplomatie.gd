extends "res://tests/cas.gd"

# Domaine diplomatie : règles comparées à l'ancien jeu (blocs 166 et 171),
# guerres historiques de 1607 à 1615, commandes et faveur des compagnies.

const D = preload("res://simulation/diplomatie.gd")
const Monde = preload("res://simulation/monde.gd")
const Commande = preload("res://commandes/commande.gd")
const Commandes = preload("res://commandes/diplomatie.gd")

const ECART := 0.000001
var _ref := {}

func _cas(regle: String) -> Array:
	if _ref.is_empty():
		_ref = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/diplomatie.json"))
	return _ref.regles[regle].cas

func _proche(a: float, b: float) -> bool:
	return absf(a - b) <= ECART

# ---------- références de l'ancien jeu ----------

func test_date_echeance() -> void:
	for c in _cas("date_echeance"):
		egal(D.date_echeance(int(c.entree.jour)), c.attendu, c.nom)

func test_cout_guerre() -> void:
	for c in _cas("cout_guerre"):
		var m: Array = c.entree.motifs.map(func(x): return {"fort": x.fort, "texte": x.texte})
		var r := D.cout_guerre(c.entree.relation, int(c.entree.treve), c.entree.nom_treve, m)
		egal(r.reputation, int(c.attendu.reputation), c.nom + " réputation")
		egal(r.mefiance, int(c.attendu.mefiance), c.nom + " méfiance")
		egal(r.texte, c.attendu.texte, c.nom + " texte")

func test_renforts() -> void:
	for c in _cas("renforts"):
		var e := D.etat_de_depart()
		e.relations.clear(); e.treves.clear(); e.unions.clear(); e.jour = 0
		for r in c.entree.relations:
			if r[2] != "paix":
				e.relations[D.cle(r[0], r[1])] = r[2]
		for k in c.entree.treves:
			e.treves[k] = 900
		if not c.entree.union.is_empty():
			e.unions[D.cle(c.entree.union[0], c.entree.union[1])] = {"chef": c.entree.union[0], "fin": 99999, "nom": "union"}
		for j in c.entree.joueurs:
			e.maitres[j] = "joueur"
		egal(D.renforts(e, c.entree.agresseur, c.entree.attaque), c.attendu, c.nom)

func test_juge_paix() -> void:
	for c in _cas("juge_paix"):
		var x: Dictionary = c.entree.duplicate(true)
		x.ennemis_de_s = []
		for g in c.entree.guerres:
			if g.has("esp"):
				x.ennemis_de_s.append(g[0] if g[1] == "esp" else g[1])
		var r := D.juge_paix("esp", "fra", x)
		egal(r.accepte, c.attendu.accepte, c.nom + " accepté")
		verifier(_proche(r.score, c.attendu.score), "%s score attendu %s, obtenu %s" % [c.nom, c.attendu.score, r.score])
		egal(r.raisons.size(), c.attendu.raisons.size(), c.nom + " nombre de raisons")
		for i in mini(r.raisons.size(), c.attendu.raisons.size()):
			egal(r.raisons[i][0], c.attendu.raisons[i][0], c.nom + " raison")
			verifier(_proche(r.raisons[i][1], c.attendu.raisons[i][1]), "%s poids de « %s »" % [c.nom, r.raisons[i][0]])

func test_regard_cour() -> void:
	for c in _cas("regard_cour"):
		var r := D.regard_cour(c.entree.a, c.entree.b, c.entree)
		for k in ["opinion", "confiance", "danger", "dependance", "exposition"]:
			egal(r[k], int(c.attendu[k]), "%s %s" % [c.nom, k])
		egal(r.rival, c.attendu.rival, c.nom + " rival")
		egal(r.attitude, c.attendu.attitude, c.nom + " attitude")

# ---------- départ et calendrier ----------

func test_depart_1607() -> void:
	var e := D.etat_de_depart()
	egal(D.relation(e, "fra", "hol"), "allie", "France et Provinces-Unies")
	egal(D.partenaire(e, "esp"), "por", "Union ibérique")
	egal(e.treves[D.cle("esp", "hol")], D.jour_de("1609-04-09"), "Cessez-le-feu")
	egal(D.jour_de("1640-12-01"), 12150, "Fin de l'union comme dans l'ancien jeu")
	egal(D.ennemis(e, "esp"), [], "Aucune guerre au départ")

func _derouler(e: Dictionary, de: int, a: int) -> Dictionary:
	var vu := {}
	for j in range(de, a + 1):
		D.quotidien(e, j)
		for k in e.guerres:
			if not vu.has(k):
				vu[k] = [j, -1]
		for k in vu:
			if vu[k][1] < 0 and not e.guerres.has(k):
				vu[k][1] = j
	return vu

func test_guerres_historiques_1607_1615() -> void:
	var e := D.etat_de_depart()
	var vu := _derouler(e, 0, D.jour_de("1615-12-30"))
	var attendu := {
		"emp|hol": ["1610-07-28", "1610-09-01"], "emp|fra": ["1610-07-28", "1610-09-01"],
		"dan|sue": ["1611-04-04", "1613-01-20"], "esp|sav": ["1614-09-01", "1615-06-21"]}
	egal(vu.keys().size(), attendu.size(), "Nombre de guerres")
	for k in attendu:
		verifier(vu.has(k), "Guerre absente : " + k)
		if vu.has(k):
			egal(vu[k], [D.jour_de(attendu[k][0]), D.jour_de(attendu[k][1])], "Début et fin de " + k)
	egal(e.guerres, {}, "Paix générale fin 1615")
	egal(e.treves[D.cle("esp", "hol")], D.jour_de("1621-04-09"), "Trêve de Douze Ans")
	egal(e.noms_treves[D.cle("esp", "hol")], "trêve de Douze Ans", "Nom de la trêve")
	verifier(D.treve(e, "dan", "sue") > 0, "Trêve après Knäred")
	egal(e.guerres.has(D.cle("esp", "hol")), false, "La trêve tient")
	egal(e.joues.size(), 10, "Événements joués")
	egal(D.relation(e, "fra", "hol"), "allie", "L'alliance franco-hollandaise tient")

func test_treves_qui_expirent_et_restauration() -> void:
	var e := D.etat_de_depart()
	_derouler(e, 0, 12180)
	egal(e.treves.has(D.cle("esp", "hol")), false, "Trêve de Douze Ans expirée")
	egal(e.unions, {}, "Union ibérique finie")
	egal(e.motifs.size(), 1, "Motif daté de l'Espagne")
	egal(e.motifs[0].o, "por", "Contre le Portugal")

func test_restauration_finit_les_guerres_suivies() -> void:
	var e := D.etat_de_depart()
	e.jour = 12000
	D.declarer(e, "fra", "esp", "test")
	verifier(D.en_guerre(e, "fra", "por"), "Le Portugal suit")
	D.quotidien(e, 12150)
	verifier(not D.en_guerre(e, "fra", "por"), "Libre de l'union, le Portugal fait la paix")
	verifier(D.en_guerre(e, "fra", "esp"), "L'Espagne reste en guerre")

func test_portugal_joue_suit_la_paix_de_l_espagne() -> void:
	var e := D.etat_de_depart()
	e.maitres["por"] = "joueur1"
	e.jour = 0
	D.declarer(e, "fra", "esp", "test")
	D.faire_paix(e, "fra", "esp")
	verifier(not D.en_guerre(e, "fra", "por"), "Même roi : la paix de l'Espagne vaut pour lui")

func test_histoire_epargne_les_couronnes_jouees() -> void:
	var e := D.etat_de_depart()
	e.maitres["dan"] = "joueur1"
	_derouler(e, 0, D.jour_de("1611-05-01"))
	verifier(not D.en_guerre(e, "dan", "sue"), "Un Danemark joué choisit sa guerre")

func test_cadet_joue_garde_l_union() -> void:
	var e := D.etat_de_depart()
	e.maitres["por"] = "joueur1"
	e.jour = 12149
	D.quotidien(e, 12150)
	egal(e.unions.size(), 1, "Un Portugal joué décide lui-même")

# ---------- commandes ----------

func _monde() -> Object:
	var m = Monde.new(7)
	D.preparer(m)
	m.etat.diplomatie.jour = 0
	return m

func _ordre(m, type: String, joueur: String, donnees: Dictionary) -> String:
	var c = Commande.creer(type, joueur, m.tick, donnees)
	var r = Commandes.TYPES[type]
	var refus = r.refus(m, c)
	if refus == "":
		r.executer(m, c)
	return refus

func test_declaration_sans_motif() -> void:
	var m = _monde()
	var e: Dictionary = m.etat.diplomatie
	egal(D.cout_guerre_de(m, "fra", "esp").texte, "motif faible, litige de frontière", "Frontière commune en Flandre")
	egal(D.cout_guerre_de(m, "fra", "sue").texte, "aucun motif ni frontière commune", "Pas de frontière avec la Suède")
	e.reputation.fra = 50
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "esp"}), "")
	egal(e.reputation.fra, 45, "Réputation −5 (motif faible)")
	egal(D.cout_guerre_de(m, "fra", "sue").reputation, 15, "Coût lu par l'écran")
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "sue"}), "")
	egal(e.reputation.fra, 30, "Réputation −15 sans motif")
	egal(D.cout_guerre_de(m, "hol", "por").texte, "motif reconnu, secourir la France", "Secours d'un allié")
	egal(e.mefiance.fra, 1080, "Les cours se méfient trois ans")
	verifier(D.en_guerre(e, "fra", "por"), "Le Portugal suit l'Espagne (même roi)")
	egal(e.guerres[D.cle("fra", "por")].liee, D.cle("fra", "esp"), "Guerre liée")
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "esp"}), "Déjà en guerre")

func test_rupture_de_treve_et_union() -> void:
	var m = _monde()
	var e: Dictionary = m.etat.diplomatie
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "esp", "contre": "por"}), "Les deux couronnes ont le même roi : ni guerre ni rupture tant que l'union tient")
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "esp", "contre": "hol"}), "")
	egal(e.reputation.esp, 25, "Trêve rompue : −25")
	verifier(D.en_guerre(e, "fra", "esp"), "La France secourt les Provinces-Unies")
	verifier(D.en_guerre(e, "por", "hol"), "Le Portugal suit l'Espagne")

func test_paix_proposee() -> void:
	var m = _monde()
	var e: Dictionary = m.etat.diplomatie
	_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "esp"})
	egal(_ordre(m, "proposer_paix", "ia", {"par": "fra", "contre": "esp"}), "")
	verifier(D.en_guerre(e, "fra", "esp"), "Paix blanche refusée tout de suite")
	egal(e.reponses.fra, "Ils se croient les plus forts, On ne traite pas sans raison", "Raisons du refus : forces réelles")
	egal(_ordre(m, "proposer_paix", "ia", {"par": "fra", "contre": "esp"}), "Une démarche par mois : attendez encore")
	e.jour = 720
	var or_fra: float = m.etat.economie.tresors.fra
	var or_esp: float = m.etat.economie.tresors.esp
	egal(_ordre(m, "proposer_paix", "ia", {"par": "fra", "contre": "esp", "or": 500}), "")
	verifier(not D.en_guerre(e, "fra", "esp"), "Paix après deux ans, 500 or offerts")
	egal(m.etat.economie.tresors.fra, or_fra - 500, "L'indemnité quitte le trésor français")
	egal(m.etat.economie.tresors.esp, or_esp + 500, "… et entre au trésor espagnol")
	verifier(not D.en_guerre(e, "fra", "por"), "Paix liée avec le Portugal")
	egal(D.treve(e, "fra", "esp"), 720 + D.TREVE, "Trêve de cinq ans")
	egal(e.traites[0][1], "Paix entre la France et le Portugal", "Dernier traité")

func test_paix_blanche_au_plus_faible() -> void:
	var m = _monde()
	var e: Dictionary = m.etat.diplomatie
	_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "dan"})
	e.jour = 720
	egal(_ordre(m, "proposer_paix", "ia", {"par": "fra", "contre": "dan"}), "")
	verifier(not D.en_guerre(e, "fra", "dan"), "Le Danemark, plus faible, accepte la paix blanche après deux ans")
	egal(e.traites[0][1], "Paix entre la France et le Danemark : chacun garde ce qu'il tient", "Termes notés")

func test_refus_des_commandes() -> void:
	var m = _monde()
	m.etat.diplomatie.maitres["fra"] = "joueur1"
	egal(_ordre(m, "declarer_guerre", "ia", {"par": "fra", "contre": "esp"}), "Vous ne parlez pas au nom de cette couronne")
	egal(_ordre(m, "declarer_guerre", "joueur1", {"par": "fra", "contre": "xyz"}), "Couronne inconnue")
	egal(_ordre(m, "declarer_guerre", "joueur1", {"par": "fra"}), "Commande mal formée")
	egal(_ordre(m, "proposer_paix", "joueur1", {"par": "fra", "contre": "esp"}), "Pas en guerre avec cette couronne")
	egal(_ordre(m, "proposer_paix", "joueur1", {"par": "fra", "contre": "esp", "or": 1.5}), "L'indemnité doit être un nombre entier, de −1 000 à 1 000")
	egal(_ordre(m, "rompre_alliance", "joueur1", {"par": "fra", "avec": "esp"}), "Pas d'alliance à rompre")
	egal(_ordre(m, "proposer_alliance", "joueur1", {"par": "fra", "a": "hol"}), "Déjà alliés")

func test_alliances() -> void:
	var m = _monde()
	var e: Dictionary = m.etat.diplomatie
	egal(_ordre(m, "rompre_alliance", "ia", {"par": "fra", "avec": "hol"}), "")
	egal(D.relation(e, "fra", "hol"), "paix", "Alliance rompue")
	egal(_ordre(m, "proposer_alliance", "ia", {"par": "fra", "a": "esp"}), "")
	egal(D.relation(e, "fra", "esp"), "paix", "L'Espagne, rivale, refuse")
	egal(e.reponses.fra, "Refus : la cour (l'Espagne) se dit méfiante envers vous, pas assez pour s'allier", "Raison lisible")
	egal(_ordre(m, "rompre_alliance", "ia", {"par": "esp", "avec": "por"}), "Les deux couronnes ont le même roi : pas de rupture tant que l'union tient")
	# Ennemi commun : la Suède et le Danemark en guerre, l'Angleterre aussi contre le Danemark.
	D.declarer(e, "dan", "sue", "test", false)
	D.declarer(e, "ang", "dan", "test", false)
	e.jour = 100
	egal(_ordre(m, "proposer_alliance", "ia", {"par": "ang", "a": "sue"}), "")
	egal(D.relation(e, "ang", "sue"), "allie", "Alliance contre un ennemi commun")

# ---------- faveur ----------

func test_faveur_des_compagnies() -> void:
	var e := D.etat_de_depart()
	e.jour = 0
	D.contrat_regle(e, "c1", "fra", 3)
	egal(D.faveur(e, "c1", "fra"), 3, "Commission réussie")
	egal(D.niveau_faveur(3), "estimee", "Estimée")
	D.declarer(e, "esp", "fra", "test", false)
	D.action(e, "c1", "esp")
	egal(D.faveur(e, "c1", "esp"), -2, "Une victoire contre l'Espagne")
	egal(D.faveur(e, "c1", "fra"), 4, "… plaît à la France, en guerre contre elle")
	egal(D.faveur(e, "c1", "hol"), 0, "… pas aux Provinces-Unies, en paix")
	for i in 10:
		D.contrat_regle(e, "c1", "fra", 3)
	egal(D.faveur(e, "c1", "fra"), D.FAVEUR_MAX, "Bornée")
	egal(D.niveau_faveur(-5), "hostile", "Hostile")
	egal(D.niveau_faveur(-1), "mefiante", "Méfiante")
	egal(D.niveau_faveur(1), "neutre", "Neutre")
	egal(D.niveau_faveur(5), "favorite", "Favorite")
	D.quotidien(e, 359)
	egal(D.faveur(e, "c1", "fra"), 10, "Pas d'érosion avant un an")
	for j in range(360, 400):
		D.quotidien(e, j)
	egal(D.faveur(e, "c1", "fra"), 9, "Un point de moins après un an sans service")
	egal(D.faveur(e, "c1", "esp"), -1, "La rancune s'efface aussi")

# ---------- état sauvegardable ----------

func _seulement_donnees(v) -> bool:
	if v is Dictionary:
		return v.keys().all(func(k): return k is String) and v.values().all(_seulement_donnees)
	if v is Array:
		return v.all(_seulement_donnees)
	return v is int or v is float or v is String or v is bool

func test_etat_sans_objet() -> void:
	var e := D.etat_de_depart()
	_derouler(e, 0, 1500)
	D.contrat_regle(e, "c1", "fra", 2)
	verifier(_seulement_donnees(e), "L'état ne garde que des nombres et des textes")
	var relu = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(e))))
	verifier(relu == e, "L'état relu par la sauvegarde typée est identique")

# ---------- temps 2 : branchée sur la date de la partie ----------

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

# Saute près d'une date (le temps est réglé à la main) puis joue des pas.
func _jusqu_a(p, jour: float, pas_joues: int) -> void:
	p.monde.etat.temps.jour = jour
	p.jouer(pas_joues)

func test_premier_pas_de_la_partie() -> void:
	var p = Partie.new(3)
	egal(p.monde.etat.diplomatie.jour, 0, "Le 1er mars 1607 avant le premier pas")
	p.jouer(1)
	egal(p.monde.etat.diplomatie.jour, 0, "Le 1er mars 1607 est traité")
	egal(D.relation_de(p.monde, "fra", "hol"), "allie", "Alliance au départ")

func test_la_date_fait_eclater_les_guerres() -> void:
	var p = Partie.new(3)
	p.jouer(1)
	_jusqu_a(p, D.jour_de("1609-04-09") - 0.02, 3)
	egal(p.monde.etat.diplomatie.noms_treves[D.cle("esp", "hol")], "trêve de Douze Ans", "Trêve signée à sa date")
	egal(p.monde.etat.diplomatie.joues.size(), 2, "Clèves et la trêve, rattrapés dans l'ordre")
	_jusqu_a(p, D.jour_de("1611-04-04") - 0.02, 3)
	verifier(D.en_guerre_de(p.monde, "dan", "sue"), "Guerre de Kalmar")
	var g := D.guerres_en_cours(p.monde)
	egal(g.size(), 1, "Une guerre en cours (Juliers est finie)")
	egal(g[0].nom_a, "le Danemark", "Le Danemark déclare")
	egal(D.chronique(p.monde)[0], ["4 avril 1611", "Christian IV déclare la guerre à la Suède : c'est la guerre de Kalmar."], "Chronique")
	_jusqu_a(p, D.jour_de("1615-12-30"), 2)
	egal(D.guerres_en_cours(p.monde), [], "Paix générale fin 1615")

func test_vue_pour_l_ia() -> void:
	var p = Partie.new(3)
	p.jouer(1)
	p.monde.etat.diplomatie.maitres["fra"] = "joueur1"
	var v := D.vue(p.monde)
	egal(v.relations, {"esp|por": "allie", "fra|hol": "allie"}, "Relations")
	egal(v.treves, {"esp|hol": D.jour_de("1609-04-09")}, "Trêves en cours")
	egal(v.humains, ["fra"], "Couronnes jouées")
	egal(v.depuis[D.cle("fra", "esp")], D.DEPUIS_TOUJOURS, "Paire jamais changée")
	D.declarer(p.monde.etat.diplomatie, "dan", "sue", "test", false)
	_jusqu_a(p, 10.5, 1)
	egal(D.vue(p.monde).depuis[D.cle("dan", "sue")], 10, "Jours écoulés depuis la déclaration")

func test_faveur_signalee() -> void:
	var p = Partie.new(3)
	p.jouer(1)
	D.signaler_contrat(p.monde, "c1", "fra", 2)
	D.signaler_action(p.monde, "c1", "esp")
	var f := D.faveurs_de(p.monde, "c1")
	egal(f.fra.n, 2, "Faveur de la France")
	egal(f.fra.texte, "Estimée", "Niveau")
	egal(f.esp.n, -2, "Rancune de l'Espagne")
	egal(f.dan.texte, "Neutre", "Sans service")
	var v := D.vue_compagnie(p.monde, "c1")
	egal(v.faveur.size(), 7, "Sept couronnes à l'écran Compagnie")
	egal(v.faveur["France"], 2, "Faveur de la France par son nom")
	egal(v.faveur["Espagne"], -2, "Faveur de l'Espagne par son nom")

func test_commande_par_la_partie_et_reprise() -> void:
	var p = Partie.new(3)
	p.jouer(1)
	egal(p.soumettre(Commande.creer("declarer_guerre", "ia", p.monde.tick, {"par": "fra", "contre": "esp"})), "")
	p.jouer(1)
	egal(p.journal[-1].refus, "", "Commande appliquée")
	verifier(D.en_guerre_de(p.monde, "fra", "esp"), "Guerre déclarée")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Reprise")
	var q = r.partie
	p.jouer(40)
	q.jouer(40)
	egal(q.monde.vers_dict(), p.monde.vers_dict(), "Même état après reprise")
	var d: Dictionary = p.vers_dict()
	d.monde.etat.diplomatie.erase("guerres")
	verifier(Partie.new().charger(d) != "", "Sauvegarde incomplète refusée")
