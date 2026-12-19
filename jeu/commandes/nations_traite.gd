extends RefCounted

# Proposer un traité à une nation : {nation, clause, or?} (commerce, frontiere, alliance,
# cadeaux {or}, cession, monopole), au nom de sa compagnie ou de sa couronne.
# La nation accepte si son attitude envers le camp le permet.

const Nations = preload("res://simulation/nations.gd")
const Commun = preload("res://commandes/nations_commun.gd")

static func refus(monde, c):
	if not (c.donnees.get("nation") is String and c.donnees.get("clause") is String):
		return Nations.TEXTES.mal_formee
	return Nations.refus_traite(monde, Commun.camp(monde, c.joueur), c.donnees)

static func executer(monde, c) -> void:
	Nations.signer(monde, Commun.camp(monde, c.joueur), c.donnees)
