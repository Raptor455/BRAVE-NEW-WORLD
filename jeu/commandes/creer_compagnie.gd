extends RefCounted

# Création de la compagnie du joueur : nom, deux couleurs, lieu de départ.
# Première commande du mode compagnie ; sert aussi d'exemple de commande.
# refus() vérifie les types avant tout : l'ordre peut venir d'un client non fiable.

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
	for id in monde.compagnies:
		if monde.compagnies[id].joueur == c.joueur:
			return "Ce joueur a déjà une compagnie"
	return ""

static func executer(monde, c) -> void:
	monde.compagnies[monde.nouvel_id("c")] = {
		"nom": c.donnees.nom.strip_edges(),
		"couleurs": [c.donnees.couleurs[0], c.donnees.couleurs[1]],
		"lieu": c.donnees.lieu,
		"joueur": c.joueur,
	}
