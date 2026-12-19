extends "res://tests/cas.gd"

# Marche : la règle portée contre les références de l'ancien jeu
# (tests/references/marche.json, produites par outils/regles/marche.cjs).
# Écart absolu toléré : 1e-6.

const Marche = preload("res://simulation/marche.gd")
const REFERENCES := "res://tests/references/marche.json"
const EFFECTIFS := "res://donnees/1607/effectifs.json"
const ECART := 1e-6

# Couches écartées par le cahier (docs/regles/marche.md, « Écarté ») :
# leurs cas de référence ne sont pas rejoués.
# Les ordres avant-garde et nuit sont rejoués depuis le rétablissement du camp
# et des ordres de marche (marche_ordres.gd).
const ECARTES := []

# Défaut de l'ancien jeu corrigé (cahier, partie 4) : au sud, le plafond hors
# route prend la saison locale. Valeurs attendues après correction, à -33°.
const PLAFOND_SUD_CORRIGE := {
	"Printemps à -33°": 3309.0, "Été à -33°": 2879.0,
	"Automne à -33°": 3329.0, "Hiver à -33°": 3529.0,
}

# Noms des haltes dans les références → clés de Marche.REPOS.
const HALTES := {
	"rase campagne": "campagne", "camp en travaux": "camp_travaux",
	"camp": "camp", "ville amie": "ville_amie", "garnison": "garnison",
}

var _ref := {}
var _genres := {}

func _init() -> void:
	_ref = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	var eff = JSON.parse_string(FileAccess.get_file_as_string(EFFECTIFS))
	for id in eff.unites:
		_genres[id] = eff.unites[id].genre

func _cas(regle: String) -> Array:
	return _ref.regles[regle].cas

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART,
		"%s : attendu %.9f, obtenu %.9f" % [message, attendu, obtenu])

func _colonne(e: Dictionary) -> Dictionary:
	var genres := []
	for u in e.unites:
		genres.append(_genres[u])
	return {
		"genres": genres,
		"bagages": e.get("bagages", false),
		"allure": "forcee" if e.get("allure", "") == "force" else "",
		"fatigue": float(e.get("fatigue", 0.0)),
		"repit": e.get("apres_bataille", false),
		"traits": e.get("traits", []),
		"zone_fort_ennemi": e.get("zone_de_fort_ennemi", false),
		"ordre": e.get("ordre", ""),
	}

func test_references_chargees() -> void:
	verifier(_ref.has("regles"), "marche.json illisible")
	var total := 0
	for r in _ref.regles.values():
		total += r.cas.size()
	egal(total, 119, "Nombre de cas de référence :")

func test_vitesse_troncon() -> void:
	var joues := 0
	for c in _cas("vitesse_troncon"):
		if c.nom in ECARTES:
			continue
		var e: Dictionary = c.entree
		_proche(Marche.vitesse_troncon(_colonne(e), e.type, e.tf, e.terrain, e.saison),
			c.attendu, c.nom)
		joues += 1
	egal(joues, 44, "Cas de vitesse joués :")

func test_fatigue_quotidienne() -> void:
	for c in _cas("fatigue_quotidienne"):
		var e: Dictionary = c.entree
		var obtenu := Marche.fatigue_jour(e.fatigue, e.en_marche, e.type,
			e.allure == "force", e.saison, e.sol_ami, HALTES.get(e.get("halte", ""), "campagne"))
		_proche(obtenu, c.attendu, c.nom)

func test_trajet_a_64_pas_par_jour() -> void:
	for c in _cas("trajet"):
		var e: Dictionary = c.entree
		var col := _colonne(e)
		var r := Marche.trajet(col, e.troncons, e.depart, e.sol_ami, 64)
		_proche(r.jours, c.attendu.jours, c.nom + " (jours)")
		_proche(r.km, c.attendu.km, c.nom + " (km)")
		verifier(r.arrivee, c.nom + " : pas arrivée")
		_proche(r.fatigue_a_l_arrivee, c.attendu.fatigue_a_l_arrivee, c.nom + " (fatigue)")
		var attendus: Array = c.attendu.position_et_fatigue_chaque_jour
		egal(r.releves.size(), attendus.size(), c.nom + " (jours relevés)")
		for i in mini(r.releves.size(), attendus.size()):
			_proche(r.releves[i][0], attendus[i][0], "%s (position, jour %d)" % [c.nom, i + 1])
			_proche(r.releves[i][1], attendus[i][1], "%s (fatigue, jour %d)" % [c.nom, i + 1])

func test_trajet_sans_modifier_la_colonne() -> void:
	var col := {"genres": ["infanterie"], "fatigue": 10.0}
	Marche.trajet(col, [[50.0, "piste"]], 0.0, true, 24)
	egal(col, {"genres": ["infanterie"], "fatigue": 10.0}, "Colonne d'entrée :")

func test_limite_des_neiges() -> void:
	for c in _cas("limite_des_neiges"):
		var e: Dictionary = c.entree
		_proche(Marche.limite_des_neiges(e.latitude, e.saison), c.attendu.limite_des_neiges_m, c.nom)
		var plafond: float = PLAFOND_SUD_CORRIGE.get(c.nom, c.attendu.plafond_hors_route_m)
		_proche(Marche.plafond_hors_route(e.latitude, e.saison), plafond, c.nom + " (plafond)")

func test_route_fermee_par_la_neige() -> void:
	for c in _cas("route_fermee_par_la_neige"):
		var e: Dictionary = c.entree
		var limite := Marche.limite_des_neiges(e.latitude, e.saison)
		egal(Marche.troncon_ferme(e.type, e.sommet_m, limite), c.attendu, c.nom)

func test_mer_et_detroit_jamais_fermes() -> void:
	egal(Marche.troncon_ferme("mer", 9000.0, 0.0), false, "Mer :")
	egal(Marche.troncon_ferme("detroit", 9000.0, 0.0), false, "Détroit :")

func test_saison_du_jour() -> void:
	egal(Marche.saison_du_jour(0), "Printemps", "1er mars :")
	egal(Marche.saison_du_jour(90), "Été", "1er juin :")
	egal(Marche.saison_du_jour(180), "Automne", "1er septembre :")
	egal(Marche.saison_du_jour(270), "Hiver", "1er décembre :")
	egal(Marche.saison_du_jour(359), "Hiver", "28 février :")
	egal(Marche.saison_du_jour(360), "Printemps", "1er mars 1608 :")

# Choix du cahier : un détroit n'a pas de boue (l'ancien jeu prenait celle de la piste).
func test_detroit_sans_boue() -> void:
	var col := {"genres": ["infanterie"]}
	for saison in ["Printemps", "Automne", "Hiver"]:
		_proche(Marche.vitesse_troncon(col, "detroit", 1.0, "plaine", saison), 20.0, "Détroit, " + saison)

func test_renfort_plus_rapide() -> void:
	_proche(Marche.vitesse_troncon({"genres": ["infanterie"], "renfort": true}, "piste", 1.0, "plaine", "Printemps"),
		22.0, "Renfort sur piste")

func test_type_inconnu_compte_comme_piste() -> void:
	_proche(Marche.vitesse_troncon({"genres": ["infanterie"]}, "sentier", 1.0, "plaine", "Hiver"),
		13.0, "Type inconnu en hiver")

func test_col_ferme_arrete_la_colonne() -> void:
	var col := {"genres": ["infanterie"], "x": 0.0, "y": 0.0, "etapes": [
		{"x": 10.0, "y": 0.0, "type": "piste"},
		{"x": 20.0, "y": 0.0, "type": "col", "sommet": 2083.0, "latitude": 45.0}]}
	egal(Marche.avancer(col, 2.0, "Hiver"), "bloquee", "Mont-Cenis en hiver :")
	_proche(col.x, 10.0, "Arrêt au pied du col")
	egal(col.etapes.size(), 0, "Étapes restantes :")
	col.etapes = [{"x": 20.0, "y": 0.0, "type": "col", "sommet": 2083.0, "latitude": 45.0}]
	col.etape_entamee = false
	egal(Marche.avancer(col, 5.0, "Été"), "arrivee", "Mont-Cenis en été :")

func test_terrain_lu_sous_la_colonne() -> void:
	# Hors route : forêt sur les 7 premiers km, plaine ensuite.
	var sonde := func(x: float, _y: float) -> Dictionary:
		return {"terrain": "foret" if x < 7.0 else "plaine"}
	var col := {"genres": ["infanterie"], "x": 0.0, "y": 0.0,
		"etapes": [{"x": 7.0, "y": 0.0, "type": "hors"}, {"x": 17.0, "y": 0.0, "type": "hors"}]}
	egal(Marche.avancer(col, 2.0, "Printemps", sonde), "arrivee", "Forêt puis plaine :")
	var col2 := {"genres": ["infanterie"], "x": 0.0, "y": 0.0,
		"etapes": [{"x": 7.0, "y": 0.0, "type": "hors"}]}
	Marche.avancer(col2, 0.5, "Printemps", sonde)
	_proche(col2.x, 3.5, "Demi-journée en forêt (7 km/j)")
