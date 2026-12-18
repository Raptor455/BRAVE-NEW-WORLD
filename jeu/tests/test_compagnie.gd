extends "res://tests/cas.gd"

# Règles du mode compagnie, comparées aux valeurs de l'ancien jeu
# (jeu/tests/references/compagnie.json, produit par outils/regles/compagnie.cjs).

const Compagnie = preload("res://simulation/compagnie_regles.gd")
const REFERENCES := "res://tests/references/compagnie.json"

var _ref := {}

func _regle(nom: String) -> Array:
	if _ref.is_empty():
		_ref = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _ref.regles[nom].cas

# Comparaison profonde ; les nombres à 1e-6 près (entiers et réels confondus).
func _proche(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return absf(a - b) <= 1e-6
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _proche(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in b:
			if not a.has(k) or not _proche(a[k], b[k]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b

func _comparer(regle: String, cas: Dictionary, obtenu) -> void:
	verifier(_proche(obtenu, cas.attendu), "%s, %s : attendu %s, obtenu %s" % [regle, cas.nom, JSON.stringify(cas.attendu), JSON.stringify(obtenu)])

func _choisir(d: Dictionary, cles: Array) -> Dictionary:
	var r := {}
	for k in cles:
		r[k] = d[k]
	return r

func test_creation() -> void:
	var cas: Dictionary = _regle("creation")[0]
	var obtenu := Compagnie.DEPART.duplicate()
	obtenu.effectif_max = Compagnie.EFFECTIF_MAX
	obtenu.ralliement = Compagnie.RALLIEMENT
	_comparer("creation", cas, obtenu)
	var effectifs = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/1607/effectifs.json"))
	verifier(effectifs is Dictionary and effectifs.has("unites") and effectifs.unites.has("cfranche"), "effectifs.json : compagnie franche absente")
	if effectifs is Dictionary and effectifs.get("unites", {}).has("cfranche"):
		egal(float(effectifs.unites.cfranche.hommes), float(Compagnie.EFFECTIF_MAX), "Compagnie franche des données 1607 :")

func test_solde_hebdomadaire() -> void:
	for cas in _regle("solde_hebdomadaire"):
		var e: Dictionary = cas.entree
		_comparer("solde", cas, Compagnie.solde_hebdomadaire(e.hommes, e.officiers, int(e.gestion)))

func test_paie() -> void:
	for cas in _regle("paie"):
		_comparer("paie", cas, _choisir(Compagnie.paie(cas.entree), ["or", "unites", "moral", "officiers"]))

func test_recrues() -> void:
	for cas in _regle("recrues"):
		var e: Dictionary = cas.entree
		_comparer("recrues", cas, Compagnie.recrues(e.hommes, e.reserve, e.officiers.has("lieutenant")))

func test_postes_et_fidelite() -> void:
	for cas in _regle("postes_d_officier"):
		_comparer("postes", cas, Compagnie.postes(int(cas.entree.renom)))
	for cas in _regle("fidelite"):
		_comparer("fidelite", cas, Compagnie.fidelite(cas.entree.officiers, cas.entree.delta))
	egal(Compagnie.partis([["quartier", 12], ["lieutenant", 40]], -12), ["quartier"], "Officier parti :")

func test_experience_du_capitaine() -> void:
	for cas in _regle("experience_du_capitaine"):
		var e: Dictionary = cas.entree
		_comparer("experience", cas, Compagnie.apprendre(int(e.experience), int(e.points), int(e.gain)))

func test_offres_locales() -> void:
	for cas in _regle("offres_locales"):
		var offres := Compagnie.offres_locales(cas.entree).map(func(o): return _choisir(o,
			["type", "pays", "prime", "fin", "reste", "prive", "cle", "ville", "general"]))
		_comparer("offres", cas, offres)

func test_signature_locale() -> void:
	for cas in _regle("signature_locale"):
		_comparer("signature", cas, Compagnie.signature_locale(cas.entree))

func test_reglement_local() -> void:
	for cas in _regle("reglement_local"):
		var r := Compagnie.reglement_local(cas.entree)
		# Chaque unité de la compagnie (une seule ici) gagne la même expérience que le capitaine.
		_comparer("reglement", cas, {"or": r.or, "tresor": r.tresor, "renom": r.renom, "accompli": r.accompli,
			"appuis": r.appuis, "experience": r.experience, "xp": [r.experience], "officiers": r.officiers,
			"grain": r.grain, "contrat": null})

func test_mission_locale() -> void:
	for cas in _regle("mission_locale"):
		var e: Dictionary = cas.entree.duplicate()
		var r := Compagnie.mission_locale(e)
		var a: Dictionary = cas.attendu
		var contexte := "mission, %s : %s" % [cas.nom, JSON.stringify(r)]
		egal(r.issue != "", a.regle, contexte)
		egal(r.issue == "reussi", a.reussi, contexte)
		if not a.regle:
			verifier(_proche(r.reste, a.reste if a.reste != null else 0), contexte)
		verifier(_proche(r.vivres, a.vivres), contexte)
		if a.moral_garnison != null:
			verifier(_proche(r.moral_garnison, a.moral_garnison), contexte)
		if a.moral_general != null:
			verifier(_proche(r.moral_general, a.moral_general), contexte)
		verifier(_proche(r.grain_livre, a.grain_arrivee if a.grain_arrivee != null else 0), contexte)

func test_commissions() -> void:
	for cas in _regle("prix_commission"):
		var e: Dictionary = cas.entree
		_comparer("prix", cas, Compagnie.prix_commission(e.hommes, int(e.duree), int(e.renom), int(e.cour), e.officiers.has("secretaire")))
	for cas in _regle("termes_commission"):
		var e: Dictionary = cas.entree
		_comparer("termes", cas, Compagnie.termes_commission(int(e.duree), int(e.base), e.choix, int(e.appui)))
	for cas in _regle("signature_commission"):
		var e: Dictionary = cas.entree.duplicate()
		_comparer("signature commission", cas, Compagnie.signature_commission(e))

func test_quinzaine_commission() -> void:
	for cas in _regle("quinzaine_commission"):
		var e: Dictionary = cas.entree.duplicate()
		e.merge({"pays": "esp", "avance": 8, "appuis": {}, "officiers": [["quartier", 60]]})
		var r := Compagnie.quinzaine_commission(e)
		if not r.en_cours:
			r.presence = null
			r.verse = null
		_comparer("quinzaine", cas, _choisir(r, ["en_cours", "presence", "verse", "or", "tresor", "renom",
			"vivres", "moral_general", "appuis", "officiers"]))

# Cas que les références ne couvrent pas, tirés du texte des blocs 186 et 233.
func test_cas_hors_references() -> void:
	var garde: Dictionary = Compagnie.offres_locales({"jour": 0, "renom": 0, "cour": 0, "secretaire": false, "accompli": {},
		"ville": {"id": "amiens", "pays": "fra", "grain": 0, "garnison": true}, "voisins": [], "generaux": [], "tresors": {"fra": 500}})[0]
	var r := Compagnie.mission_locale({"jour": 1, "jour_paye": 1, "contrat": garde, "lieu": "amiens", "en_marche": false,
		"proprietaire": "fra", "garnison": true, "distance_general": null, "guerres": {}, "vivres": 5, "unites": 1})
	egal(r.issue, "", "Une garde tirée des offres se poursuit :")
	egal(r.reste, 6, "Jours de garde restants :")
	var s := Compagnie.signature_commission({"jour": 10, "duree": 30, "choix": "fixe", "distance": 100, "or": 100, "tresor": 500,
		"hommes": 36, "renom": 0, "employeur_servi": false, "deja_engage": true})
	egal(s.signe, false, "Pas de commission pendant un contrat :")
	var q := Compagnie.quinzaine_commission({"jour": 12, "debut": 10, "fin": 40, "duree": 30, "presence": 1, "proche": true,
		"prime": 40, "quinzaine": 11, "verse": 8, "avance": 8, "or": 20, "tresor": 300, "renom": 3, "vivres": 5, "unites": 1,
		"moral_general": 70, "pays": "esp", "general_disponible": false})
	egal([q.en_cours, q.tresor, q.renom, q.delai], [false, 332, 1, 42], "Général indisponible :")
