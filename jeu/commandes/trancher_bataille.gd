extends RefCounted

# Trancher une bataille depuis le conseil de combat : {armee, issue}.
# issue « auto » : résolution immédiate et définitive (Bataille.resoudre_vite) ;
# issue « retraite » : le camp de l'armée renonce et se replie (Bataille.retraite).

const Bataille = preload("res://simulation/bataille.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Textes = preload("res://simulation/bataille_textes.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("armee") is String and d.get("issue") in ["auto", "retraite"]):
		return Textes.ISSUE_INCONNUE
	var inst := Bataille.de_l_armee(monde, d.armee)
	if inst.is_empty():
		return Textes.PAS_EN_BATAILLE
	if not Troupes.commande_par(monde, c.joueur, str(Troupes.armee(monde, d.armee).get("camp", ""))):
		return Textes.PAS_A_VOUS
	# trancher d'un coup ne se fait pas contre un autre joueur qui commande l'autre camp
	if d.issue == "auto":
		var autre := 1 - Ordres.camp_de(inst, d.armee)
		for aid in inst.ids[autre]:
			if not Troupes.ordinateur(monde, str(Troupes.armee(monde, aid).get("camp", ""))):
				return Textes.AUTRE_JOUEUR
	return ""

static func executer(monde, c) -> void:
	var inst := Bataille.de_l_armee(monde, c.donnees.armee)
	if c.donnees.issue == "auto":
		Bataille.resoudre_vite(monde, inst)
	else:
		Bataille.retraite(monde, inst, Ordres.camp_de(inst, c.donnees.armee))
