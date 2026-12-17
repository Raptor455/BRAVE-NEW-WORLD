extends "res://tests/cas.gd"

# Règles des troupes comparées aux valeurs de l'ancien jeu
# (tests/references/troupes.json, produit par outils/regles/troupes.cjs).

const Troupes = preload("res://simulation/troupes_regles.gd")
const REFERENCES := "res://tests/references/troupes.json"
const ECART := 1e-6

var _regles := {}

func _cas(regle: String) -> Array:
	if _regles.is_empty():
		_regles = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))["regles"]
	var cas: Array = _regles.get(regle, {}).get("cas", [])
	verifier(not cas.is_empty(), "Aucun cas de référence pour " + regle)
	return cas

# Compare un nombre ou une liste de nombres à l'écart absolu près.
func proche(obtenu, attendu, message: String) -> void:
	if attendu is Array:
		if not (obtenu is Array) or obtenu.size() != attendu.size():
			echecs.append("%s attendu %s, obtenu %s" % [message, str(attendu), str(obtenu)])
			return
		for i in attendu.size():
			proche(obtenu[i], attendu[i], "%s [%d]" % [message, i])
		return
	if absf(float(obtenu) - float(attendu)) > ECART:
		echecs.append("%s attendu %s, obtenu %s" % [message, str(attendu), str(obtenu)])

func _hommes(regiments: Array) -> Array:
	var r := []
	for u in regiments:
		r.append(u["hommes"])
	return r

func test_types() -> void:
	for c in _cas("types"):
		var t := Troupes.type_de(c["entree"]["type"])
		var a: Dictionary = c["attendu"]
		var m: String = c["nom"] + " :"
		egal(t["hommes"], int(a["hommes"]), m)
		egal(t["prix"], int(a["prix"]), m)
		egal(t["jours_de_levee"], int(a["jours_de_levee"]), m)
		egal(t["garnison"], a["garnison"], m)

func test_levee() -> void:
	for c in _cas("levee"):
		var e: Dictionary = c["entree"]
		var reste := int(e["jours_restants"])
		var jours := 0
		var r := {}
		while jours < 100:
			jours += 1
			r = Troupes.avancer_levee(reste, e["ville_tenue"])
			reste = r["jours_restants"]
			if r["finie"]:
				break
		egal(jours, int(c["attendu"]["jours_ecoules"]), c["nom"] + " :")
		egal(r["levee"], c["attendu"]["levee"], c["nom"] + " :")

func test_moral_du_jour() -> void:
	for c in _cas("moral_du_jour"):
		var e: Dictionary = c["entree"].duplicate()
		e["etoiles"] = -1 if e["etoiles"] == null else int(e["etoiles"])
		e["hommes"] = float(e["regiments"]) * 1200.0
		var cible := Troupes.moral_cible(e)
		proche(Troupes.moral_du_jour(e["moral"], cible), c["attendu"]["moral"], c["nom"] + " :")

func test_desertion() -> void:
	for c in _cas("desertion"):
		var e: Dictionary = c["entree"]
		var avant: Array = e["regiments"]
		var apres := Troupes.desertion(e["moral"], e["aime"], avant)
		var partis := 0.0
		var gardes := []
		for i in apres.size():
			partis += float(avant[i]) - float(apres[i])
			if Troupes.garde(e["type"], apres[i]):
				gardes.append(apres[i])
		proche(gardes, c["attendu"]["hommes"], c["nom"] + " :")
		egal(gardes.is_empty(), c["attendu"]["dissoute"], c["nom"] + " (dissoute) :")
		# Une armée dissoute est annoncée par TEXTES["dissoute"] ; sinon, message tous les dix jours.
		var message := gardes.is_empty() or Troupes.prevenir_desertion(partis, int(e["jour"]))
		egal(message, c["attendu"]["message"], c["nom"] + " (message) :")

func test_mutinerie() -> void:
	for c in _cas("mutinerie"):
		var e: Dictionary = c["entree"]
		var tirages: Array = e["tirages"].duplicate()
		var a := {"moral": float(e["moral"]), "mutinee": e["mutinee"], "joueur": e["joueur"], "ordinateur": e["ordinateur"], "affamee": e["affamee"],
			"solde_impayee": e["solde_impayee"], "hommes": []}
		for i in int(e["regiments"]):
			a["hommes"].append(1200.0)
		var r := Troupes.mutinerie_du_jour(a, func() -> float: return tirages.pop_front())
		var x: Dictionary = c["attendu"]
		var m: String = c["nom"] + " :"
		proche(r["moral"], x["moral"], m)
		egal(r["mutinee"], x["mutinee"], m + " mutinée")
		egal(r["arretee"], x["arretee"], m + " arrêtée")
		egal(r["pause"], x["pause"], m + " pause")
		proche(r["hommes"], x["hommes"], m)
		egal(tirages.size(), int(x["tirages_restants"]), m + " tirages")

func test_remedes() -> void:
	for c in _cas("remedes"):
		var e: Dictionary = c["entree"]
		var x: Dictionary = c["attendu"]
		var regiments := []
		for h in e["regiments"]:
			regiments.append({"type": "piquiers", "hommes": h})
		if e["remede"] == "donativum":
			var r := Troupes.donativum(regiments.size(), e["or"], e["moral"])
			proche(r["or"], x["or"], c["nom"] + " or :")
			proche(r["moral"], x["moral"], c["nom"] + " :")
			egal(r["mutinee"], x["mutinee"], c["nom"] + " :")
		else:
			var r := Troupes.decimation(e["moral"], regiments)
			proche(r["moral"], x["moral"], c["nom"] + " :")
			proche(_hommes(r["regiments"]), x["hommes"], c["nom"] + " :")
			egal(r["mutinee"], x["mutinee"], c["nom"] + " :")
			egal(e["general_aime"] and not r["perd_aime"], x["general_aime"], c["nom"] + " (aimé) :")

func test_apres_bataille() -> void:
	for c in _cas("apres_bataille"):
		var e: Dictionary = c["entree"]
		var x: Dictionary = c["attendu"]
		proche(Troupes.moral_apres_bataille(e["vainqueur"], "vainqueur"), x["vainqueur"], c["nom"] + " vainqueur :")
		proche(Troupes.moral_apres_bataille(e["vaincu"], "vaincu"), x["vaincu"], c["nom"] + " vaincu :")
		proche(Troupes.moral_apres_bataille(e["autre_armee_du_vainqueur"], "camp_vainqueur"), x["autre_armee_du_vainqueur"], c["nom"] + " :")
		proche(Troupes.moral_apres_bataille(e["autre_armee_du_vaincu"], "camp_vaincu"), x["autre_armee_du_vaincu"], c["nom"] + " :")
		proche(Troupes.moral_apres_bataille(e["armee_d_un_tiers"], ""), x["armee_d_un_tiers"], c["nom"] + " tiers :")

func test_repli() -> void:
	for c in _cas("repli"):
		var e: Dictionary = c["entree"]
		var regiments := []
		for h in e["regiments"]:
			regiments.append({"type": "piquiers", "hommes": h})
		var r := Troupes.repli(e["moral"], regiments, e["prudent"])
		proche(r["moral"], c["attendu"]["moral"], c["nom"] + " :")
		proche(_hommes(r["regiments"]), c["attendu"]["hommes"], c["nom"] + " :")
		egal(r["regiments"].is_empty(), c["attendu"]["dissoute"], c["nom"] + " :")

func test_renfort() -> void:
	for c in _cas("renfort"):
		var e: Dictionary = c["entree"]
		proche(Troupes.moral_apres_renfort(e["moral_armee"], e["hommes_armee"], e["moral_regiment"], e["hommes_regiment"]),
			c["attendu"]["moral"], c["nom"] + " :")

func test_solde_impayee() -> void:
	for c in _cas("solde_impayee"):
		var apres := []
		for m in c["entree"]["moraux"]:
			apres.append(Troupes.moral_solde_impayee(m))
		proche(apres, c["attendu"]["moraux"], c["nom"] + " :")

func test_plafond_ordinateur() -> void:
	for c in _cas("plafond_ordinateur"):
		var p = c["attendu"]["plafond"]
		egal(Troupes.plafond_ordinateur(c["entree"]["puissance"], c["entree"]["en_guerre"]), -1 if p == null else int(p), c["nom"] + " :")

func test_dissolution() -> void:
	for c in _cas("dissolution"):
		egal(Troupes.garde(c["entree"]["type"], c["entree"]["hommes"]), c["attendu"]["garde"], c["nom"] + " :")

func test_composition() -> void:
	for c in _cas("composition"):
		var e: Dictionary = c["entree"]
		var r := Troupes.composition(e["puissance"], int(e["regiments"]))
		var attendu := {}
		for t in c["attendu"]:
			attendu[t] = int(c["attendu"][t])
		egal(r, attendu, c["nom"] + " :")
		egal(r.keys(), attendu.keys(), c["nom"] + " (ordre) :")

func test_conges() -> void:
	for c in _cas("conges"):
		var e: Dictionary = c["entree"]
		var x: Dictionary = c["attendu"]
		var possible := Troupes.conges_possibles(e["fatigue"], e["moral"], e["or"], e["deja_ce_mois"])
		egal(possible, x["accorde"], c["nom"] + " :")
		var r := Troupes.conges(e["fatigue"], e["moral"], e["or"]) if possible else {"fatigue": e["fatigue"], "moral": e["moral"], "or": e["or"]}
		proche(r["fatigue"], x["fatigue"], c["nom"] + " fatigue :")
		proche(r["moral"], x["moral"], c["nom"] + " :")
		proche(r["or"], x["or"], c["nom"] + " or :")

# Les effectifs du JSON des données et ceux de l'ancien jeu doivent rester d'accord.
func test_toutes_les_unites_ont_un_delai() -> void:
	for t in Troupes.effectifs()["unites"]:
		verifier(not Troupes.type_de(t).is_empty(), "Type sans délai de levée : " + t)
