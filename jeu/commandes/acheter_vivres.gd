extends RefCounted

# Acheter jusqu'à 7 jours de vivres au marché de la ville où la compagnie fait halte
# (bloc 233, cfBuy), dans la limite de ce que portent ses bagages.

const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	if Compagnie.dispersee(monde, id):
		return "La compagnie est dispersée"
	if Compagnie.ici(monde, id) == "":
		return "Faites halte dans une ville pour acheter des vivres"
	if Compagnie.vivres_achetables(monde, id) <= 0.0:
		return "Les bagages sont pleins"
	if Compagnie.Economie.caisse(monde, id) < Compagnie.prix_vivres(monde, id):
		return "Il faut %d or" % Compagnie.prix_vivres(monde, id)
	return ""

static func executer(monde, c) -> void:
	Compagnie.acheter_vivres(monde, Compagnie.de_joueur(monde, c.joueur))
