extends RefCounted

# « Préparer un ravitaillement » pour une armée d'une couronne : {armee}.
# 8 + 2 or par régiment ; jusqu'à dix jours de vivres à la clôture suivante
# (simulation/intendance.gd).

const Intendance = preload("res://simulation/intendance.gd")

static func refus(monde, c):
	return Intendance.refus(monde, c.joueur, c.donnees)

static func executer(monde, c) -> void:
	Intendance.preparer_livraison(monde, c.donnees.armee)
