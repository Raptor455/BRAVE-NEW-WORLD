extends "res://tests/cas.gd"

# Buts, score et fin de partie (simulation/buts.gd), portés du bloc 162 de l'ancien
# jeu : mesures au départ de 1607, établissements fondés, capitale prise puis perdue,
# paix d'Utrecht le 11 avril 1713, sauvegarde.

const Monde = preload("res://simulation/monde.gd")
const Buts = preload("res://simulation/buts.gd")
const Carte = preload("res://simulation/carte.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _monde() -> Monde:
	return Monde.new(1607)

func _but(m, p: String, id: String) -> Dictionary:
	for b in Buts.etat(m, p).buts:
		if b.id == id:
			return b
	return {}

func test_depart_1607() -> void:
	var m := _monde()
	egal(Buts.puissances().size(), 5, "Cinq puissances jouables ont des buts :")
	egal(_but(m, "fra", "precarre").part, 0.0, "Lille, Dunkerque et Besançon sont espagnoles en 1607 :")
	egal(_but(m, "esp", "couronnes").part, 1.0, "L'Espagne tient ses couronnes d'Europe :")
	egal(_but(m, "hol", "republique").part, 1.0, "La République tient ses villes :")
	verifier(Buts.score(m, "esp") > Buts.score(m, "fra"), "L'Espagne part devant la France : %d contre %d" % [Buts.score(m, "esp"), Buts.score(m, "fra")])
	egal(Buts.rang(m).size(), 5, "Classement des cinq :")

func test_lieux_pris_et_etablissement_fonde() -> void:
	var m := _monde()
	Carte.ceder(m, "lille", "fra")
	egal(_but(m, "fra", "precarre").mesure, "1 sur 3", "Lille prise :")
	var avant: int = Buts.etablissements(m, "fra", "nfrance")
	var q := Carte.lieu("quebec")
	m.etat.colonisation.etablissements["cv1"] = {"camp": "fra", "x": q.x, "y": q.y, "site": "quebec"}
	egal(Buts.etablissements(m, "fra", "nfrance"), avant + 1, "Québec fondé compte en Nouvelle-France :")

func test_capitale_un_an() -> void:
	var m := _monde()
	m.etat.diplomatie.maitres["fra"] = "j1"
	m.etat.diplomatie.relations[Diplomatie.cle("esp", "fra")] = "guerre"
	verifier(Diplomatie.en_guerre_de(m, "esp", "fra"), "Guerre posée entre l'Espagne et la France")
	Carte.ceder(m, "paris", "esp")
	Buts.mensuel(m, 30)
	egal(Buts.chute(m, "fra"), 30, "Chute de Paris notée :")
	verifier(Buts.fin(m).is_empty(), "La partie continue pendant l'année de grâce")
	Buts.mensuel(m, 30 + 360)
	egal(Buts.fin(m).get("raison"), "capitale", "Un an sans reprendre Paris : la partie est jugée :")
	egal(Buts.fin(m).s.fra.verdict, "defaite", "Défaite pour la France :")

func test_capitale_reprise() -> void:
	var m := _monde()
	m.etat.diplomatie.maitres["fra"] = "j1"
	m.etat.diplomatie.relations[Diplomatie.cle("esp", "fra")] = "guerre"
	Carte.ceder(m, "paris", "esp")
	Buts.mensuel(m, 30)
	Carte.ceder(m, "paris", "fra")
	Buts.mensuel(m, 60)
	egal(Buts.chute(m, "fra"), -1, "Paris reprise :")
	Buts.mensuel(m, 30 + 360)
	verifier(Buts.fin(m).is_empty(), "Pas de fin après la reprise")

func test_couronne_de_l_ia_sans_regle_de_capitale() -> void:
	var m := _monde()
	m.etat.diplomatie.relations[Diplomatie.cle("esp", "fra")] = "guerre"
	Carte.ceder(m, "paris", "esp")
	Buts.mensuel(m, 30)
	egal(Buts.chute(m, "fra"), -1, "La règle de la capitale ne vaut que pour une couronne jouée :")

func test_paix_d_utrecht() -> void:
	var m := _monde()
	Buts.mensuel(m, Buts.FIN - 10)
	verifier(Buts.fin(m).is_empty(), "Pas de fin avant le 11 avril 1713")
	Buts.mensuel(m, Buts.FIN)
	var f := Buts.fin(m)
	egal(f.raison, "1713", "Paix d'Utrecht :")
	egal(f.s.size(), 5, "Un verdict par puissance :")
	egal(f.s.esp.verdict, Buts.Couronne.verdict(f.s.esp.score), "Verdict selon les seuils :")
	Buts.mensuel(m, Buts.FIN + 30)
	egal(Buts.fin(m).jour, f.jour, "La partie continue sans être jugée deux fois :")

func test_releve_annuel_et_sauvegarde() -> void:
	var m := _monde()
	Buts.mensuel(m, 360)
	egal(Buts.historique(m).size(), 1, "Un relevé par an :")
	egal(Buts.historique(m)[0].an, 1608, "Relevé de 1608 :")
	var d: Dictionary = m.vers_dict()
	var n := Monde.new(1607)
	egal(n.charger(d), "", "Rechargement :")
	egal(Buts.historique(n), Buts.historique(m), "Historique gardé :")
	n.etat.erase("buts")
	egal(Buts.fin(n), {}, "Une sauvegarde d'avant les buts repart d'un état neuf :")

const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")

func _choix(m, joueur: String, p: String, choix: String) -> String:
	return Registre.appliquer(m, Commande.creer("buts_choisir", joueur, m.tick, {"puissance": p, "choix": choix}))

# Cinq buts tenus pour l'Espagne jouée : on force la mesure par les buts atteints.
func _espagne_comblee(m) -> void:
	m.etat.diplomatie.maitres["esp"] = "j1"
	Buts._cache.clear()
	var e := Buts.etat(m, "esp")
	for b in e.buts:
		b.part = 1.0
	e.faits = 5

func test_offre_de_triomphe_puis_conclure() -> void:
	var m := _monde()
	_espagne_comblee(m)
	egal(_choix(m, "j1", "esp", "conclure"), "Aucune offre de triomphe en attente", "Pas d'offre avant un relevé :")
	Buts.mensuel(m, 0)
	verifier(not Buts.offre(m, "esp"), "Pas d'offre au jour 0")
	Buts.mensuel(m, 30)
	verifier(Buts.offre(m, "esp"), "Cinq buts tenus au relevé : offre de triomphe")
	egal(_choix(m, "j2", "esp", "conclure"), "Cette couronne n'est pas la vôtre", "Seul son joueur conclut :")
	egal(_choix(m, "j1", "esp", "conclure"), "", "Conclure :")
	egal(Buts.fin(m).raison, "triomphe", "Partie jugée sur un triomphe :")
	verifier(not Buts.offre(m, "esp"), "Plus d'offre après la fin")
	egal(_choix(m, "j1", "esp", "libre"), "", "Continuer sans échéance :")
	verifier(Buts.libre(m) >= 0, "Le choix de continuer est noté")
	egal(_choix(m, "j1", "esp", "libre"), "La partie n'est pas jugée", "Une seule fois :")

func test_poursuivre_jusqu_en_1713() -> void:
	var m := _monde()
	_espagne_comblee(m)
	Buts.mensuel(m, 30)
	egal(_choix(m, "j1", "esp", "poursuivre"), "", "Poursuivre :")
	verifier(not Buts.offre(m, "esp"), "L'offre refusée ne revient pas")
	egal(m.etat.buts.suite.has("esp"), true, "Le refus est noté :")
	m.etat.buts.off.erase("esp")
	Buts._cache.clear()
	_espagne_comblee(m)
	Buts.mensuel(m, 60)
	verifier(Buts.offre(m, "esp") == false, "Ni au relevé suivant, même si l'offre est refaite")
	verifier(Buts.fin(m).is_empty(), "La partie continue")
	egal(_choix(m, "j1", "esp", "libre"), "La partie n'est pas jugée", "Pas de « continuer » avant la fin :")

func test_offre_seulement_en_solo_et_buts_tenus() -> void:
	var m := _monde()
	_espagne_comblee(m)
	m.etat.diplomatie.maitres["fra"] = "j2"
	Buts.mensuel(m, 30)
	verifier(not Buts.offre(m, "esp"), "Deux couronnes jouées : pas d'offre")
	m.etat.diplomatie.maitres.erase("fra")
	Buts.mensuel(m, 60)
	verifier(Buts.offre(m, "esp"), "Seul : offre")
	m.tick += 1
	Buts._cache.clear()
	egal(_choix(m, "j1", "esp", "conclure"), "Vos cinq buts ne sont plus tous tenus", "Un but perdu depuis l'offre :")

func test_pas_de_suite_apres_une_defaite() -> void:
	var m := _monde()
	Buts.finir(m, 400, "capitale")
	egal(_choix(m, "j1", "fra", "libre"), "La partie n'est pas jugée", "Pas de « continuer » après une défaite :")

func test_couronne_de_l_ia_sans_offre() -> void:
	var m := _monde()
	_espagne_comblee(m)
	m.etat.diplomatie.maitres.erase("esp")
	Buts.mensuel(m, 30)
	verifier(not Buts.offre(m, "esp"), "Pas d'offre à une couronne de l'ordinateur")

func test_bilan_et_echeances() -> void:
	var m := _monde()
	var b := Buts.bilan(m, "fra")
	egal(b.lieux, b.origine, "En 1607, la France tient ses lieux d'origine :")
	verifier(b.lieux > 10, "La France tient des lieux : %d" % b.lieux)
	verifier(b.or > 0, "Un trésor : %d" % b.or)
	for k in ["amerique", "commerce", "navires", "traites"]:
		verifier(b.has(k), "Bilan : " + k)
	egal(Buts.prochain_releve(m), 30, "Premier relevé au 31 mars 1607 :")
	verifier(Buts.repere("fra") != "", "Repère historique de 1713")
	var ancien: Dictionary = m.etat.buts
	ancien.erase("off")
	ancien.erase("suite")
	ancien.erase("libre")
	verifier(not Buts.offre(m, "fra") and Buts.libre(m) == -1, "Sauvegarde sans ces clés lue sans erreur")
