extends RefCounted

# Confier une mission au général d'une armée : {armee, action, region}.
# action : defendre, reprendre, rouvrir (les lignes) ou seine (tenir le fleuve).
# Le général choisit chaque jour sa cible (simulation/ia_missions.gd).
# Temps 2 : vérifier que l'armée existe et appartient au joueur (registre des
# armées du domaine troupes), et qu'elle est à l'arrêt.

const Missions = preload("res://simulation/ia_missions.gd")
const REGION_MAX := 40

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("action") is String and d.get("region") is String):
		return "Commande mal formée"
	if d.armee == "":
		return "Commandement indisponible"
	if not d.action in Missions.ACTIONS or d.region == "" or d.region.length() > REGION_MAX \
			or (d.action == "seine") != (d.region == "seine"):
		return "Objectif de campagne inconnu"
	var avant = monde.etat.ia.missions.get(d.armee)
	if avant is Dictionary and avant.get("joueur", "") != c.joueur:
		return "Commandement indisponible"
	return ""

static func executer(monde, c) -> void:
	var missions: Dictionary = monde.etat.ia.missions
	var avant: Dictionary = missions.get(c.donnees.armee, {})
	missions[c.donnees.armee] = {"action": c.donnees.action, "region": c.donnees.region,
		"cible": avant.get("cible", ""), "etat": "", "raison": "", "joueur": c.joueur}
