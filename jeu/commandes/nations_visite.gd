extends RefCounted

# Envoyer un émissaire à une nation, ou la rencontrer en personne : {nation, mode}
# (mode « emissaire » de loin, « rencontre » à moins de 60 km d'un de ses villages),
# au nom de sa compagnie ou de sa couronne.

const Nations = preload("res://simulation/nations.gd")
const Commun = preload("res://commandes/nations_commun.gd")

static func refus(monde, c):
	if not (c.donnees.get("nation") is String and c.donnees.get("mode") is String):
		return Nations.TEXTES.mal_formee
	var id := Commun.camp(monde, c.joueur)
	return Nations.refus_visite(monde, id, c.donnees, Commun.ici(monde, id))

static func executer(monde, c) -> void:
	Nations.visiter(monde, Commun.camp(monde, c.joueur), c.donnees)
