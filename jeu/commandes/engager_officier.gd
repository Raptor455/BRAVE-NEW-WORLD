extends RefCounted

# Engager un officier en ville : {officier: « quartier », « secretaire » ou « lieutenant »}.
# Un poste, puis deux à 4 de renom, trois à 8 ; fermé 14 jours après un départ.

const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/compagnie_regles.gd")
const Marche = preload("res://simulation/marche.gd")
const Temps = preload("res://simulation/temps.gd")

static func refus(monde, c):
	var cle = c.donnees.get("officier")
	if not (cle is String and Regles.OFFICIERS.has(cle)):
		return "Officier inconnu"
	var id := Compagnie.de_joueur(monde, c.joueur)
	if id == "":
		return "Vous n'avez pas de compagnie"
	var f := Compagnie.fiche(monde, id)
	if Marche.lieu(monde, f.armee) == "":
		return "Faites halte dans une ville pour engager un officier"
	if f.officiers.any(func(o): return o[0] == cle):
		return "Cet officier sert déjà la compagnie"
	if f.officiers.size() >= Regles.postes(f.renom):
		return "Aucun poste libre : le renom en ouvre d'autres"
	if f.attente > Temps.jour(monde):
		return "Aucun officier ne se présente avant quelques jours"
	if f.or < Regles.OFFICIERS[cle].prix:
		return "Il faut %d or" % Regles.OFFICIERS[cle].prix
	return ""

static func executer(monde, c) -> void:
	Compagnie.engager(monde, Compagnie.de_joueur(monde, c.joueur), c.donnees.officier)
