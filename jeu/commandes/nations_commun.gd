extends RefCounted

# Qui donne un ordre aux nations : la couronne que tient le joueur (mode pays),
# sinon sa compagnie ; et d'où il peut les rencontrer en personne.

const Couronne = preload("res://simulation/couronne.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Troupes = preload("res://simulation/troupes.gd")

static func camp(monde, joueur: String) -> String:
	var p := Couronne.puissance_du_joueur(monde, joueur)
	return p if p != "" else Compagnie.de_joueur(monde, joueur)

# Le lieu de la compagnie, ou ceux des armées de la couronne.
static func ici(monde, camp_: String):
	if camp_ == "":
		return ""
	if not Couronne.ROYAUMES.has(camp_):
		return Compagnie.ici(monde, camp_)
	var lieux := []
	for id in Troupes.armees(monde):
		if str(Troupes.armee(monde, id).get("camp", "")) == camp_:
			lieux.append(Troupes.ou_est(monde, id))
	return lieux
