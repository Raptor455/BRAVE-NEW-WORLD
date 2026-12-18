extends RefCounted

# Choix de fin de partie : {puissance, choix}, choix parmi
#   conclure    cinq buts tenus : la partie est jugée tout de suite, sur un triomphe ;
#   poursuivre  on refuse l'offre et l'on attend la paix d'Utrecht ;
#   libre       après la fin, continuer sans échéance (l'écran de fin ne se rouvre plus).
# Conclure et poursuivre sont réservés au joueur de cette couronne ; continuer après la
# fin vaut pour tout joueur (en compagnie aussi). Le refus est celui de Buts.refus_choix.

const Buts = preload("res://simulation/buts.gd")
const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("choix") is String):
		return "Commande mal formée"
	if d.choix != "libre" and not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	return Buts.refus_choix(monde, d.puissance, d.choix)

static func executer(monde, c) -> void:
	Buts.choisir(monde, c.donnees.puissance, c.donnees.choix)
