extends "res://tests/cas.gd"

# Nations amérindiennes (temps 1, règles pures) contre les cas de référence de
# l'ancien jeu : jeu/tests/references/nations.json (node outils/regles/nations.cjs).
# Chaque cas fournit ses tirages au hasard, rendus dans l'ordre par _tireur().

const Nations = preload("res://simulation/nations.gd")
const ECART := 1e-6

var _ref: Dictionary = {}

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/nations.json"))
	verifier(d is Dictionary, "Lecture impossible : references/nations.json")
	_ref = d["regles"] if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var c: Array = _ref.get(regle, {}).get("cas", [])
	verifier(not c.is_empty(), "Aucun cas pour " + regle)
	return c

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART, "%s attendu %s, obtenu %s" % [message, attendu, obtenu])

# Rend les tirages du cas dans l'ordre (0,5 au-delà, comme l'outil), et compte les lus.
func _tireur(tirages: Array, lus: Array) -> Callable:
	var file := tirages.duplicate()
	return func() -> float:
		lus[0] += 1
		return file.pop_front() if not file.is_empty() else 0.5

func _nation(n: Dictionary) -> Dictionary:
	return {"pop": int(n.pop), "caractere": n.get("caractere", ""),
		"part": Nations.part_guerriers(int(n.get("fiche_pop", 0)), int(n.get("fiche_guerriers", 0)))}

func test_guerriers() -> void:
	for c in _cas("guerriers"):
		var e: Dictionary = c.entree
		var part := Nations.part_guerriers(int(e.fiche_pop), int(e.fiche_guerriers))
		_proche(part, c.attendu.part, c.nom + " part")
		egal(Nations.guerriers(int(e.pop), part), int(c.attendu.guerriers), c.nom)

func test_reputation() -> void:
	for c in _cas("reputation_rupture"):
		var rep: float = Nations.REPUTATION_DEPART if c.entree.rep == null else c.entree.rep
		var k: float = c.entree.k
		_proche(Nations.reputation_apres_rupture(rep, k), c.attendu.rep, c.nom)
		var at: Dictionary = c.attendu.attitude
		egal(-Nations.atteinte_attitude(k, "ami"), int(at.ami), c.nom + " ami")
		egal(-Nations.atteinte_attitude(k, "rival"), int(at.rival), c.nom + " rival")
		egal(-Nations.atteinte_attitude(k, ""), int(at.autre), c.nom + " autre")
	for c in _cas("reputation_gain"):
		var rep: float = Nations.REPUTATION_DEPART if c.entree.rep == null else c.entree.rep
		_proche(Nations.reputation_apres_gain(rep, c.entree.k), c.attendu, c.nom)
	for c in _cas("reputation_texte"):
		egal(Nations.texte_reputation(c.entree.rep), c.attendu, c.nom)

func test_pression_colons() -> void:
	for c in _cas("pression_colons"):
		_proche(Nations.pression_colons(int(c.entree.etablissements), c.entree.veut_terres), c.attendu, c.nom)

func test_raid_entre_nations() -> void:
	for c in _cas("raid_entre_nations"):
		var lus := [0]
		var r := Nations.raid_entre_nations(_nation(c.entree.a), _nation(c.entree.b), _tireur(c.entree.tirages, lus))
		var at: Dictionary = c.attendu
		egal(r.lance, at.lance, c.nom + " lancé")
		egal(r.pop_a, int(at.pop_a), c.nom + " pop a")
		egal(r.pop_b, int(at.pop_b), c.nom + " pop b")
		egal(r.pertes_a, int(at.pertes_a), c.nom + " pertes a")
		egal(r.pertes_b, int(at.pertes_b), c.nom + " pertes b")
		egal(r.prise_tentee, at.prise_tentee, c.nom + " prise")
		# L'ancien jeu tire encore une fois pour choisir le village : au temps 2.
		egal(lus[0] + (1 if r.prise_tentee else 0), int(at.tirages_lus), c.nom + " tirages")

func test_raid_sur_puissance() -> void:
	for c in _cas("raid_sur_puissance"):
		var e: Dictionary = c.entree
		var lus := [0]
		var r := Nations.raid_sur_puissance(_nation(e.nation), int(e.garnison), int(e.taille), e["or"], _tireur(e.tirages, lus))
		egal(r.lance, c.attendu.lance, c.nom + " lancé")
		egal(r.reussi, c.attendu.reussi, c.nom + " réussi")
		_proche(e["or"] - r.butin, c.attendu["or"], c.nom + " or")
		egal(r.pop, int(c.attendu.pop), c.nom + " pop")
		egal(lus[0], int(c.attendu.tirages_lus), c.nom + " tirages")

func test_epidemie() -> void:
	for c in _cas("epidemie"):
		var e: Dictionary = c.entree
		var contacts := Nations.contacts_epidemie(e.get("etablissements", []), int(e.get("traites_commerce", 0)))
		var depuis: int = -1 if e.get("derniere") == null else int(e.get("jour", 0)) - int(e.derniere)
		var lus := [0]
		var r := Nations.epidemie(int(e.pop), contacts, depuis, _tireur(e.tirages, lus))
		egal(r.survient, c.attendu.survient, c.nom)
		egal(r.pop, int(c.attendu.pop), c.nom + " pop")
		egal(r.maladie, c.attendu.maladie, c.nom + " maladie")
		egal(lus[0], int(c.attendu.tirages_lus), c.nom + " tirages")

func test_bonus_foret() -> void:
	for c in _cas("bonus_foret"):
		var e: Dictionary = c.entree
		_proche(Nations.bonus_foret(e.chances, e.terrain, e.part_attaquant, e.part_defenseur, e.assaut), c.attendu, c.nom)

func test_traite() -> void:
	for c in _cas("traite"):
		var e: Dictionary = c.entree
		_proche(Nations.traite("fra", e.traite, e.monopole, int(e.pop), int(e.pop0)), c.attendu, c.nom)

# Règles écrites d'après le bloc 143 (mode formule) et tension par étapes (nouvelle).
func test_tension_par_etapes() -> void:
	egal(Nations.palier_tension(10, 0, false, false), 0, "sans colons : paix")
	egal(Nations.palier_tension(10, 2, false, false), 1, "colons sans accord : méfiance")
	egal(Nations.palier_tension(-30, 2, false, false), 2, "colère et colons : guérilla")
	egal(Nations.palier_tension(-30, 0, false, false), 0, "colère sans colons : paix")
	egal(Nations.palier_tension(-75, 0, false, false), 2, "offenses graves : guérilla")
	egal(Nations.palier_tension(-60, 3, true, false), 0, "ligne de frontière : paix")
	egal(Nations.palier_tension(20, 0, true, true), 3, "guerre déclarée")
	_proche(Nations.chance_guerre_ouverte(-40, 3, "belliqueux", false), 0.0, "guérilla avant -45")
	_proche(Nations.chance_guerre_ouverte(-45, 1, "belliqueux", false), 0.12, "guerre à -45, belliqueux")
	_proche(Nations.chance_guerre_ouverte(-60, 0, "prudent", false), 0.0, "sans colons, -60")
	_proche(Nations.chance_guerre_ouverte(-70, 0, "prudent", false), 0.036, "sans colons, -70")
	_proche(Nations.chance_guerre_ouverte(-90, 4, "fier", true), 0.0, "accord")
	_proche(Nations.chance_paix_usure(239, 500, 4000, false), 0.0, "moins de huit mois")
	_proche(Nations.chance_paix_usure(240, 1000, 3999, false), 0.0925, "huit mois, un quart de pertes")
	_proche(Nations.chance_paix_usure(400, 0, 4000, true), 0.0, "alliance contre l'ennemi")

# Même graine, mêmes tirages : le raid se rejoue à l'identique.
func test_hasard_a_graine() -> void:
	var Hasard = load("res://simulation/hasard.gd")
	var h1 = Hasard.new(1607)
	var h2 = Hasard.new(1607)
	var a := {"pop": 25000, "part": 0.16, "caractere": "fidele"}
	var b := {"pop": 21000, "part": 0.12, "caractere": "belliqueux"}
	egal(Nations.raid_entre_nations(a, b, h1.reel), Nations.raid_entre_nations(a, b, h2.reel), "rejeu")
