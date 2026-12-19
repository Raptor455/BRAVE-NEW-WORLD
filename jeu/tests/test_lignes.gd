extends "res://tests/cas.gd"

# Lignes d'approvisionnement, convois et relais comparés à l'ancien jeu
# (tests/references/lignes.json, produit par outils/regles/lignes.cjs).

const Lignes := preload("res://simulation/lignes.gd")
const PRECISION := 1e-6

var _refs := {}

func _regle(nom: String) -> Array:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/lignes.json"))
	return _refs["regles"][nom]["cas"]

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= PRECISION, "%s : attendu %s, obtenu %s" % [message, attendu, obtenu])

static func _ensemble(ids: Array) -> Dictionary:
	var e := {}
	for id in ids:
		e[id] = true
	return e

func test_ligne_de_ravitaillement() -> void:
	var cas := _regle("ligne_de_ravitaillement")
	var g: Dictionary = cas[0]["graphe"]
	var graphe := {"lieux": g["lieux"], "voisins": Lignes.voisins_depuis_troncons(g["troncons"])}
	for c in cas:
		var e: Dictionary = c["entree"]
		var situation := "chez_soi" if e["chez_soi"] else ("par_mer" if e["par_mer"] else "")
		var sources := {}
		for id in e["amies"]:
			if not id in e["colonies"] and not id in e["assiegees"]:
				sources[id] = true
		var r := Lignes.chercher_ligne(situation, graphe, e["position"], e["departs"], sources,
			_ensemble(e["hostiles"]), Lignes.lieux_menaces(g["lieux"], e["ennemis"]))
		var a: Dictionary = c["attendu"]
		egal(r["etat"], a["etat"], c["nom"])
		if a["etat"] == "ouverte":
			egal(r["depuis"], a["depuis"], c["nom"] + " (source)")
			egal(r["km"], int(a["km"]), c["nom"] + " (km)")
			egal(r["chemin"], a["chemin"], c["nom"] + " (chemin)")

func test_apport_de_la_ligne() -> void:
	for c in _regle("apport_de_la_ligne"):
		var e: Dictionary = c["entree"]
		var r := Lignes.apport_de_la_ligne(int(e["regiments"]), e["vivres"], e["capacite"], e["stock"])
		_proche(r["vivres"], c["attendu"]["vivres"], c["nom"] + " (vivres)")
		if e["stock"] == null:
			verifier(r["stock"] == null, c["nom"] + " : pas de dépôt")
		else:
			_proche(r["stock"], c["attendu"]["stock"], c["nom"] + " (stock)")
		_proche(Lignes.pertes_rendues(e["hommes_avant"], e["hommes_apres"]), c["attendu"]["hommes"], c["nom"] + " (hommes)")

func test_depart_de_convoi() -> void:
	for c in _regle("depart_de_convoi"):
		var e: Dictionary = c["entree"]
		var charge := Lignes.charge_de_convoi(e["stock"], e["demande"], e["route"])
		_proche(charge, c["attendu"]["charge"], c["nom"] + " (charge)")
		_proche(e["stock"] - charge, c["attendu"]["stock"], c["nom"] + " (stock)")

func test_envoi_automatique() -> void:
	for c in _regle("envoi_automatique"):
		var e: Dictionary = c["entree"]
		_proche(Lignes.envoi_automatique(e["capacite"], e["vivres"], e["stock_apres_production"], e["distance"], e["en_route"]),
			c["attendu"]["charge"], c["nom"])

func test_duree_de_convoi() -> void:
	for c in _regle("duree_de_convoi"):
		var troncons := []
		for t in c["entree"]["troncons"]:
			troncons.append([t[1], t[3]])
		_proche(Lignes.duree_de_convoi(troncons), c["attendu"]["jours"], c["nom"])

func test_livraison() -> void:
	for c in _regle("livraison"):
		var e: Dictionary = c["entree"]
		var r := Lignes.livraison(e["charge"], e["vivres"], e["capacite"], e["stock"], e["capacite_depot"])
		_proche(r["vivres"], c["attendu"]["vivres"], c["nom"] + " (vivres)")
		_proche(r["stock"], c["attendu"]["stock"], c["nom"] + " (stock)")
		verifier(c["attendu"]["convoi_fini"], c["nom"] + " : le convoi finit à l'arrivée")

func test_constantes() -> void:
	var a: Dictionary = _regle("constantes")[0]["attendu"]
	_proche(Lignes.CONVOI_KM_JOUR, a["convoi_km_jour"], "vitesse des convois")
	_proche(Lignes.CONVOI_CHARGE, a["convoi_charge"], "charge d'un convoi")
	_proche(Lignes.LIGNE_KM, a["ligne_km"], "portée d'une ligne")

# Seule l'arrivée compte (décision du 12 décembre) : règle nouvelle, sans référence.
func test_sort_a_l_arrivee() -> void:
	egal(Lignes.sort_a_l_arrivee({"etat": "ouverte", "depuis": "amiens"}), Lignes.LIVRE, "ligne ouverte")
	egal(Lignes.sort_a_l_arrivee({"etat": "coupee"}), Lignes.PERDU, "ligne coupée à l'arrivée")
	egal(Lignes.sort_a_l_arrivee({"etat": "chez_soi"}), Lignes.LIVRE, "armée chez elle")
	egal(Lignes.sort_a_l_arrivee({"etat": "aucune"}), Lignes.ATTEND, "armée embarquée")
	egal(Lignes.sort_a_l_arrivee(null), Lignes.RENDU, "armée disparue")
	_proche(Lignes.envoi_automatique(350, 0, 500, 30, false, false), 0.0, "pas d'envoi d'office sans route")

# Égalité de coût : la ville la plus haut placée dans la liste des lieux l'emporte, comme en JS.
func test_egalite_de_cout() -> void:
	var lieux := {}
	var troncons := []
	for i in 40:
		var id := "v%02d" % (39 - i)
		lieux[id] = [float(i), 0.0]
		troncons.append(["x", id, 10.0, 0.5])
	lieux["x"] = [0.0, 1.0]
	var graphe := {"lieux": lieux, "voisins": Lignes.voisins_depuis_troncons(troncons)}
	var sources := lieux.duplicate()
	sources.erase("x")
	var r := Lignes.chercher_ligne("", graphe, [0.0, 1.0], [["x", 0.0]], sources, {}, {})
	egal(r["depuis"], "v39", "première ville de la liste")

# Une armée posée sur un lieu inconnu de la carte (« arras » au lieu de « arras240 ») : pas de plantage, la ligne est coupée.
func test_depart_hors_du_reseau() -> void:
	var lieux := {"a": [0.0, 0.0], "b": [10.0, 0.0]}
	var graphe := {"lieux": lieux, "voisins": Lignes.voisins_depuis_troncons([["a", "b", 10.0, 0.5]])}
	var r := Lignes.chercher_ligne("", graphe, [5.0, 3.0], [["arras", 0.0]], {"a": true}, {}, {})
	egal(r["etat"], "coupee", "Départ inconnu du réseau :")
	r = Lignes.chercher_ligne("", graphe, [5.0, 3.0], [["arras", 0.0], ["b", 0.2]], {"a": true}, {}, {})
	egal(r["etat"], "ouverte", "Un autre départ connu suffit :")

func test_relais() -> void:
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/lignes-reseau.json"))
	var ordre := []
	var chefs := {}
	var forts := {}
	var voisins := {}
	for s in net["sites"]:
		ordre.append(s[0])
		voisins[s[0]] = []
		if s[1] == "chef":
			chefs[s[0]] = true
		elif s[1] == "fort":
			forts[s[0]] = true
	for chaine in net["chaines"]:
		for i in range(1, chaine.size()):
			for sens in [[chaine[i - 1], chaine[i]], [chaine[i], chaine[i - 1]]]:
				if not sens[1] in voisins[sens[0]]:
					voisins[sens[0]].append(sens[1])
	for c in _regle("relais"):
		var fermes := _ensemble(c["entree"]["fermes"])
		var sources := ordre.filter(func(id): return chefs.has(id) and not fermes.has(id))
		var r := Lignes.reseau(voisins, ordre, sources, fermes, chefs, forts)
		var a: Dictionary = c["attendu"]
		var relies := 0
		var isoles := []
		var front := []
		var champs := {"impact": {}, "priorite": {}, "rempart": {}}
		for id in ordre:
			var i: Dictionary = r[id]
			if i["relie"]:
				relies += 1
			elif not fermes.has(id):
				isoles.append(id)
			if i["front"]:
				front.append(id)
			for cle in champs:
				if (i[cle] is Array and not i[cle].is_empty()) or (not i[cle] is Array and i[cle] > 0):
					champs[cle][id] = i[cle]
		egal(relies, int(a["relies"]), c["nom"] + " (reliés)")
		egal(isoles, a["isoles"], c["nom"] + " (isolés)")
		egal(front, a["front"], c["nom"] + " (front)")
		egal(champs["rempart"], a["rempart"], c["nom"] + " (remparts)")
		for cle in ["impact", "priorite"]:
			var attendu := {}
			for id in a[cle]:
				attendu[id] = int(a[cle][id])
			egal(champs[cle], attendu, c["nom"] + " (" + cle + ")")
		for id in a["lignes"]:
			egal(r[id]["ligne"], a["lignes"][id], c["nom"] + " (ligne de " + id + ")")
