extends RefCounted

# Une armée bâtit un fort là où elle se tient, ou élève le sien d'un niveau : {armee}
# (bloc 123). L'or est payé au départ ; le chantier s'arrête si l'armée bouge.

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")

static func refus(monde, c):
	var r := Commun.refus_armee(monde, c)
	if r != "":
		return r
	var pourquoi := Colonisation.raison_chantier(monde, c.donnees.armee)
	if pourquoi != "":
		return pourquoi
	var p := Colonisation.chantier_possible(monde, c.donnees.armee)
	var cout := Colonisation.cout_chantier(monde, c.donnees.armee, p.niveau, p.depuis)
	if Economie.caisse(monde, Troupes.armee(monde, c.donnees.armee).camp) < cout.or:
		return "Il faut %d or" % cout.or
	return ""

static func executer(monde, c) -> void:
	var p := Colonisation.chantier_possible(monde, c.donnees.armee)
	Colonisation.commencer_fort(monde, c.donnees.armee, p.niveau, p.depuis)
