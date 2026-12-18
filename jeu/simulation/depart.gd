extends RefCounted

# Domaine « depart » : les choix de l'écran de départ qui valent pour toute la
# partie (la difficulté, comme S.diff de l'ancien jeu). Rien n'y change avec le
# temps. Une sauvegarde d'avant ce domaine se lit en difficulté normale.

const NIVEAUX := ["facile", "normal", "difficile"]

static func preparer(monde) -> void:
	monde.etat["depart"] = {"difficulte": "normal"}

static func pas(_monde) -> void:
	pass

static func difficulte(monde) -> String:
	var d := str(monde.etat.get("depart", {}).get("difficulte", "normal"))
	return d if d in NIVEAUX else "normal"

static func choisir(monde, niveau: String) -> void:
	if not monde.etat.has("depart"):
		preparer(monde)
	monde.etat["depart"]["difficulte"] = niveau
