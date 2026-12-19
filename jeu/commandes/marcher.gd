extends RefCounted

# Mettre une armée en marche vers un lieu : {armee, vers}, ou vers un point libre
# de la carte : {armee, x, y} en km. Le chemin est le plus court par terre ; il est
# refusé en mer, si la neige le ferme déjà, ou si l'armée se bat. « via » (facultatif) :
# une ville de son pays par où passer.

const Marche = preload("res://simulation/marche.gd")
const Bataille = preload("res://simulation/bataille.gd")
const TextesBataille = preload("res://simulation/bataille_textes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	var vers = _vers(d)
	if not d.get("armee") is String or vers == null:
		return Marche.TEXTES.mal_formee
	if d.has("via") and not d.via is String:
		return Marche.TEXTES.mal_formee
	var r = Marche.refus_marcher(monde, c.joueur, d.armee, vers, str(d.get("via", "")))
	if r == "" and Bataille.engagee(monde, d.armee):
		return TextesBataille.ENGAGEE
	return r

static func executer(monde, c) -> void:
	monde.DOMAINES["ia"].Missions.ordre_manuel(monde, c.donnees.armee)
	Marche.marcher(monde, c.donnees.armee, _vers(c.donnees), str(c.donnees.get("via", "")))
	monde.DOMAINES["troupes"].Garnison.viser(monde, c.donnees.armee, _vers(c.donnees))

# Le lieu visé, le point [x, y], ou null si la commande ne dit ni l'un ni l'autre.
static func _vers(d: Dictionary):
	if d.get("vers") is String:
		return d.vers
	var p := [d.get("x"), d.get("y")]
	return [float(p[0]), float(p[1])] if Marche._est_point(p) else null
