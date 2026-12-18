extends "res://tests/cas.gd"

# Économie simple (temps 1, règles pures) contre les 123 cas de référence de
# l'ancien jeu : jeu/tests/references/economie.json (node outils/regles/economie.cjs).
# Les cas posent un monde à une ligne : la ville i est au km 500 × i, une armée au
# km 500 × pres_de + km. Le joueur est la France ; son ennemi, l'Espagne. Comme dans
# l'ancien jeu, l'impôt et l'ordre public ne touchent que les villes du joueur.

const Economie = preload("res://simulation/economie.gd")
const ECART := 1e-6
const JOUEUR := "fra"

var _ref: Dictionary = {}
var _unites: Dictionary = {}
var _navires: Dictionary = {}
var _puissances: Dictionary = {}

func _init() -> void:
	_ref = _json("res://tests/references/economie.json")["regles"]
	_unites = _json("res://donnees/1607/effectifs.json")["unites"]
	_navires = _json("res://donnees/1607/navires.json")["navires"]
	_puissances = _json("res://donnees/1607/puissances.json")["puissances"]

func _json(chemin: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	verifier(d is Dictionary, "Lecture impossible : " + chemin)
	return d if d is Dictionary else {}

func _cas(regle: String) -> Array:
	return _ref.get(regle, {}).get("cas", [])

func _proche(obtenu: float, attendu: float, message: String) -> void:
	verifier(absf(obtenu - attendu) <= ECART, "%s attendu %s, obtenu %s" % [message, attendu, obtenu])

# ---- Traduction d'un cas en entrées de la règle ----

func _ennemis(camp: String) -> Array:
	return ["esp"] if camp == JOUEUR else [JOUEUR]

# Une armée à moins de km de la ville i : à soi (ami) ou ennemie hors garnison.
func _armee_pres(e: Dictionary, i: int, camp: String, ami: bool, km: float) -> bool:
	for a in e.get("armees", []):
		var cote: String = a.get("a", JOUEUR)
		var x: float = 500.0 * a.get("pres_de", 0) + a.get("km", 0)
		if absf(x - 500.0 * i) >= km:
			continue
		if ami and cote == camp:
			return true
		if not ami and cote in _ennemis(camp) and not a.get("garnison", false):
			return true
	return false

func _ville(e: Dictionary, v: Dictionary, i: int) -> Dictionary:
	var camp: String = v.get("a", JOUEUR)
	var bat: Dictionary = v.get("batiments", {})
	var d := {
		"base": Economie.revenu_de_base(int(v.get("taille", 2)), v.get("port", false)),
		"bloquee": v.get("bloquee", false), "razziee": v.get("razziee", false),
		"marche": int(bat.get("mar", 0)), "port_amenage": int(bat.get("port", 0)),
	}
	if camp == JOUEUR:
		d["impot"] = e.get("impot", "norm")
		d["ennemi_proche"] = _armee_pres(e, i, camp, false, Economie.KM_ENNEMI_REVENU)
		if v.get("ordre") != null:
			d["ordre"] = v["ordre"]
	return d

func _prix(types: Array) -> Array:
	var p := []
	for t in types:
		p.append(float(_unites[t]["cout"]))
	return p

func _gages(a: Dictionary) -> int:
	return Economie.gages_du_general(int(a["general"]), a.get("avide", false)) if a.get("general") != null else 0

# ---- Les tests ----

func test_references_completes() -> void:
	var n := 0
	for r in _ref:
		n += _cas(r).size()
	egal(n, 123, "Nombre de cas de référence :")

func test_revenu_de_base() -> void:
	for c in _cas("revenu_de_base"):
		var e: Dictionary = c["entree"]
		egal(Economie.revenu_de_base(int(e.get("taille", 0)), e.get("port", false), e.get("col", false)), int(c["attendu"]), c["nom"] + " :")

func test_revenu_de_ville() -> void:
	for c in _cas("revenu_de_ville"):
		var e: Dictionary = c["entree"]
		egal(Economie.revenu_de_ville(_ville(e, e, 0)), int(c["attendu"]), c["nom"] + " :")

func test_ordre_cible() -> void:
	for c in _cas("ordre_cible"):
		var e: Dictionary = c["entree"]
		var bat: Dictionary = e.get("batiments", {})
		var o := {
			"eglise": int(bat.get("tem", 0)), "greniers": bat.get("gre", 0) > 0, "impot": e.get("impot", "norm"),
			"troupes_proches": _armee_pres(e, 0, JOUEUR, true, Economie.KM_TROUPES_EN_VILLE),
			"tresor_vide": e.get("tresor", 100) <= 0,
			"ennemi_proche": _armee_pres(e, 0, JOUEUR, false, Economie.KM_ENNEMI_ORDRE),
		}
		if e.get("conquise_depuis") != null:
			o["jours_depuis_conquete"] = int(e["conquise_depuis"])
		egal(Economie.ordre_cible(o), int(c["attendu"]), c["nom"] + " :")

func test_ordre_mensuel_et_revolte() -> void:
	for c in _cas("ordre_mensuel"):
		var e: Dictionary = c["entree"]
		var ordre = e["ordre"]
		var apres := Economie.ordre_du_mois(int(ordre) if ordre != null else null, int(e["cible"]))
		egal(apres, int(c["attendu"]["ordre"]), c["nom"] + ", ordre :")
		egal(Economie.revolte(apres, e["troupes_en_ville"], e["tirage"]), c["attendu"]["revolte"], c["nom"] + ", révolte :")

func test_unites_prix_et_solde() -> void:
	for c in _cas("unites"):
		var t: String = c["entree"]["type"]
		var a: Dictionary = c["attendu"]
		verifier(_unites.has(t), "Unité absente de effectifs.json : " + t)
		if not _unites.has(t):
			continue
		var u: Dictionary = _unites[t]
		egal(int(u["cout"]), int(a["prix"]), c["nom"] + ", prix :")
		egal(int(u["hommes"]), int(a["hommes"]), c["nom"] + ", hommes :")
		egal(u.get("garnison", false), a["reste_dans_ses_murs"], c["nom"] + ", garnison :")
		_proche(Economie.solde_par_mois(float(u["cout"])), a["solde_par_mois"], c["nom"] + ", solde :")

func test_navires() -> void:
	for c in _cas("navires"):
		var t: String = c["entree"]["type"]
		var a: Dictionary = c["attendu"]
		var v: Dictionary = _navires.get(t, {})
		egal(int(v.get("prix", -1)), int(a["prix"]), c["nom"] + ", prix :")
		_proche(float(v.get("entretien", -1)), a["entretien_par_mois"], c["nom"] + ", entretien :")
		egal(int(v.get("chantier", -1)), int(a["jours_de_chantier"]), c["nom"] + ", chantier :")

func test_solde_d_une_armee() -> void:
	for c in _cas("solde_d_une_armee"):
		var a: Dictionary = c["entree"]
		egal(Economie.solde_d_une_armee(_prix(a["unites"]), a.get("garnison", false), _gages(a)), int(c["attendu"]), c["nom"] + " :")

func test_budget_mensuel() -> void:
	for c in _cas("budget_mensuel"):
		var e: Dictionary = c["entree"]
		var p: String = e["puissance"]
		var revenus := []
		var villes: Array = e.get("villes", [])
		for i in villes.size():
			if villes[i].get("a", JOUEUR) == p:
				revenus.append(Economie.revenu_de_ville(_ville(e, villes[i], i)))
		var armees := []
		var gages := []
		for a in e.get("armees", []):
			if a.get("a", JOUEUR) != p:
				continue
			armees.append({"prix": _prix(a["unites"]), "garnison": a.get("garnison", false)})
			if a.get("general") != null:
				gages.append(_gages(a))
		var flotte := 0.0
		var entretien := {}
		for t in _navires:
			entretien[t] = _navires[t]["entretien"]
		for f in e.get("flottes", []):
			flotte += Economie.entretien_d_une_flotte(f["navires"], entretien, f.get("au_port", false))
		var b := Economie.budget_du_mois(revenus, float(_puissances[p]["revenu_des_villes"]), armees, gages, flotte)
		for k in ["recettes", "depenses", "solde"]:
			egal(b[k], int(c["attendu"][k]), "%s, %s :" % [c["nom"], k])

func test_cloture_du_tresor() -> void:
	for c in _cas("cloture_du_tresor"):
		var e: Dictionary = c["entree"]
		var r := Economie.cloture_du_tresor(float(e["tresor"]), int(e["recettes"]), int(e["depenses"]))
		_proche(r["tresor"], float(c["attendu"]["tresor"]), c["nom"] + ", trésor :")
		egal(r["solde_impayee"], c["attendu"]["solde_impayee"], c["nom"] + ", solde impayée :")

func test_arrondi_comme_l_ancien_jeu() -> void:
	egal(Economie.arrondi(2.5), 3, "2,5 :")
	egal(Economie.arrondi(-0.5), 0, "-0,5 :")
	egal(Economie.arrondi(-1.5), -1, "-1,5 :")

func test_cas_hors_references() -> void:
	egal(Economie.ordre_cible({"impot": ""}), 50, "Ville non imposée, ordre :")
	_proche(Economie.entretien_d_une_flotte({"galion": 2, "quin": 3}, {"galion": 0.3}), 0.6, "Type de navire inconnu :")
	egal(Economie.troubles(20, 2, false, 0.2), true, "Troubles à 20, tirage 0,2 :")
	egal(Economie.troubles(20, 2, false, 0.3), false, "Pas de troubles à 20, tirage 0,3 :")
	egal(Economie.troubles(20, 0, false, 0.0), false, "Pas de troubles dans un village :")
	egal(Economie.troubles(20, 2, true, 0.0), false, "Pas de troubles avec des troupes :")
