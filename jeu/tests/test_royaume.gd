extends "res://tests/cas.gd"

# Habitants des provinces et outre-mer (couronne_provinces.gd) contre les cas de
# référence de l'ancien jeu : jeu/tests/references/royaume.json
# (node outils/regles/royaume.cjs). Une ville part de la fiche neuve de sa taille.

const Couronne = preload("res://simulation/couronne.gd")
const Provinces = preload("res://simulation/couronne_provinces.gd")
const ECART := 1e-9
const RECRUES_MAX := 1000         # réservoir de l'entourage des références (popMax)
const RECRUES_DEPART := 800

var _ref: Dictionary = {}

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/royaume.json"))
	verifier(d is Dictionary, "Lecture impossible : royaume.json")
	_ref = d["regles"] if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var c: Array = _ref.get(regle, {}).get("cas", [])
	verifier(not c.is_empty(), "Aucun cas pour " + regle)
	return c

# La fiche posée par un cas (fichePosee dans royaume.cjs).
func _fiche(taille: int, z) -> Dictionary:
	var f := Provinces.fiche(null, taille, "fra")
	if z is Dictionary:
		for k in z:
			f[k] = z[k] if z[k] is String else int(z[k])
	return f

# Compare deux valeurs JSON : null attendu = "" (maître perdu) ou {} (pas de fiche).
func _pareil(o, a) -> bool:
	if a == null:
		return o == null or (o is String and o == "") or (o is Dictionary and o.is_empty())
	if a is Dictionary:
		if not o is Dictionary:
			return false
		for k in a:
			if not _pareil(o.get(k), a[k]):
				return false
		return true
	if a is String or a is bool:
		return typeof(o) == typeof(a) and o == a
	if a is Array:
		return o is Array and o == a
	return (o is int or o is float) and absf(float(o) - a) <= ECART

func _comparer(obtenu: Dictionary, attendu: Dictionary, nom: String) -> void:
	for k in attendu:
		verifier(_pareil(obtenu.get(k), attendu[k]), "%s · %s : attendu %s, obtenu %s" % [nom, k, str(attendu[k]), str(obtenu.get(k))])

func _vue(z: Dictionary) -> Dictionary:
	var v := {}
	for k in ["pop", "faim", "fievre", "entrees", "sorties", "deces", "liberte", "rupture", "statut", "maitre"]:
		v[k] = z[k]
	return v

func _recrues(n: int):
	return null if n == 0 else clampi(RECRUES_DEPART + n, 0, RECRUES_MAX)

func test_ville_a_la_cloture() -> void:
	for c in _cas("ville_a_la_cloture"):
		var e: Dictionary = c.entree
		var v: Dictionary = e.get("ville", {})
		var taille := int(v.get("taille", 1))
		var z := _fiche(taille, e.get("z"))
		var r := Provinces.interieur(z, {"taille": taille, "port": v.get("port", false), "i": int(v.get("i", 0)),
			"manque": e.get("manque", false) or e.get("siege", false)}, int(e.get("mois", 0)))
		var obtenu := _vue(z)
		obtenu.merge({"trouble": r.trouble, "recrues": _recrues(r.recrues)})
		_comparer(obtenu, c.attendu, c.nom)

func _villes(liste: Array) -> Array:
	var villes := []
	for k in liste.size():
		var v: Dictionary = liste[k]
		villes.append({"id": v.id, "taille": int(v.get("taille", 1)), "port": v.get("port", false), "i": k,
			"manque": v.get("manque", false) or v.get("siege", false), "siege": v.get("siege", false),
			"amerique": v.get("amerique", false), "maitre": "fra"})
	return villes

func test_habitants_des_provinces() -> void:
	for c in _cas("habitants_des_provinces"):
		var e: Dictionary = c.entree
		var x := Couronne.creer("fra", 0)
		x["accueil"] = e.get("accueil", "")
		var fiches := {}
		for v in e.villes:
			if v.has("z"):
				fiches[v.id] = _fiche(int(v.get("taille", 1)), v.z)
		var avant := fiches.duplicate(true)
		var r := Provinces.habitants(x, _villes(e.villes), fiches, int(e.get("mois", 1)))
		var villes := {}
		for id in r.villes:
			villes[id] = _vue(r.villes[id])
		_comparer({"flux": x.flux, "pertes": x.pertes, "malades": x.malades, "disettes": x.disettes,
			"accueil": x.accueil, "note": r.note, "villes": villes}, c.attendu, c.nom)
		egal(fiches, avant, c.nom + " : le registre d'entrée n'est pas modifié")

func test_outre_mer() -> void:
	for c in _cas("outre_mer"):
		var e: Dictionary = c.entree
		var m := int(e.get("mois", 0))
		var x := Couronne.creer("fra", 0)
		if e.has("stabilite"):
			x.stabilite = int(e.stabilite)
		x.regence = int(e.get("regence", 0))
		x.guerre_civile = e.get("guerre_civile", false)
		x["choc"] = int(e.get("choc", 0))
		var fiches := {"q": _fiche(1, e.get("z"))}
		var v := {"id": "q", "taille": 1, "i": 4, "fourni": float(e.get("fourni", -1)),
			"siege": e.get("siege", false), "capitale": e.get("capitale", false)}
		var r := Provinces.outre_mer(x, [v], fiches, m, 30.0 * m)
		var obtenu := _vue(fiches.q)
		obtenu.merge({"stabilite": x.stabilite, "choc": x.choc, "note": r.notes[0] if r.notes.size() else "",
			"perdue": r.secessions.has("q"),
			# La garnison de la ville perdue est retirée par couronne.gd (une des deux armées du cas).
			"armees": 1 if r.secessions.has("q") else 2})
		_comparer(obtenu, c.attendu, c.nom)

func test_actes_des_provinces() -> void:
	for c in _cas("actes_des_provinces"):
		var e: Dictionary = c.entree
		var m := int(e.get("mois", 0))
		var page: String = e.page
		var tresor := float(e.get("tresor", 300))
		var x := Couronne.creer("fra", 0)
		if e.has("lois"):
			x.privileges = e.lois.map(func(b): return int(b) != 0)
		x["accueil"] = e.get("accueil", "")
		if e.get("acte_ce_mois", false):
			x.actes[page] = m
		var z := _fiche(2, e.get("z"))
		var amerique: bool = e.get("ville", {}).get("amerique", page == "colonie")
		var v := {"id": "a", "siege": e.get("siege", false)}
		# Une ville d'Europe n'a pas d'actes d'outre-mer, et l'inverse (couronne.gd choisit la page).
		var liste: Array = Provinces.actes(x, z, v, page, m, tresor) if amerique == (page == "colonie") else []
		var k := {}
		for a in liste:
			if a.action == e.action:
				k = a
		var r: Dictionary = Provinces.signer(x, z, v, page, e.action, m, tresor) if not liste.is_empty() else {"refus": "x"}
		var apres: Dictionary = r.get("royaume", x)
		var f: Dictionary = r.get("fiche", z)
		_comparer({"actions": liste.map(func(a): return a.action), "cout": k.get("cout"),
			"refus": k.get("refus"), "signe": r.refus == "", "tresor": r.get("tresor", tresor),
			"accueil": apres.accueil, "autorite": apres.autorite, "secours": f.secours, "lazaret": f.lazaret,
			"statut": f.statut, "liberte": f.liberte, "rupture": f.rupture, "foire": f.foire}, c.attendu, c.nom)
	egal(Provinces.signer(Couronne.creer("fra"), Provinces.fiche(null, 1, "fra"), {"id": "a"}, "province", "danser", 0, 300.0).refus,
		Provinces.TEXTES.refus_inconnue, "acte inconnu")

func test_ordre_et_production() -> void:
	for c in _cas("ordre_et_production"):
		var e: Dictionary = c.entree
		var m := int(e.get("mois", 0))
		var x := Couronne.creer("fra", 0)
		x.stabilite = int(e.get("stabilite", 62))
		var z = null
		if e.has("z"):
			var f := _fiche(1, e.z)
			z = f if f.maitre == "fra" else null
		var ordre := Couronne.ordre_public(x, e.get("guerre_villes", false)) - Provinces.malus_d_ordre(z)
		_comparer({"ordre": ordre, "part": Provinces.part(z, m), "facteurs": Provinces.facteurs(z, 1, 30.0 * m)},
			c.attendu, c.nom)
