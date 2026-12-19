extends "res://tests/cas.gd"

# Habitants des provinces (couronne_provinces.gd) contre les cas de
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
		if not (o is Array and o.size() == a.size()):
			return false
		for i in a.size():
			if not _pareil(o[i], a[i]):
				return false
		return true
	return (o is int or o is float) and absf(float(o) - a) <= ECART

func _comparer(obtenu: Dictionary, attendu: Dictionary, nom: String) -> void:
	for k in attendu:
		verifier(_pareil(obtenu.get(k), attendu[k]), "%s · %s : attendu %s, obtenu %s" % [nom, k, str(attendu[k]), str(obtenu.get(k))])

func _vue(z: Dictionary) -> Dictionary:
	var v := {}
	for k in ["pop", "faim", "fievre", "entrees", "sorties", "deces", "maitre"]:
		v[k] = z[k]
	return v

# Les champs d'outre-mer de la fiche de l'ancien jeu (liberte, statut…) sont tenus par
# possessions.gd : on ne les compare pas ici.
func _sans(d: Dictionary, cles: Array) -> Dictionary:
	var r := d.duplicate()
	for k in cles:
		r.erase(k)
	return r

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
		_comparer(obtenu, _sans(c.attendu, ["liberte", "rupture", "statut"]), c.nom)

func _villes(liste: Array) -> Array:
	var villes := []
	for k in liste.size():
		var v: Dictionary = liste[k]
		villes.append({"id": v.id, "taille": int(v.get("taille", 1)), "port": v.get("port", false), "i": k,
			"manque": v.get("manque", false) or v.get("siege", false), "siege": v.get("siege", false),
			"amerique": v.get("amerique", false), "maitre": "fra"})
	return villes

func _sans_outre_mer(a: Dictionary) -> Dictionary:
	var r := a.duplicate(true)
	for id in r.villes:
		r.villes[id] = _sans(r.villes[id], ["liberte", "rupture", "statut"])
	return r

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
			"accueil": x.accueil, "note": r.note, "villes": villes}, _sans_outre_mer(c.attendu), c.nom)
		egal(fiches, avant, c.nom + " : le registre d'entrée n'est pas modifié")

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
		var v := {"id": "a", "siege": e.get("siege", false)}
		var liste: Array = Provinces.actes(x, z, v, page, m, tresor)
		var k := {}
		for a in liste:
			if a.action == e.action:
				k = a
		var r: Dictionary = Provinces.signer(x, z, v, page, e.action, m, tresor) if not liste.is_empty() else {"refus": "x"}
		var apres: Dictionary = r.get("royaume", x)
		var f: Dictionary = r.get("fiche", z)
		_comparer({"actions": liste.map(func(a): return a.action), "cout": k.get("cout"),
			"refus": k.get("refus"), "signe": r.refus == "", "tresor": r.get("tresor", tresor),
			"accueil": apres.accueil, "autorite": apres.autorite, "secours": f.secours, "lazaret": f.lazaret},
			_sans(c.attendu, ["statut", "liberte", "rupture", "foire"]), c.nom)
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
		_comparer({"ordre": ordre, "facteurs": Provinces.facteurs(z, 1, 30.0 * m)}, c.attendu, c.nom)

# ---- Maison et fronde (couronne_maison.gd) ----

const Maison = preload("res://simulation/couronne_maison.gd")

# Le royaume posé par un cas (royaumePose dans royaume.cjs).
func _maison(p: String, e: Dictionary) -> Dictionary:
	var x := Couronne.creer(p, 0)
	var r: Dictionary = e.get("royaume", {})
	for k in r:
		var v = r[k]
		if v is Array:
			x[k] = v.map(func(n): return int(n))
		elif v is Dictionary:
			x[k] = _entiers(v)
		elif v is float:
			x[k] = int(v)
		else:
			x[k] = v
	if x.guerre is Dictionary and not x.guerre.is_empty():
		x.guerre_civile = true
	return x

func _entiers(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		r[k] = int(d[k]) if d[k] is float else (d[k].duplicate() if d[k] is Array else d[k])
	return r

func _vue_maison(x: Dictionary) -> Dictionary:
	return {"ordres": x.ordres, "autorite": x.autorite, "stabilite": x.stabilite, "legitimite": x.legitimite,
		"regence": x.regence, "candidat": x.candidat, "alliance": x.alliance, "dot": x.dot, "mandat": x.mandat,
		"releve": x.releve, "complot": x.complot, "meneur": x.meneur, "treve": x.treve,
		"guerre": null if x.guerre.is_empty() else x.guerre, "enquete": null if x.enquete.is_empty() else x.enquete}

func test_succession() -> void:
	for c in _cas("succession"):
		var e: Dictionary = c.entree
		var p: String = e.get("puissance", "fra")
		var x := _maison(p, e)
		var a: String = x.alliance
		var tenue: bool = a != "" and not a in e.get("guerres", []) and (a in e.get("allies", []) or a in e.get("traites", []))
		var r := Maison.succession(x, int(e.get("mois", 0)), p, tenue)
		var obtenu := _vue_maison(x)
		obtenu.merge({"note": r.notes[0] if r.notes.size() else "", "tresor": float(e.get("tresor", 300)) + r.or,
			"souvenirs": r.souvenirs})
		_comparer(obtenu, c.attendu, c.nom)

func test_complot_et_guerre_civile() -> void:
	for c in _cas("complot_et_guerre_civile"):
		var e: Dictionary = c.entree
		var x := _maison("fra", e)
		var villes := []
		var liste: Array = e.get("villes", [])
		for k in liste.size():
			var v: Dictionary = liste[k]
			villes.append({"id": v.id, "taille": int(v.get("taille", 1)), "i": k, "siege": v.get("siege", false),
				"tenue": v.get("tenue", false), "capitale": v.id == e.get("capitale", "")})
		var r := Maison.intrigues(x, int(e.get("mois", 0)), villes)
		var obtenu := _vue_maison(x)
		obtenu.merge({"note": r.notes[-1] if r.notes.size() else "", "perdues": [r.perdue] if r.perdue != "" else []})
		_comparer(obtenu, c.attendu, c.nom)
		egal(x.guerre_civile, not x.guerre.is_empty(), c.nom + " : guerre_civile suit la guerre")

func test_renseignements() -> void:
	for c in _cas("renseignements"):
		var e: Dictionary = c.entree
		_comparer(Maison.indices(_maison("fra", e), int(e.get("mois", 0))), c.attendu, c.nom)

func test_actes_de_la_maison() -> void:
	for c in _cas("actes_de_la_maison"):
		var e: Dictionary = c.entree
		var p: String = e.get("puissance", "fra")
		var m := int(e.get("mois", 0))
		var tresor := float(e.get("tresor", 300))
		var id: String = e.get("id", "")
		var x := _maison(p, e)
		if e.get("acte_ce_mois", false):
			x.actes[e.page] = m
		var partenaire: bool = id in e.get("allies", [])
		var liste := Maison.actes(x, e.page, id, m, tresor, p, partenaire)
		var k := {}
		for a in liste:
			if a.action == e.action:
				k = a
		var r := Maison.signer(x, e.page, id, e.action, m, tresor, p, partenaire)
		var apres: Dictionary = r.get("royaume", x)
		var obtenu := _vue_maison(apres)
		obtenu.merge({"actions": liste.map(func(a): return a.action), "nom": k.get("nom"), "cout": k.get("cout"),
			"refus": k.get("refus"), "signe": r.refus == "", "tresor": r.get("tresor", tresor),
			"souvenirs": r.get("souvenirs", [])})
		var attendu := _sans(c.attendu, ["note"])
		_comparer(obtenu, attendu, c.nom)
