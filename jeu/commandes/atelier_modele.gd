extends RefCounted

# Atelier des régiments : enregistrer un modèle {camp, tenue, id?} (id : remplacer ce modèle)
# (remplacer : l'ancien est retiré, un nouvel id est créé) ou le retirer du registre {camp, id, retirer: true}. Réservé aux couronnes.

const Troupes = preload("res://simulation/troupes.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not d.get("camp") is String or not (d.get("id", "") is String):
		return "Commande mal formée"
	if not Troupes.commande_par(monde, c.joueur, d.camp):
		return "Ce camp n'est pas le vôtre"
	if not Compagnie.fiche(monde, d.camp).is_empty():
		return Atelier.TEXTES["compagnie"]
	var id: String = d.get("id", "")
	var m := Atelier.modele(monde, id) if id != "" else {}
	if id != "" and (str(m.get("camp", "")) != d.camp or m.get("retire", false)):
		return Atelier.TEXTES["inconnu"]
	if d.get("retirer", false):
		return "" if id != "" else Atelier.TEXTES["inconnu"]
	if not d.get("tenue") is Dictionary:
		return "Commande mal formée"
	if id == "" and Atelier.modeles(monde, d.camp).size() >= Atelier.MODELES_MAX:
		return Atelier.TEXTES["plein"]
	if Atelier.nom_pris(monde, d.camp, Atelier.nom_de(d.tenue), id):
		return Atelier.TEXTES["nom"]
	return Atelier.refus_modele(d.camp, d.tenue)

static func executer(monde, c) -> void:
	var d: Dictionary = c.donnees
	if d.get("retirer", false):
		Atelier.retirer(monde, d.id)
	else:
		Atelier.enregistrer(monde, d.camp, d.tenue, d.get("id", ""))
