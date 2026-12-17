extends RefCounted

# Un ordre, du joueur ou de l'IA, sous forme de données sérialisables :
# il peut être sauvegardé, rejoué ou envoyé à la partie qui fait foi.
# Le type renvoie à une règle déclarée dans registre.gd.

var type := ""
var joueur := ""       # qui donne l'ordre (identifiant de joueur ou d'IA)
var tick := 0          # pas où l'ordre s'applique
var donnees := {}      # paramètres propres au type, en texte ou en nombres

static func creer(type_: String, joueur_: String, tick_: int, donnees_: Dictionary = {}) -> RefCounted:
	var c = load("res://commandes/commande.gd").new()
	c.type = type_
	c.joueur = joueur_
	c.tick = tick_
	c.donnees = donnees_.duplicate(true)
	return c

func vers_dict() -> Dictionary:
	return {"type": type, "joueur": joueur, "tick": tick, "donnees": donnees.duplicate(true)}

# Relit une commande venue d'une sauvegarde ou du réseau. Retourne "" ou le refus.
func charger(d) -> String:
	if not d is Dictionary or not (d.get("type") is String and d.get("joueur") is String
			and (d.get("tick") is int or d.get("tick") is float) and d.get("donnees") is Dictionary):
		return "Commande mal formée"
	type = d.type
	joueur = d.joueur
	tick = int(d.tick)
	donnees = d.donnees.duplicate(true)
	return ""
