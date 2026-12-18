extends RefCounted

# Création de la compagnie du joueur : nom, deux couleurs, lieu de départ.
# Première commande du mode compagnie ; sert aussi d'exemple de commande.
# refus() vérifie les types avant tout : l'ordre peut venir d'un client non fiable.

const Compagnie = preload("res://simulation/compagnie.gd")
const Carte = preload("res://simulation/carte.gd")

const NOM_MAX := 40

static func refus(monde, c):
	var d: Dictionary = c.donnees
	if not (d.get("nom") is String and d.get("lieu") is String and d.get("couleurs") is Array):
		return "Commande mal formée"
	var nom: String = d.nom.strip_edges()
	if nom == "" or nom.length() > NOM_MAX:
		return "Le nom de la compagnie doit compter de 1 à %d lettres" % NOM_MAX
	if d.couleurs.size() != 2:
		return "Il faut deux couleurs"
	for k in d.couleurs:
		if not (k is String and Color.html_is_valid(k)):
			return "Couleur illisible : %s" % str(k)
	if d.lieu == "":
		return "Il faut un lieu de départ"
	if Carte.lieu(d.lieu).is_empty():
		return "Lieu inconnu : %s" % d.lieu
	if Compagnie.de_joueur(monde, c.joueur) != "":
		return "Ce joueur a déjà une compagnie"
	return ""

static func executer(monde, c) -> void:
	Compagnie.creer(monde, c.joueur, c.donnees.nom.strip_edges(),
		[c.donnees.couleurs[0], c.donnees.couleurs[1]], c.donnees.lieu)
