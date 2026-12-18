extends RefCounted

# Domaine « depart » : les choix de l'écran de départ qui valent pour toute la
# partie (la difficulté, comme S.diff de l'ancien jeu). Rien n'y change avec le
# temps. Une sauvegarde d'avant ce domaine se lit en difficulté normale.

const NIVEAUX := ["facile", "normal", "difficile"]
# Recettes des couronnes de l'ordinateur selon la difficulté (DIFF.ai de la V250,
# bloc 058) : −20 % en facile, +25 % en difficile.
const REVENUS_IA := {"facile": 0.8, "normal": 1.0, "difficile": 1.25}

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

# Multiplicateur des recettes d'un camp : celui de la difficulté si
# l'ordinateur le tient, 1 si un joueur le tient (comme income() de la V250).
static func coef_revenus(monde, camp: String) -> float:
	var maitres: Dictionary = monde.etat.get("diplomatie", {}).get("maitres", {})
	if str(maitres.get(camp, "ia")) != "ia":
		return 1.0
	return float(REVENUS_IA[difficulte(monde)])
