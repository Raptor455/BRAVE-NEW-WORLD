extends "res://tests/cas.gd"

# Mode pays (temps 1, règles pures) contre les cas de référence de l'ancien jeu :
# jeu/tests/references/couronne.json (node outils/regles/couronne.cjs).
# Un cas part du royaume de la France en 1607 (trésor 300) puis applique ses changements.

const Couronne = preload("res://simulation/couronne.gd")
const ECART := 1e-9

var _ref: Dictionary = {}
var _buts: Dictionary = {}

func _init() -> void:
	_ref = _json("res://tests/references/couronne.json")["regles"]
	_buts = _json("res://donnees/1607/buts.json")

func _json(chemin: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	verifier(d is Dictionary, "Lecture impossible : " + chemin)
	return d if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var c: Array = _ref.get(regle, {}).get("cas", [])
	verifier(not c.is_empty(), "Aucun cas pour " + regle)
	return c

func _ints(l: Array) -> Array:
	return l.map(func(v): return int(v))

# Le royaume d'un cas, comme royaume() dans outils/regles/couronne.cjs.
func _royaume(e: Dictionary) -> Dictionary:
	var p: String = e.get("puissance", "fra")
	var mois := int(e.get("mois", 0))
	var x := Couronne.creer(p, mois)
	if e.has("ordres"):
		x.ordres = _ints(e.ordres)
	for k in ["autorite", "stabilite", "legitimite", "disettes", "malades"]:
		if e.has(k):
			x[k] = int(e[k])
	if e.has("lois"):
		x.privileges = e.lois.map(func(v): return int(v) != 0)
	if e.has("revision"):
		x.revision = _ints(e.revision)
	if e.has("taxe"):
		x.contribution = int(e.taxe)
	if e.has("regence"):
		x.regence = int(e.regence)
	if e.has("train"):
		x.train = e.train
	x.guerre_civile = e.get("guerre_civile", false)
	if e.get("acte_ce_mois", false):
		x.actes["etats"] = mois
	return x

func _vue(x: Dictionary) -> Dictionary:
	return {"ordres": x.ordres, "autorite": x.autorite, "stabilite": x.stabilite, "legitimite": x.legitimite,
		"lois": x.privileges, "revision": x.revision, "taxe": x.contribution}

func _comparer(obtenu: Dictionary, attendu: Dictionary, nom: String) -> void:
	for k in attendu:
		var a = attendu[k]
		var o = obtenu.get(k)
		var ok: bool
		if a is Array:
			ok = o is Array and o.size() == a.size()
			for i in (a.size() if ok else 0):
				ok = ok and (o[i] == a[i] if a[i] is bool or a[i] is String else absf(float(o[i]) - a[i]) <= ECART)
		elif a is String or a is bool:
			ok = typeof(o) == typeof(a) and o == a
		else:
			ok = (o is int or o is float) and absf(float(o) - a) <= ECART
		verifier(ok, "%s · %s : attendu %s, obtenu %s" % [nom, k, str(a), str(o)])

func test_royaumes_1607() -> void:
	for c in _cas("royaumes_1607"):
		var x := Couronne.creer(c.entree.puissance, 0)
		_comparer({"maison": x.maison, "ordres": x.ordres, "autorite": x.autorite, "stabilite": x.stabilite,
			"legitimite": x.legitimite, "releve": x.releve}, c.attendu, c.nom)

func test_stabilite_visee() -> void:
	for c in _cas("stabilite_visee"):
		_comparer({"v": Couronne.stabilite_visee(_royaume(c.entree))}, {"v": c.attendu}, c.nom)

func test_cloture_des_etats() -> void:
	for c in _cas("cloture_des_etats"):
		var e: Dictionary = c.entree
		var avant := _royaume(e)
		var x := Couronne.cloture(e.get("puissance", "fra"), avant, int(e.get("mois", 0)), float(e.get("tresor", 300)))
		_comparer(_vue(x), c.attendu, c.nom)
		egal(avant, _royaume(e), c.nom + " : le royaume d'entrée n'est pas modifié")

func test_decisions_des_etats() -> void:
	for c in _cas("decisions_des_etats"):
		var e: Dictionary = c.entree
		var x := _royaume(e)
		var mois := int(e.get("mois", 0))
		var tresor := float(e.get("tresor", 300))
		var action: String = e.action.replace("loi", "privilege")
		var d := {}
		for k in Couronne.decisions(x, mois, tresor):
			if k.action == action:
				d = k
		var r := Couronne.signer(x, action, mois, tresor)
		var apres: Dictionary = r.get("royaume", x)
		var t: float = r.get("tresor", tresor)
		var obtenu := _vue(apres)
		obtenu.merge({"cout": d.get("cout"), "refus": r.refus, "signe": r.refus == "", "tresor": t, "depense": tresor - t})
		_comparer(obtenu, c.attendu, c.nom)
		egal(d.refus, r.refus, c.nom + " : decisions() et signer() donnent le même refus")
	egal(Couronne.signer(Couronne.creer("fra"), "abdiquer", 0, 300.0).refus, Couronne.TEXTES.refus_inconnue, "décision inconnue")
	egal(Couronne.decisions(Couronne.creer("fra"), 0, 300.0).size(), 5, "cinq lignes : trois privilèges, levée, États")
	# Les textes d'effet citent les constantes de la règle.
	var t: Dictionary = Couronne.TEXTES
	verifier(t.accorder_effet.begins_with("Appui +%d · autorité −%d" % [Couronne.PRIVILEGE_APPUI, Couronne.PRIVILEGE_AUTORITE]), "texte d'octroi")
	verifier(t.revoquer_effet.contains("appui −%d" % -Couronne.PRIVILEGE_REVOCATION), "texte de révocation")
	verifier(t.lever_effet.begins_with("+%d or" % Couronne.CONTRIBUTION), "texte de la levée")

func test_budget_de_la_couronne() -> void:
	for c in _cas("budget_de_la_couronne"):
		var e: Dictionary = c.entree
		_comparer(Couronne.budget(_royaume(e), int(e.get("dehors", 0)), int(e.get("hiver", 0))), c.attendu, c.nom)

func test_train_de_campagne() -> void:
	for c in _cas("train_de_campagne"):
		var t = c.entree.train
		_comparer({"v": Couronne.vivres(t if t is String else "", c.entree.hiver)}, {"v": c.attendu}, c.nom)

func test_ordre_public_par_la_stabilite() -> void:
	for c in _cas("ordre_public_par_la_stabilite"):
		var x := _royaume({"stabilite": c.entree.stabilite})
		_comparer({"v": Couronne.ordre_public(x, c.entree.get("ville_soulevee", false))}, {"v": c.attendu}, c.nom)

func test_administration_de_l_empire() -> void:
	for c in _cas("administration_de_l_empire"):
		var e: Dictionary = c.entree
		_comparer({"taux": Couronne.taux_administration(int(e.villes)),
			"charge": Couronne.administration(e.recettes, int(e.villes))}, c.attendu, c.nom)

func test_garnisons_lointaines() -> void:
	for c in _cas("garnisons_lointaines"):
		var armees := []
		for a in c.entree.armees:
			var unites := []
			for s in a.soldes:
				unites.append({"solde": s.solde, "milice": s.get("milice", true)} if s is Dictionary
					else {"solde": s, "milice": true})
			armees.append({"km": a.km, "garnison": a.get("garnison", false), "unites": unites})
		var r := Couronne.garnisons_lointaines(armees)
		_comparer({"x": r.or, "k": r.troupes}, c.attendu, c.nom)

func test_part_d_un_but() -> void:
	for c in _cas("part_d_un_but"):
		var e: Dictionary = c.entree
		var but := {}
		for b in _buts.puissances[e.puissance].buts:
			if b.id == e.but:
				but = b
		verifier(not but.is_empty(), c.nom + " : but introuvable dans buts.json")
		_comparer(Couronne.part_d_un_but(but, e.mesure), c.attendu, c.nom)

func test_score_et_verdict() -> void:
	for c in _cas("score_et_verdict"):
		var s := Couronne.score(c.entree.parts)
		_comparer({"score": s, "verdict": Couronne.verdict(s)}, c.attendu, c.nom)
	var seuils := []
	for s in _buts.seuils:
		seuils.append([int(s.points), s.verdict])
	egal(seuils, Couronne.SEUILS, "seuils du score : buts.json et couronne.gd")

func test_buts_des_puissances() -> void:
	for p in _buts.puissances:
		var buts: Array = _buts.puissances[p].buts
		egal(buts.size(), 5, p + " : cinq buts")
		for b in buts:
			verifier(b.sorte in ["etab", "lieux", "garder", "commerce", "premier", "traites", "flotte"],
				"%s · %s : sorte inconnue %s" % [p, b.id, b.sorte])
			verifier(not b.has("zone") or _buts.zones.has(b.zone), "%s · %s : zone inconnue" % [p, b.id])

func test_decisions_de_l_ia() -> void:
	for c in _cas("decisions_de_l_ia"):
		var e: Dictionary = c.entree
		var x := _royaume(e)
		var r := Couronne.decisions_ia(x, int(e.get("mois", 0)), float(e.get("tresor", 300)))
		var obtenu := _vue(r.royaume)
		obtenu.merge({"decisions": r.decisions, "tresor": r.tresor, "train": r.royaume.train})
		_comparer(obtenu, c.attendu, c.nom)
		egal(x, _royaume(e), c.nom + " : le royaume d'entrée n'est pas modifié")
