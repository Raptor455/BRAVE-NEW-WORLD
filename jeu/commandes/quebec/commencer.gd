extends RefCounted

# Commencer la partie guidée Québec 1608 : {} sur une partie neuve de 1607.
# Le joueur prend la France en facile, au 3 juillet 1608 (bloc 167, qcStart).

const Quebec = preload("res://simulation/quebec.gd")
const HOTE := "j1"
const T := {
	"hote": "Seul l'hôte choisit la partie guidée",
	"engagee": "La partie guidée commence sur une partie neuve",
}

static func refus(monde, c):
	if c.joueur != HOTE:
		return T.hote
	if monde.tick > 0 or Quebec.actif(monde):
		return T.engagee
	return Quebec.refus_mettre_en_place(monde, c.joueur)

static func executer(monde, c) -> void:
	Quebec.mettre_en_place(monde, c.joueur)
