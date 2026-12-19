extends RefCounted

# Règles pures du trésor royal et des provinces (mode pays), reprises de l'intendance
# de la V250 Godot (jeu/outils/intendance113.cjs) : emprunt à intérêts fixes, échéance
# mensuelle et impayés, projection du trésor sur douze mois et risque de faillite ;
# fiscalité locale de chaque ville (allégée, normale, forte) et comptoir de commerce.
# Les travaux (moulins, tissages) passent par les marchés (couronne_marches.gd).
# Prouvé par jeu/tests/references/royaume.json, cahier docs/regles/royaume.md.
#
# Compte d'une couronne (monde.etat.couronne.tresor[puissance]) :
#   dette  {capital, interets, solde, mensuel, retard, dernier (mois)} ou {}
#   local  lieu -> {taux (−1, 0, 1), reforme (mois de la dernière réforme), commerce}

const Temps = preload("res://simulation/temps.gd")

const COURONNES := ["fra", "ang", "esp", "hol", "por"]   # comme l'intendance de la V250
const TRANCHE := 40
const EMPRUNTS := [["court", 1, 5, 6], ["long", 2, 10, 12]]   # id, tranches × base, taux %, durée en mois
const FISCALITE := 0.2            # part de recette par cran de fiscalité
const FISCALITE_ORDRE := 12       # points d'ordre visé par cran
const COMMERCE := 0.2
const COMMERCE_COUT := 50
const PROJECTION := 12

const TEXTES := {
	"emprunter": "Emprunter %d or", "emprunt_texte": "%d %% · %d or · %d/mois sur %d mois",
	"solder": "Solder la dette", "solder_texte": "Verser %d or, intérêts compris.",
	"recu": "%d or reçus. Total à rendre de %d or.", "rembourse": "Dette intégralement remboursée.",
	"faillite": "Risque de faillite dès %s %d.", "impaye": "Impayé de %d or. ",
	"echeance": "Échéance impayée · %d or reportés au mois prochain.",
	"fiscalites": ["Allégée", "Normale", "Forte"],
	"taux": "Fiscalité · %s", "taux_texte": "%s %% de recette · %s en ordre cible", "taux_fait": "Fiscalité modifiée à %s.",
	"commerce": "Commerce", "commerce_texte": "50 or · +20 % de recette hors blocus et siège",
	"commerce_fait": "Comptoir ouvert à %s.",
	"refus_tresor": "Trésor insuffisant.", "refus_reforme": "Une seule réforme locale par mois.",
	"refus_dette": "Un seul emprunt à la fois.", "refus_sans_dette": "Aucune dette.",
	"refus_entravee": "Trésor insuffisant ou ville entravée.", "refus_commerce": "Comptoir déjà ouvert.",
	"refus_inconnue": "Décision inconnue.",
	"refus_specialite": "Une seule spécialité par ville de marché : comptoir ou atelier.",
}

static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func signe(n: float) -> String:
	return ("+" if arrondi(n) > 0 else "") + str(arrondi(n))

# ---- 1. Emprunts ----

# Les deux emprunts proposés selon les recettes du prochain mois : [{id, capital, taux,
# duree, interets, solde, mensuel, nom, texte}].
static func emprunts(recettes: float) -> Array:
	var base := TRANCHE * maxi(1, arrondi(recettes / TRANCHE))
	var liste := []
	for e in EMPRUNTS:
		var capital: int = base * e[1]
		var interets := arrondi(capital * e[2] / 100.0)
		var solde := capital + interets
		var mensuel := ceili(solde / float(e[3]))
		liste.append({"id": e[0], "capital": capital, "taux": e[2], "duree": e[3], "interets": interets,
			"solde": solde, "mensuel": mensuel, "nom": TEXTES.emprunter % capital,
			"texte": TEXTES.emprunt_texte % [e[2], interets, mensuel, e[3]]})
	return liste

# Prend un emprunt : {refus} ou {refus: "", dette, tresor, message}.
static func emprunter(dette: Dictionary, choix: String, recettes: float, m: int, tresor: float) -> Dictionary:
	if not dette.is_empty():
		return {"refus": TEXTES.refus_dette}
	for e in emprunts(recettes):
		if e.id == choix:
			return {"refus": "", "tresor": tresor + e.capital, "message": TEXTES.recu % [e.capital, e.solde],
				"dette": {"capital": e.capital, "interets": e.interets, "solde": e.solde, "mensuel": e.mensuel,
					"retard": 0, "dernier": m}}
	return {"refus": TEXTES.refus_inconnue}

# Solde toute la dette : {refus} ou {refus: "", tresor, message}.
static func solder(dette: Dictionary, tresor: float) -> Dictionary:
	if dette.is_empty():
		return {"refus": TEXTES.refus_sans_dette}
	if tresor < dette.solde:
		return {"refus": TEXTES.refus_tresor}
	return {"refus": "", "tresor": tresor - dette.solde, "message": TEXTES.rembourse}

# Échéance du mois : mensualités dues depuis la dernière plus l'impayé, prises sur le
# trésor entier. Rend {dette ({} une fois éteinte), verse, avis ("" sans impayé)}.
static func echeance(dette: Dictionary, m: int, tresor: float) -> Dictionary:
	if dette.is_empty() or m <= int(dette.dernier):
		return {"dette": dette, "verse": 0, "avis": ""}
	var d := dette.duplicate()
	var du := mini(int(d.solde), int(d.retard) + int(d.mensuel) * (m - int(d.dernier)))
	var verse := mini(du, maxi(0, floori(tresor)))
	d.solde = int(d.solde) - verse
	d.retard = du - verse
	d.dernier = m
	if not d.solde:
		return {"dette": {}, "verse": verse, "avis": ""}
	return {"dette": d, "verse": verse, "avis": TEXTES.echeance % d.retard if d.retard else ""}

# Trésor projeté sur douze mois au solde ordinaire, échéances comprises. Rend
# {serie: [or à la fin de chaque mois], risque ("" ou « Risque de faillite dès … »), message}.
static func projection(tresor: float, recettes: float, charges: float, dette: Dictionary, m: int) -> Dictionary:
	var serie := []
	var risque := ""
	for i in range(1, PROJECTION + 1):
		var rembourse := 0
		if not dette.is_empty():
			rembourse = mini(int(dette.solde), int(dette.retard) + i * int(dette.mensuel))
		var o := tresor + i * (recettes - charges) - rembourse
		if o < 0 and risque == "":
			var t := Temps.MOIS_DEPART + m + i
			risque = TEXTES.faillite % [Temps.MOIS[posmod(t, 12)], 1607 + floori(t / 12.0)]
		serie.append(arrondi(o))
	var message := risque
	if not dette.is_empty() and int(dette.retard):
		message = TEXTES.impaye % int(dette.retard) + risque
	return {"serie": serie, "risque": risque, "message": message}

# ---- 2. Provinces : fiscalité locale et commerce ----

# Recette d'une ville réglée par sa province ; actif : ni blocus, ni siège, ni razzia.
static func recette_locale(brut: float, profil: Dictionary, actif: bool) -> int:
	if profil.is_empty():
		return int(brut)
	var bonus := COMMERCE if profil.get("commerce", false) and actif else 0.0
	return maxi(0, arrondi(brut * (1.0 + FISCALITE * int(profil.get("taux", 0)) + bonus)))

# Points d'ordre visé ôtés (fiscalité forte) ou ajoutés (allégée).
static func ordre_local(profil: Dictionary) -> int:
	return -FISCALITE_ORDRE * int(profil.get("taux", 0))

# Le cran suivant : allégée → normale → forte → allégée.
static func taux_suivant(taux: int) -> int:
	return -1 if taux == 1 else taux + 1

# Actes d'une province : [{action, nom, texte, refus}] ; travaux en sus par les marchés.
static func actes_locaux(profil: Dictionary, m: int, tresor: float, actif: bool) -> Array:
	var suivant := taux_suivant(int(profil.get("taux", 0)))
	var liste := [{"action": "taux", "nom": TEXTES.taux % TEXTES.fiscalites[suivant + 1],
		"texte": TEXTES.taux_texte % [signe(20 * suivant), signe(-12 * suivant)],
		"refus": TEXTES.refus_reforme if profil.get("reforme", -1) == m else ""}]
	liste.append({"action": "commerce", "nom": TEXTES.commerce, "texte": TEXTES.commerce_texte,
		"refus": TEXTES.refus_commerce if profil.get("commerce", false) else
			TEXTES.refus_entravee if tresor < COMMERCE_COUT or not actif else ""})
	return liste

# Signe un acte local : {refus} ou {refus: "", profil, tresor}.
static func signer_local(profil: Dictionary, action: String, m: int, tresor: float, actif: bool) -> Dictionary:
	var a := {}
	for k in actes_locaux(profil, m, tresor, actif):
		if k.action == action:
			a = k
	if a.is_empty():
		return {"refus": TEXTES.refus_inconnue}
	if a.refus != "":
		return {"refus": a.refus}
	var p := profil.duplicate()
	if action == "taux":
		p.taux = taux_suivant(int(profil.get("taux", 0)))
		p.reforme = m
		return {"refus": "", "profil": p, "tresor": tresor}
	p.commerce = true
	if not p.has("taux"):
		p.taux = 0
	return {"refus": "", "profil": p, "tresor": tresor - COMMERCE_COUT}

# Prospérité d'une ville (0 à 100) : ordre, habitants, recette ; −20 si siège, pillage
# ou occupation récente.
static func prosperite(ordre: float, pop: int, recette: float, trouble: bool) -> int:
	return clampi(arrondi(ordre * 0.4 + minf(30, pop / 800.0) + minf(30, recette * 1.5) - (20 if trouble else 0)), 0, 100)
