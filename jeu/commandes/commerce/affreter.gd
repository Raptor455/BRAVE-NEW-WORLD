extends RefCounted

# Affréter un convoi de l'Atlantique : {vers, mission, escorte} — un port d'Amérique de la
# couronne, mission « secours » (Greniers), « atelier » (Ateliers) ou « foire », escorte
# de trois vaisseaux ou non (bloc 153).

const Commerce = preload("res://simulation/commerce.gd")
const Commun = preload("res://commandes/commerce/commun.gd")

static func refus(monde, c):
	return Commerce.devis_atlantique(monde, Commun.camp(monde, c.joueur), c.donnees).erreur

static func executer(monde, c) -> void:
	Commerce.affreter(monde, Commun.camp(monde, c.joueur), c.donnees)
