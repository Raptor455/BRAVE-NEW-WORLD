extends "res://tests/cas.gd"

# Mer, temps 1 (règles pures) contre les cas de référence de l'ancien jeu :
# tests/references/mer.json (node outils/regles/mer.cjs). Écart absolu ≤ 1e-6.

const Mer = preload("res://simulation/mer_regles.gd")
const ECART := 1e-6

var _ref: Dictionary = {}
var _types: Dictionary = {}

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/mer.json"))
	verifier(d is Dictionary, "Lecture impossible : references/mer.json")
	_ref = d["regles"] if d is Dictionary else {}
	_types = _cas("types")[0]["attendu"] if not _cas("types").is_empty() else {}

func _cas(regle: String) -> Array:
	var r = _ref.get(regle, {}).get("cas", [])
	verifier(not r.is_empty(), "Aucun cas pour " + regle)
	return r

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART, "%s : attendu %s, obtenu %s" % [message, attendu, obtenu])

func test_vent() -> void:
	for c in _cas("vent"):
		var e: Dictionary = c.entree
		var w := Mer.vent(e.lon, e.lat, int(e.mois))
		_proche(w[0], c.attendu.u, c.nom + " u")
		_proche(w[1], c.attendu.v, c.nom + " v")
		_proche(w[2], c.attendu.force, c.nom + " force")
		egal(w[3], c.attendu.zone, c.nom + " zone")

func test_allure() -> void:
	for c in _cas("allure"):
		var e: Dictionary = c.entree
		_proche(Mer.allure(e.vent_x, e.vent_y, e.force, e.courant_x, e.courant_y, e.cap_x, e.cap_y), c.attendu, c.nom)

func test_mauvais_temps() -> void:
	for c in _cas("mauvais_temps"):
		var e: Dictionary = c.entree
		egal(Mer.ouragan(e.lon, e.lat, int(e.mois)), c.attendu.ouragan, c.nom + " ouragan")
		egal(Mer.tempete_hiver(e.lon, e.lat, int(e.mois)), c.attendu.tempete, c.nom + " tempête")

func test_courant() -> void:
	for c in _cas("courant"):
		var r := Mer.courant(c.entree.x, c.entree.y)
		_proche(r[0], c.attendu.x, c.nom + " x")
		_proche(r[1], c.attendu.y, c.nom + " y")

func test_multiplicateur() -> void:
	for c in _cas("multiplicateur"):
		var e: Dictionary = c.entree
		_proche(Mer.multiplicateur(e.x, e.y, e.cap_x, e.cap_y, int(e.mois), e.cote), c.attendu, c.nom)

func test_ratio_et_saison() -> void:
	for c in _cas("ratio"):
		_proche(Mer.ratio(c.entree.navires, _types), c.attendu, c.nom)
	for c in _cas("saison"):
		var m := Mer.mois_du_jour(c.entree.jour)
		egal(m, int(c.attendu.mois), c.nom + " mois")
		_proche(Mer.multiplicateur_saison(m), c.attendu.multiplicateur, c.nom)

func test_traversee() -> void:
	for c in _cas("traversee"):
		var e: Dictionary = c.entree
		var cote: bool = e.cote
		var r := Mer.traversee(e.navires, _types, e.mode, e.points, e.depart, func(_x, _y): return cote)
		for cle in ["km", "jours", "large", "risque"]:
			egal(r[cle], int(c.attendu[cle]), "%s %s" % [c.nom, cle])

func test_capacite_entretien_chaloupes() -> void:
	for c in _cas("capacite"):
		egal(Mer.capacite(c.entree.navires, _types), int(c.attendu), c.nom)
	for c in _cas("entretien"):
		_proche(Mer.entretien(c.entree.navires, _types, c.entree.abri), c.attendu, c.nom)
	for c in _cas("chaloupes"):
		_proche(Mer.duree_embarquement(int(c.entree.regiments)), c.attendu.embarquement, c.nom)
		_proche(Mer.duree_debarquement(int(c.entree.regiments)), c.attendu.debarquement, c.nom)

# L'ancienne règle arrondissait avant d'ajouter le navire du tirage. La règle portée
# garde la partie entière et le tirage : on vérifie qu'elle ne dépasse jamais l'ancienne
# d'un navire, et qu'elles s'accordent quand la fraction donne un nombre entier.
func test_pertes() -> void:
	for c in _cas("pertes"):
		var e: Dictionary = c.entree
		var tirage: float = e.tirage
		var p := Mer.pertes(e.navires, _types, e.fraction, func(): return tirage)
		var total := 0
		for k in p:
			var x: float = int(e.navires.get(k, 0)) * e.fraction
			egal(p[k], mini(int(e.navires.get(k, 0)), int(floor(x)) + (1 if tirage < x - floor(x) else 0)), c.nom + " " + k)
			total += p[k]
		verifier(total <= int(c.attendu.perdus), "%s : %d perdus, ancien %d" % [c.nom, total, c.attendu.perdus])
	var entier := Mer.pertes({"flute": 4}, _types, 1.0, func(): return 0.5)
	egal(entier.flute, 4, "fraction 1")

func test_journee() -> void:
	for c in _cas("journee"):
		var r := Mer.journee(c.entree)
		for cle in ["eau", "cale", "vivres"]:
			egal(r[cle], int(c.attendu[cle]), "%s %s" % [c.nom, cle])
		_proche(r.perte, c.attendu.perte, c.nom + " perte")

func test_tempetes_et_convois() -> void:
	for c in _cas("tempetes"):
		var e: Dictionary = c.entree
		_proche(Mer.naissance_tempete(e.saison), c.attendu.naissance, c.nom)
		_proche(Mer.frappe_tempete(e.cote), c.attendu.frappe, c.nom + " frappe")
		_proche(Mer.fraction_tempete(e.tirage), c.attendu.fraction, c.nom + " fraction")
		_proche(Mer.risque_zone(e.zone), c.attendu.zone_probabilite, c.nom + " zone")
		_proche(Mer.fraction_zone(e.zone, e.tirage), c.attendu.zone_fraction, c.nom + " zone fraction")
	for c in _cas("naissance_tempete"):
		var n := Mer.nouvelle_tempete(c.entree.tirages)
		for cle in ["rayon", "vx", "vy", "angle"]:
			_proche(n[cle], c.attendu[cle], "%s %s" % [c.nom, cle])
		egal(n.jours, int(c.attendu.jours), c.nom + " jours")
	for c in _cas("convois"):
		var e: Dictionary = c.entree
		egal(Mer.convoi_expose(int(e.guerre), int(e.charge)), c.attendu.expose, c.nom)
		_proche(Mer.risque_convoi(int(e.guerre), int(e.charge), e.patrouille), c.attendu.probabilite, c.nom)
		_proche(Mer.fraction_convoi(e.tirage), c.attendu.fraction, c.nom + " fraction")

func test_course_et_blocus() -> void:
	for c in _cas("course"):
		egal(Mer.butin_course(int(c.entree.guerre)), int(c.attendu.or_par_jour), c.nom)
	for c in _cas("revenu_cotier"):
		egal(Mer.revenu_cotier(int(c.entree.revenu), c.entree.blocus, c.entree.course), int(c.attendu), c.nom)
	for c in _cas("forceurs"):
		var e: Dictionary = c.entree
		_proche(Mer.tentative_forceur(e.siege), c.attendu.tentative, c.nom)
		_proche(Mer.prise_forceur(int(e.bloqueurs), e.tempete), c.attendu.prise, c.nom + " prise")
