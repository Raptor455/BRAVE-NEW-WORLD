extends RefCounted

# Prendre une couronne (mode pays) : {puissance}. Le joueur en tient dès lors le
# gouvernement et la diplomatie ; une seule couronne par joueur.

const Couronne = preload("res://simulation/couronne.gd")
const T := {
	"inconnue": "Couronne inconnue",
	"tenue": "Cette couronne a déjà un maître",
	"deja": "Vous tenez déjà une couronne",
	"ordinateur": "L'ordinateur ne prend pas de couronne",
}

static func refus(monde, c):
	var p = c.donnees.get("puissance")
	if not p is String:
		return "Commande mal formée"
	if not Couronne.ROYAUMES.has(p):
		return T.inconnue
	if c.joueur == "" or c.joueur.begins_with(Couronne.IA):
		return T.ordinateur
	if Couronne.maitre(monde, p) != Couronne.IA:
		return T.tenue
	if Couronne.puissance_du_joueur(monde, c.joueur) != "":
		return T.deja
	return ""

static func executer(monde, c) -> void:
	Couronne.prendre(monde, c.joueur, c.donnees.puissance)
