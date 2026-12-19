extends RefCounted

# Missions confiées aux généraux, en partie (domaine « ia ») : chaque jour, le
# général d'une armée en mission choisit sa cible dans la région (règles pures de
# ia_missions.gd) et s'y met en marche ; une marche ou une halte ordonnée à la
# main met fin à la mission (commandes marcher et halte). Repris de
# outils/missions200.cjs (jour, decider, envoyer, reservations).
#
# monde.etat["ia"].missions : armée -> {action, region, cible, etat, raison, joueur}
# Régions : celles de lieux.json ; un lieu appartient à la région dont le centre
# est le plus proche.

const Regles = preload("res://simulation/ia_missions.gd")
const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")

const ACTIONS_JOUEUR := ["defendre", "reprendre", "rouvrir"]
const NOMS := {"defendre": "Défendre", "reprendre": "Reconquérir", "rouvrir": "Rétablir les lignes", "seine": "Seine"}

static var _regions := {}   # région -> [ids de lieux]

static func regions() -> Dictionary:
	if _regions.is_empty():
		var centres := []
		for r in Donnees.lire("lieux")["regions"]:
			centres.append([r["nom"], Carte.km(float(r["lon"]), float(r["lat"]))])
			_regions[r["nom"]] = []
		for l in Donnees.lire("lieux")["lieux"]:
			var f := Carte.lieu(l["id"])
			var meilleur := ""
			var d := INF
			for c in centres:
				var e := Vector2(f.x - c[1][0], f.y - c[1][1]).length()
				if e < d:
					d = e
					meilleur = c[0]
			_regions[meilleur].append(l["id"])
	return _regions

# Région d'un lieu ("" si aucune).
static func region_de(lieu: String) -> String:
	for r in regions():
		if lieu in regions()[r]:
			return r
	return ""

# Camp qui fait la guerre pour l'armée : la couronne qui emploie une compagnie.
static func cote(monde, camp: String) -> String:
	var c: Dictionary = monde.DOMAINES["compagnie"].fiche(monde, camp)
	return camp if c.is_empty() else String(c.contrat.get("pays", camp))

static func mission(monde, id: String) -> Dictionary:
	return monde.etat["ia"]["missions"].get(id, {})

# Fiches de lieux de la région, telles que les lit ia_missions.gd.
static func _lieux(monde, region: String, cote_: String) -> Array:
	var S = monde.DOMAINES["sieges"]
	var T = monde.DOMAINES["troupes"]
	var r := []
	for id in regions().get(region, []):
		var f := Carte.lieu(id)
		var pays: String = S.maitre(monde, id)
		var origine := String(f.get("maitre", ""))
		r.append({"id": id, "x": f.x, "y": f.y, "fort": f.get("genre", "") == "f" or int(f.get("taille", 0)) >= 2,
			"pont": false, "origine": origine, "pays": pays, "attaque": not S.siege(monde, id).is_empty(),
			"occupe": pays != origine, "garnison": S.garnison(monde, id), "priorite": 0, "impact": 0,
			"pression": 0, "souverain": "", "terre": true, "connu": true})
	return r

# Le jour : chaque armée en mission décide, puis marche vers sa cible ou s'arrête.
static func jour(monde) -> void:
	var missions: Dictionary = monde.etat["ia"]["missions"]
	var T = monde.DOMAINES["troupes"]
	var M = monde.DOMAINES["marche"]
	var vue: Dictionary = monde.DOMAINES["diplomatie"].vue(monde)
	for id in missions.keys():
		var a: Dictionary = T.armee(monde, id)
		if a.is_empty():
			missions.erase(id)
			continue
		var m: Dictionary = missions[id]
		var p: Array = M.position(monde, id)
		if p.is_empty():
			continue
		var cote_ := cote(monde, a["camp"])
		var engages := {}
		for autre in missions:
			var n: Dictionary = missions[autre]
			if autre != id and n.cible != "" and T.armee(monde, autre).get("camp", "") == a["camp"]:
				engages[n.cible] = engages.get(n.cible, 0.0) + T.effectif(monde, autre)
		var armee := {"puissance": cote_, "x": p[0], "y": p[1], "hommes": T.effectif(monde, id),
			"disponible": not a["mutinee"] and not monde.DOMAINES["bataille"].engagee(monde, id)}
		var lieux := _lieux(monde, m.region, cote_)
		var routes := {}
		for c in Regles.candidats(vue, armee, m, lieux, engages, false).slice(0, 3):
			routes[c.id] = not M._itineraire(monde, id, c.id).has("refus")
		var r := Regles.decider(vue, armee, m, lieux, engages, routes, false)
		m.cible = r.cible
		m.etat = r.etat
		m.raison = r.raison
		if r.etat == Regles.TEXTES.en_marche and M.destination(monde, id) != r.cible:
			M.marcher(monde, id, r.cible)
		elif r.cible == "" and M.en_marche(monde, id):
			M.halte(monde, id)

# Un ordre de marche ou de halte donné à la main reprend la main (AR-134).
static func ordre_manuel(monde, id: String) -> void:
	monde.etat["ia"]["missions"].erase(id)
