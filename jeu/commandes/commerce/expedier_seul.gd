extends RefCounted

# Expédier seul : {lieu, seul} ; faux, le port n'envoie plus de navire de lui-même
# chaque mois, il attend « Expédier maintenant » (bloc 132, data-cmoff).

const Commerce = preload("res://simulation/commerce.gd")
const Commun = preload("res://commandes/commerce/commun.gd")

static func refus(monde, c):
	return Commerce.refus_seul(monde, Commun.camp(monde, c.joueur), c.donnees)

static func executer(monde, c) -> void:
	Commerce.expedier_seul(monde, c.donnees, Commun.camp(monde, c.joueur))
