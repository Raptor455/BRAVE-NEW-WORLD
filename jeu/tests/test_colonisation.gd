extends "res://tests/cas.gd"

# Règles de la colonisation, comparées aux valeurs de l'ancien jeu
# (jeu/tests/references/colonisation.json, produit par outils/regles/colonisation.cjs),
# puis le modèle de zones de contrôle, nouveau, prouvé par ses propres cas.

const Colonisation = preload("res://simulation/colonisation.gd")
const REFERENCES := "res://tests/references/colonisation.json"

var _ref := {}

func _regle(nom: String) -> Array:
	if _ref.is_empty():
		_ref = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _ref.regles[nom].cas

func _proche(a, b) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return absf(a - b) <= 1e-6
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

# Les clés de l'ancien jeu, traduites dans celles du portage.
const BUDGET := {"stock": "stock", "demand": "besoin", "cap": "plafond", "harvest": "recolte", "imports": "apports",
	"cold": "hiver", "trade": "commerce", "next": "voisin", "shortage": "manque", "reserve": "reserve",
	"balance": "solde", "departs": "departs"}

func _budget(e: Dictionary) -> Dictionary:
	var v := {"pop": e.pop, "grain": e.grain, "terrain": e.terrain}
	return Colonisation.grenier(v, {"hiver": e.hiver, "commerce": e.get("traite", false), "voisin": e.get("voisin", false)})

func test_palier() -> void:
	for cas in _regle("palier"):
		_comparer("palier", cas, Colonisation.palier(cas.entree.pop))

func test_taux_croissance() -> void:
	for cas in _regle("taux_croissance"):
		_comparer("taux", cas, Colonisation.taux_croissance(cas.entree))

func test_croissance_jour() -> void:
	for cas in _regle("croissance_jour"):
		var e: Dictionary = cas.entree
		_comparer("jour", cas, Colonisation.croissance_jour(e.pop, e.palier, e.taux, e.menace, e.ruine))

func test_grenier() -> void:
	for cas in _regle("grenier"):
		var b := _budget(cas.entree)
		var obtenu := {}
		for cle in BUDGET:
			obtenu[cle] = b[BUDGET[cle]]
		_comparer("grenier", cas, obtenu)

func test_bilan_mois() -> void:
	for cas in _regle("bilan_mois"):
		var e: Dictionary = cas.entree
		var v := {"pop": e.pop, "grain": e.grain, "famine": e.famine}
		var abri = e.refuge
		var candidats := []
		if abri is Dictionary:
			candidats.append({"id": "abri", "km": abri.km, "fort": abri.fort, "deja": abri.get("deja", 0.0)})
		var places: float = Colonisation.choisir_refuge(candidats).places
		var r := Colonisation.bilan_mois(v, _budget(e), e.guerre, e.fort, places)
		var obtenu := {"pop": r.pop, "grain": r.grain, "famine": r.famine, "exode": r.exode,
			"refuge": r.accueillis if abri is Dictionary else null}
		_comparer("bilan du mois", cas, obtenu)

func test_gestes() -> void:
	for cas in _regle("gestes"):
		var e: Dictionary = cas.entree
		var v := {"pop": e.pop, "grain": e.grain, "famine": e.famine, "terrain": "plaine"}
		var obtenu := {"cout": Colonisation.cout_vivres(e.pop), "or": e.or, "pop": e.pop, "grain": e.grain, "famine": e.famine}
		if e.geste == "vivres":
			var b := _budget({"pop": e.pop, "grain": e.grain, "terrain": "plaine", "hiver": false})
			var r := Colonisation.livrer_vivres(v, b, e.guerre, e.or)
			obtenu.ok = r.ok
			if r.ok:
				obtenu.or = r.or
				obtenu.grain = r.grain
				obtenu.famine = r.famine
		elif e.geste == "accueil":
			obtenu.ok = Colonisation.peut_accueillir(v, e.guerre, e.or)
			if obtenu.ok:
				obtenu.or = e.or - Colonisation.ACCUEIL.or
				obtenu.pop = e.pop + Colonisation.ACCUEIL.pop
		else:
			obtenu.raison = Colonisation.raison_palissade(v, e.guerre, e.fort_proche, e.or)
		_comparer("gestes", cas, obtenu)

func test_chantier_fort() -> void:
	for cas in _regle("chantier_fort"):
		var e: Dictionary = cas.entree
		var r := Colonisation.cout_chantier(e.niveau, e.depuis if e.depuis != null else "", int(e.unites), e.ingenieur)
		_comparer("chantier", cas, {"m": r.materiel, "or": r.or, "d": r.jours})

func test_jour_fort() -> void:
	for cas in _regle("jour_fort"):
		var e: Dictionary = cas.entree
		var f := {"niveau": e.niveau, "garnison": e.garnison, "vivres": e.vivres}
		var r := Colonisation.jour_fort(f, Colonisation.apport_fort(e.villages, e.villes), e.assiegeants > 0, e.assiegeants, e.secours)
		_comparer("fort", cas, r)

func test_fondation() -> void:
	for cas in _regle("fondation"):
		var e: Dictionary = cas.entree
		var raison := Colonisation.raison_terrain([{"id": "lieu", "nom": "Lieu", "km": e.lieu_km}], [{"nom": "Hameau", "km": e.village_km}],
			"lieu" if e.pres else "", e.eau, e.terrain, e.altitude)
		_comparer("fondation", cas, {"ok": raison == "", "raison": raison})

# ---- zones de contrôle (nouveau modèle) ----

func test_rayons() -> void:
	egal(Colonisation.rayon({"pop": 0}), 10.0, "Rayon d'un lieu vide :")
	egal(Colonisation.rayon({"pop": 400}), 20.0, "Rayon d'un village de 400 :")
	egal(Colonisation.rayon({"pop": 10000}), 60.0, "Rayon d'une ville de 10 000 :")
	egal(Colonisation.rayon({"fort": "bastion"}), 24.0, "Rayon d'un fort bastionné :")

func test_zones() -> void:
	var quebec := {"id": "quebec", "x": 0.0, "y": 0.0, "puissance": "fra", "ville": "quebec", "pop": 2500}
	var poste := {"id": "cv1", "x": 30.0, "y": 0.0, "puissance": "fra", "ville": "quebec", "pop": 400}
	var fort := {"id": "ft1", "x": 0.0, "y": 45.0, "puissance": "ang", "ville": "boston", "fort": "palissade"}
	var S := [quebec, poste, fort]
	var m := Colonisation.maitre(45.0, 0.0, S)
	egal(m.puissance, "fra", "Le poste étend la zone de Québec :")
	egal(m.ville, "quebec", "Rattachement au chef-lieu :")
	egal(Colonisation.maitre(200.0, 0.0, S).puissance, "", "Hors de toute zone :")
	egal(Colonisation.maitre(0.0, 50.0, S).puissance, "ang", "Près du fort anglais :")
	verifier(Colonisation.maitre(0.0, 32.0, S).contestee, "Entre Québec et le fort : zone contestée")
	egal(Colonisation.fondation_en_zone(200.0, 0.0, "fra", S), {"raison": "", "ville": ""}, "Fonder au large ouvre une zone :")
	egal(Colonisation.fondation_en_zone(45.0, 0.0, "fra", S), {"raison": "", "ville": "quebec"}, "Fonder chez soi :")
	egal(Colonisation.fondation_en_zone(0.0, 52.0, "fra", S, {"ang": "de l'Angleterre"}).raison, "dans la zone de l'Angleterre", "Fonder chez l'autre :")
	egal(Colonisation.fondation_en_zone(0.0, 32.0, "ang", S).raison, "dans une zone contestée", "Zone contestée :")
	# l'ordre des sources ne change rien
	var inverse := S.duplicate()
	inverse.reverse()
	egal(Colonisation.maitre(20.0, 20.0, inverse), Colonisation.maitre(20.0, 20.0, S), "Ordre des sources :")

func test_etat_de_depart() -> void:
	var m = load("res://simulation/monde.gd").new()
	Colonisation.preparer(m)
	egal(m.etat.colonisation, {"etablissements": {}, "forts": {}}, "État de départ :")

func test_refuge_et_noms() -> void:
	var c := [{"id": "loin", "km": 40.0, "fort": "bastion"}, {"id": "plein", "km": 10.0, "fort": "blockhaus", "deja": 60.0},
		{"id": "nu", "km": 5.0, "fort": ""}, {"id": "bon", "km": 20.0, "fort": "palissade", "deja": 30.0}]
	egal(Colonisation.choisir_refuge(c), {"id": "bon", "places": 120.0}, "Refuge le plus proche avec des places :")
	egal(Colonisation.raison_terrain([{"id": "alb", "nom": "Albany", "km": 9.6}], [], "", false, "plaine", 0.0), "à 10 km d'Albany (15 km au moins)", "Élision :")
	egal(Colonisation.croissance_jour(5000.0, "ville", 0.1, false, false).palier, "ville", "Une ville ne repasse pas en bourg :")
