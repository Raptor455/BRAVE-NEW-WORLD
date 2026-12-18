extends RefCounted

# Fonder un poste sur un site libre à portée : {armee, site}. 120 or pris au camp de
# l'armée ; 60 habitants, 150 de plus sur le site (bloc 160, etFound ; zones : cahier).

const Commun = preload("res://commandes/colonisation/commun.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")

static func refus(monde, c):
	var r := Commun.refus_armee(monde, c)
	if r != "":
		return r
	if not c.donnees.get("site") is String:
		return "Commande mal formée"
	var a_portee := false
	for s in Colonisation.sites_a_portee(monde, c.donnees.armee):
		a_portee = a_portee or s.id == c.donnees.site
	if not a_portee:
		return "Ce site n'est pas libre à moins de %d km" % int(Colonisation.PORTEE)
	var camp: String = Troupes.armee(monde, c.donnees.armee).camp
	var pourquoi := Colonisation.raison_fonder(monde, camp, c.donnees.site)
	if pourquoi != "":
		return "On ne peut pas fonder ici : %s" % pourquoi
	if Economie.caisse(monde, camp) < Colonisation.Regles.POSTE.or:
		return "Il faut %d or" % Colonisation.Regles.POSTE.or
	return ""

static func executer(monde, c) -> void:
	var camp: String = Troupes.armee(monde, c.donnees.armee).camp
	if Economie.payer(monde, camp, Colonisation.Regles.POSTE.or):
		Colonisation.fonder(monde, camp, c.donnees.site)
