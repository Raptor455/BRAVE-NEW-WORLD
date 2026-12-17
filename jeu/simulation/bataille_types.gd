extends RefCounted

# Types de régiment de la bataille Pike & Shot (1607-1713), repris du bloc 002
# de l'ancien jeu avec les effectifs historiques du bloc 024.
# Cahier : docs/regles/bataille.md, section 1. Valeurs vérifiées par
# tests/test_bataille.gd contre la table « types » de bataille.json.
#
# Un régiment est découpé en carrés de 16 m (10, ou le nombre « carres »).
# hommes : effectif de calcul de l'ancien jeu (« hommes d'origine », m0) ;
# k : facteur d'effectif (effectif réel = hommes × k).
# tir : portee (m), degats, recharge (s), arme, rangs, boulet, mitraille.

const TYPES := {
	"piquiers": {"nom": "Piquiers", "genre": "inf", "hommes": 600, "k": 2.0, "vitesse": 11.0, "rotation": 0.5, "attaque": 7.0, "defense": 1.45, "moral": 100.0, "robustesse": 1.0, "charge": 1.05, "piques": true},
	"mousquet": {"nom": "Mousquetaires", "genre": "inf", "hommes": 600, "k": 2.0, "vitesse": 13.0, "rotation": 0.75, "attaque": 4.0, "defense": 0.8, "moral": 90.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 170.0, "degats": 9.0, "recharge": 9.0, "arme": "mousquet", "rangs": 6}},
	"arquebuse": {"nom": "Arquebusiers", "genre": "inf", "hommes": 600, "k": 2.0, "vitesse": 14.0, "rotation": 0.8, "attaque": 4.5, "defense": 0.8, "moral": 85.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 120.0, "degats": 7.0, "recharge": 6.5, "arme": "arquebuse", "rangs": 5}},
	"tercio": {"nom": "Tercio", "genre": "inf", "hommes": 750, "k": 2.0, "vitesse": 10.0, "rotation": 0.45, "attaque": 7.0, "defense": 1.4, "moral": 115.0, "robustesse": 1.0, "charge": 1.05, "piques": true, "mixte": {"pike": "piquiers", "shot": "mousquet", "angles": 4}, "tir": {"portee": 170.0, "degats": 9.0, "recharge": 9.0, "arme": "mousquet", "rangs": 6}},
	"enfants": {"nom": "Enfants perdus", "genre": "skirm", "hommes": 300, "k": 2.0, "vitesse": 19.0, "rotation": 1.6, "attaque": 3.5, "defense": 0.65, "moral": 80.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 150.0, "degats": 6.0, "recharge": 5.0, "arme": "mousquet", "rangs": 1}},
	"cuirass": {"nom": "Cuirassiers", "genre": "cav", "hommes": 250, "k": 2.0, "vitesse": 30.0, "rotation": 1.5, "attaque": 10.0, "defense": 1.35, "moral": 105.0, "robustesse": 1.0, "charge": 2.0, "tir": {"portee": 40.0, "degats": 5.0, "recharge": 12.0, "arme": "pistolet", "rangs": 2}},
	"reitres": {"nom": "Reîtres", "genre": "cav", "hommes": 250, "k": 2.0, "vitesse": 32.0, "rotation": 1.7, "attaque": 8.0, "defense": 1.1, "moral": 95.0, "robustesse": 1.0, "charge": 1.6, "caracole": true, "tir": {"portee": 40.0, "degats": 6.0, "recharge": 10.0, "arme": "pistolet", "rangs": 2}},
	"chevleg": {"nom": "Chevau-légers", "genre": "cav", "hommes": 300, "k": 2.0, "vitesse": 37.0, "rotation": 1.9, "attaque": 9.5, "defense": 0.95, "moral": 100.0, "robustesse": 1.0, "charge": 2.4},
	"dragons": {"nom": "Dragons", "genre": "lcav", "hommes": 300, "k": 2.0, "vitesse": 34.0, "rotation": 1.9, "attaque": 5.5, "defense": 0.9, "moral": 90.0, "robustesse": 1.0, "charge": 1.3, "dragons": true, "tir": {"portee": 140.0, "degats": 7.0, "recharge": 8.0, "arme": "mousquet", "rangs": 3}},
	"canleg": {"nom": "Canons légers", "genre": "art", "hommes": 12, "k": 4.0, "carres": 4, "vitesse": 7.0, "rotation": 0.6, "attaque": 2.0, "defense": 0.7, "moral": 85.0, "robustesse": 3.0, "charge": 1.0, "tir": {"portee": 600.0, "degats": 14.0, "recharge": 12.0, "arme": "canon", "rangs": 1, "boulet": true, "mitraille": {"portee": 190.0, "degats": 22.0}}},
	"canlourd": {"nom": "Canons lourds", "genre": "art", "hommes": 16, "k": 4.0, "carres": 3, "vitesse": 3.5, "rotation": 0.35, "attaque": 2.0, "defense": 0.8, "moral": 90.0, "robustesse": 4.0, "charge": 1.0, "tir": {"portee": 900.0, "degats": 22.0, "recharge": 20.0, "arme": "canon", "rangs": 1, "boulet": true, "mitraille": {"portee": 220.0, "degats": 30.0}}},
	"guerriers": {"nom": "Guerriers amérindiens", "genre": "skirm", "hommes": 300, "k": 2.0, "vitesse": 22.0, "rotation": 1.8, "attaque": 7.5, "defense": 0.85, "moral": 95.0, "robustesse": 1.0, "charge": 1.4, "foret": true, "tir": {"portee": 140.0, "degats": 5.0, "recharge": 2.6, "arme": "arc", "rangs": 1}},
	"tireurs": {"nom": "Tireurs amérindiens", "genre": "skirm", "hommes": 300, "k": 2.0, "vitesse": 21.0, "rotation": 1.8, "attaque": 6.0, "defense": 0.8, "moral": 90.0, "robustesse": 1.0, "charge": 1.2, "foret": true, "tir": {"portee": 160.0, "degats": 7.0, "recharge": 7.0, "arme": "fusil", "rangs": 1}},
	"cgarn": {"nom": "Compagnie de garnison", "genre": "inf", "hommes": 600, "k": 0.4, "vitesse": 13.0, "rotation": 0.75, "attaque": 4.5, "defense": 0.9, "moral": 95.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 170.0, "degats": 9.0, "recharge": 9.0, "arme": "mousquet", "rangs": 6}},
	"cpresidio": {"nom": "Compagnie de presidio", "genre": "inf", "hommes": 600, "k": 0.4, "vitesse": 12.0, "rotation": 0.7, "attaque": 5.5, "defense": 1.05, "moral": 110.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 170.0, "degats": 9.0, "recharge": 9.0, "arme": "mousquet", "rangs": 6}},
	"milice": {"nom": "Milice bourgeoise", "genre": "inf", "hommes": 300, "k": 0.4, "vitesse": 13.0, "rotation": 0.75, "attaque": 4.0, "defense": 0.8, "moral": 70.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 120.0, "degats": 7.0, "recharge": 6.5, "arme": "arquebuse", "rangs": 5}},
	"cfranche": {"nom": "Compagnie franche", "genre": "inf", "hommes": 180, "k": 2.0 / 3.0, "carres": 3, "vitesse": 14.0, "rotation": 0.8, "attaque": 5.0, "defense": 0.9, "moral": 95.0, "robustesse": 1.0, "charge": 1.0, "tir": {"portee": 170.0, "degats": 9.0, "recharge": 9.0, "arme": "mousquet", "rangs": 6}},
}

# Doctrine (bloc 025) : « defense » (la pique tient, fatigue plus lente),
# « mobilite » (les traits de l'arc ébranlent davantage). Cohésion : 50 par défaut.
const DOCTRINE := {"tercio": "defense", "piquiers": "defense", "guerriers": "mobilite", "tireurs": "mobilite", "enfants": "mobilite", "dragons": "mobilite"}
const COHESION := {"tercio": 72, "piquiers": 66, "cuirass": 62, "guerriers": 40, "tireurs": 40}

const COLONNES := [0, -1, 1, -2, 2]

static var _cache := {}

# Nombre de carrés d'un régiment.
static func nombre_carres(type: String) -> int:
	return int(TYPES[type].get("carres", 10))

# Effectif réel d'un régiment entier.
static func hommes_regiment(type: String) -> int:
	var t: Dictionary = TYPES[type]
	return int(round(t.hommes * t.k))

# Valeurs de combat d'un carré. role : "" ou, pour le tercio, "pike" (piquiers)
# ou "shot" (mousquetaires des angles). Le carré d'un tercio prend les valeurs
# de son arme mais garde le moral, la vitesse et la rotation du tercio.
static func carre(type: String, role: String = "") -> Dictionary:
	var cle := type + "/" + role
	if _cache.has(cle):
		return _cache[cle]
	var t0: Dictionary = TYPES[type]
	var n := nombre_carres(type)
	var base: Dictionary = t0
	if t0.has("mixte") and role != "":
		base = TYPES[t0.mixte[role]]
	var t := base.duplicate(true)
	t.erase("mixte")
	t["cle"] = type
	t["role"] = role
	t["nom"] = t0.nom
	t["n"] = n
	t["k"] = t0.k
	t["moral"] = t0.moral
	t["vitesse"] = t0.vitesse
	t["rotation"] = t0.rotation
	t["hommes_carre"] = hommes_regiment(type) / float(n)
	t["mixte"] = t0.has("mixte")
	t["piques"] = bool(t.get("piques", false))
	t["foret"] = bool(t.get("foret", false))
	t["dragons"] = bool(t.get("dragons", false))
	t["caracole"] = bool(t.get("caracole", false))
	t["tir"] = t.get("tir", null)
	t["cavalerie"] = t.genre == "cav" or t.genre == "lcav"
	t["doctrine"] = DOCTRINE.get(type, "")
	t["cohesion"] = float(COHESION.get(type, 50))
	var arme := "" if t.tir == null else String(t.tir.arme)
	t["arme_a_feu"] = arme != "" and arme != "arc"
	# Réglages Pike & Shot (bloc 035) : tous ces types, sauf les chevau-légers
	# qui n'ont aucun des champs qui les marquent (bizarrerie 6 du cahier).
	t["ps"] = t.arme_a_feu or t.piques or t.genre == "art" or t.foret or t.caracole or t.dragons or t.mixte
	_cache[cle] = t
	return t

# Place de chaque carré dans le régiment : [colonne, rang] (rang 0 devant, -1 derrière).
static func places(type: String) -> Array:
	var n := nombre_carres(type)
	var p := []
	if n == 10:
		for r in [0, -1]:
			for c in COLONNES:
				p.append([c, r])
	else:
		var art: bool = TYPES[type].genre == "art"
		for k in n:
			p.append([(k - (n - 1) / 2.0) * (1.7 if art else 1.0), 0])
	return p
