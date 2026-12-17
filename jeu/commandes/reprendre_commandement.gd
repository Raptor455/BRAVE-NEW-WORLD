extends RefCounted

# Retirer sa mission au général : {armee}. Le joueur reprend la main.

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("armee") is String:
		return "Commande mal formée"
	var m = monde.etat.ia.missions.get(d.armee)
	if not m is Dictionary or m.get("joueur", "") != c.joueur:
		return "Aucune mission à suspendre"
	return ""

static func executer(monde, c) -> void:
	monde.etat.ia.missions.erase(c.donnees.armee)
