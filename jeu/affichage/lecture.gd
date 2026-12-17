extends RefCounted

# Lecture de l'état pour l'affichage. Rien ici n'écrit dans le monde :
# ces fonctions rendent des copies prêtes à dessiner.
#
# Positions : coordonnées de la carte « nord en haut » de terrain.gd,
# centrées sur Paris (x vers l'est, y vers le sud, en unités de la carte).
# Les lieux viennent des données de 1607 en lecture seule, en attendant
# les fonctions du domaine carte (carte.lieu) qui les remplaceront.

const FICHIERS_LIEUX := ["res://donnees/1607/lieux.json", "res://donnees/1607/localites.json"]
const Temps = preload("res://simulation/temps.gd")
const Calendrier = preload("res://calendrier.gd")
const Horloge = preload("res://simulation/horloge.gd")

static var _lieux := {}

# Même projection que geographie.gd (nord) : degrés vers la carte.
static func vers_carte(lon: float, lat: float) -> Vector2:
	return Vector2((lon - 2.35) * 90.0, (48.86 - lat) * 111.195)

static func lieux() -> Dictionary:
	if _lieux.is_empty():
		for chemin in FICHIERS_LIEUX:
			var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
			if not d is Dictionary:
				continue
			for l in d.get("lieux", []):
				# lieux.json fait foi pour un lieu présent dans les deux fichiers.
				if not _lieux.has(l.id):
					_lieux[l.id] = {"nom": l.nom, "p": vers_carte(l.lon, l.lat)}
	return _lieux

static func lieu(id: String) -> Dictionary:
	return lieux().get(id, {})

# Compagnies du monde, où que le domaine les range (monde.compagnies
# aujourd'hui, etat.compagnie quand le domaine sera branché).
static func compagnies(monde) -> Dictionary:
	var toutes := {}
	if "compagnies" in monde:
		toutes.merge(monde.compagnies)
	var dom = monde.etat.get("compagnie", {})
	if dom is Dictionary and dom.get("compagnies") is Dictionary:
		toutes.merge(dom.compagnies)
	return toutes

static func compagnie_du_joueur(monde, joueur: String) -> Dictionary:
	var toutes := compagnies(monde)
	for id in toutes:
		if toutes[id].get("joueur", "") == joueur:
			var c: Dictionary = toutes[id].duplicate(true)
			c["id"] = id
			return c
	return {}

# Pions à dessiner : un par compagnie, à la position de son lieu.
# Les armées s'ajouteront quand le domaine troupes sera branché.
static func pions(monde) -> Array:
	var liste := []
	var toutes := compagnies(monde)
	var ids := toutes.keys()
	ids.sort()
	for id in ids:
		var c: Dictionary = toutes[id]
		var l := lieu(str(c.get("lieu", "")))
		if l.is_empty():
			continue
		var couleurs: Array = c.get("couleurs", ["#808080", "#ffffff"])
		liste.append({
			"id": id, "genre": "compagnie", "nom": str(c.get("nom", id)),
			"p": l.p, "lieu": l.nom, "joueur": str(c.get("joueur", "")),
			"fond": Color(couleurs[0]), "bord": Color(couleurs[1]),
		})
	return liste

static func _a_fonction(script: Script, nom: String) -> bool:
	for m in script.get_script_method_list():
		if m.name == nom:
			return true
	return false

# Date en texte : celle du domaine temps dès qu'il la fournit,
# sinon le calendrier de l'ancien jeu (douze mois de trente jours).
static func date(monde) -> String:
	var temps: Script = Temps
	if _a_fonction(temps, "date_texte"):
		return temps.call("date_texte", monde)
	return Calendrier.date(Horloge.jour(monde.tick))
