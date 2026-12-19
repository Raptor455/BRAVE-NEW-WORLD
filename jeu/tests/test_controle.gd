extends "res://tests/cas.gd"

# Contrôle des provinces : les cas de référence du moteur européen de l'ancien jeu
# (jeu/tests/references/controle.json), rejoués sur simulation/controle_regles.gd.

const C = preload("res://simulation/controle_regles.gd")
const R = preload("res://simulation/sieges_regles.gd")

var _regles := {}

func _cas(regle: String) -> Array:
	if _regles.is_empty():
		_regles = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/controle.json"))["regles"]
	return _regles[regle]["cas"]

func test_nombre_de_cas() -> void:
	var total := 0
	for r in ["reseau", "presence", "fronts", "pertes"]:
		total += _cas(r).size()
	egal(total, 30, "Cas de référence :")

func test_reseau() -> void:
	for c in _cas("reseau"):
		var e: Dictionary = c.entree
		var infos := C.reseau(e.sites, e.voisins, e.fermes)
		for id in c.attendu:
			var a: Dictionary = c.attendu[id]
			var o: Dictionary = infos[id]
			for k in ["relie", "front"]:
				egal(o[k], a[k], "%s, %s, %s :" % [c.nom, id, k])
			for k in ["priorite", "impact"]:
				egal(o[k], int(a[k]), "%s, %s, %s :" % [c.nom, id, k])
			egal(o.appui != "", a.appui, "%s, %s, appui :" % [c.nom, id])

func test_presence() -> void:
	for c in _cas("presence"):
		var e: Dictionary = c.entree
		var site := R.site_initial("ang", int(e.niveau))
		var g := R.garnison(e.genre, site) + C.appui(e.fort_relie, int(e.points), e.tenu)
		egal(g, int(c.attendu.garnison), "%s :" % c.nom)

func test_fronts() -> void:
	for c in _cas("fronts"):
		var e: Dictionary = c.entree
		var r := C.jour_de_front(e.front, e.conteste, int(e.surcout), int(e.points), int(e.jour))
		for k in c.attendu:
			egal(int(r[k]), int(c.attendu[k]), "%s, %s :" % [c.nom, k])

func test_pertes() -> void:
	for c in _cas("pertes"):
		var e: Dictionary = c.entree
		var r := C.prelevement(int(e.dette), int(e.perte), float(e.tresor))
		egal(r.paye, int(c.attendu.paye), "%s, payé :" % c.nom)
		egal(r.dette, int(c.attendu.dette), "%s, dette :" % c.nom)

func test_points_armee() -> void:
	egal([C.points_armee(99), C.points_armee(100), C.points_armee(999), C.points_armee(1000), C.points_armee(3000)],
		[0, 1, 1, 2, 3], "Points de présence :")

func test_secours() -> void:
	var q := C.front_initial()
	egal(C.secours_possible(q), false, "Province intacte :")
	q.stabilite = 70
	egal(C.secours_possible(q), true, "Province éprouvée :")
	var r := C.secourir(q)
	egal([r.stabilite, r.population, r.secours], [82, 100, 30], "Secours :")
	egal(C.secours_possible(r), false, "Secours déjà en route :")
