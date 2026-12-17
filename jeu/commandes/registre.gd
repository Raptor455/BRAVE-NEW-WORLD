extends RefCounted

# Liste des commandes connues. Fichier partagé : tenu par la session
# d'intégration (règle 4 de STUDIO/CHANTIERS.md). Chaque script de commande
# déclare deux fonctions statiques :
#   refus(monde, commande)              "" si l'ordre est valable, sinon la raison
#                                       (sans type de retour : si elle plante sur
#                                       un ordre mal formé, elle rend null = refus)
#   executer(monde, commande) -> void  change l'état du monde

const TYPES := {
	"creer_compagnie": preload("res://commandes/creer_compagnie.gd"),
}

static func connait(type: String) -> bool:
	return TYPES.has(type)

# Vérifie puis exécute. Retourne "" si appliquée, sinon la raison du refus ;
# un ordre refusé ne change rien à l'état.
static func appliquer(monde, c) -> String:
	var regle = TYPES.get(c.type)
	if regle == null:
		return "Commande inconnue : %s" % c.type
	var refus = regle.refus(monde, c)
	if not refus is String:
		return "Commande mal formée"
	if refus == "":
		regle.executer(monde, c)
	return refus
