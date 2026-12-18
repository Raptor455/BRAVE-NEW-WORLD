extends RefCounted

# Signer une offre du lieu ou d'un général proche : {offre: clé de l'offre}.
# Un seul contrat à la fois ; l'offre doit être encore proposée à ce pas.

const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	if not c.donnees.get("offre") is String:
		return "Commande mal formée"
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	if not Compagnie.fiche(monde, id).contrat.is_empty():
		return "Un seul contrat à la fois"
	if not Compagnie.offres(monde, id).any(func(o): return o.cle == c.donnees.offre):
		return "Cette offre n'est plus proposée"
	return ""

static func executer(monde, c) -> void:
	Compagnie.signer(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees.offre)
