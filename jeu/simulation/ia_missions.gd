extends RefCounted

# Missions confiées à un général (défendre, reprendre, rouvrir les lignes,
# tenir un fleuve) et intervention locale des armées de l'ordinateur.
# Porté de missions200.cjs (V200). Règles pures : la liste des lieux possibles
# (secteur, province, fleuve, ou rayon de 90 km pour l'IA) vient de la carte,
# le contrôle de chaque lieu vient des sièges. Cahier : docs/regles/ia.md.
#
# armee = {puissance, x, y, hommes, disponible}
# mission = {action, region, cible, etat, raison}
# lieu = {id, x, y, fort, pont, origine, pays, attaque, occupe, garnison,
#         priorite (lieux privés de vivres derrière lui), impact, pression,
#         souverain, terre, connu}

const ACTIONS := ["defendre", "reprendre", "rouvrir", "seine"]
const INTERVENIR := "intervenir"   # mission de l'IA, jamais donnée par le joueur
const SUR_PLACE := 1.0             # distance où l'armée est arrivée

# Textes affichés, regroupés pour la traduction.
const TEXTES := {
	"secourir": "Secourir une garnison assiégée",
	"reprendre_fort": "Reprendre une place forte occupée",
	"investir_fort": "Investir une place forte",
	"passage": "Rétablir le contrôle du passage",
	"liberer": "Libérer une localité occupée",
	"garder_fort": "Garder une place forte",
	"garder_passage": "Garder un passage",
	"garder_seine": "Protéger le passage de la Seine",
	"appuyer": "Appuyer une garnison débordée",
	"vivres_1": "Rétablir les vivres pour %d lieu isolé",
	"vivres_n": "Rétablir les vivres pour %d lieux isolés",
	"indisponible": "Armée indisponible",
	"sans_passage": "Aucun passage ouvert",
	"sans_coupure": "Aucune coupure à lever dans la région",
	"sans_reprise": "Aucune cible à reprendre",
	"sans_place": "Aucune place accessible",
	"en_attente": "En attente",
	"veille": "Veille",
	"sur_place": "Sur place",
	"en_marche": "En marche",
}

static func _guerre(vue: Dictionary, a: String, b: String) -> bool:
	return vue.get("relations", {}).get(a + "|" + b if a < b else b + "|" + a, "paix") == "guerre"

static func _distance(a: Dictionary, b: Dictionary) -> float:
	var dx := float(a.x) - float(b.x)
	var dy := float(a.y) - float(b.y)
	return sqrt(dx * dx + dy * dy)

# Lieux où l'armée peut servir sa mission, du meilleur au moins bon :
# [{id, raison, score, gain, d}]. engages = {lieu: hommes déjà envoyés par
# d'autres armées du même camp}. ia : intervention locale de l'ordinateur.
static func candidats(vue: Dictionary, armee: Dictionary, mission: Dictionary, lieux: Array,
		engages: Dictionary, ia: bool) -> Array:
	var cote: String = armee.puissance
	var action: String = mission.action
	var lignes := action == "rouvrir"
	var liste := []
	for l in lieux:
		var d := _distance(armee, l)
		var pays: String = l.get("pays", "")
		var ami := pays == cote
		var gain := int(l.get("priorite", 0))
		var fort: bool = l.get("fort", false)
		var pont: bool = l.get("pont", false)
		var origine: String = l.get("origine", "")
		var origine_ou_fra := origine if origine != "" else "fra"   # reste du pilote normand (V190)
		if lignes and (gain == 0 or not (l.get("occupe", false) or l.get("attaque", false))):
			continue
		var impact := 0
		if ia:
			impact = gain if cote == "fra" else int(l.get("impact", 0))
			if not (fort or pont or impact != 0):
				continue
		var priorite := 0
		var raison := ""
		if ami and l.get("attaque", false) and action != "reprendre":
			priorite = 5
			raison = TEXTES.secourir
		elif not ami and _guerre(vue, cote, pays) \
				and (cote == origine_ou_fra or _guerre(vue, cote, origine_ou_fra)):
			if float(armee.hommes) <= float(l.get("garnison", 0)) or (action == "defendre" and not l.get("occupe", false)):
				continue
			priorite = 4 if fort else 3 if pont else 2
			if fort:
				raison = TEXTES.reprendre_fort if l.get("occupe", false) else TEXTES.investir_fort
			else:
				raison = TEXTES.passage if pont else TEXTES.liberer
		elif not ia and not lignes and ami and action != "reprendre" and (fort or pont):
			priorite = 1
			raison = TEXTES.garder_fort if fort else TEXTES.garder_passage if origine != "" else TEXTES.garder_seine
		else:
			continue
		var souverain = l.get("souverain")
		if souverain is String and souverain != "" and souverain != cote and not _guerre(vue, cote, souverain):
			continue
		if not l.get("terre", true) or not l.get("connu", true):
			continue
		var engage := float(engages.get(l.id, 0))
		var soutien: bool = engage > 0 and ami and l.get("attaque", false) and float(l.get("pression", 0)) > float(l.get("garnison", 0)) + engage
		if soutien:
			raison = TEXTES.appuyer
		# Une autre cible utile passe avant une mission déjà couverte ; le premier
		# général garde son mandat.
		var doublon: bool = engage > 0 and not soutien and l.id != mission.cible
		if lignes:
			raison = (TEXTES.vivres_1 if gain == 1 else TEXTES.vivres_n) % gain
		var score := mini(impact, 6) * 5000 + priorite * 10000 + (2000 if l.id == mission.cible else 0) \
			- ((80000 if ia else 45000) if doublon else 0) + (350 if fort else 0) - d
		liste.append({"id": l.id, "raison": raison, "score": score,
			"gain": gain if lignes and not doublon else 0, "d": d})
	liste.sort_custom(func(u, v):
		if u.gain != v.gain:
			return u.gain > v.gain
		if u.score != v.score:
			return u.score > v.score
		return u.id < v.id)
	return liste

# Choix du jour : la meilleure des trois premières cibles qu'on peut atteindre.
# routes = {lieu: false} quand la carte ne trouve pas de chemin.
# Rend {cible, etat, raison} ; la marche elle-même est une commande à part.
static func decider(vue: Dictionary, armee: Dictionary, mission: Dictionary, lieux: Array,
		engages: Dictionary, routes: Dictionary, ia: bool) -> Dictionary:
	if not armee.get("disponible", true):
		return {"cible": mission.get("cible", ""), "etat": TEXTES.en_attente, "raison": TEXTES.indisponible}
	var choix := candidats(vue, armee, mission, lieux, engages, ia)
	for c in choix.slice(0, 3):
		var arrive: bool = c.d <= SUR_PLACE
		if not arrive and routes.get(c.id, true) == false:
			continue
		return {"cible": c.id, "etat": TEXTES.sur_place if arrive else TEXTES.en_marche, "raison": c.raison}
	var raison: String = TEXTES.sans_passage
	if choix.is_empty():
		raison = TEXTES.sans_coupure if mission.action == "rouvrir" \
			else TEXTES.sans_reprise if mission.action == "reprendre" else TEXTES.sans_place
	return {"cible": "", "etat": TEXTES.en_attente if not choix.is_empty() else TEXTES.veille, "raison": raison}
