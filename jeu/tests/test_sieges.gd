extends "res://tests/cas.gd"

# Sièges et contrôle des provinces : les cas de référence de l'ancien jeu
# (jeu/tests/references/sieges.json), rejoués sur simulation/sieges.gd, à 1e-6 près.

const R = preload("res://simulation/sieges_regles.gd")
const ECART := 1e-6
const MACHINES := {"lad": "echelles", "rams": "gabions", "tow": "approches", "cat": "batteries"}

var _regles := {}

func _cas(regle: String) -> Array:
	if _regles.is_empty():
		var texte := FileAccess.get_file_as_string("res://tests/references/sieges.json")
		_regles = JSON.parse_string(texte)["regles"]
	return _regles[regle]["cas"]

func _proche(obtenu, attendu, message: String) -> void:
	if attendu is Dictionary:
		for cle in attendu:
			_proche(obtenu.get(cle, "absent") if obtenu is Dictionary else "absent", attendu[cle], "%s, %s" % [message, cle])
	elif attendu is float or attendu is int:
		if not (obtenu is float or obtenu is int) or absf(float(obtenu) - float(attendu)) > ECART:
			echecs.append("%s : attendu %s, obtenu %s" % [message, attendu, obtenu])
	else:
		egal(obtenu, attendu, message + " :")

static func _guerre(paires: Array) -> Callable:
	return func(a, b):
		for p in paires:
			if (p[0] == a and p[1] == b) or (p[0] == b and p[1] == a):
				return true
		return false

static func _site(e: Dictionary) -> Dictionary:
	return {"pays": e.get("pays", "fra"), "niveau": int(e["niveau"]), "reserve": e.get("reserve", false),
		"attaque": e.get("attaque", ""), "jours": int(e.get("jours", 0)), "coupe": e.get("coupe", false)}

func test_nombre_de_cas() -> void:
	var total := 0
	for r in _regles_toutes():
		total += _cas(r).size()
	egal(total, 178, "Cas de référence :")

func _regles_toutes() -> Array:
	_cas("sites")
	return _regles.keys()

func test_sites() -> void:
	for c in _cas("sites"):
		var e: Dictionary = c["entree"]
		var s := _site(e)
		_proche({"poids": R.poids(e["genre"]), "garnison": R.garnison(e["genre"], s),
			"duree": R.duree(e["genre"], s, "fra", not e["isole"]),
			"cout": R.prix_amelioration(s["niveau"]) if e["genre"] == "fort" else 0}, c["attendu"], c["nom"])

func test_travaux_de_place() -> void:
	for c in _cas("travaux_de_place"):
		var e: Dictionary = c["entree"]
		var s := _site(e)
		s["attaque"] = "ang" if e["assiege"] else ""
		var r := R.ordre_de_place(e["action"], e["genre"], s, "fra", "Caen", float(e["or"]), int(e["reserves"]))
		var a: Dictionary = c["attendu"]
		_proche({"accepte": r["refus"] == "", "niveau": r["site"]["niveau"], "reserve": r["site"]["reserve"],
			"or": e["or"] - r["cout"], "message": r["refus"] if r["refus"] != "" else r["message"]}, a, c["nom"])

func test_jour_de_site() -> void:
	for c in _cas("jour_de_site"):
		var e: Dictionary = c["entree"]
		var r := R.jour_de_site(e["genre"], _site(e), e["forces"], _guerre(e["guerres"]), "fra",
			float(e["appui"]), e["relie"])
		_proche(r, c["attendu"], c["nom"])

# Rejoue la prise entière, jour après jour, avec les mêmes entrées que l'ancien moteur.
func test_prise_de_site() -> void:
	var guerre := _guerre([["ang", "fra"]])
	for c in _cas("prise_de_site"):
		var e: Dictionary = c["entree"]
		var s := R.site_initial("fra", int(e["niveau"]))
		s["reserve"] = e["reserve"]
		var jours := 0
		while s["pays"] == "fra" and jours < 60:
			s = R.jour_de_site(e["genre"], s, {"ang": e["hommes"]}, guerre, "fra", float(e["appui"]), e["relie"])
			jours += 1
		_proche({"jours": jours, "pays": s["pays"]}, c["attendu"], c["nom"])

func test_phase_sans_site() -> void:
	egal(R.phase_de_province([], "fra")["phase"], "sure", "Province vide :")

func test_puissance_des_canons() -> void:
	_proche(R.puissance_des_canons([{"type": "canlourd", "part": 1.0}, {"type": "canleg", "part": 0.5},
		{"type": "piquiers", "part": 1.0}]), 1.175, "Deux batteries")

func test_paix() -> void:
	for c in _cas("paix"):
		var e: Dictionary = c["entree"]
		_proche(R.apres_paix(_site(e), _guerre(e["guerres"]), "fra"), c["attendu"], c["nom"])

func test_phase_de_province() -> void:
	var noms := {"Sûre": "sure", "Contestée": "contestee", "Occupée": "occupee", "Conquise": "conquise"}
	for c in _cas("phase_de_province"):
		var e: Dictionary = c["entree"]
		var attendu: Dictionary = c["attendu"].duplicate()
		attendu["phase"] = noms[attendu["phase"]]
		_proche(R.phase_de_province(e["sites"], e["souverain"]), attendu, c["nom"])
		egal(R.TEXTES[attendu["phase"]], c["attendu"]["phase"], c["nom"] + ", libellé :")

func test_besoin_de_place() -> void:
	for c in _cas("besoin_de_place"):
		_proche(R.besoin_de_place(c["entree"]["taille"], c["entree"]["rationne"]), c["attendu"], c["nom"])

func test_jour_de_place() -> void:
	for c in _cas("jour_de_place"):
		var e: Dictionary = c["entree"]
		_proche(R.jour_de_place(e["jours"], e["besoin"], e), c["attendu"], c["nom"])

func test_gel_de_place() -> void:
	for c in _cas("gel_de_place"):
		egal(R.gel(c["entree"]["garnison"], c["entree"]["assiegeants"]), c["attendu"], c["nom"] + " :")

func test_assaut() -> void:
	for c in _cas("assaut"):
		var e: Dictionary = c["entree"]
		var o := {"breche": e.get("breche", false), "echelles": e.get("echelles", false), "gabions": e.get("gabions", false),
			"approches": e.get("approches", false), "canons": e.get("canons", 0), "contre_mur": e.get("contreMur", false)}
		_proche(R.chance_d_assaut(e["chance"], e["taille"], o), c["attendu"], c["nom"])

func test_assaut_sans_garnison() -> void:
	for c in _cas("assaut_sans_garnison"):
		_proche(R.pertes_assaut_vide(c["entree"]["taille"], c["entree"]["tirage"]), c["attendu"], c["nom"])

func test_duree_des_travaux() -> void:
	for c in _cas("duree_des_travaux"):
		var e: Dictionary = c["entree"]
		var t: String = e["travaux"]
		var r
		if t == "mine":
			r = R.duree_mine(e["taille"], e["regiments"], e["poliorcete"])
		elif R.LIGNES_JOURS.has(t):
			r = R.duree_lignes(t, e["regiments"], e["poliorcete"])
		else:
			r = R.chantier_machine(MACHINES[t], e["regiments"], e["poliorcete"], e["ingenieur"])
		_proche(r, c["attendu"], c["nom"])

func test_mine() -> void:
	for c in _cas("mine"):
		var e: Dictionary = c["entree"]
		_proche(R.mine(e["jours"], e["besoin"], e.get("contreMine", false), e.get("garnison", false),
			e.get("tirage1", 1.0), e.get("tirage2", 1.0)), c["attendu"], c["nom"])

func test_negociation() -> void:
	for c in _cas("negociation"):
		var e: Dictionary = c["entree"]
		_proche(R.chance_de_reddition(e["jours"], e["besoin"], e), c["attendu"], c["nom"])

func test_butin() -> void:
	for c in _cas("butin"):
		_proche(R.butin(c["entree"]["taille"]), c["attendu"], c["nom"])

func test_forts_du_genie() -> void:
	for c in _cas("forts_du_genie"):
		var e: Dictionary = c["entree"]
		if e.has("depuis"):
			_proche(R.chantier_fort(e["niveau"], e["depuis"], e["regiments"]), c["attendu"], c["nom"])
		else:
			var f: Dictionary = R.FORTS[e["niveau"]]
			_proche(f, c["attendu"], c["nom"])

# Les choix gardés : niveau de fort de la V210 et défense du fort du génie au même rang.
func test_un_seul_systeme_de_forts() -> void:
	for n in [1, 2, 3]:
		var s := R.site_initial("fra", n)
		egal(R.garnison("fort", s), 50 + 100 * n, "Garnison du niveau %d :" % n)
		verifier(R.FORTS[n]["defense"] > R.FORTS[n - 1].get("defense", 1.0), "Défense croissante au niveau %d" % n)
