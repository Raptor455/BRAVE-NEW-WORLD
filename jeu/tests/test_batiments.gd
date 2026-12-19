extends "res://tests/cas.gd"

# Bâtiments des villes (couronne_batiments.gd) contre les cas de l'ancien jeu
# (jeu/tests/references/batiments.json, node outils/regles/batiments.cjs), puis
# branchés dans la partie : commande, achèvement à la clôture, revenu, ordre, marchés,
# blocus des ports, IA, sauvegarde.

const Batiments = preload("res://simulation/couronne_batiments.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Economie = preload("res://simulation/economie.gd")
const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Temps = preload("res://simulation/temps.gd")
const MOIS := Temps.PAS_PAR_JOUR * Temps.JOURS_PAR_MOIS

var _ref: Dictionary = {}
var _cle := {}   # ancienne clé -> clé de Godot

func _init() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/batiments.json"))
	verifier(d is Dictionary, "Lecture impossible : batiments.json")
	_ref = d["regles"] if d is Dictionary else {}
	for k in Batiments.BATIMENTS:
		_cle[Batiments.BATIMENTS[k].ancien] = k

func test_constantes() -> void:
	var a: Dictionary = _ref.constantes.cas[0].attendu
	for ancien in a:
		var b: Dictionary = Batiments.BATIMENTS[_cle[ancien]]
		egal([b.max, b.cout, b.jours, b.port], [int(a[ancien].max), a[ancien].cout.map(func(x): return int(x)),
			a[ancien].jours.map(func(x): return int(x)), a[ancien].port], "Bâtiment %s :" % ancien)

func test_travaux() -> void:
	var maitres := {"paris": "fra", "rouen": "fra", "lyon": "esp"}
	for c in _ref.travaux.cas:
		var e := {"batiments": {}, "travaux": {}}
		var tresor := int(c.entree.or)
		var jour := 0
		for i in c.entree.etapes.size():
			var s: Array = c.entree.etapes[i]
			if s[0] == "batir":
				var k: String = _cle.get(s[2], s[2])
				if Batiments.refus_de(e, s[1], k, "fra", maitres[s[1]], s[1] == "rouen", tresor, jour) == "":
					tresor -= Batiments.commencer(e, s[1], k, "fra", jour)
			else:
				jour += int(s[1])
				Batiments.achever(e, jour, {})
			var bld := {}
			for l in e.batiments:
				bld[l] = {}
				for k in e.batiments[l]:
					bld[l][Batiments.BATIMENTS[k].ancien] = e.batiments[l][k]
			var bq := {}
			for l in e.travaux:
				var t: Dictionary = e.travaux[l]
				if int(t.fin) > jour:
					bq[l] = {"k": Batiments.BATIMENTS[t.cle].ancien, "d": int(t.fin) - jour}
			var a: Dictionary = c.attendu[i]
			egal([tresor, bld, bq], [int(a.or), _entiers(a.bld), _entiers(a.bq)], "%s, étape %d :" % [c.nom, i + 1])

func _entiers(v):
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _entiers(v[k])
		return d
	return int(v) if v is float else v

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _cloture(p: Partie) -> void:
	for i in MOIS + 1:
		p.pas()
		if Temps.nouveau_mois(p.monde):
			return

func test_marche_bati_dans_la_partie() -> void:
	var p := Partie.new(1)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "madrid", "batiment": "marche"}),
		Batiments.TEXTES.refus_lieu, "Pas de chantier à Madrid :")
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "paris", "batiment": "port"}),
		Batiments.TEXTES.refus_port, "Paris n'a pas de port :")
	var revenu := Economie.revenu_de_ville(Economie._situation_revenu(p.monde, "paris", "fra"))
	var cible := Economie.ordre_cible(Economie._situation_ordre(p.monde, "rouen"))
	var avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "paris", "batiment": "marche"}), "", "Marché à Paris :")
	egal(Economie.caisse(p.monde, "fra"), avant - 60, "Marché payé :")
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "paris", "batiment": "greniers"}),
		Batiments.TEXTES.refus_travaux, "Un chantier à la fois :")
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "rouen", "batiment": "greniers"}), "", "Greniers à Rouen :")
	_cloture(p)
	p.jouer(Temps.PAS_PAR_JOUR * 2)
	egal(Batiments.niveau(p.monde, "paris", "marche"), 1, "Marché achevé après trente jours :")
	verifier(Economie.revenu_de_ville(Economie._situation_revenu(p.monde, "paris", "fra")) > revenu, "Revenu de Paris accru")
	var rouen: Dictionary = Couronne.villes_des_marches(p.monde).filter(func(v): return v.id == "rouen")[0]
	verifier(rouen.greniers, "Greniers de Rouen lus par les marchés")
	egal(Economie.ordre_cible(Economie._situation_ordre(p.monde, "rouen")) - cible, Economie.ORDRE_GRENIERS, "Greniers : ordre +5 :")
	var s := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(s.get("refus", ""), "", "Sauvegarde :")
	if not s.has("refus"):
		egal(Batiments.niveau(s.partie.monde, "paris", "marche"), 1, "Marché après reprise :")

func test_blocus_lu_par_les_marches() -> void:
	var p := Partie.new(1)
	p.jouer(Temps.PAS_PAR_JOUR * 2)
	var rouen := func(): return Couronne.villes_des_marches(p.monde).filter(func(v): return v.id == "rouen")[0]
	verifier(not rouen.call().blocus, "Rouen libre")
	p.monde.etat["mer"].get_or_add("blocus", {})["rouen"] = {"camp": "esp", "force": 0}
	verifier(rouen.call().blocus, "Rouen bloqué pour les marchés")

func test_ville_prise_abandonne_le_chantier() -> void:
	var p := Partie.new(1)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	p.jouer(Temps.PAS_PAR_JOUR * 2)
	egal(_ordre(p, "batir_en_ville", "j1", {"puissance": "fra", "lieu": "lyon", "batiment": "temple"}), "", "Église à Lyon :")
	p.jouer(Temps.PAS_PAR_JOUR * 30)   # achevée après la clôture du mois, pas encore rangée
	egal(Batiments.niveau(p.monde, "lyon", "temple"), 1, "Église achevée :")
	Couronne.Carte.ceder(p.monde, "lyon", "esp")
	egal(Batiments.niveau(p.monde, "lyon", "temple"), 0, "Le nouveau maître n'hérite pas du chantier :")
	egal(Couronne.refus_batir(p.monde, "esp", "lyon", "marche"), "", "Il peut bâtir aussitôt :")
	egal(Couronne.chantier_de_batiment(p.monde, "lyon"), {}, "Plus de travaux affichés :")
	_cloture(p)
	verifier(not p.monde.etat["couronne"]["travaux"].has("lyon"), "Chantier abandonné à la clôture")
	egal(Batiments.niveau(p.monde, "lyon", "temple"), 0, "Rien d'achevé :")

func test_l_ia_agrandit_ses_marches() -> void:
	var p := Partie.new(1)
	for i in 6:
		_cloture(p)
	var n := 0
	for l in p.monde.etat["couronne"]["batiments"]:
		n += int(p.monde.etat["couronne"]["batiments"][l].get("marche", 0))
	verifier(n > 0, "Des marchés bâtis par l'ordinateur en six mois")
