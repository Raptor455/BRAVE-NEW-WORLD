extends "res://tests/cas.gd"

# Commerce (temps 1, règles pures) contre les cas de référence de l'ancien jeu :
# jeu/tests/references/commerce.json (node outils/regles/commerce.cjs).
# Les zones et routes commerciales sont un modèle nouveau : cas écrits à la main.

const Commerce = preload("res://simulation/commerce.gd")
const ECART := 1e-6

var _ref: Dictionary = {}
var _m: Dictionary = {}

func _init() -> void:
	_ref = _json("res://tests/references/commerce.json").get("regles", {})
	_m = _json("res://donnees/1607/marchandises.json")

func _json(chemin: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	verifier(d is Dictionary, "Lecture impossible : " + chemin)
	return d if d is Dictionary else {}

func _cas(regle: String) -> Array:
	var c: Array = _ref.get(regle, {}).get("cas", [])
	verifier(not c.is_empty(), "Aucun cas pour " + regle)
	return c

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART, "%s attendu %s, obtenu %s" % [message, attendu, obtenu])

# Deux dictionnaires de quantités : mêmes clés, mêmes valeurs à 1e-6 près.
func _memes(obtenu: Dictionary, attendu: Dictionary, message: String) -> void:
	var a := obtenu.keys()
	var b := attendu.keys()
	a.sort()
	b.sort()
	if a != b:
		verifier(false, "%s clés attendues %s, obtenues %s" % [message, b, a])
		return
	for k in attendu:
		_proche(float(obtenu[k]), float(attendu[k]), "%s [%s]" % [message, k])

func _marche(inonde := {}, humeur := {}) -> Dictionary:
	var m := {"inonde": {}, "humeur": {}}
	for g in Commerce.VENDUES:
		m["inonde"][g] = float(inonde.get(g, 0.0))
		m["humeur"][g] = float(humeur.get(g, 1.0))
	return m

func _km_mine(e: Dictionary) -> float:
	var k := float(e.get("km_mine", 999))
	return INF if k >= 999 else k

func test_aptitude() -> void:
	for c in _cas("aptitude"):
		var e: Dictionary = c["entree"]
		_proche(Commerce.aptitude(e["g"], int(e["kg"]), int(e["bi"]), e["lat"], e["port"], _km_mine(e)), c["attendu"], c["nom"])

func test_production() -> void:
	for c in _cas("production"):
		var e: Dictionary = c["entree"]
		_memes(Commerce.production(_m, int(e["taille"]), int(e["kg"]), int(e["bi"]), e["lat"], e["port"], _km_mine(e)), c["attendu"], c["nom"])

func test_climat_par_latitude() -> void:
	for c in _cas("climat_par_latitude"):
		var o := Commerce.climat_par_latitude(c["entree"]["lat"])
		egal(o["kg"], int(c["attendu"]["kg"]), c["nom"] + " kg")
		egal(o["bi"], int(c["attendu"]["bi"]), c["nom"] + " biome")

func test_prix() -> void:
	for c in _cas("prix"):
		var e: Dictionary = c["entree"]
		var m := _marche({e["g"]: e["inonde"]}, {e["g"]: e["humeur"]})
		_proche(Commerce.prix(_m, m, e["g"], e["lot"]), c["attendu"], c["nom"])

func test_vente() -> void:
	for c in _cas("vente"):
		var e: Dictionary = c["entree"]
		var m := _marche({e["g"]: e["inonde"]}, {e["g"]: e["humeur"]})
		var recu := Commerce.vendre(_m, m, e["g"], e["q"])
		_proche(recu, c["attendu"]["recu"], c["nom"] + " reçu")
		_proche(10.0 + recu, c["attendu"]["tresor"], c["nom"] + " trésor")
		_proche(m["inonde"][e["g"]], c["attendu"]["inonde"], c["nom"] + " marché")

func test_marche_mensuel() -> void:
	for c in _cas("marche_mensuel"):
		var e: Dictionary = c["entree"]
		var m := _marche()
		for g in Commerce.VENDUES:
			m["inonde"][g] = float(e["inonde"])
			m["humeur"][g] = float(e["humeur"])
		Commerce.marche_mensuel(m, e["tirages"])
		_memes(m["inonde"], c["attendu"]["inonde"], c["nom"] + " inondé")
		_memes(m["humeur"], c["attendu"]["humeur"], c["nom"] + " humeur")

func test_ateliers_d_europe() -> void:
	for c in _cas("ateliers_d_europe"):
		var e: Dictionary = c["entree"]
		_proche(Commerce.ateliers(e["stock"], e["tailles"].map(func(t): return int(t)), e["ateliers"]), c["attendu"], c["nom"])

func test_besoin_des_colonies() -> void:
	for c in _cas("besoin_des_colonies"):
		var st := {"manuf": float(c["entree"]["stock"])}
		egal(Commerce.besoin(int(c["entree"]["taille"]), st), c["attendu"]["fournie"], c["nom"] + " fournie")
		_proche(st["manuf"], c["attendu"]["stock"], c["nom"] + " stock")

# Comptoirs à x = 0 (et 200, ou [x, puissance]) km, villages sur l'axe x, comme dans
# outils/regles/commerce.cjs. Les Anglais partent d'une relation 0 avec chaque nation.
func test_traite() -> void:
	for c in _cas("traite"):
		var e: Dictionary = c["entree"]
		var comptoirs := []
		for k in e.get("comptoirs", [0]):
			var x = k[0] if k is Array else k
			var voisins := []
			for i in e["villages"].size():
				var v: Dictionary = e["villages"][i]
				var km := absf(float(v["km"]) - float(x))
				if km >= Commerce.RAYON_TRAITE:
					continue
				var kg := int(v.get("kg", 26))
				var lat := float(v.get("lat", 46))
				voisins.append({"village": "v%d" % i, "nation": v.get("f", "hur"), "taille": v["taille"], "km": km,
					"bon": e.get("bon", 1), "aptitudes": {"four": Commerce.aptitude("four", kg, 5, lat, false),
					"tabac": Commerce.aptitude("tabac", kg, 5, lat, false)}})
			comptoirs.append({"puissance": k[1] if k is Array else "fra", "stock": {"manuf": float(e["manuf"])}, "voisins": voisins})
		var relations := {"hur": {"fra": 0.0, "ang": 0.0}, "mic": {"fra": 0.0, "ang": 0.0}}
		var guerres := {"fra": []}
		for v in e["villages"]:
			relations[v.get("f", "hur")]["fra"] = float(v["relation"])
			if v.get("guerre", false):
				guerres["fra"].append(v.get("f", "hur"))
		var tresors := {"fra": float(e["tresor"]), "ang": 500.0}
		var achats := Commerce.traite(_m, comptoirs, relations, guerres, tresors)
		var a: Dictionary = c["attendu"]
		for i in comptoirs.size():
			_memes(comptoirs[i]["stock"], a["stocks"][i], "%s comptoir %d" % [c["nom"], i])
		_proche(tresors["fra"], a["tresor"], c["nom"] + " trésor")
		_proche(tresors["ang"], a["tresor_ang"], c["nom"] + " trésor anglais")
		_proche(achats.get("fra", 0.0), a["achats"], c["nom"] + " achats")
		_memes({"hur": relations["hur"]["fra"], "mic": relations["mic"]["fra"]}, a["relations"], c["nom"] + " relations")
		_memes({"hur": relations["hur"]["ang"], "mic": relations["mic"]["ang"]}, a["relations_ang"], c["nom"] + " relations anglaises")

func test_relation_nation() -> void:
	for c in _cas("relation_nation"):
		_proche(Commerce.relation_nation(c["entree"]["relation"], c["entree"]["guerre"]), c["attendu"], c["nom"])

func test_vitesse_convoi() -> void:
	for c in _cas("vitesse_convoi"):
		var e: Dictionary = c["entree"]
		_proche(Commerce.vitesse(e["genre"], e["saison"] == "Hiver", e["lat"]), c["attendu"], c["nom"])

func test_duree_voyage() -> void:
	egal(Commerce.duree(6000.0, "mer", false, 45.0), 71, "Atlantique en été")
	egal(Commerce.duree(85.0, "mer", false, 45.0), 1, "un jour juste")
	egal(Commerce.duree(0.0, "canot", true, 47.0), 1, "au moins un jour")
	egal(Commerce.duree(105.0, "canot", true, 47.0), 10, "canots en hiver au nord")

func test_prise_flotte_argent() -> void:
	for c in _cas("prise_flotte_argent"):
		_proche(Commerce.prise_flotte(c["entree"]["vaisseaux"], c["entree"]["escorte"]), c["attendu"], c["nom"])

func test_arrivee_europe() -> void:
	for c in _cas("arrivee_europe"):
		var e: Dictionary = c["entree"]
		var m := _marche()
		var entrepot := {"manuf": float(e["entrepot"])}
		var r := Commerce.arrivee_europe(_m, m, e["cargaison"], int(e["taille"]), entrepot)
		_proche(r["or"], c["attendu"]["tresor"], c["nom"] + " or")
		_proche(r["retour"], c["attendu"]["retour"], c["nom"] + " retour")
		_proche(entrepot["manuf"], c["attendu"]["entrepot"], c["nom"] + " entrepôt")
		_memes(m["inonde"], c["attendu"]["inonde"], c["nom"] + " marché")

func test_arrivee_colonie() -> void:
	for c in _cas("arrivee_colonie"):
		var st := {}
		_proche(Commerce.arrivee_colonie(_m, st, c["entree"]["balles"]), c["attendu"]["tresor"], c["nom"] + " marge")
		_proche(st["manuf"], c["attendu"]["stock"], c["nom"] + " stock")

func test_peage_fort() -> void:
	for c in _cas("peage_fort"):
		var convoi := {"cargaison": c["entree"]["cargaison"].duplicate()}
		_proche(Commerce.passer_fort(_m, _marche(), convoi, "f1"), c["attendu"]["prises"], c["nom"] + " prises")
		_memes(convoi["cargaison"], c["attendu"]["cargaison"], c["nom"])
		_proche(Commerce.passer_fort(_m, _marche(), convoi, "f1"), 0.0, c["nom"] + " second passage")
		_memes(convoi["cargaison"], c["attendu"]["deuxieme_passage"], c["nom"] + " second passage")

func test_tempete() -> void:
	for c in _cas("tempete"):
		var convoi := {"genre": c["entree"]["genre"], "cargaison": c["entree"]["cargaison"].duplicate()}
		Commerce.tempete(convoi)
		_memes(convoi["cargaison"], c["attendu"]["cargaison"], c["nom"])
		Commerce.tempete(convoi)
		_memes(convoi["cargaison"], c["attendu"]["deuxieme_tempete"], c["nom"] + " seconde tempête")

# Les colonies du cas sont près de La Havane ; « passee » : une flotte est déjà partie.
func test_flotte_argent() -> void:
	for c in _cas("flotte_argent"):
		var e: Dictionary = c["entree"]
		var colonies := []
		for col in e.get("colonies", []):
			colonies.append({"id": col["id"], "lat": col["lat"], "stock": col["stock"].duplicate()})
		var premiere: bool = not e.get("passee", false) and not e.has("retenue") and float(e["jour"]) < 45
		var r := Commerce.flotte_argent(int(e["mois"]), premiere, colonies, e.get("mine", false),
			e["tirage"], e.get("retenue", {}), e.get("blocus", false))
		var a: Dictionary = c["attendu"]
		egal(r["part"], a["part"], c["nom"] + " départ")
		if a["part"]:
			_memes(r["cargaison"], a["cargaison"], c["nom"] + " cargaison")
		verifier(absf(r["avance"] - float(a["avance"])) < 0.001, c["nom"] + " avance")
		_memes(r["retenue"], a["retenue"] if a["retenue"] != null else {}, c["nom"] + " retenue")
		for col in colonies:
			_memes(col["stock"], a["stocks"][col["id"]], c["nom"] + " stock " + col["id"])

# ---- Zones et routes (modèle nouveau) ----

func _zones() -> Dictionary:
	return {
		"saint_laurent": {"valeur": 100.0, "aval": ["terre_neuve"]},
		"terre_neuve": {"valeur": 20.0, "aval": ["manche", "biscaye"]},
		"caraibes": {"valeur": 200.0, "aval": ["seville"]},
		"manche": {"valeur": 0.0, "europe": true},
		"biscaye": {"valeur": 0.0, "europe": true},
		"seville": {"valeur": 0.0, "europe": true},
	}

func test_zone_de() -> void:
	var z := {"a": {"centre": [0.0, 0.0], "rayon": 500.0}, "b": {"centre": [800.0, 0.0], "rayon": 500.0}}
	egal(Commerce.zone_de(100.0, 0.0, z), "a", "plus proche")
	egal(Commerce.zone_de(500.0, 0.0, z), "b", "chevauchement : la plus proche")
	egal(Commerce.zone_de(400.0, 0.0, z), "a", "égalité de distance : ordre des noms")
	egal(Commerce.zone_de(0.0, 900.0, z), "", "hors de toute zone")

func test_ordre_et_routes() -> void:
	var z := _zones()
	var o := Commerce.ordre_zones(z)
	egal(o.size(), 6, "toutes les zones")
	verifier(o.find("saint_laurent") < o.find("terre_neuve") and o.find("terre_neuve") < o.find("manche"), "amont avant aval")
	verifier(Commerce.route_possible(z, "caraibes", "biscaye"), "nouvelle route")
	verifier(not Commerce.route_possible(z, "manche", "saint_laurent"), "boucle refusée")
	verifier(not Commerce.route_possible(z, "caraibes", "seville"), "route déjà ouverte")
	var inconnue := _zones()
	inconnue["caraibes"]["aval"] = ["nulle_part"]
	egal(Commerce.ordre_zones(inconnue), [], "aval inconnu")
	z["manche"]["aval"] = ["saint_laurent"]
	egal(Commerce.ordre_zones(z), [], "boucle détectée")

func test_flux() -> void:
	var p := {
		"saint_laurent": {"fra": {"pouvoir": 3.0, "choix": "terre_neuve"}, "ang": {"pouvoir": 1.0, "choix": "collecte"}},
		"terre_neuve": {"fra": {"pouvoir": 1.0, "choix": "biscaye"}, "ang": {"pouvoir": 1.0, "choix": "manche"}},
		"biscaye": {"fra": {"pouvoir": 1.0}},
		"manche": {"ang": {"pouvoir": 1.0}, "fra": {"pouvoir": 1.0}},
		"seville": {"esp": {"pouvoir": 1.0}},
	}
	var r := Commerce.flux(_zones(), p)
	# Saint-Laurent : 75 dirigés (+5 % = 78,75), 25 collectés à moitié par l'Angleterre.
	_proche(r["total"]["terre_neuve"], 98.75, "Terre-Neuve reçoit")
	# Terre-Neuve : 98,75 / 2 vers chaque côté, +5 %.
	_proche(r["total"]["biscaye"], 51.84375, "Biscaye")
	_proche(r["revenus"]["fra"], 51.84375 + 25.921875, "France")
	_proche(r["revenus"]["ang"], 12.5 + 25.921875, "Angleterre")
	# Caraïbes sans personne : tout descend, sans bonus.
	_proche(r["revenus"]["esp"], 200.0, "Espagne à Séville")
