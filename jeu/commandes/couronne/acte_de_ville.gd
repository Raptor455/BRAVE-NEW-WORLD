extends RefCounted

# Signer un acte pour une ville de sa couronne : {puissance, lieu, action}.
# En Europe : accueil (refuge), ble (soupes), soins (lazaret) ; en Amérique :
# direct, assemblee, compagnie (institution), foire, amnistie. Le refus est celui de
# la règle (couronne_provinces.signer) ; un refus ne change rien.

const Couronne = preload("res://simulation/couronne.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("puissance") is String and d.get("lieu") is String and d.get("action") is String):
		return "Commande mal formée"
	if not Couronne.commande_par(monde, c.joueur, d.puissance):
		return "Cette couronne n'est pas la vôtre"
	if Couronne.Economie.maitre(monde, d.lieu) != d.puissance:
		return "Cette ville n'est pas à votre couronne"
	return Couronne.refus_acte_de_ville(monde, d.lieu, d.action)

static func executer(monde, c) -> void:
	Couronne.signer_acte_de_ville(monde, c.donnees.lieu, c.donnees.action)
