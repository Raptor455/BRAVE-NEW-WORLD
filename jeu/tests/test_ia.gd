extends "res://tests/cas.gd"

# IA des couronnes et missions des généraux : les règles portées contre les
# références de l'ancien jeu (tests/references/ia.json, outils/regles/ia.cjs).

const Ia = preload("res://simulation/ia.gd")
const Missions = preload("res://simulation/ia_missions.gd")
const Monde = preload("res://simulation/monde.gd")
const Commande = preload("res://commandes/commande.gd")
const ORDRES := {
	"confier_mission": preload("res://commandes/confier_mission.gd"),
	"reprendre_commandement": preload("res://commandes/reprendre_commandement.gd"),
}
const REFERENCES := "res://tests/references/ia.json"
const ECART := 1e-6

var _ref := {}

func _init() -> void:
	_ref = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))

func _cas(regle: String) -> Array:
	return _ref.regles[regle].cas

# Égalité profonde ; les nombres comparés à 1e-6 près (JSON les lit en réels).
func _pareil(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) <= ECART
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _pareil(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _pareil(a[k], b[k]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b

func _comparer(obtenu, attendu, nom: String) -> void:
	verifier(_pareil(obtenu, attendu), "%s : attendu %s, obtenu %s" % [nom, JSON.stringify(attendu), JSON.stringify(obtenu)])

func test_references_chargees() -> void:
	verifier(_ref.get("domaine") == "ia", "ia.json illisible")

func test_revendications() -> void:
	_comparer(Ia.revendications(), _cas("revendications")[0].attendu, "revendications.json")

func test_nb_villes_visees() -> void:
	for c in _cas("nb_villes_visees"):
		var e: Dictionary = c.entree
		_comparer(Ia.nb_villes_visees(int(e.nb_villes), e.humain, e.difficulte), c.attendu, c.nom)

func test_frontiere() -> void:
	for c in _cas("frontiere"):
		var e: Dictionary = c.entree
		_comparer(Ia.frontiere(e.vue, e.s, e.o, int(e.k), float(e.km)), c.attendu, c.nom)

func test_buts() -> void:
	for c in _cas("buts"):
		var e: Dictionary = c.entree
		var m = e.max
		_comparer(Ia.buts(e.vue, e.s, e.o, e.objectif, int(m) if m != null else 0), c.attendu, c.nom)

func test_pret() -> void:
	for c in _cas("pret"):
		var e: Dictionary = c.entree
		_comparer(Ia.pret(e.vue, e.s, e.objectif, e.acces), c.attendu, c.nom)

func test_revue_guerre() -> void:
	for c in _cas("revue_guerre"):
		var e: Dictionary = c.entree
		_comparer(Ia.revue_guerre(e.vue, e.guerre), c.attendu, c.nom)

func test_paix_acceptee() -> void:
	for c in _cas("paix_acceptee"):
		var e: Dictionary = c.entree
		_comparer(Ia.paix_acceptee(e.vue, e.guerre, e.s, e.de), c.attendu, c.nom)

func test_objectif() -> void:
	var table := Ia.revendications()
	for c in _cas("objectif"):
		var e: Dictionary = c.entree
		var tirages: Array = e.tirages.duplicate()
		_comparer(Ia.objectif(e.vue, e.s, e.actuel, tirages, table), c.attendu, c.nom)

func test_declarer() -> void:
	for c in _cas("declarer"):
		var e: Dictionary = c.entree
		_comparer(Ia.declarer(e.vue, e.s, e.objectif, e.pret, e.prudent, float(e.chance), float(e.tirage)), c.attendu, c.nom)

func test_suivi() -> void:
	for c in _cas("suivi"):
		var e: Dictionary = c.entree
		var guerres: Dictionary = e.guerres.duplicate(true)
		var journal := []
		Ia.suivre(e.vue, e.ancien, guerres, journal)
		_comparer({"journal": journal, "guerres": guerres}, c.attendu, c.nom)

func test_missions() -> void:
	for c in _cas("missions"):
		var e: Dictionary = c.entree
		var liste := Missions.candidats(e.vue, e.armee, e.mission, e.lieux, e.engages, e.ia)
		for p in liste:
			p.erase("d")
		_comparer(liste, c.attendu.candidats, c.nom + " (candidats)")
		_comparer(Missions.decider(e.vue, e.armee, e.mission, e.lieux, e.engages, e.routes, e.ia),
			c.attendu.decision, c.nom + " (décision)")

# ---- État et commandes ----

func _monde():
	var m = Monde.new(7)
	if not m.etat.has("ia"):
		Ia.preparer(m)
	return m

func _ordre(m, type: String, joueur: String, donnees: Dictionary) -> String:
	var r = ORDRES[type]
	var c = Commande.creer(type, joueur, m.tick, donnees)
	var refus = r.refus(m, c)
	if refus == "":
		r.executer(m, c)
	return refus

func _sully(m) -> String:
	for id in m.etat.troupes.armees:
		if m.etat.troupes.armees[id].general == "Sully":
			return id
	return ""

func test_confier_et_reprendre() -> void:
	var m = _monde()
	var a := _sully(m)
	egal(_ordre(m, "confier_mission", "ia:fra", {"armee": a, "action": "piller", "region": "Normandie"}), "Objectif de campagne inconnu")
	egal(_ordre(m, "confier_mission", "ia:fra", {"armee": 3}), "Commande mal formée")
	egal(_ordre(m, "confier_mission", "ia:fra", {"armee": a, "action": "defendre", "region": "caux"}), "Objectif de campagne inconnu")
	egal(_ordre(m, "confier_mission", "ia:fra", {"armee": a, "action": "defendre", "region": "Normandie"}), "")
	egal(m.etat.ia.missions[a].action, "defendre")
	egal(_ordre(m, "confier_mission", "ia:esp", {"armee": a, "action": "reprendre", "region": "Normandie"}), "Commandement indisponible")
	egal(_ordre(m, "reprendre_commandement", "ia:esp", {"armee": a}), "Aucune mission à suspendre")
	egal(_ordre(m, "reprendre_commandement", "ia:fra", {"armee": a}), "")
	verifier(not m.etat.ia.missions.has(a), "la mission reste après reprise")

func test_etat_sauvegarde() -> void:
	var m = _monde()
	_ordre(m, "confier_mission", "ia:fra", {"armee": _sully(m), "action": "rouvrir", "region": "Normandie"})
	var copie = Monde.new(7)
	egal(copie.charger(JSON.parse_string(JSON.stringify(m.vers_dict()))), "")
	verifier(_pareil(copie.etat.ia, m.etat.ia), "l'état de l'IA ne survit pas à la sauvegarde")

func test_guerre_nouvelle_et_cibles() -> void:
	var vue := {"jour": 400, "difficulte": "normal", "humains": [], "puissances": ["esp", "fra"],
		"capitales": {"fra": "paris"}, "forces": {"esp": 900, "fra": 500}, "villes": [
			{"id": "paris", "x": 100, "y": 0, "taille": 3, "maitre": "fra"},
			{"id": "amiens", "x": 50, "y": 0, "taille": 1, "maitre": "fra"},
			{"id": "calais", "x": 30, "y": 20, "taille": 1, "maitre": "fra"},
			{"id": "lille", "x": 0, "y": 0, "taille": 1, "maitre": "esp"}]}
	var g := Ia.guerre_nouvelle(vue, "esp", "fra", {"esp": {"f": "fra", "c": ["calais", "paris"]}})
	egal(g.ba, ["calais"], "buts de l'attaquant (un quart de 3 villes)")
	egal(g.bb, ["lille"], "buts du défenseur")
	egal(Ia.attaquant(vue, "fra", "esp"), "esp")
	verifier(Ia.cible_permise(g, "esp", "calais") and not Ia.cible_permise(g, "esp", "amiens"), "cibles de l'Espagne")
	g.pr["amiens"] = "esp"
	verifier(Ia.cible_permise(g, "esp", "amiens"), "une ville prise peut être reprise")
	var o := {"f": "fra", "c": ["amiens"], "d": 0, "k": "circ"}
	Ia.compter_acces(o, null)
	Ia.compter_acces(o, {"k": "chantier"})
	egal(o.na, 2)
	Ia.compter_acces(o, {"k": "terre"})
	egal(o.na, 0)
	verifier(Ia.objectif(vue, "esp", o, [], {}) == o, "un objectif encore ouvert est gardé")
	egal(Ia.objectif(vue, "esp", null, [], {}), null, "sans tirage, pas de revendication de circonstance")
