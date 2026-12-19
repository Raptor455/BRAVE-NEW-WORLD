extends "res://tests/cas.gd"

# Marchés de 1607 (mode pays, règles pures) contre les cas de référence de l'ancien jeu :
# jeu/tests/references/marches.json (node outils/regles/marches.cjs).

const Marches = preload("res://simulation/couronne_marches.gd")
const ECART := 1e-9
const PUISSANCES := ["fra", "esp", "hol"]

var _ref: Dictionary = {}

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/marches.json"))
	verifier(d is Dictionary, "Lecture impossible : marches.json")
	_ref = d.regles if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var c: Array = _ref.get(regle, {}).get("cas", [])
	verifier(not c.is_empty(), "Aucun cas pour " + regle)
	return c

# Compare en profondeur ; les nombres à ECART près (le JSON rend des réels).
func _pareil(o, a) -> bool:
	if a is Dictionary:
		if not o is Dictionary or o.size() < a.size():
			return false
		for k in a:
			if not o.has(k) or not _pareil(o[k], a[k]):
				return false
		return true
	if a is Array:
		if not o is Array or o.size() != a.size():
			return false
		for i in a.size():
			if not _pareil(o[i], a[i]):
				return false
		return true
	if a is float or a is int:
		return (o is int or o is float) and absf(float(o) - a) <= ECART
	return typeof(o) == typeof(a) and o == a

func _comparer(o, a, nom: String) -> void:
	verifier(_pareil(o, a), "%s : attendu %s, obtenu %s" % [nom, JSON.stringify(a), JSON.stringify(o)])

# Une ville du calcul à partir d'un lieu de référence et des réglages du monde.
func _ville(l: Dictionary, w: Dictionary) -> Dictionary:
	var bat: Dictionary = w.get("batiments", {}).get(l.id, {})
	var bloque := false
	for b in w.get("blocus", []):
		if b[0] == l.id and b[1] != l.o:
			bloque = true
	return {"id": l.id, "maitre": l.o, "origine": l.get("o0", l.o), "taille": int(l.taille), "port": l.get("port", false),
		"terrain": l.get("terr", "plaine"), "lon": l.lon, "lat": l.lat, "x": l.x, "y": l.y,
		"siege": l.id in w.get("sieges", []), "blocus": bloque, "marche": int(bat.get("mar", 0)),
		"port_amenage": int(bat.get("port", 0)), "greniers": bat.get("gre", 0) > 0}

func test_ville() -> void:
	for c in _cas("ville"):
		var e: Dictionary = c.entree
		var v := {"id": e.id, "taille": e.taille, "port": e.port, "terrain": e.terrain, "lat": e.lat, "origine": e.origine}
		_comparer({"besoin": Marches.besoins(v), "profil": Marches.profil(v), "ouverture": Marches.ouverture(v)}, c.attendu, c.nom)

func test_prix() -> void:
	for c in _cas("prix"):
		var e: Dictionary = c.entree
		_comparer(Marches.prix(int(e.bien), e.stock, e.besoin, e.manque), c.attendu, c.nom)

func test_production() -> void:
	for c in _cas("production"):
		var e: Dictionary = c.entree
		var v: Dictionary = e.lieu.duplicate()
		v.merge({"siege": e.siege, "blocus": e.blocus, "marche": int(e.marche)})
		var ch = e.chantier
		var r := Marches.fabrication(v, int(e.jour), ch if ch is Dictionary else {})
		_comparer({"besoin": r.besoin, "prod": r.prod, "sousSiege": r.siege, "blocus": r.blocus, "rendement": r.rendement},
			c.attendu, c.nom)

func test_mois_de_marche() -> void:
	var registres := {}
	for c in _cas("mois_de_marche"):
		var w: Dictionary = c.entree
		var villes := []
		for l in w.lieux:
			villes.append(_ville(l, w))
		var avant := {"choix": w.get("choix", {}), "chantiers": w.get("chantiers", {})}
		if w.get("mois_precedent") is String:
			avant = registres.get(w.mois_precedent, {})
			verifier(not avant.is_empty(), c.nom + " : mois précédent introuvable")
		var R := Marches.calcul(int(w.jour), villes, w.get("liaisons", []), avant, PUISSANCES,
			{"guerres": w.get("guerres", []), "allies": w.get("allies", []), "embargos": w.get("embargos", []),
			"traites": w.get("traites", {})})
		registres[c.nom] = R
		for id in c.attendu.villes:
			_comparer(R.villes.get(id), c.attendu.villes[id], "%s · %s" % [c.nom, id])
		for s in c.attendu.pays:
			_comparer(R.pays.get(s), c.attendu.pays[s], "%s · %s" % [c.nom, s])
		_comparer(R.liens, c.attendu.liens, c.nom + " · échanges")
		_comparer(R.choix, c.attendu.choix, c.nom + " · choix")
		_comparer(R.contrats, c.attendu.contrats, c.nom + " · livraisons des traités")
		egal(R.villes.size(), c.attendu.villes.size(), c.nom + " : villes réglées")

func test_decisions() -> void:
	var lieux := {}
	for id in ["paris", "chartres", "orleans", "rouen", "beauce"]:
		lieux[id] = {"maitre": "fra", "lon": 2.0, "lat": 48.0}
	lieux["lille"] = {"maitre": "esp", "lon": 3.06, "lat": 50.63}
	for c in _cas("decisions"):
		var e: Dictionary = c.entree
		var l := lieux.duplicate(true)
		if e.siege is String:
			l[e.siege].siege = true
		var r := Marches.decider({"choix": e.choix, "chantiers": e.chantiers}, e.puissance, e.ordre, int(e.jour), e.or, l, PUISSANCES)
		var R: Dictionary = r.get("registre", {"choix": e.choix, "chantiers": e.chantiers})
		_comparer({"accepte": r.refus == "", "choix": R.choix, "chantiers": R.chantiers, "or": r.get("tresor", e.or)}, c.attendu, c.nom)
		verifier(r.refus == "" or r.refus in Marches.TEXTES.values(), c.nom + " : refus sans texte")

func test_effets() -> void:
	egal(Marches.revenu_apres_penurie(20, {"perte": 22, "side": "fra"}, "fra"), 16, "pénurie : −22 %")
	egal(Marches.revenu_apres_penurie(20, {"perte": 22, "side": "esp"}, "fra"), 20, "ville passée à un autre maître")
	egal(Marches.comptes({"droits": 3, "redevances": 2, "entretien": 1, "aide": 4}), {"recettes": 5, "charges": 5}, "comptes")
	egal(Marches.ateliers({"manque": [0, 0, 10], "besoin": [1, 1, 20]}), 0.725, "ateliers")
	egal(Marches.saison(0), "Printemps", "jour 0")
	egal(Marches.saison(300), "Hiver", "jour 300")
	verifier(not Marches.en_europe({"col": true, "lon": 7.0, "lat": 46.0}), "un col n'est pas un marché")
	var l := {"paris": {"maitre": "sue", "lon": 2.0, "lat": 48.0}}
	verifier(Marches.decider({}, "sue", {"action": "batir", "id": "paris", "g": 0}, 0, 500.0, l, ["fra"]).refus != "",
		"une couronne sans marché ne bâtit pas")
	egal(Marches.choix({"choix": {"fra": {"edit": "foire"}}}, "fra"), {"edit": "foire", "priorite": null}, "choix incomplet")
	# Un embargo coupe le commerce comme la guerre.
	var v := [{"id": "a", "side": "fra", "sousSiege": false, "blocus": false}, {"id": "b", "side": "esp", "sousSiege": false, "blocus": false}]
	var co := {"a": {"x": 0.0, "y": 0.0, "port": false}, "b": {"x": 50.0, "y": 0.0, "port": false}}
	verifier(is_inf(Marches.reseau(v, co, [["a", "b", 50, "route"]], {"embargos": [["esp", "fra"]]}).D[1]), "embargo")
	verifier(not is_inf(Marches.reseau(v, co, [["a", "b", 50, "route"]], {}).D[1]), "sans embargo")
