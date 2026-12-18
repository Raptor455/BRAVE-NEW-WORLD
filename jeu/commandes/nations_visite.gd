extends RefCounted

# Envoyer un émissaire à une nation, ou la rencontrer en personne : {nation, mode}
# (mode « emissaire » de loin, « rencontre » à moins de 60 km d'un de ses villages).

const Nations = preload("res://simulation/nations.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	if not (c.donnees.get("nation") is String and c.donnees.get("mode") is String):
		return Nations.TEXTES.mal_formee
	var id := Compagnie.de_joueur(monde, c.joueur)
	return Nations.refus_visite(monde, id, c.donnees, Compagnie.ici(monde, id) if id != "" else "")

static func executer(monde, c) -> void:
	Nations.visiter(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees)
