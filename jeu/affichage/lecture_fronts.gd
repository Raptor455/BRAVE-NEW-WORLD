extends RefCounted

# Lecture des fronts d'un pays (volet Fronts de la V250, fronts220.gd et ligne230.gd) :
# relais reliés à un chef-lieu ouvert, lieux isolés, lieux occupés ou assiégés,
# relais dont la prise isolerait le plus de lieux, chemin de ravitaillement d'un
# lieu et fort en appui (rempart). La règle est Lignes.reseau (simulation/lignes.gd) ;
# ce module ne fait que lui donner la carte du jour. Lecture seule, gardée par jour.

const Lignes = preload("res://simulation/lignes.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const LL = preload("res://affichage/lecture_lieu.gd")
const Lecture = preload("res://affichage/lecture.gd")

static var _cache := {}

# Pays dont le joueur suit les fronts : le sien, ou celui qui emploie sa compagnie.
static func pays_du_joueur(monde, joueur: String, mode: String) -> String:
	return LL.employeur(monde, Lecture.camp_du_joueur(monde, joueur, mode))

# Lieux du pays : ceux qu'il tient aujourd'hui, et ceux de 1607 qu'un ennemi en guerre
# occupe (un lieu cédé par traité n'est plus un front). Sans les sites à fonder.
static func _lieux(monde, camp: String) -> Array:
	var r := []
	var D = monde.DOMAINES["diplomatie"]
	for id in Carte.ids():
		var m := Carte.proprietaire(monde, id)
		if m == camp or (m != "" and Carte.lieu(id).get("pays", "") == camp and D.en_guerre_de(monde, camp, m)):
			r.append(id)
	return r

# {id: {relie, source, ligne, front, impact, priorite, rempart, ferme, attaque}}.
static func reseau(monde, camp: String) -> Dictionary:
	if monde == null or camp == "":
		return {}
	var vite := [monde.get_instance_id(), camp, monde.tick]
	if _cache.get("vite") == vite:
		return _cache["infos"]
	var cle := [monde.get_instance_id(), camp, floori(Temps.jour(monde)), _empreinte(monde)]
	if _cache.get("cle") == cle:
		_cache["vite"] = vite
		return _cache["infos"]
	var ordre := _lieux(monde, camp)
	var dedans := {}
	for id in ordre:
		dedans[id] = true
	var voisins := {}
	var fermes := {}
	var attaques := {}
	var chefs := {}
	var forts := {}
	for id in ordre:
		voisins[id] = Carte.voisins(id).filter(func(v): return dedans.has(v))
		var l := Carte.lieu(id)
		var s: Dictionary = monde.DOMAINES["sieges"].siege(monde, id)
		if not s.is_empty() and s.get("camp", "") != camp:
			attaques[id] = String(s.get("camp", ""))
		if Carte.proprietaire(monde, id) != camp or attaques.has(id):
			fermes[id] = true
		if l.get("localite", "") == "chef":
			chefs[id] = true
		if float(l.get("fort", 0)) > 0.0 or l.get("genre", "") == "f":
			forts[id] = true
	var sources := ordre.filter(func(id): return chefs.has(id) and not fermes.has(id))
	var infos := Lignes.reseau(voisins, ordre, sources, fermes, chefs, forts)
	for id in infos:
		infos[id]["ferme"] = fermes.has(id) and not attaques.has(id)
		infos[id]["attaque"] = attaques.get(id, "")
	_cache = {"vite": vite, "cle": cle, "infos": infos, "coupures": _coupures(infos)}
	return infos

# Clé du dernier calcul (jour et maîtres) : le calque ne redessine que si elle change.
static func version(monde, camp: String) -> Array:
	reseau(monde, camp)
	return _cache.get("cle", [])

static func _empreinte(monde) -> int:
	return hash([monde.etat["carte"]["proprietaires"], monde.etat.get("sieges", {}).get("places", {}).keys(),
		monde.etat["diplomatie"]["relations"]])

# Ce que montre le volet : alertes (occupés, assiégés, par priorité), relais
# sensibles (par lieux exposés), lieux coupés, et les comptes.
static func resume(monde, camp: String) -> Dictionary:
	var infos := reseau(monde, camp)
	var r := {"alertes": [], "sensibles": [], "coupes": [], "relies": 0, "isoles": 0}
	for id in infos:
		var d: Dictionary = infos[id]
		if d.ferme or d.attaque != "":
			r.alertes.append(id)
		elif d.relie:
			r.relies += 1
			if d.impact > 0:
				r.sensibles.append(id)
		else:
			r.isoles += 1
			r.coupes.append(id)
	r.alertes.sort_custom(func(x, y): return infos[x].priorite > infos[y].priorite or (infos[x].priorite == infos[y].priorite and x < y))
	r.sensibles.sort_custom(func(x, y): return infos[x].impact > infos[y].impact or (infos[x].impact == infos[y].impact and x < y))
	return r

# Paires de lieux voisins de part et d'autre d'un front (l'un fermé, l'autre non).
static func coupures(monde, camp: String) -> Array:
	reseau(monde, camp)
	return _cache.get("coupures", [])

static func _coupures(infos: Dictionary) -> Array:
	var r := []
	for id in infos:
		var d: Dictionary = infos[id]
		if not d.front:
			continue
		var g: bool = d.ferme or d.attaque != ""
		for v in Carte.voisins(id):
			if id < v and infos.has(v):
				var e: Dictionary = infos[v]
				if g != (e.ferme or e.attaque != ""):
					r.append([id, v])
	return r
