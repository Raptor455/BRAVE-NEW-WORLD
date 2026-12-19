extends RefCounted

# Lever un modèle de l'atelier dans une ville que l'on tient : {camp, lieu, modele}.
# Prix et délai suivent l'instruction (levée, réguliers, vétérans) ; cavalerie et vétérans
# demandent une ville, pas un bourg. Le régiment paraît avec le modèle et son moral de départ.

const Troupes = preload("res://simulation/troupes.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Economie = preload("res://simulation/economie.gd")
const Compagnie = preload("res://simulation/compagnie.gd")

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("camp") is String and d.get("lieu") is String and d.get("modele") is String):
		return "Commande mal formée"
	if not Troupes.commande_par(monde, c.joueur, d.camp):
		return "Ce camp n'est pas le vôtre"
	if not Compagnie.fiche(monde, d.camp).is_empty():
		return Atelier.TEXTES["compagnie"]
	var m := Atelier.modele(monde, d.modele)
	if m.is_empty() or str(m.camp) != d.camp or m.get("retire", false):
		return Atelier.TEXTES["inconnu"]
	return refus_lieu(monde, d.camp, d.lieu, m)

# Motif qui empêche la levée de ce modèle dans ce lieu, ou "" (aussi pour la liste des villes).
static func refus_lieu(monde, camp: String, lieu: String, m: Dictionary) -> String:
	var l := Troupes.Carte.lieu(lieu)
	if l.is_empty() or int(l.get("taille", 0)) < 1 or not Atelier.corps_du_camp(camp).has(str(m.base)):
		return Atelier.TEXTES["ville"]
	if Troupes.maitre(monde, lieu) != camp:
		return Atelier.TEXTES["tenue"]
	if not Troupes.levee(monde, lieu).is_empty():
		return Atelier.TEXTES["deja"]
	if int(l.get("taille", 0)) < 2 and Atelier.ville_requise(m):
		return Atelier.TEXTES["ville_requise"]
	var prix: int = Atelier.stats(m).prix
	if Economie.caisse(monde, camp) < prix:
		return "Pas assez d'or : %d or" % prix
	return ""

static func executer(monde, c) -> void:
	var d: Dictionary = c.donnees
	var s := Atelier.stats(Atelier.modele(monde, d.modele))
	Economie.payer(monde, d.camp, s.prix)
	Troupes.lancer_levee(monde, d.camp, d.lieu, str(Atelier.modele(monde, d.modele).base), d.modele)
