extends "res://tests/cas.gd"

# Partie guidée Québec 1608 (bloc 167) : mise en place au 3 juillet 1608, les cinq
# étapes jouées par les commandes du guide et des domaines, l'hiver 1608-1609,
# les Innus affamés, le bilan du printemps et la sauvegarde exacte.

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Temps = preload("res://simulation/temps.gd")
const Quebec = preload("res://simulation/quebec.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Mer = preload("res://simulation/mer.gd")
const Exploration = preload("res://simulation/exploration.gd")
const Carte = preload("res://simulation/carte.gd")
const Depart = preload("res://simulation/depart.gd")

func _ordre(p, type: String, d := {}) -> String:
	return Registre.appliquer(p.monde, Commande.creer(type, "j1", p.monde.tick, d))

func _partie() -> Partie:
	var p := Partie.new(1607)
	egal(_ordre(p, "quebec_commencer"), "", "Départ guidé :")
	p.pas()
	return p

# Joue jusqu'à ce que la condition soit vraie, un jour à la fois (au plus n jours).
func _jusqu_a(p, n: int, cond: Callable) -> bool:
	for i in n:
		if cond.call():
			return true
		p.jouer(Temps.PAS_PAR_JOUR)
	return cond.call()

func test_mise_en_place() -> void:
	var p := _partie()
	var m = p.monde
	egal(floori(Temps.jour(m)), Quebec.D0, "Date :")
	egal(Couronne.puissance_du_joueur(m, "j1"), "fra", "Le joueur tient la France :")
	egal(Depart.difficulte(m), "facile", "Difficulté :")
	egal(m.DOMAINES["sieges"].maitre(m, "quebec"), "fra", "Québec est français :")
	egal(Economie.maitre(m, "quebec"), "fra", "Québec compte pour l'économie :")
	var a := Quebec.champlain(m)
	verifier(a != "", "Champlain existe")
	egal(Troupes.ou_est(m, a), "quebec", "Champlain est à Québec :")
	egal(Quebec.compagnons(m), 28, "Vingt-huit compagnons :")
	var hab := Colonisation.etablissement(m, Quebec.etat(m).habitation)
	egal(hab.nom, "Québec", "L'Habitation :")
	egal(Quebec.villages(m), [], "Pas encore de village :")
	var flute := false
	for f in Mer.flottes(m).values():
		flute = flute or (f.nom == "Le Don-de-Dieu" and f.port == "quebec")
	verifier(flute, "Le Don-de-Dieu mouille à Québec")
	var t := Carte.km(-70.1, 47.7)
	verifier(Exploration.connue(m, "fra", t[0], t[1]), "Le fleuve est reconnu jusqu'à Tadoussac")
	egal(int(Quebec.etat(m).etape), 0, "Première étape :")
	egal(_ordre(p, "quebec_commencer"), "La partie guidée commence sur une partie neuve", "Pas deux fois :")

func test_refus() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "quebec_choisir"), Quebec.TEXTES.refus_guide, "Sans partie guidée :")
	egal(Registre.appliquer(p.monde, Commande.creer("quebec_commencer", "j2", 0, {})), "Seul l'hôte choisit la partie guidée", "Hôte :")
	egal(_ordre(p, "prendre_couronne", {"puissance": "ang"}), "", "Angleterre prise :")
	egal(_ordre(p, "quebec_commencer"), Quebec.TEXTES.refus_couronne, "Une autre couronne :")
	p = _partie()
	egal(_ordre(p, "quebec_fonder"), Quebec.TEXTES.refus_etape, "Fonder avant de choisir :")
	egal(_ordre(p, "quebec_innus", {"donner": true}), Quebec.TEXTES.refus_question, "Innus avant février :")

# Les cinq étapes, avec le convoi livré : 18 compagnons au printemps.
func test_parcours_complet() -> void:
	var p := _partie()
	var m = p.monde
	egal(_ordre(p, "quebec_choisir"), "", "Choisir Champlain :")
	egal(int(Quebec.etat(m).etape), 1, "Étape du village :")
	egal(_ordre(p, "quebec_fonder"), Quebec.TEXTES.refus_loin, "Trop loin de Beaupré :")
	var b := Quebec.beaupre()
	egal(_ordre(p, "marcher", {"armee": Quebec.champlain(m), "x": b[0], "y": b[1]}), "", "Marcher vers Beaupré :")
	verifier(_jusqu_a(p, 20, func(): return not Quebec.en_route(m)), "Champlain arrive à Beaupré")
	verifier(Quebec.km_de_beaupre(m) <= Quebec.ARRIVEE_KM, "À Beaupré : %.1f km" % Quebec.km_de_beaupre(m))
	var caisse := Economie.caisse(m, "fra")
	egal(_ordre(p, "quebec_fonder"), "", "Fonder le poste :")
	egal(Economie.caisse(m, "fra"), caisse - 120.0, "120 or :")
	egal(Quebec.villages(m).size(), 1, "Un village :")
	egal(int(Quebec.etat(m).etape), 2, "Étape du convoi :")
	egal(_ordre(p, "marcher", {"armee": Quebec.champlain(m), "vers": "quebec"}), "", "Rentrer à Québec :")
	verifier(_jusqu_a(p, 20, func(): return Quebec.a_quebec(m)), "Champlain rentre à l'Habitation")
	egal(_ordre(p, "commerce_affreter", {"vers": "quebec", "mission": "secours", "escorte": false}), "", "Convoi :")
	p.pas()
	egal(int(Quebec.etat(m).etape), 3, "Étape des Innus :")
	egal(_ordre(p, "nations_traite", {"nation": "inn", "clause": "cadeaux", "or": 30}), "", "Traité :")
	p.pas()
	egal(int(Quebec.etat(m).etape), 4, "Étape de l'hiver :")
	verifier(_jusqu_a(p, 200, func(): return int(Quebec.etat(m).liv) > 0), "Le convoi est livré avant les glaces")
	verifier(int(Quebec.etat(m).liv) < Quebec.GLACES, "Livré le jour %d" % int(Quebec.etat(m).liv))
	verifier(_jusqu_a(p, 200, func(): return int(Quebec.etat(m).inn) == 1), "Les Innus demandent des vivres")
	egal(Quebec.compagnons(m), 18, "Le mal de terre, avec le convoi :")
	var att: float = m.DOMAINES["nations"].attitude(m, "inn", "fra")
	egal(_ordre(p, "quebec_innus", {"donner": true}), "", "Partager :")
	egal(int(Quebec.etat(m).inn), 2, "Vivres partagés :")
	egal(m.DOMAINES["nations"].attitude(m, "inn", "fra"), minf(100.0, att + 12.0), "Attitude +12 :")
	verifier(_jusqu_a(p, 40, func(): return int(Quebec.etat(m).fin) > 0), "Le printemps vient : %s" % str(Quebec.etat(m)))
	egal(int(Quebec.etat(m).etape), Quebec.FIN_DU_GUIDE, "Guide fini :")
	egal(Quebec.etat(m).bilan.size(), 4, "Bilan :")
	verifier(str(Quebec.etat(m).bilan[3]).begins_with("18 des 28"), "Bilan des compagnons : %s" % str(Quebec.etat(m).bilan))

# Sans convoi : huit compagnons au printemps ; refuser les Innus coûte 8 d'attitude.
func test_hiver_sans_convoi() -> void:
	var p := _partie()
	var m = p.monde
	m.etat.temps.jour = float(Quebec.FAIM) - 1.0 / Temps.PAS_PAR_JOUR
	var v := Colonisation.fonder_poste(m, "fra", Quebec.beaupre()[0], Quebec.beaupre()[1], "Beaupré")
	Colonisation.etablissement(m, v).grain = 10.0
	var att: float = m.DOMAINES["nations"].attitude(m, "inn", "fra")
	p.pas()
	egal(Quebec.compagnons(m), 8, "Le mal de terre, sans convoi :")
	egal(int(Quebec.etat(m).gl), 1, "Les glaces :")
	egal(int(Quebec.etat(m).inn), 1, "Question des Innus :")
	egal(_ordre(p, "quebec_innus", {"donner": false}), "", "Refuser :")
	egal(m.DOMAINES["nations"].attitude(m, "inn", "fra"), maxf(-100.0, att - 8.0), "Attitude −8 :")
	egal(Colonisation.etablissement(m, v).grain, 10.0, "Grenier gardé :")

func test_sauvegarde() -> void:
	var p := _partie()
	_ordre(p, "quebec_choisir")
	p.jouer(Temps.PAS_PAR_JOUR * 3)
	var q := Partie.new(1607)
	egal(q.monde.charger(p.monde.vers_dict()), "", "Recharge :")
	p.jouer(Temps.PAS_PAR_JOUR * 5)
	q.jouer(Temps.PAS_PAR_JOUR * 5)
	egal(Quebec.etat(q.monde), Quebec.etat(p.monde), "Même état du guide :")
	egal(q.monde.vers_dict(), p.monde.vers_dict(), "Même monde :")

# Une levée qui rejoint Champlain à Québec ne compte pas parmi les compagnons et n'est pas rognée.
func test_levee_a_quebec() -> void:
	var p := _partie()
	var m = p.monde
	var a := Quebec.champlain(m)
	Troupes.armee(m, a).regiments.append({"type": "cfranche", "hommes": 100.0})
	m.etat.temps.jour = float(Quebec.MAL) - 1.0 / Temps.PAS_PAR_JOUR
	p.pas()
	egal(Quebec.compagnons(m), 8, "Compagnons seuls :")
	verifier(float(Troupes.armee(m, a).regiments[1].hommes) >= 100.0, "Levée intacte")

# Les Innus laissés sans réponse au printemps repartent (refus, −8).
func test_innus_sans_reponse() -> void:
	var p := _partie()
	var m = p.monde
	var v := Colonisation.fonder_poste(m, "fra", Quebec.beaupre()[0], Quebec.beaupre()[1], "Beaupré")
	Colonisation.etablissement(m, v).grain = 10.0
	m.etat.temps.jour = float(Quebec.FAIM) - 1.0 / Temps.PAS_PAR_JOUR
	p.pas()
	egal(int(Quebec.etat(m).inn), 1, "Question posée :")
	m.etat.temps.jour = float(Quebec.PRINTEMPS) - 1.0 / Temps.PAS_PAR_JOUR
	p.pas()
	egal(int(Quebec.etat(m).inn), 3, "Repartis sans réponse :")
