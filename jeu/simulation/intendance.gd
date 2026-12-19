extends RefCounted

# Intendance des armées d'une couronne (domaine « ravitaillement », chantier T4,
# AR-130, FE-60). Repris de l'ancien jeu : intendance.gd et outils/conseil.cjs
# (V250, rubrique Intendance du Conseil).
#
# - Le train de campagne signé au Gouvernement (couronne.gd, TRAINS) règle les
#   vivres consommés hors de chez soi (Ravitaillement._train) et les frais payés à
#   la clôture : par 5 régiments hors du royaume, ceux qui hivernent comptant
#   triple (Couronne.frais_de_campagne, dehors() ci-dessous).
# - « Préparer un ravitaillement » : 8 + 2 or par régiment ; à la clôture suivante,
#   l'armée reçoit jusqu'à dix jours de vivres. La livraison est perdue si l'armée
#   est à bord, devant ou dans une place assiégée, ou dissoute. Une à la fois.
#
# État : etat.ravitaillement.livraisons  camp -> {armee, mois}.
# Ce script ne précharge aucun domaine : il les lit par monde.DOMAINES.

const Temps = preload("res://simulation/temps.gd")

const LIVRAISON_JOURS := 10
const LIVRAISON_BASE := 8
const LIVRAISON_PAR_REGIMENT := 2

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"pas_couronne": "L'intendance est celle d'une couronne",
	"en_cours": "Livraison déjà en cours",
	"tresor": "Trésor insuffisant : %d or",
	"livree": "%s reçoit le ravitaillement préparé : %d jours de vivres.",
	"pas_la_votre": "Cette armée n'est pas la vôtre",
	"perdue": "Le ravitaillement préparé pour %s est perdu.",
}

static func _R(monde):
	return monde.DOMAINES["ravitaillement"]

static func _T(monde):
	return monde.DOMAINES["troupes"]

static func _mois(monde) -> int:
	return floori(Temps.jour(monde) / Temps.JOURS_PAR_MOIS)

static func livraison(monde, camp: String) -> Dictionary:
	return monde.etat.get("ravitaillement", {}).get("livraisons", {}).get(camp, {})

static func cout_livraison(monde, id: String) -> int:
	return LIVRAISON_BASE + LIVRAISON_PAR_REGIMENT * int(_T(monde).armee(monde, id).get("regiments", []).size())

# L'armée est-elle dans l'hiver de son lieu (saison locale, comme la consommation) ?
static func en_hiver(monde, id: String) -> bool:
	var a: Dictionary = _T(monde).armee(monde, id)
	if a.is_empty():
		return false
	var s: Dictionary = _R(monde)._situation(monde, a, id)
	return _R(monde).saison_locale(Temps.saison(monde), s.latitude) == "Hiver"

# Régiments de la couronne en campagne hors de ses terres, et ceux d'entre eux qui
# sont en hiver : [dehors, en_hiver] (frais de campagne de la clôture).
static func dehors(monde, camp: String) -> Array:
	var n := 0
	var h := 0
	var saison := Temps.saison(monde)
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		var a: Dictionary = armees[id]
		if a.camp != camp or a.place:
			continue
		var s: Dictionary = _R(monde)._situation(monde, a, id)
		if s.situation != _R(monde).DEHORS:
			continue
		n += a.regiments.size()
		if _R(monde).saison_locale(saison, s.latitude) == "Hiver":
			h += a.regiments.size()
	return [n, h]

# ---- « Préparer un ravitaillement » (commandes/ravitaillement/livraison.gd) : {armee} ----

static func refus(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("armee") is String:
		return TEXTES.mal_formee
	var a: Dictionary = _T(monde).armee(monde, d.armee)
	if a.is_empty() or a.place or not _T(monde).commande_par(monde, joueur, a.camp):
		return TEXTES.pas_la_votre
	if monde.DOMAINES["couronne"].royaume(monde, a.camp).is_empty():
		return TEXTES.pas_couronne
	if not livraison(monde, a.camp).is_empty():
		return TEXTES.en_cours
	var c := cout_livraison(monde, d.armee)
	if monde.DOMAINES["economie"].caisse(monde, a.camp) < c:
		return TEXTES.tresor % c
	return ""

static func preparer_livraison(monde, id: String) -> void:
	var a: Dictionary = _T(monde).armee(monde, id)
	monde.DOMAINES["economie"].payer(monde, a.camp, cout_livraison(monde, id))
	monde.etat["ravitaillement"].get_or_add("livraisons", {})[a.camp] = {"armee": id, "nom": a.nom, "mois": _mois(monde)}

# ---- Clôture du mois (Ravitaillement.pas) ----

static func mensuel(monde) -> void:
	var l: Dictionary = monde.etat["ravitaillement"].get("livraisons", {})
	for camp in l.keys():
		if int(l[camp].mois) >= _mois(monde):
			continue
		var l_c: Dictionary = l[camp]
		var id := String(l_c.armee)
		l.erase(camp)
		var a: Dictionary = _T(monde).armee(monde, id)
		if a.is_empty() or _perdue(monde, id):
			_T(monde)._avis(monde, camp, TEXTES.perdue % String(a.get("nom", l_c.get("nom", id))))
			continue
		var n: int = a.regiments.size()
		var pris: float = _R(monde).recevoir(monde, id, float(LIVRAISON_JOURS * n))
		_T(monde)._avis(monde, camp, TEXTES.livree % [a.nom, floori(pris / maxf(1.0, n))])

static func _perdue(monde, id: String) -> bool:
	if monde.DOMAINES["mer"].a_bord(monde, id) != "":
		return true
	var lieu: String = monde.DOMAINES["marche"].lieu(monde, id)
	return lieu != "" and not monde.DOMAINES["sieges"].siege(monde, lieu).is_empty()
