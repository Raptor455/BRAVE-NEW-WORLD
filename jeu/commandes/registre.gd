extends RefCounted

# Liste des commandes connues. Fichier tenu par l'intégration ; les types
# eux-mêmes sont déclarés dans commandes/<domaine>.gd. Chaque script de commande
# déclare deux fonctions statiques :
#   refus(monde, commande)              "" si l'ordre est valable, sinon la raison
#                                       (sans type de retour : si elle plante sur
#                                       un ordre mal formé, elle rend null = refus)
#   executer(monde, commande) -> void  change l'état du monde

# Un fichier de commandes par domaine : chaque chantier n'édite que le sien.
const PAR_DOMAINE := [
	preload("res://commandes/depart.gd"),
	preload("res://commandes/temps.gd"),
	preload("res://commandes/carte.gd"),
	preload("res://commandes/diplomatie.gd"),
	preload("res://commandes/ia.gd"),
	preload("res://commandes/troupes.gd"),
	preload("res://commandes/marche.gd"),
	preload("res://commandes/mer.gd"),
	preload("res://commandes/ravitaillement.gd"),
	preload("res://commandes/lignes.gd"),
	preload("res://commandes/economie.gd"),
	preload("res://commandes/commerce.gd"),
	preload("res://commandes/couronne.gd"),
	preload("res://commandes/compagnie.gd"),
	preload("res://commandes/libres.gd"),
	preload("res://commandes/camp.gd"),
	preload("res://commandes/colonisation.gd"),
	preload("res://commandes/nations.gd"),
	preload("res://commandes/sieges.gd"),
	preload("res://commandes/controle.gd"),
	preload("res://commandes/bataille.gd"),
	preload("res://commandes/buts.gd"),
	preload("res://commandes/quebec.gd"),
]

static func regle(type: String):
	for d in PAR_DOMAINE:
		if d.TYPES.has(type):
			return d.TYPES[type]
	return null

static func connait(type: String) -> bool:
	return regle(type) != null

# Vérifie puis exécute. Retourne "" si appliquée, sinon la raison du refus ;
# un ordre refusé ne change rien à l'état.
static func appliquer(monde, c) -> String:
	monde.DOMAINES["carte"].synchroniser(monde)   # lieux nés en cours de partie (carte.gd)
	var r = regle(c.type)
	if r == null:
		return "Commande inconnue : %s" % c.type
	var refus = r.refus(monde, c)
	if not refus is String:
		return "Commande mal formée"
	if refus == "":
		r.executer(monde, c)
	return refus
