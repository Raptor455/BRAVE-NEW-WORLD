extends RefCounted

# Création de la compagnie du joueur : nom, deux couleurs, lieu de départ ;
# en option le nom du capitaine et son âge (18 à 60 ans).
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
	var cap = d.get("capitaine", Compagnie.CAPITAINE)
	if not (cap is String and cap.length() <= NOM_MAX):
		return "Le nom du capitaine doit compter au plus %d lettres" % NOM_MAX
	var age = d.get("age", Compagnie.AGE_CAPITAINE)
	if not ((age is int or (age is float and age == floorf(age))) and age >= Compagnie.AGES[0] and age <= Compagnie.AGES[1]):
		return "Le capitaine doit avoir de %d à %d ans" % Compagnie.AGES
	var m = d.get("maison", {})
	if not m is Dictionary:
		return "Commande mal formée"
	for k in [["nom", 26], ["devise", 32]]:
		if m.has(k[0]) and not (m[k[0]] is String and m[k[0]].length() <= k[1]):
			return "Nom de maison ou devise trop long"
	var o = m.get("origine", 0)
	if not ((o is int or (o is float and o == floorf(o))) and o >= 0 and o < Compagnie.ORIGINES.size()):
		return "Origine inconnue"
	if not (m.get("enfants", 1) in [0, 1, 3, 0.0, 1.0, 3.0]):
		return "Situation familiale inconnue"
	if Compagnie.de_joueur(monde, c.joueur) != "":
		return "Ce joueur a déjà une compagnie"
	return ""

static func executer(monde, c) -> void:
	Compagnie.creer(monde, c.joueur, c.donnees.nom.strip_edges(),
		[c.donnees.couleurs[0], c.donnees.couleurs[1]], c.donnees.lieu,
		c.donnees.get("capitaine", "").strip_edges() if c.donnees.get("capitaine", "").strip_edges() != "" else Compagnie.CAPITAINE,
		_age(c.donnees), _maison(c.donnees.get("maison", {})))

# Trois enfants : le capitaine a 42 ans au moins (bloc 233).
static func _age(d: Dictionary) -> int:
	var a := int(d.get("age", Compagnie.AGE_CAPITAINE))
	return maxi(42, a) if int(d.get("maison", {}).get("enfants", 1)) == 3 else a

static func _maison(m: Dictionary) -> Dictionary:
	var r := {"origine": int(m.get("origine", 0)), "enfants": int(m.get("enfants", 1))}
	for k in ["nom", "devise"]:
		if str(m.get(k, "")).strip_edges() != "":
			r[k] = str(m[k]).strip_edges()
	return r
