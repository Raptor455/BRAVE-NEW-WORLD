extends RefCounted

# Bâtiments des villes de la couronne (ancien bloc 057 : BLD, build, ecoDaily) :
# marché, port marchand, greniers et temple. Un chantier à la fois par ville, payé au
# départ, achevé quand sa durée est écoulée. Les niveaux servent aux marchés (capacité,
# draps, greniers à six mois), au revenu de la ville et à son ordre public.
# Règles pures : état {batiments: {lieu: {cle: niveau}}, travaux: {lieu: {cle, fin, camp}}}.
# Voir docs/regles/batiments.md.

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")

const BATIMENTS := {
	"marche": {"ancien": "mar", "max": 3, "cout": [60, 120, 200], "jours": [30, 45, 60], "port": false},
	"port": {"ancien": "port", "max": 2, "cout": [80, 160], "jours": [40, 60], "port": true},
	"greniers": {"ancien": "gre", "max": 1, "cout": [60], "jours": [30], "port": false},
	"temple": {"ancien": "tem", "max": 2, "cout": [50, 120], "jours": [30, 50], "port": false},
}
const IA_RESERVE := 260   # l'IA bâtit un marché au-dessus de cette caisse (ancien ecoMonthly)

const TEXTES := {
	"noms": {"marche": "Marché", "port": "Port marchand", "greniers": "Greniers", "temple": "Église"},
	"effets": {"marche": "revenu +15 % par niveau ; draps et capacité du marché",
		"port": "+2 or par mois et par niveau, rien si le port est bloqué ; capacité du marché",
		"greniers": "ordre +5 ; réserve de grains de six mois au lieu de quatre",
		"temple": "ordre public +8 par niveau"},
	"batir": "Bâtir · %s%s · %d écus, %d jours", "niveau": " (niveau %d)",
	"travaux": "Travaux : %s, encore %d jours.",
	"acheve": "%s%s achevé à %s.",
	"refus_lieu": "Cette ville n'est pas à vous.", "refus_travaux": "Un chantier est déjà ouvert dans cette ville.",
	"refus_max": "Niveau le plus haut atteint.", "refus_port": "Il faut un port.",
	"refus_tresor": "Trésor insuffisant.", "refus_inconnu": "Bâtiment inconnu.",
}

static func _etat(monde) -> Dictionary:
	var c: Dictionary = monde.etat["couronne"]
	if not c.get("batiments") is Dictionary:
		c["batiments"] = {}
	if not c.get("travaux") is Dictionary:
		c["travaux"] = {}
	return c

static func _jour(monde) -> int:
	return floori(Temps.jour(monde))

# Le chantier de lieu s'il est bien formé et tenu par le maître actuel ({} sinon :
# une ville prise abandonne le chantier de l'ancien maître, ancien capture()).
static func _travaux(e: Dictionary, lieu: String, maitre: String) -> Dictionary:
	var t = e.get("travaux", {}).get(lieu)
	if t is Dictionary and BATIMENTS.has(t.get("cle")) and t.get("camp") == maitre:
		return t
	return {}

# Niveau d'un bâtiment, un chantier achevé compté dès son dernier jour.
static func niveau_de(e: Dictionary, lieu: String, k: String, jour: int, maitre: String) -> int:
	var n := int(e.get("batiments", {}).get(lieu, {}).get(k, 0))
	var t := _travaux(e, lieu, maitre)
	if not t.is_empty() and t.cle == k and int(t.fin) <= jour:
		n += 1
	return n

static func niveau(monde, lieu: String, k: String) -> int:
	var c: Dictionary = monde.etat.get("couronne", {})
	var t = c.get("travaux", {}).get(lieu)
	if t == null:   # le cas courant, lu chaque jour par l'économie : sans chantier
		return int(c.get("batiments", {}).get(lieu, {}).get(k, 0))
	return niveau_de(c, lieu, k, _jour(monde), Carte.proprietaire(monde, lieu))

# Refus de bâtir k à lieu ("" s'il passe). maitre : maître de la ville ; port : la ville a un port.
static func refus_de(e: Dictionary, lieu: String, k: String, camp: String, maitre: String, port: bool,
		tresor: float, jour: int) -> String:
	if not BATIMENTS.has(k):
		return TEXTES.refus_inconnu
	var b: Dictionary = BATIMENTS[k]
	var l := niveau_de(e, lieu, k, jour, maitre)
	var t := _travaux(e, lieu, maitre)
	if maitre != camp:
		return TEXTES.refus_lieu
	if not t.is_empty() and int(t.fin) > jour:
		return TEXTES.refus_travaux
	if l >= int(b.max):
		return TEXTES.refus_max
	if b.port and not port:
		return TEXTES.refus_port
	if tresor < int(b.cout[l]):
		return TEXTES.refus_tresor
	return ""

# Ouvre le chantier : rend le coût payé (le refus est vérifié avant).
static func commencer(e: Dictionary, lieu: String, k: String, camp: String, jour: int) -> int:
	var b: Dictionary = BATIMENTS[k]
	var l := niveau_de(e, lieu, k, jour, camp)
	var t := _travaux(e, lieu, camp)
	if not t.is_empty():   # chantier achevé du même maître : rangé avant le suivant
		var n: Dictionary = e.batiments.get_or_add(lieu, {})
		n[t.cle] = int(n.get(t.cle, 0)) + 1
	e.travaux[lieu] = {"cle": k, "fin": jour + int(b.jours[l]), "camp": camp}
	return int(b.cout[l])

# Range les chantiers achevés dans les niveaux et abandonne ceux d'une ville qui a
# changé de maître. maitres : lieu -> maître actuel ({} : ne rien abandonner).
# Rend [[camp, lieu, cle, niveau]] des chantiers achevés.
static func achever(e: Dictionary, jour: int, maitres: Dictionary) -> Array:
	var faits := []
	for lieu in e.travaux.keys():
		var t = e.travaux[lieu]
		if not (t is Dictionary and BATIMENTS.has(t.get("cle")) and t.has("fin") and t.has("camp")):
			e.travaux.erase(lieu)   # entrée illisible d'une sauvegarde
		elif maitres.has(lieu) and maitres[lieu] != t.camp:
			e.travaux.erase(lieu)
		elif int(t.fin) <= jour:
			var b: Dictionary = e.batiments.get_or_add(lieu, {})
			b[t.cle] = int(b.get(t.cle, 0)) + 1
			e.travaux.erase(lieu)
			faits.append([t.camp, lieu, t.cle, b[t.cle]])
	return faits

# Lignes de la fiche d'une ville : [{cle, nom, niveau, cout, jours, effet, refus}].
static func offres(e: Dictionary, lieu: String, camp: String, maitre: String, port: bool, tresor: float,
		jour: int) -> Array:
	var liste := []
	for k in BATIMENTS:
		var b: Dictionary = BATIMENTS[k]
		if b.port and not port:
			continue
		var l := niveau_de(e, lieu, k, jour, maitre)
		var plein := l >= int(b.max)
		liste.append({"cle": k, "nom": TEXTES.noms[k], "niveau": l, "cout": 0 if plein else int(b.cout[l]),
			"jours": 0 if plein else int(b.jours[l]), "effet": TEXTES.effets[k],
			"refus": refus_de(e, lieu, k, camp, maitre, port, tresor, jour)})
	return liste

# Le chantier en cours à lieu : {cle, reste (jours)} ou {}.
static func chantier(e: Dictionary, lieu: String, jour: int, maitre: String) -> Dictionary:
	var t := _travaux(e, lieu, maitre)
	if not t.is_empty() and int(t.fin) > jour:
		return {"cle": t.cle, "reste": int(t.fin) - jour}
	return {}
