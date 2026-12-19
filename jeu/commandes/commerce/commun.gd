extends RefCounted

# Au nom de qui part un ordre de commerce : la couronne que tient le joueur (mode
# pays), la couronne de l'ordinateur (« ia:esp »), sinon le joueur lui-même.

const Couronne = preload("res://simulation/couronne.gd")

static func camp(monde, joueur: String) -> String:
	var p := Couronne.puissance_du_joueur(monde, joueur)
	if p != "":
		return p
	if joueur.begins_with("ia:"):
		var c := joueur.substr(3)
		# L'ordinateur n'agit que pour une couronne qu'aucun joueur ne tient.
		return c if not Couronne.ROYAUMES.has(c) or Couronne.maitre(monde, c) == Couronne.IA else ""
	return joueur
