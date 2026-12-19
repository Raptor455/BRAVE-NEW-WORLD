extends RefCounted

# Acheter du matériel du génie : {armee}. 25 or les 10 unités, dans une ville de
# son camp, au calme, jusqu'à la capacité des chariots (simulation/genie.gd).

const Genie = preload("res://simulation/genie.gd")

static func refus(monde, c):
	return Genie.refus_achat(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Genie.acheter(monde, c.donnees.armee)
