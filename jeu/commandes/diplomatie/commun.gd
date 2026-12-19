extends RefCounted

# Vérifications communes aux commandes de diplomatie : {par, <autre>} sont deux
# couronnes différentes, et celui qui donne l'ordre parle au nom de « par ».

const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")

static func refus(monde, c, autre: String, avec_delai := false) -> String:
	var d: Dictionary = c.donnees
	if not (d.get("par") is String and d.get(autre) is String) or d.par == d[autre]:
		return T.MAL_FORMEE
	if not (D.COURONNES.has(d.par) and D.COURONNES.has(d[autre])):
		return T.COURONNE_INCONNUE
	var e: Dictionary = monde.etat.diplomatie
	if e.maitres.get(d.par, D.IA) != c.joueur:
		return T.PAS_VOTRE_COURONNE
	if avec_delai and e.delais.get(D.cle(d.par, d[autre]), -1) > e.jour:
		return T.ATTENDRE
	return ""

static func marquer_delai(e: Dictionary, a: String, b: String) -> void:
	e.delais[D.cle(a, b)] = e.jour + D.DELAI

static func _entier(v) -> bool:
	return (v is int) or (v is float and v == floorf(v))
