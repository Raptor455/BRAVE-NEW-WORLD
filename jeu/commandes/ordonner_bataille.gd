extends RefCounted

# Donner un ordre dans une bataille en cours : {armee, ordre, regs, ...}.
# armee : une armée du joueur dans cette bataille ; regs : rangs des premiers
# carrés des régiments visés ; le reste dépend de l'ordre (bataille_ordres.gd) :
# marche {x, y, forme?}, attaque {cible}, formation {forme}, tenue {mode},
# feu {mode}, commandement {mode : « joueur » ou « auto »}, halte, herisson,
# creuser, caracole.

const Bataille = preload("res://simulation/bataille.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Textes = preload("res://simulation/bataille_textes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("ordre") is String and d.get("regs", []) is Array):
		return Textes.ORDRE_INCONNU
	var inst := Bataille.de_l_armee(monde, d.armee)
	if inst.is_empty():
		return Textes.PAS_EN_BATAILLE
	if not Troupes.commande_par(monde, c.joueur, str(Troupes.armee(monde, d.armee).get("camp", ""))):
		return Textes.PAS_A_VOUS
	return Ordres.refus(inst, Ordres.camp_de(inst, d.armee), d)

static func executer(monde, c) -> void:
	var inst := Bataille.de_l_armee(monde, c.donnees.armee)
	inst["vu_tick"] = int(monde.tick)
	Ordres.executer(inst, Ordres.camp_de(inst, c.donnees.armee), c.donnees)
