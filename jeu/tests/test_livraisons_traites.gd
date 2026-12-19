extends "res://tests/cas.gd"

# Livraisons promises par les traités (MC-117) : servies sur les marchés avant les
# réserves ordinaires, comptées dans le traité, lues par la diplomatie (flux).

const Partie = preload("res://simulation/partie.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Temps = preload("res://simulation/temps.gd")

func _jours(p, n: int) -> void:
	for i in n * Temps.PAS_PAR_JOUR:
		p.pas()

# La France vend du grain à l'Espagne dès le premier mois (graine 1) : un traité
# lui fait livrer un lot et demi par mois en priorité.
func _traite(p) -> Dictionary:
	var t := Cours.base()
	t.merge({"a": "esp", "b": "fra", "bien": 0, "lots": 15, "fin": 360, "reste": 0, "retards": 0}, true)
	Cours.co(p.monde.etat.diplomatie).traites["esp|fra"] = t
	return t

func test_livraisons_servies_et_comptees() -> void:
	var p := Partie.new(1)
	var t := _traite(p)
	verifier(Couronne.relations_des_marches(p.monde).traites.has("esp|fra"), "Le traité est lu par les marchés")
	_jours(p, 31)
	var R: Dictionary = Couronne.marches(p.monde)
	var livre := int(R.contrats.get("esp|fra", 0))
	verifier(livre > 0 and livre <= 15, "Livraisons du premier mois : %d dixièmes (quota 15)" % livre)
	egal(int(Cours.co(p.monde.etat.diplomatie).traites["esp|fra"].livre), livre, "Le traité garde le volume livré :")
	_jours(p, 30)
	var flux: Dictionary = Cours.co(p.monde.etat.diplomatie).get("flux", {})
	verifier(float(flux.get("esp", {}).get("fra", 0)) > 0, "La diplomatie voit le grain venu de France")
	verifier(Cours.regard(p.monde, p.monde.DOMAINES["diplomatie"], "esp", "fra").dependance > 0, "L'Espagne dépend de la France")

func test_sans_traite_pas_de_contrat() -> void:
	var p := Partie.new(1)
	_jours(p, 31)
	egal(Couronne.marches(p.monde).contrats, {}, "Aucun traité, aucune livraison :")

func test_traite_echu() -> void:
	var p := Partie.new(1)
	_traite(p).fin = 0
	_jours(p, 31)
	egal(Couronne.marches(p.monde).contrats, {}, "Un traité échu ne livre plus :")

func test_contexte_lit_le_marche() -> void:
	var p := Partie.new(1)
	_jours(p, 31)
	var D = p.monde.DOMAINES["diplomatie"]
	var c := Cours.base()
	c.bien = 0
	c.lots = 10
	var x := Cours.contexte(p.monde, D, "esp", "fra", c)
	verifier(x.marche != null and x.marche.besoin.size() == 3, "La cour sollicitée juge sur son propre marché")

func test_ecran_propose_et_montre_les_livraisons() -> void:
	var L = load("res://affichage/ecrans/couronnes_lecture.gd")
	var p := Partie.new(1)
	_jours(p, 31)
	var offres: Array = L.traites_possibles(p.monde, "esp", "fra", 12)
	var lots: Array = offres.filter(func(x): return int(x.clauses.lots) > 0)
	egal(lots.size(), 1, "Une offre de livraisons :")
	egal(int(lots[0].clauses.lots), 10, "Un lot par mois :")
	_traite(p)
	_jours(p, 30)
	var f: Dictionary = L.fiche_cour(p.monde, "esp", "fra")
	var ligne: Array = f.lignes.filter(func(x): return String(x[0]).begins_with("Livraisons de grain"))
	egal(ligne.size(), 1, "La fiche montre les livraisons reçues :")
