extends RefCounted

# Confier une mission au général d'une armée : {armee, action, region}.
# action : defendre, reprendre, rouvrir (les lignes) ou seine (tenir le fleuve).
# Le général choisit chaque jour sa cible (simulation/ia_missions.gd).
# L'armée doit être au joueur, en campagne, hors combat ; la région, l'une de lieux.json.

const Missions = preload("res://simulation/ia_missions.gd")
const Execution = preload("res://simulation/missions.gd")
const Troupes = preload("res://simulation/troupes.gd")
const REGION_MAX := 40

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("action") is String and d.get("region") is String):
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty() or a.place or not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Commandement indisponible"
	if not d.action in Execution.ACTIONS_JOUEUR or d.region.length() > REGION_MAX \
			or not Execution.regions().has(d.region):
		return "Objectif de campagne inconnu"
	if a.mutinee or monde.DOMAINES["bataille"].engagee(monde, d.armee):
		return "Armée indisponible"
	var avant = monde.etat.ia.missions.get(d.armee)
	if avant is Dictionary and avant.get("joueur", "") != c.joueur:
		return "Commandement indisponible"
	return ""

static func executer(monde, c) -> void:
	var missions: Dictionary = monde.etat.ia.missions
	var avant: Dictionary = missions.get(c.donnees.armee, {})
	missions[c.donnees.armee] = {"action": c.donnees.action, "region": c.donnees.region,
		"cible": avant.get("cible", ""), "etat": "", "raison": "", "joueur": c.joueur}
