extends RefCounted

# Maîtres des provinces pour la carte politique (couleurs et traits de frontière),
# comme l'ancien jeu les recevait du moteur à chaque prise (campagne.gd, synchro.cjs) :
# - la province d'une ville prise ou cédée prend la couleur de son nouveau maître ;
# - une province encore inconnue du joueur n'a pas de maître (ni couleur, ni frontière,
#   ni nom de pays) : la terra incognita reste vierge.
# Rien ici n'écrit dans le monde.

const Carte = preload("res://simulation/carte.gd")

# Maître d'un lieu aujourd'hui, ou "" s'il n'a pas changé depuis 1607 :
# une place prise (domaine des sièges) ou un lieu cédé (traité, domaine carte).
# Même ordre que lecture_lieux.gd (Sieges.maitre d'abord). Tant que sieges.gd n'écrit pas
# aussi dans carte.proprietaires, une place prise puis cédée garde la couleur de la prise.
static func maitre_actuel(monde, id: String) -> String:
	if monde == null:
		return ""
	var pris = monde.etat.get("sieges", {}).get("maitres", {}).get(id)
	if pris != null:
		return String(pris)
	var cede := String(monde.etat.get("carte", {}).get("proprietaires", {}).get(id, ""))
	var l := Carte.lieu(id)
	var origine := String(l.get("maitre", l.get("pays", "")))
	return cede if cede != "" and cede != origine else ""

# Liste des maîtres par numéro de province, à donner à geographie.frontieres().
# base : maîtres de 1607 (reperes.json, proprietaires) ; cites : [{i, id, km}] ;
# revele : Callable(Vector2 km) -> bool, ou un Callable vide pour tout montrer.
# Comme l'ancien moteur (simulation.cjs, decouvrir ; synchro.cjs:189), une province est
# connue si sa ville l'est : une côte reconnue dont la ville est inconnue reste vierge.
static func liste(monde, base: Array, cites: Array, revele: Callable) -> Array:
	var l := base.duplicate()
	for n in cites:
		var i := int(n.i)
		if i < 0 or i >= l.size():
			continue
		if revele.is_valid() and n.has("km") and not revele.call(Vector2(n.km[0], n.km[1])):
			l[i] = null
			continue
		var m := maitre_actuel(monde, String(n.id))
		if m != "":
			l[i] = m
	return l

# Change quand une place change de mains ou qu'un lieu est cédé.
static func revision(monde) -> int:
	if monde == null:
		return 0
	return hash([monde.etat.get("sieges", {}).get("maitres", {}), monde.etat.get("carte", {}).get("proprietaires", {})])
