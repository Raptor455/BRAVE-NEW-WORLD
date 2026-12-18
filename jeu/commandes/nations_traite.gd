extends RefCounted

# Proposer un traité à une nation : {nation, clause} (commerce, frontiere, alliance).
# La nation accepte si son attitude envers la compagnie le permet.

const Nations = preload("res://simulation/nations.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	if not (c.donnees.get("nation") is String and c.donnees.get("clause") is String):
		return Nations.TEXTES.mal_formee
	return Nations.refus_traite(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees)

static func executer(monde, c) -> void:
	Nations.signer(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees)
