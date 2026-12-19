extends RefCounted

# Donner la chasse à une flotte ennemie ou à une bande de pirates en mer : {flotte, cible} ;
# cible "" met fin à la poursuite.

const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("flotte") is String and d.get("cible") is String):
		return Mer.TEXTES.mal_formee
	var r := Mer.refus_flotte(monde, c.joueur, d.flotte)
	if r != "" or d.cible == "":
		return r
	var f := Mer.flotte(monde, d.flotte)
	var g := Combat._p(monde, d.cible)
	if g.is_empty():
		return Mer.TEXTES.inconnue
	if not Combat.hostiles(monde, f.camp, g.camp):
		return Combat.TEXTES.pas_en_guerre % g.nom
	if g.port != "":
		return Combat.TEXTES.au_port % g.nom
	return ""

static func executer(monde, c) -> void:
	var f := Mer.flotte(monde, c.donnees.flotte)
	Combat.poursuivre(monde, c.donnees.flotte, c.donnees.cible)
	if c.donnees.cible == "":
		f.chemin = []
	else:
		Mer._avis(monde, f.camp, Combat.TEXTES.chasse % [f.nom, Combat._p(monde, c.donnees.cible).nom])
