extends RefCounted

# Ordres de la colonne à l'arrêt ou en marche, au-delà de l'allure (blocs 033,
# 046 et 050 de l'ancien jeu, revue.gd et commandement150 de la V250) :
#   camp fortifié   à l'arrêt en rase campagne : un jour de travaux (repos 6),
#                   puis repos 15 par jour ; +15 % en défense ; levé au départ
#   ordre de marche en colonne, avec avant-garde (−8 % de vitesse, pas de
#                   surprise) ou de nuit (+20 %, fatigue +5 par jour, surprend)
#   embuscade       à l'arrêt en terrain couvert : la colonne ennemie qui tombe
#                   dessus se bat diminuée ; levée au départ
#   refus           si elle est attaquée, l'armée tente de se dérober
# L'état vit dans l'entrée de marche de l'armée (simulation/marche.gd) ; la
# vitesse et la fatigue de nuit, le camp au jour le jour et les ordres de
# l'ordinateur y sont appliqués. Ici : les refus, les ordres et ce que la
# bataille lit (surprise, défense du camp, dérobade).

const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Grille = preload("res://simulation/mer_grille.gd")

const ORDRES := ["", "ag", "nuit"]
# Embuscade (ambushMul, bloc 046) : force de la colonne surprise divisée par…
const SURPRISE := {"": 1.35, "ag": 1.1, "nuit": 1.5}
const ATTAQUE_DE_NUIT := 1.12     # la marche de nuit surprend une armée qui ne guette pas
const AVANT_GARDE_DEFEND := 1.08  # une colonne attaquée en marche se défend mieux avec avant-garde
const CAMP_DEFENSE := 1.15        # défense dans un camp fortifié prêt (bloc 031)
# Terrain couvert : la carte de la simulation ne connaît pas la forêt sous un
# point ; on prend les tronçons de montagne ou de marais (facteur de terrain
# ≤ 0,9, sommet ≥ 700 m, cols) à moins de 12 km, comme les cols de l'ancien jeu.
const COUVERT_KM := 12.0
const COUVERT_TF := 0.9
const COUVERT_SOMMET := 700.0
# Se dérober (refuseTry, bloc 050) : chance 0,65 + 0,25 × part de cavalerie
# − 0,3 × celle de l'ennemi − 0,25 si fatigue > 60, entre 0,1 et 0,9.
const DEROBADE_KM := 25.0

const TEXTES := {
	"en_marche": "L'armée est en marche : faites d'abord halte",
	"camp_halte": "Un camp nécessite une halte en campagne, hors de vos villes",
	"camp_deja": "Le camp est déjà établi",
	"ordre_inconnu": "Ordre de marche inconnu",
	"couvert": "Possible seulement à l'arrêt en forêt, en montagne, dans un marais ou près d'un col",
	"camp": "%s établit un camp fortifié.",
	"embuscade": "%s se cache et tend une embuscade.",
	"derobee": "%s refuse la bataille et se dérobe (fatigue +20).",
	"rattrapee": "%s tente de se dérober, mais l'ennemi la rattrape : la bataille s'engage.",
	"eclaireurs_delai": "Prochaine reconnaissance dans %d jours",
	"eclaireurs": "%s envoie ses patrouilles d'éclaireurs dans toutes les directions.",
	"repere": "Éclaireurs : %s et %d régiments près de %s !",
	"interceptee": "Une patrouille d'éclaireurs de %s est interceptée par %s.",
}

# Éclaireurs (sendScouts, bloc 035 ; commandement150 de la V250) : quatre
# patrouilles, une par quart d'horizon, poussent à 45, 85 puis 125 km. Ce qu'elles
# voient (15 km autour de chaque point) est reconnu, et chaque armée ennemie
# repérée fait une dépêche ; une patrouille qui tombe sur l'ennemi est
# interceptée une fois sur deux et s'arrête là. Douze jours entre deux sorties ;
# les points reconnus restent visibles huit jours (vision de l'affichage).
# La mission « Surveiller les environs » les renvoie dès qu'elles sont prêtes.
const ECLAIREURS_DELAI := 12.0
const ECLAIREURS_VUE := 8.0          # jours où les points reconnus restent vus
const ECLAIREURS_KM := [45.0, 85.0, 125.0]
const ECLAIREURS_PORTEE := 15.0      # km vus autour de chaque point (SCOUT_VIS)
const ECLAIREURS_RISQUE := 0.5

# ---- Lu par l'affichage et la bataille ----

static func ordre(monde, id: String) -> String:
	return String(Marche.armee(monde, id).get("ordre", ""))

# "" sans camp, « travaux » le premier jour, « pret » ensuite.
static func camp(monde, id: String) -> String:
	return String(Marche.armee(monde, id).get("camp", ""))

static func embuscade(monde, id: String) -> bool:
	return bool(Marche.armee(monde, id).get("embuscade", false))

static func refuse(monde, id: String) -> bool:
	return bool(Marche.armee(monde, id).get("refus", false))

# Vrai si un camp peut être établi là où l'armée se tient (sans vérifier le joueur).
static func camp_possible(monde, id: String) -> bool:
	var c := Marche.armee(monde, id)
	if c.is_empty() or not c.etapes.is_empty() or c.get("camp", "") != "":
		return false
	return c.lieu == "" or Troupes.maitre(monde, c.lieu) != Troupes.armee(monde, id).get("camp", "")

static func embuscade_possible(monde, id: String) -> bool:
	var c := Marche.armee(monde, id)
	return not c.is_empty() and c.etapes.is_empty() and couvert(float(c.x), float(c.y))

# Rapport de force dû à la surprise entre les armées att (qui marchaient sur
# l'ennemi) et def : > 1 avantage l'attaquant, < 1 le défenseur (ambushMul).
static func surprise(monde, att: Array, def: Array) -> float:
	var m := 1.0
	var en_marche := func(L: Array, o: String) -> bool:
		return L.any(func(x): return Marche.en_marche(monde, x) and (o == "*" or ordre(monde, x) == o))
	var guet := def.any(func(x): return embuscade(monde, x) and not Marche.en_marche(monde, x))
	if guet and en_marche.call(att, "*"):
		m /= SURPRISE.ag if en_marche.call(att, "ag") else (SURPRISE.nuit if en_marche.call(att, "nuit") else SURPRISE[""])
	if en_marche.call(att, "nuit") and not guet:
		m *= ATTAQUE_DE_NUIT
	if en_marche.call(def, "ag"):
		m /= AVANT_GARDE_DEFEND
	return m

# Défense de l'armée dans la bataille : ×1,15 dans un camp prêt.
static func defense(monde, id: String) -> float:
	return CAMP_DEFENSE if camp(monde, id) == "pret" else 1.0

# Chance de se dérober pour les armées def qui refusent la bataille contre att
# (0 si l'une d'elles ne refuse pas). part_cav(ids) : part de cavalerie, 0 à 1.
static func chance_de_derobade(monde, att: Array, def: Array, part_cav: Callable) -> float:
	if def.is_empty() or not def.all(func(x): return refuse(monde, x)):
		return 0.0
	var fat := 0.0
	for x in def:
		fat = maxf(fat, Marche.fatigue(monde, x))
	var p := 0.65 + 0.25 * float(part_cav.call(def)) - 0.3 * float(part_cav.call(att)) - (0.25 if fat > 60.0 else 0.0)
	return clampf(p, 0.1, 0.9)

# Suites d'une tentative : dérobée, l'armée recule de 25 km à l'opposé de
# l'ennemi (fatigue +20) ; rattrapée, elle perd son refus (fatigue +8).
static func se_derober(monde, id: String, de: Array, reussi: bool) -> void:
	var c := Marche.armee(monde, id)
	if c.is_empty():
		return
	c["refus"] = false
	c["embuscade"] = false
	var nom: String = Troupes.armee(monde, id).get("nom", id)
	var camp_id: String = Troupes.armee(monde, id).get("camp", "")
	if not reussi:
		c.fatigue = minf(100.0, c.fatigue + 8.0)
		Troupes._avis(monde, camp_id, TEXTES.rattrapee % nom)
		return
	c.fatigue = minf(100.0, c.fatigue + 20.0)
	c["camp"] = ""
	var dx: float = float(c.x) - float(de[0])
	var dy: float = float(c.y) - float(de[1])
	var d := maxf(sqrt(dx * dx + dy * dy), 0.001)
	var vers := [float(c.x) + dx / d * DEROBADE_KM, float(c.y) + dy / d * DEROBADE_KM]
	# Recul sans passer par le joueur : seul compte qu'un chemin existe.
	if not Troupes.arretee(monde, id) and not Marche.apercu(monde, id, vers).has("refus"):
		Marche.marcher(monde, id, vers)
	Troupes._avis(monde, camp_id, TEXTES.derobee % nom)

# ---- Ordres (appelés par commandes/) ----

# Entrée de marche de l'armée, créée si elle vient d'être levée dans ce pas.
static func _entree(monde, id: String) -> Dictionary:
	Marche._suivre_les_troupes(monde)
	return Marche.armee(monde, id)

static func refus_camper(monde, joueur: String, id: String) -> String:
	var r := Marche.refus_ordre(monde, joueur, id)
	if r != "":
		return r
	if Marche.en_marche(monde, id):
		return TEXTES.en_marche
	if camp(monde, id) != "":
		return TEXTES.camp_deja
	return "" if camp_possible(monde, id) else TEXTES.camp_halte

static func camper(monde, id: String) -> void:
	var c := _entree(monde, id)
	c["camp"] = "travaux"
	c["camp_pret"] = Temps.jour(monde) + Marche.CAMP_TRAVAUX
	Troupes._avis(monde, Troupes.armee(monde, id).camp, TEXTES.camp % Troupes.armee(monde, id).nom)

static func refus_ordre_de_marche(monde, joueur: String, id: String, o: String) -> String:
	if not o in ORDRES:
		return TEXTES.ordre_inconnu
	return Marche.refus_ordre(monde, joueur, id)

static func donner_ordre(monde, id: String, o: String) -> void:
	var c := _entree(monde, id)
	c["ordre"] = o
	c["ordre_ia"] = false

static func refus_embuscade(monde, joueur: String, id: String, oui: bool) -> String:
	var r := Marche.refus_ordre(monde, joueur, id)
	if r != "" or not oui:
		return r
	if Marche.en_marche(monde, id):
		return TEXTES.en_marche
	return "" if embuscade_possible(monde, id) else TEXTES.couvert

static func tendre_embuscade(monde, id: String, oui: bool) -> void:
	var c := _entree(monde, id)
	c["embuscade"] = oui
	if oui:
		c["refus"] = false
		Troupes._avis(monde, Troupes.armee(monde, id).camp, TEXTES.embuscade % Troupes.armee(monde, id).nom)

static func refuser_bataille(monde, id: String, oui: bool) -> void:
	var c := _entree(monde, id)
	c["refus"] = oui
	if oui:
		c["embuscade"] = false

# ---- Éclaireurs ----

# Jour où les éclaireurs seront de nouveau prêts (0 : prêts).
static func eclaireurs_prets(monde, id: String) -> float:
	return float(Marche.armee(monde, id).get("eclaireurs", {}).get("pret", 0.0))

static func surveille(monde, id: String) -> bool:
	return bool(Marche.armee(monde, id).get("veille", false))

# Points reconnus encore vus par le camp : [[x, y]…] (lus par l'affichage).
static func reperes(monde, id: String) -> Array:
	var e: Dictionary = Marche.armee(monde, id).get("eclaireurs", {})
	return e.get("points", []) if Temps.jour(monde) < float(e.get("vus", 0.0)) else []

static func refus_eclaireurs(monde, joueur: String, id: String) -> String:
	var r := Marche.refus_ordre(monde, joueur, id)
	if r != "":
		return r
	var reste := eclaireurs_prets(monde, id) - Temps.jour(monde)
	return TEXTES.eclaireurs_delai % ceili(reste) if reste > 0.0 else ""

static func envoyer_eclaireurs(monde, id: String) -> void:
	var c := _entree(monde, id)
	var a := Troupes.armee(monde, id)
	var camp_id := String(a.get("camp", ""))
	var jour := Temps.jour(monde)
	var points := []
	var vus := {}
	var depart: float = monde.hasard.reel() * TAU
	Troupes._avis(monde, camp_id, TEXTES.eclaireurs % a.nom)
	for k in 4:
		var angle: float = depart + k * PI / 2.0
		for km in ECLAIREURS_KM:
			var x: float = float(c.x) + cos(angle) * km
			var y: float = float(c.y) + sin(angle) * km
			if Grille.en_mer(x, y):
				continue
			points.append([x, y])
			monde.DOMAINES["exploration"].decouvrir(monde, camp_id, x, y, ECLAIREURS_PORTEE)
			var ennemi := _ennemi_pres(monde, camp_id, x, y, vus)
			if ennemi == "":
				continue
			var e := Troupes.armee(monde, ennemi)
			Troupes._avis(monde, camp_id, TEXTES.repere % [e.nom, e.get("regiments", []).size(), _pres_de(x, y)])
			if monde.hasard.reel() < ECLAIREURS_RISQUE:
				Troupes._avis(monde, camp_id, TEXTES.interceptee % [a.nom, e.nom])
				break
	c["eclaireurs"] = {"pret": jour + ECLAIREURS_DELAI, "vus": jour + ECLAIREURS_VUE, "points": points}

static func surveiller(monde, id: String, oui: bool) -> void:
	_entree(monde, id)["veille"] = oui

# Appelé chaque jour par la marche : la mission « Surveiller les environs ».
static func veille_du_jour(monde, id: String) -> void:
	if surveille(monde, id) and eclaireurs_prets(monde, id) <= Temps.jour(monde) \
			and not Troupes.arretee(monde, id) and monde.DOMAINES["mer"].a_bord(monde, id) == "":
		envoyer_eclaireurs(monde, id)

# Première armée ennemie (en guerre, hors garnison) à portée du point, pas encore vue.
static func _ennemi_pres(monde, camp_id: String, x: float, y: float, vus: Dictionary) -> String:
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for o in ids:
		var e := Troupes.armee(monde, o)
		if vus.has(o) or bool(e.get("place", false)) or String(e.get("camp", "")) == camp_id \
				or not Diplomatie.en_guerre_de(monde, camp_id, String(e.get("camp", ""))):
			continue
		var q := Marche.position(monde, o)
		if not q.is_empty() and Vector2(q[0] - x, q[1] - y).length() <= ECLAIREURS_PORTEE:
			vus[o] = true
			return o
	return ""

static func _pres_de(x: float, y: float) -> String:
	var l: Array = Marche._acces(x, y)
	return String(Carte.lieu(l[0][1]).get("nom", l[0][1])) if not l.is_empty() else "?"

# ---- Terrain couvert ----

# Cases de COUVERT_KM : indice -> points [x, y] des tronçons de montagne et de marais.
static var _couvert := {}

static func couvert(x: float, y: float) -> bool:
	if _couvert.is_empty():
		_relever_le_couvert()
	var i := floori(x / COUVERT_KM)
	var j := floori(y / COUVERT_KM)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for p in _couvert.get(Vector2i(i + di, j + dj), []):
				if (p[0] - x) * (p[0] - x) + (p[1] - y) * (p[1] - y) <= COUVERT_KM * COUVERT_KM:
					return true
	return false

static func _relever_le_couvert() -> void:
	_couvert[Vector2i(-99999, -99999)] = []      # relevé fait, même sans rien
	for a in Carte.ids():
		for b in Carte.voisins(a):
			if b < a:
				continue
			var t := Carte.troncon(a, b)
			if t.type == "mer" or t.type == "detroit":
				continue
			if not (t.type == "col" or float(t.get("tf", 1.0)) <= COUVERT_TF or float(t.get("sommet", 0.0)) >= COUVERT_SOMMET):
				continue
			var pts := Marche.points_troncon(a, b, t)
			for k in pts.size():
				var p: Array = pts[k]
				_noter(p)
				# points intermédiaires sur les longs segments, pour ne pas laisser de trou
				if k + 1 < pts.size():
					var q: Array = pts[k + 1]
					var n := floori(Vector2(q[0] - p[0], q[1] - p[1]).length() / (COUVERT_KM * 0.5))
					for s in range(1, n + 1):
						var f := float(s) / float(n + 1)
						_noter([lerpf(p[0], q[0], f), lerpf(p[1], q[1], f)])

static func _noter(p: Array) -> void:
	var k := Vector2i(floori(p[0] / COUVERT_KM), floori(p[1] / COUVERT_KM))
	if not _couvert.has(k):
		_couvert[k] = []
	_couvert[k].append(p)
