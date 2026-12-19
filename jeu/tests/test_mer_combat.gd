extends "res://tests/cas.gd"

# Combat naval de campagne (règles pures) contre l'ancien jeu :
# tests/references/mer_combat.json (node outils/regles/mer_combat.cjs). Écart ≤ 1e-9.

const R = preload("res://simulation/mer_combat_regles.gd")
const Mer = preload("res://simulation/mer.gd")
const ECART := 1e-9

var _ref: Dictionary = {}

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/mer_combat.json"))
	verifier(d is Dictionary, "Lecture impossible : references/mer_combat.json")
	_ref = d["regles"] if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var r = _ref.get(regle, {}).get("cas", [])
	verifier(not r.is_empty(), "Aucun cas pour " + regle)
	return r

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART, "%s : attendu %s, obtenu %s" % [message, attendu, obtenu])

func test_force() -> void:
	for c in _cas("force"):
		var e: Dictionary = c.entree
		var f: float = R.force_pirates(int(e.pirates)) if e.has("pirates") else R.force(e.navires, int(e.regiments), float(e.xp))
		_proche(f, c.attendu, c.nom)

func test_manoeuvres() -> void:
	for c in _cas("manoeuvres"):
		var e: Dictionary = c.entree
		if e.has("pirates"):
			_proche(R.multiplicateur_pirates(e.tactique), c.attendu.mul, c.nom)
			continue
		_proche(R.multiplicateur(e.navires, e.tactique, e.troupes, e.trait), c.attendu.mul, c.nom)
		egal(R.tactique_ia(e.navires), c.attendu.ia, c.nom + " (ordinateur)")

func test_allure() -> void:
	for c in _cas("allure"):
		var e: Dictionary = c.entree
		var v: float = R.allure_pirates(e.saison) if e.has("pirates") else \
			R.allure(e.navires, Mer.NAVIRES, e.mode == "cote", e.saison, e.trait, e.tempete)
		_proche(v, c.attendu, c.nom)

func test_derobade() -> void:
	for c in _cas("derobade"):
		var e: Dictionary = c.entree
		_proche(R.chance_derobade(e.v_fuyard, e.v_poursuivant, e.tempete, e.trait_fuyard, e.trait_poursuivant,
			e.vigie, e.flotte_fuyard, e.flotte_poursuivant), c.attendu, c.nom)

func test_combat() -> void:
	for c in _cas("combat"):
		var e: Dictionary = c.entree
		var r: Dictionary = R.combat(e.force_a, e.force_b, e.mul_a, e.mul_b, e.tactique_a, e.tactique_b, e.tirage_a, e.tirage_b,
			e.trait_a, e.trait_b)
		egal(r.a_gagne, c.attendu.a_gagne, c.nom + " vainqueur")
		for k in ["perte_vaincu", "perte_vainqueur", "prises", "prises_vainqueur"]:
			_proche(r[k], c.attendu[k], c.nom + " " + k)

# ---- Règles propres à Godot (sans équivalent exact dans l'ancien jeu) ----

func test_pertes_et_prises() -> void:
	var t := func(): return 0.0
	var r: Dictionary = R.pertes({"vaisseau": 6, "fregate": 4}, Mer.NAVIRES, 0.5, 0.5, t)
	egal(r.total_coules + r.total_pris, 5, "moitié de 6 et de 4")
	egal(r.pris, {"vaisseau": 2, "fregate": 1}, "prises par type")
	var z: Dictionary = R.pertes({"galion": 3}, Mer.NAVIRES, 0.0, 0.5, t)
	egal(z.total_coules + z.total_pris, 0, "aucune perte")
	var p: Dictionary = R.pertes_pirates(10, 0.35, 0.5, 0.9)
	egal(p.total_coules + p.total_pris, 3, "pirates : 3,5 → 3 au tirage haut")
	egal(p.total_pris, 2, "pirates : moitié prise, arrondie")

func test_butin() -> void:
	egal(R.butin_pirates({"flute": 2, "galion": 1, "sloop": 4}), 15, "flûtes 6, lourds 3")
	egal(R.butin_sur_pirates(100, 2, 5), {"or": 66, "reste": 40, "aneantie": false}, "bande qui fuit")
	egal(R.butin_sur_pirates(100, 2, 2), {"or": 131, "reste": 0, "aneantie": true}, "bande anéantie")
	_proche(R.experience_apres(95.0, true), 100.0, "expérience plafonnée")

func test_veut() -> void:
	verifier(R.veut({"chasse": true, "bord": true}, {}), "une poursuite cherche toujours le combat")
	verifier(not R.veut({"bord": true, "guerre": 10, "force": 99.0}, {"force": 1.0}), "troupes à bord : on évite")
	verifier(not R.veut({"guerre": 2, "force": 99.0}, {"force": 1.0}), "moins de 3 navires de guerre")
	verifier(not R.veut({"humain": true, "guerre": 10, "force": 99.0}, {"force": 1.0}), "joueur sans mission : pas de combat")
	verifier(R.veut({"humain": true, "guerre": 10, "mission": "patrouille"}, {}), "patrouille du joueur")
	verifier(not R.veut({"humain": true, "guerre": 10, "mission": "chasse"}, {"pirates": false}), "chasse : pirates seulement")
	verifier(R.veut({"guerre": 5, "force": 9.0}, {"force": 10.0}), "ordinateur : 0,9 de la force suffit")
	verifier(not R.veut({"guerre": 5, "force": 8.0}, {"force": 10.0}), "ordinateur plus faible")
	egal(R.rapport(70.0, 30.0), "nettement favorable", "rapport")
	egal(R.rapport(50.0, 50.0), "équilibré", "rapport égal")

func test_butin_vainqueurs() -> void:
	egal(R.butin_victoire_pirates(3), 22, "pirates vainqueurs")
	egal(R.or_corsaire(40, "cor"), 60, "corsaire +50 %")
	egal(R.or_corsaire(40, "man"), 40, "autre amiral")
