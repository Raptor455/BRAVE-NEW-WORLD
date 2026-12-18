extends RefCounted

# Expédier maintenant : {lieu}, un port d'Amérique du joueur charge tout son magasin
# sur un navire pour l'Europe, sans attendre le seuil du mois (bloc 132, data-cmexp).

const Commerce = preload("res://simulation/commerce.gd")
const Commun = preload("res://commandes/commerce/commun.gd")

static func refus(monde, c):
	return Commerce.refus_expedier(monde, Commun.camp(monde, c.joueur), c.donnees)

static func executer(monde, c) -> void:
	Commerce.expedier(monde, c.donnees)
