extends RefCounted

# Lecture de l'état pour l'atelier des régiments (ecrans/atelier.gd) : rien n'écrit dans le monde.

const Atelier = preload("res://simulation/atelier.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Economie = preload("res://simulation/economie.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Calendrier = preload("res://simulation/temps.gd")
const LeverModele = preload("res://commandes/lever_modele.gd")
const Marche = preload("res://simulation/marche.gd")

# Camp de la couronne du joueur, ou "" (capitaine d'une compagnie).
static func camp(monde, joueur: String) -> String:
	return Couronne.puissance_du_joueur(monde, joueur)

# Tout ce que l'atelier affiche pour un brouillon : {or, date, corps {type: nom}, instruction,
# stats, km (marche par jour du corps), ville_requise, modeles [{id, tenue}], villes [{id, nom, taille, refus}]}.
static func dossier(monde, joueur: String, tenue: Dictionary) -> Dictionary:
	var c := camp(monde, joueur)
	if c == "":
		return {}
	var corps := {}
	for t in Atelier.corps_du_camp(c):
		corps[t] = str(Regles.type_de(t).get("nom", t))
	var instruction := {}
	for k in Atelier.donnees()["instruction"]:
		instruction[k] = str(Atelier.donnees()["instruction"][k]["nom"])
	return {"camp": c, "or": Economie.caisse(monde, c), "date": Calendrier.date_texte(monde),
		"corps": corps, "instruction": instruction, "stats": Atelier.stats(tenue),
		"km": int(Marche.VITESSE_GENRE.get(str(Atelier.stats(tenue).get("genre", "")), 20.0)),
		"ville_requise": Atelier.ville_requise(tenue), "modeles": Atelier.modeles(monde, c), "villes": villes(monde, c, tenue)}

# Villes et bourgs du camp où lever ce modèle, les plus grandes d'abord, avec le motif d'un refus.
static func villes(monde, camp_: String, tenue: Dictionary) -> Array:
	var r := []
	for id in Carte.lieux_de(monde, camp_):
		var l := Carte.lieu(id)
		if int(l.get("taille", 0)) < 1 or LeverModele.Troupes.maitre(monde, id) != camp_:
			continue
		r.append({"id": id, "nom": str(l.nom), "taille": int(l.taille), "refus": LeverModele.refus_lieu(monde, camp_, id, tenue)})
	r.sort_custom(func(a, b): return a.taille > b.taille or (a.taille == b.taille and a.nom < b.nom))
	return r
