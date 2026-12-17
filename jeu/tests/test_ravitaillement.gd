extends "res://tests/cas.gd"

# Ravitaillement : les 128 cas de référence de l'ancien jeu (jeu/tests/references/ravitaillement.json),
# rejoués sur les règles pures de simulation/ravitaillement.gd, à 1e-6 près.

const R = preload("res://simulation/ravitaillement.gd")
const ECART := 1e-6
const SITUATIONS := {"hors de ses terres": R.DEHORS, "chez soi": R.CHEZ_SOI,
	"garnison": R.GARNISON, "ravitaillée par mer": R.PAR_MER}
const RELATIONS := {"own": "soi", "neutre": "neutre", "hostile": "hostile"}

var _regles := {}

func _cas(regle: String) -> Array:
	if _regles.is_empty():
		var texte := FileAccess.get_file_as_string("res://tests/references/ravitaillement.json")
		_regles = JSON.parse_string(texte)["regles"]
	return _regles[regle]["cas"]

# Compare un nombre, null ou un dictionnaire de résultats, clé par clé.
func _proche(obtenu, attendu, message: String) -> void:
	if attendu is Dictionary:
		for cle in attendu:
			_proche(obtenu.get(cle, "absent"), attendu[cle], "%s, %s" % [message, cle])
	elif attendu == null or attendu is bool:
		egal(obtenu, attendu, message + " :")
	elif not (obtenu is float or obtenu is int) or absf(float(obtenu) - float(attendu)) > ECART:
		echecs.append("%s : attendu %s, obtenu %s" % [message, attendu, obtenu])

func test_nombre_de_cas() -> void:
	var total := 0
	for regle in ["vivres_portes", "consommation_quotidienne", "ration_de_campagne", "frais_de_train",
			"usure_quotidienne", "multiplicateur_d_usure", "depots", "constantes", "villages", "achat_au_village"]:
		total += _cas(regle).size()
	egal(total, 128, "Cas de référence :")

func test_vivres_portes() -> void:
	for c in _cas("vivres_portes"):
		var e: Dictionary = c["entree"]
		var maxi := R.capacite(int(e["regiments"]), e["bagages"])
		var vivres: float = maxi if e["vivres"] == null else float(e["vivres"])
		_proche({"capacite": maxi, "jours_de_vivres": R.jours_de_vivres(int(e["regiments"]), vivres)},
			c["attendu"], c["nom"])

func test_consommation_quotidienne() -> void:
	for c in _cas("consommation_quotidienne"):
		var e: Dictionary = c["entree"]
		var village := {}
		if e["village"] != null:
			village = {"vivres": float(e["village"]["vivres"]), "relation": RELATIONS[e["village"]["relation"]]}
		var route: String = "" if e["route"] == null else e["route"]
		var r := R.consommation_jour(int(e["regiments"]), e["bagages"], float(e["vivres"]),
			SITUATIONS[e["situation"]], route, village)
		_proche(r, c["attendu"], c["nom"])

# La ration du train se multiplie à celle de la route : magasins mobiles en hiver sur voie pavée.
func test_ration_et_route() -> void:
	var ration := R.ration_de_campagne("reserve", "Hiver")
	var r := R.consommation_jour(10, true, 200.0, R.DEHORS, "via", {}, ration)
	_proche(r["vivres"], 200.0 - 10 * 0.7 * 1.45 * 0.72, "Voie pavée, hiver, magasins mobiles")

func test_ration_de_campagne() -> void:
	for c in _cas("ration_de_campagne"):
		var e: Dictionary = c["entree"]
		var saison := R.saison_locale(e["saison"], float(e["latitude"]))
		_proche(R.ration_de_campagne(e["train"], saison), c["attendu"], c["nom"])

func test_frais_de_train() -> void:
	for c in _cas("frais_de_train"):
		var e: Dictionary = c["entree"]
		_proche(R.frais_de_train(int(e["regiments_dehors"]), int(e["dont_en_hiver"]), e["train"],
			e["loi_d_intendance"]), c["attendu"], c["nom"])

func test_usure_quotidienne() -> void:
	for c in _cas("usure_quotidienne"):
		var e: Dictionary = c["entree"]
		_proche(R.usure_jour(float(e["hommes"]), 1200.0, e["chez_soi"], e["en_marche"], e["garnison"],
			e["par_mer"], e["nourrie"], e["col"], e["saison"], e["terrain"]), c["attendu"], c["nom"])

func test_multiplicateur_d_usure() -> void:
	for c in _cas("multiplicateur_d_usure"):
		var e: Dictionary = c["entree"]
		_proche(R.multiplicateur_usure(e["en_marche"], e["allure"], e["camp"] == "pret",
			float(e["fatigue"]), "dur" in e["traits"]), c["attendu"], c["nom"])

func test_depots() -> void:
	for c in _cas("depots"):
		var e: Dictionary = c["entree"]
		var t := int(e["taille"])
		_proche({"capacite": R.depot_capacite(t), "production_par_jour": R.depot_production(t, e["saison"])},
			c["attendu"], c["nom"])

func test_constantes() -> void:
	var valeurs := [R.JOURS_DE_VIVRES, R.COEF_BAGAGES, R.CONVOI_KM_JOUR, R.CONVOI_CHARGE, R.LIGNE_KM]
	var cas := _cas("constantes")
	egal(cas.size(), valeurs.size(), "Nombre de constantes :")
	for i in mini(cas.size(), valeurs.size()):
		_proche(valeurs[i], cas[i]["attendu"], cas[i]["nom"])

func test_villages() -> void:
	for c in _cas("villages"):
		var e: Dictionary = c["entree"]
		_proche({"capacite": R.village_capacite(e["type"]), "reserve_de_depart": R.village_reserve_de_depart(e["type"]),
			"vivres_le_lendemain": R.village_repousse(e["type"], float(e["vivres"]), e["saison"])},
			c["attendu"], c["nom"])

func test_achat_au_village() -> void:
	for c in _cas("achat_au_village"):
		var e: Dictionary = c["entree"]
		_proche(R.achat_au_village(float(e["reserve_du_village"]), float(e["manque"]), float(e["tresor"])),
			c["attendu"], c["nom"])

# Ordres de grandeur du cahier : un régiment de 1 200 nourri au printemps perd 26 hommes par mois ;
# affamé l'hiver, environ 18 par jour ; il est dissous sous 120 hommes.
func test_ordres_de_grandeur() -> void:
	var h := 1200.0
	for j in 30:
		h = R.usure_jour(h, 1200.0, false, true, false, false, true, false, "Printemps", "plaine")
	verifier(absf(1200.0 - h - 26.0) < 0.5, "Un mois nourri au printemps : %.1f hommes perdus" % (1200.0 - h))
	var jour := 1200.0 - R.usure_jour(1200.0, 1200.0, false, true, false, false, false, false, "Hiver", "plaine")
	verifier(absf(jour - 18.0) < 1e-6, "Un jour affamé l'hiver : %.2f hommes perdus" % jour)
	verifier(R.dissous(119.0, 1200.0) and not R.dissous(120.0, 1200.0), "Seuil de dissolution à 10 %")
