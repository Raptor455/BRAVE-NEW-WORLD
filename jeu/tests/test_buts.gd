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
