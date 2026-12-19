extends RefCounted

# Lecture de l'ambiance de la carte (calque 35_ambiance.gd) : ce que voit et
# connaît le joueur, ses chariots de vivres sur les routes. Ne modifie jamais l'état.

const Lecture = preload("res://affichage/lecture.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Mer = preload("res://simulation/mer.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Lignes = preload("res://simulation/lignes.gd")
const Exploration = preload("res://simulation/exploration.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const MarcheOrdres = preload("res://simulation/marche_ordres.gd")
const Garnison = preload("res://simulation/garnison.gd")

# Portées de vision en km (VIS du bloc 018) ; au-delà de la portée, une bande
# de 40 % où l'on aperçoit encore (VIS.band).
const VUE := {"armee": 15.0, "cavalerie": 30.0, "ville": 8.0, "flotte": 25.0}
const BANDE := 1.4

# Camps dont le joueur partage la vue : le sien, et pour une compagnie la couronne
# qui l'emploie (ou, sans contrat, celle du lieu où elle a été levée).
static func camps_amis(monde, camp: String) -> Array:
	if camp == "":
		return []
	var r := [camp]
	var c: Dictionary = Compagnie.compagnies(monde).get(camp, {})
	if not c.is_empty():
		var patron := str(c.contrat.get("pays", "")) if not c.contrat.is_empty() else Sieges.maitre(monde, str(c.origine))
		if patron != "" and not r.has(patron):
			r.append(patron)
	return r

# Sources de vision : [{p (carte), r (portée), R (portée avec la bande)}].
static func sources(monde, camps: Array) -> Array:
	return sources_mobiles(monde, camps) + sources_lieux(monde, camps)

# Armées de campagne et flottes des camps amis.
static func sources_mobiles(monde, camps: Array) -> Array:
	var r := []
	var armees: Dictionary = Troupes.armees(monde)
	for id in armees:
		var a: Dictionary = armees[id]
		if not camps.has(str(a.camp)) or bool(a.get("place", false)):
			continue
		var p: Array = Marche.position(monde, id)
		if p.is_empty():
			continue
		var cav := 0
		for u in a.regiments:
			if str(Regles.type_de(str(u.type)).get("genre", "")).begins_with("cavalerie"):
				cav += 1
		_source(r, p[0], p[1], VUE.cavalerie if cav >= 2 else VUE.armee)
		# points reconnus par ses éclaireurs, vus quelques jours (marche_ordres.gd)
		for q in MarcheOrdres.reperes(monde, id):
			_source(r, q[0], q[1], MarcheOrdres.ECLAIREURS_PORTEE)
	var flottes: Dictionary = Mer.flottes(monde)
	for id in flottes:
		if camps.has(str(flottes[id].camp)):
			_source(r, flottes[id].x, flottes[id].y, VUE.flotte)
	return r

# Lieux tenus par les camps amis, et leurs patrouilles (garnison.gd).
static func sources_lieux(monde, camps: Array) -> Array:
	var r := []
	for id in Carte.ids():
		if camps.has(Sieges.maitre(monde, id)):
			var l := Carte.lieu(id)
			_source(r, l.x, l.y, VUE.ville + float(l.get("taille", 0)))
	var pat: Dictionary = monde.etat["troupes"].get("patrouilles", {})
	for id in pat:
		if camps.has(str(pat[id].camp)):
			for q in Garnison.positions(monde, id):
				_source(r, q[0], q[1], Garnison.PATROUILLE_VUE)
	return r

static func _source(r: Array, x: float, y: float, portee: float) -> void:
	r.append({"p": Lecture.depuis_km(x, y), "r": portee, "R": portee * BANDE})

# Cases reconnues depuis 1607 par les camps amis : {indice: 1} (grille de exploration.gd).
static func reconnues(monde, camps: Array) -> Dictionary:
	var r := {}
	for c in camps:
		r.merge(Exploration.cases(monde, c))
	return r

static var _durees := {}   # convoi -> jours de route

# Chariots de vivres des camps amis : [{id, p (carte), rations, origine}].
# Le convoi va du dépôt à l'armée en ligne droite, au pas de sa durée de route.
static func chariots(monde, camps: Array) -> Array:
	var r := []
	var convois: Dictionary = monde.etat.get("lignes", {}).get("convois", {})
	var jour := Temps.jour(monde)
	for id in convois:
		var c: Dictionary = convois[id]
		if not camps.has(str(c.camp)) or float(c.charge) <= 0.0:
			continue
		var depart: Dictionary = Carte.lieu(str(c.depot))
		var cible: Array = Marche.position(monde, str(c.armee))
		if depart.is_empty() or cible.is_empty():
			continue
		# Durée de route prise au premier relevé du convoi, puis gardée : le chariot
		# ne saute pas quand l'armée bouge. (Fonctions de lignes.gd ; un jour de
		# départ noté par la simulation dans le convoi les remplacerait.)
		if not _durees.has(id):
			_durees[id] = Lignes._trajet(str(c.depot), Lignes._ou(monde, str(c.armee)), Temps.saison(monde))
		var duree: float = _durees[id]
		var f := 1.0 - clampf((float(c.arrivee) - jour) / duree, 0.0, 1.0) if duree > 0.0 else 1.0
		r.append({"id": id, "p": Lecture.depuis_km(lerpf(depart.x, cible[0], f), lerpf(depart.y, cible[1], f)),
			"rations": roundi(float(c.charge)), "origine": str(depart.get("nom", c.depot))})
	return r
