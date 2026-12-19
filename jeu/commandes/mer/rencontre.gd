extends RefCounted

# Répondre au conseil d'une rencontre en mer : {rencontre, choix} ; choix « canon » (bordées),
# « abord » (abordage), « prudent » (combat prudent) ou « fuir » (se dérober, ou laisser filer
# quand c'est notre flotte qui a engagé).

const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const CHOIX := ["canon", "abord", "prudent", "fuir"]

static func _rencontre(monde, id) -> Dictionary:
	for r in Combat.rencontres(monde):
		if r.id == id:
			return r
	return {}

static func _camp(monde, joueur: String, r: Dictionary) -> String:
	for id in [r.a, r.b]:
		var f := Mer.flotte(monde, id)
		if not f.is_empty() and Combat.humain(monde, f.camp) \
				and monde.DOMAINES["troupes"].commande_par(monde, joueur, f.camp):
			return f.camp
	return ""

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("rencontre") is String and d.get("choix") is String):
		return Mer.TEXTES.mal_formee
	if not d.choix in CHOIX:
		return Combat.TEXTES.choix_inconnu
	var r := _rencontre(monde, d.rencontre)
	if r.is_empty():
		return Combat.TEXTES.rencontre_inconnue
	if _camp(monde, c.joueur, r) == "":
		return Combat.TEXTES.pas_votre_rencontre
	return ""

static func executer(monde, c) -> void:
	var r := _rencontre(monde, c.donnees.rencontre)
	Combat.decider(monde, c.donnees.rencontre, c.donnees.choix, _camp(monde, c.joueur, r))
