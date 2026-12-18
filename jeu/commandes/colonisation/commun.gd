extends RefCounted

# Vérifications communes aux commandes de la colonisation.

const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")

# Refus pour un ordre donné à une armée : "" si l'armée est au joueur, arrêtée, en Amérique.
static func refus_armee(monde, c) -> String:
	var d: Dictionary = c.donnees
	if not d.get("armee") is String:
		return "Commande mal formée"
	var a := Troupes.armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not Troupes.commande_par(monde, c.joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	if monde.DOMAINES.has("mer") and monde.DOMAINES["mer"].a_bord(monde, d.armee) != "":
		return "Débarquez l'armée d'abord"
	var p: Array = monde.DOMAINES["marche"].position(monde, d.armee)
	if p.is_empty() or monde.DOMAINES["marche"].en_marche(monde, d.armee):
		return "Arrêtez la marche d'abord"
	if not Colonisation.en_amerique(p[0], p[1]):
		return "Rejoignez les terres américaines"
	return ""

# Refus pour un ordre donné sur un établissement : "" s'il dépend du joueur.
static func refus_etablissement(monde, c) -> String:
	var d: Dictionary = c.donnees
	if not d.get("etablissement") is String:
		return "Commande mal formée"
	var v := Colonisation.etablissement(monde, d.etablissement)
	if v.is_empty():
		return "Établissement inconnu"
	if not Troupes.commande_par(monde, c.joueur, v.camp):
		return "Ce village ne dépend pas de vous"
	if v.palier == "ville":
		return "C'est désormais une ville"
	return ""
