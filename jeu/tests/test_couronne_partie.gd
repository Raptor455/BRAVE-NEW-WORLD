extends "res://tests/cas.gd"

# Mode pays branché dans la partie : sept royaumes de 1607, prise d'une couronne,
# actes signés par commande, solde fiscal et clôture des États chaque mois,
# reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const MOIS := Temps.PAS_PAR_JOUR * Temps.JOURS_PAR_MOIS

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _jusqu_a_la_cloture(p: Partie) -> void:
	for i in MOIS + 1:
		p.pas()
		if Temps.nouveau_mois(p.monde):
			return

func test_depart() -> void:
	var p := Partie.new(1)
	egal(p.monde.etat.couronne.royaumes.keys().size(), 7, "Royaumes :")
	egal(Couronne.royaume(p.monde, "fra"), Couronne.creer("fra", 0), "France de 1607 :")
	egal(Couronne.mois(p.monde), 0, "Mois de départ :")
	egal(Couronne.tresor(p.monde, "fra"), 700, "Trésor lu dans l'économie :")
	egal(Couronne.decisions_du_mois(p.monde, "fra").size(), 5, "Lignes de décision :")
	egal(Couronne.puissance_du_joueur(p.monde, "j1"), "", "Aucun joueur n'a de couronne :")

func test_prendre_une_couronne() -> void:
	var p := Partie.new(1)
	egal(_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"}), "", "Prendre la France :")
	egal(Couronne.puissance_du_joueur(p.monde, "j1"), "fra", "Couronne du joueur :")
	egal(p.monde.etat.diplomatie.maitres.get("fra"), "j1", "Maître noté dans la diplomatie :")
	verifier(_ordre(p, "prendre_couronne", "j2", {"puissance": "fra"}) != "", "Une couronne tenue est refusée")
	verifier(_ordre(p, "prendre_couronne", "j1", {"puissance": "esp"}) != "", "Une seconde couronne est refusée")
	verifier(_ordre(p, "prendre_couronne", "j2", {"puissance": "hur"}) != "", "Une nation n'est pas une couronne")
	verifier(_ordre(p, "prendre_couronne", "ia:esp", {"puissance": "esp"}) != "", "L'ordinateur ne prend pas de couronne")
	verifier(_ordre(p, "prendre_couronne", "j2", {"puissance": 3}) != "", "Ordre mal formé refusé")

func test_signer_des_actes() -> void:
	var p := Partie.new(1)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	verifier(_ordre(p, "signer_acte", "ia:fra", {"puissance": "fra", "action": "lever"}) != "", "L'ordinateur ne signe plus pour la France")
	verifier(_ordre(p, "signer_acte", "j1", {"puissance": "esp", "action": "lever"}) != "", "Le joueur ne signe pas pour l'Espagne")
	egal(_ordre(p, "signer_acte", "j1", {"puissance": "fra", "action": "lever"}), "", "Contribution :")
	egal(Economie.caisse(p.monde, "fra"), 700.0 + Couronne.CONTRIBUTION, "Trésor après la levée :")
	var attendu := Couronne.signer(Couronne.creer("fra", 0), "lever", 0, 700.0)
	egal(Couronne.royaume(p.monde, "fra"), attendu.royaume, "Royaume après la levée :")
	egal(_ordre(p, "signer_acte", "j1", {"puissance": "fra", "action": "convoquer"}), Couronne.TEXTES.refus_deja, "Un acte par mois :")
	egal(_ordre(p, "signer_acte", "j1", {"puissance": "fra", "action": "train_rapide"}), "", "Train allégé, autre rubrique :")
	egal(Couronne.royaume(p.monde, "fra").train, "rapide", "Train noté :")
	egal(_ordre(p, "signer_acte", "ia:esp", {"puissance": "esp", "action": "convoquer"}), "", "Les États d'Espagne réunis par l'ordinateur :")
	egal(Economie.caisse(p.monde, "esp"), 900.0 - Couronne.ETATS_COUT, "Trésor de l'Espagne :")
	egal(_ordre(p, "signer_acte", "ia", {"puissance": "esp", "action": "abdiquer"}), Couronne.TEXTES.refus_inconnue, "Acte inconnu :")
	_jusqu_a_la_cloture(p)
	egal(_ordre(p, "signer_acte", "j1", {"puissance": "fra", "action": "convoquer"}), "", "Le mois suivant, les États :")

func test_cloture_du_mois() -> void:
	var p := Partie.new(1)
	var x := Couronne.royaume(p.monde, "fra").duplicate(true)
	_jusqu_a_la_cloture(p)
	egal(Couronne.mois(p.monde), 1, "Mois après la clôture :")
	var b := Couronne.budget(x)
	egal(p.monde.etat.couronne.budgets.fra, b, "Budget de la couronne :")
	egal(Economie.comptes(p.monde, "fra").get("entrees", 0.0), 0.0, "Comptes de l'économie clos avant :")
	var attendu := Couronne.cloture("fra", x, 1, Economie.caisse(p.monde, "fra"))
	attendu.meneur = Couronne.Maison.faible(attendu)   # la fronde note l'ordre le plus hostile
	egal(Couronne.royaume(p.monde, "fra"), attendu, "Royaume après la clôture :")
	var avant := Economie.caisse(p.monde, "fra")
	_jusqu_a_la_cloture(p)
	verifier(Economie.caisse(p.monde, "fra") != avant, "Le trésor bouge chaque mois")

func test_regence_et_dette() -> void:
	var p := Partie.new(1)
	var x := Couronne.royaume(p.monde, "ang")
	x.regence = 1
	x.guerre_civile = true
	Economie.payer(p.monde, "ang", Economie.caisse(p.monde, "ang"))
	_jusqu_a_la_cloture(p)
	egal(Couronne.royaume(p.monde, "ang").regence, 0, "Régence close à son terme :")
	egal(p.monde.etat.couronne.budgets.ang.net, -8, "Guerre civile seule, solde fiscal :")
	# La dette du mois sort après la clôture de l'économie : elle prend ce qui reste.
	var sorti: float = p.monde.etat.economie.mouvements.get("ang", {}).get("sorties", 0.0)
	var caisse := Economie.caisse(p.monde, "ang")
	# Les armées en garnison sont à demi-solde (garnison.gd) : le mois peut finir en excédent,
	# la sortie compte alors la solde en plus des 8 de la dette.
	verifier(sorti >= 8.0 or (caisse == 0.0 and sorti < 8.0), "Dette payée : %s sorti, %s en caisse" % [sorti, caisse])

func test_sauvegarde_d_avant_le_branchement() -> void:
	var a := Partie.new(2)
	a.monde.etat.couronne = {}
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(a))
	verifier(not r.has("refus"), "Reprise : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var b: Partie = r.partie
	egal(Couronne.royaume(b.monde, "esp"), Couronne.creer("esp", 0), "Espagne de 1607 retrouvée :")
	_jusqu_a_la_cloture(b)
	egal(Couronne.mois(b.monde), 1, "Le mois se clôt sans erreur :")

func test_reprise_apres_sauvegarde() -> void:
	var a := Partie.new(5)
	_ordre(a, "prendre_couronne", "j1", {"puissance": "hol"})
	_ordre(a, "signer_acte", "j1", {"puissance": "hol", "action": "privilege2"})
	_jusqu_a_la_cloture(a)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(a))
	verifier(not r.has("refus"), "Reprise : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var b: Partie = r.partie
	_jusqu_a_la_cloture(a)
	_jusqu_a_la_cloture(b)
	egal(b.monde.etat.couronne, a.monde.etat.couronne, "Même état des couronnes après reprise :")
	egal(Couronne.puissance_du_joueur(b.monde, "j1"), "hol", "Couronne du joueur après reprise :")

func test_marches_a_la_cloture() -> void:
	var p := Partie.new(1)
	egal(Couronne.marches(p.monde), {}, "Pas de registre avant la première clôture :")
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	var projet := Couronne.projet_des_marches(p.monde, "fra")
	egal(p.monde.etat.couronne.marches, {}, "Le projet n'écrit rien :")
	verifier(projet.villes.has("paris") and projet.villes.paris.side == "fra", "Paris dans les marchés de la France")
	verifier(not projet.villes.has("quebec") and not projet.villes.has("venise"), "Ni l'Amérique ni un État neutre")
	_jusqu_a_la_cloture(p)
	var R := Couronne.marches(p.monde)
	egal(R.jour, 30, "Registre du premier mois clos :")
	egal(R.villes.paris, projet.villes.paris, "Le règlement est celui du projet :")
	egal(R.pays.keys().size(), 7, "Un bilan par couronne :")
	var affames: int = R.villes.values().filter(func(v): return v.side == "fra" and v.manque[0] > 0).size()
	egal(Couronne.royaume(p.monde, "fra").disettes, affames, "Disettes du premier mois :")

func test_cols_fermes_l_hiver() -> void:
	var ete := Couronne._liaisons(4 * 30)
	var hiver := Couronne._liaisons(10 * 30)
	verifier(ete.all(func(l): return not l[4]), "Aucune route fermée en été")
	verifier(hiver.any(func(l): return l[4]), "Des cols fermés en hiver")

func test_decider_les_marches() -> void:
	var p := Partie.new(1)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	verifier(_ordre(p, "decider_marche", "j1", {"puissance": "esp", "ordre": {"action": "edit", "valeur": "foire"}}) != "", "Pas les marchés de l'Espagne")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "edit", "valeur": "pillage"}}), Couronne.Marches.TEXTES.refus_edit, "Édit inconnu :")
	var libre := Couronne.projet_des_marches(p.monde, "fra")
	var reserve := Couronne.projet_des_marches(p.monde, "fra", {"action": "edit", "valeur": "reserve"})
	verifier(reserve.pays.fra.aide > 0 and libre.pays.fra.aide == 0, "Les réserves royales coûtent une aide aux grains")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "edit", "valeur": "reserve"}}), "", "Signer les réserves :")
	egal(Couronne.choix_des_marches(p.monde, "fra"), {"edit": "reserve", "priorite": null}, "Édit en vigueur :")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "priorite", "id": "rouen"}}), "", "Priorité à Rouen :")
	egal(Couronne.choix_des_marches(p.monde, "fra").priorite, "rouen", "Priorité notée :")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "priorite", "id": "madrid"}}), Couronne.Marches.TEXTES.refus_ville, "Pas de priorité à Madrid :")
	var caisse := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "batir", "id": "rouen", "g": 2}}), "", "Tissages à Rouen :")
	egal(Economie.caisse(p.monde, "fra"), caisse - Couronne.Marches.PRIX_TRAVAUX[2], "Tissages payés :")
	egal(_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "batir", "id": "rouen", "g": 0}}), Couronne.Marches.TEXTES.refus_chantier, "Un chantier par ville :")
	_jusqu_a_la_cloture(p)
	var R := Couronne.marches(p.monde)
	egal(R.choix.fra.edit, "reserve", "L'édit passe la clôture :")
	egal(R.chantiers.rouen.fin, 30, "Atelier achevé à la clôture :")
	egal(R.pays.fra.entretien, 1, "Entretien de l'atelier :")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(Couronne.marches(r.partie.monde), R, "Registre repris après sauvegarde :")

func test_penurie_lue_par_l_economie() -> void:
	var p := Partie.new(1)
	var avant: int = Economie.budget(p.monde, "fra").recettes
	egal(Economie.ordre_cible(Economie._situation_ordre(p.monde, "rouen")), Economie.ordre_cible({"impot": "norm", "troupes_proches": Economie._situation_ordre(p.monde, "rouen").troupes_proches}), "Sans registre, rien :")
	p.monde.etat.couronne.marches = {"villes": {"rouen": {"side": "fra", "ordre": 9, "perte": 40}, "madrid": {"side": "fra", "ordre": 9, "perte": 40}}}
	var s := Economie._situation_ordre(p.monde, "rouen")
	egal(s.get("penurie"), 9, "Rouen manque de grains :")
	egal(Economie._situation_ordre(p.monde, "madrid").get("penurie", 0), 0, "Madrid n'est pas à la France :")
	verifier(Economie.budget(p.monde, "fra").recettes < avant, "La pénurie de Rouen coûte du revenu")

func test_embargo_ferme_les_marches() -> void:
	var p := Partie.new(1)
	egal(Couronne.relations_des_marches(p.monde).embargos, [], "Pas d'embargo en 1607 :")
	if not p.monde.etat.diplomatie.has("cours"):
		p.monde.etat.diplomatie["cours"] = {"embargos": {}}
	p.monde.etat.diplomatie.cours.embargos["esp>hol"] = 0
	egal(Couronne.relations_des_marches(p.monde).embargos, [["esp", "hol"]], "Embargo de l'Espagne :")
	verifier(Couronne.Marches._ferme(Couronne.relations_des_marches(p.monde), "hol", "esp"), "La route est fermée dans les deux sens")

func test_grain_et_chantier_lus_par_les_autres() -> void:
	var p := Partie.new(1)
	var g := Couronne.grain(p.monde, "rouen")
	verifier(g.q > 10 and g.prix > 0, "Grain de Rouen avant la clôture : %s" % str(g))
	egal(Couronne.grain(p.monde, "quebec"), {}, "Québec hors des marchés :")
	verifier(Couronne.prendre_grain(p.monde, "rouen", 10), "Acheter un lot à Rouen")
	egal(Couronne.grain(p.monde, "rouen").q, g.q - 10, "Le lot sort du stock :")
	verifier(not Couronne.prendre_grain(p.monde, "rouen", 100000), "Pas plus que le stock")
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	_ordre(p, "decider_marche", "j1", {"puissance": "fra", "ordre": {"action": "batir", "id": "rouen", "g": 0}})
	egal(Couronne.chantier(p.monde, "rouen").nom, "Moulins", "Chantier lu :")
	verifier(not Couronne.chantier(p.monde, "rouen").acheve, "Pas encore achevé")
