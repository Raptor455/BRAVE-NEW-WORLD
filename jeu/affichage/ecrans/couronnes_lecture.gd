extends RefCounted

# Lecture, pour les écrans Gouvernement et Diplomatie, de ce que savent
# les couronnes : cours, relations, guerres, faveur, trésor, provinces.
# Rien ici n'écrit l'état. Chaque fonction demande d'abord au domaine
# qui fait foi (diplomatie, economie, couronne) s'il fournit la réponse ;
# sinon elle lit la situation de départ de 1607 (donnees/1607), en lecture seule.
# Fonctions attendues des domaines, toutes statiques :
#   Diplomatie.relation(monde, a, b) -> "paix" | "alliance" | "treve" | "guerre"
#   Diplomatie.guerres(monde) -> [{attaquant, defenseur, debut}]
#   Diplomatie.faveur(monde, compagnie, puissance) -> int
#   Economie.tresor(monde, puissance) -> int
#   Couronne.puissance_du_joueur(monde, joueur) -> "" ou id (mode couronne)

const DOSSIER := "res://donnees/1607/"
const AMERIQUES_LON := -25.0   # à l'ouest : outre-mer

static var _json := {}

static func _fichier(nom: String) -> Dictionary:
	if not _json.has(nom):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + nom))
		_json[nom] = d if d is Dictionary else {}
	return _json[nom]

# Script d'un domaine s'il fournit la fonction, sinon null.
static func _domaine(monde, nom: String, fonction: String) -> Script:
	var s = monde.DOMAINES.get(nom) if monde != null else null
	if s == null:
		return null
	for m in (s as Script).get_script_method_list():
		if m.name == fonction:
			return s
	return null

static func cours() -> Dictionary:
	return _fichier("puissances.json").get("puissances", {})

static func cour(id: String) -> Dictionary:
	return cours().get(id, {})

static func nations() -> Dictionary:
	return _fichier("nations.json").get("nations", {})

static func relation(monde, a: String, b: String) -> String:
	var d := _domaine(monde, "diplomatie", "relation")
	if d:
		return str(d.call("relation", monde, a, b))
	for r in _fichier("puissances.json").get("relations", []):
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return str(r.etat)
	return "paix"

static func guerres(monde) -> Array:
	var d := _domaine(monde, "diplomatie", "guerres")
	return d.call("guerres", monde) if d else []

# null tant que le domaine de la diplomatie ne la calcule pas.
static func faveur(monde, compagnie: String, puissance: String):
	var d := _domaine(monde, "diplomatie", "faveur")
	return d.call("faveur", monde, compagnie, puissance) if d else null

# {or, depart} : depart vaut true quand c'est le trésor de 1607 des données.
static func tresor(monde, puissance: String) -> Dictionary:
	var d := _domaine(monde, "economie", "tresor")
	if d:
		return {"or": int(d.call("tresor", monde, puissance)), "depart": false}
	return {"or": int(cour(puissance).get("tresor", 0)), "depart": true}

# Lieux tenus par une puissance, triés par taille puis par nom.
static func provinces(puissance: String, outre_mer: bool) -> Array:
	var liste := []
	for l in _fichier("lieux.json").get("lieux", []):
		if l.maitre == puissance and (float(l.lon) < AMERIQUES_LON) == outre_mer:
			liste.append(l)
	liste.sort_custom(func(x, y): return x.nom < y.nom if x.taille == y.taille else x.taille > y.taille)
	return liste

static func nom_lieu(id: String) -> String:
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == id:
			return l.nom
	return id

static func flottes(puissance: String) -> Array:
	return _fichier("puissances.json").get("flottes", []).filter(func(f): return f.puissance == puissance)

static func compagnie_du_joueur(monde, joueur: String) -> Dictionary:
	for id in monde.compagnies:
		if monde.compagnies[id].get("joueur", "") == joueur:
			var c: Dictionary = monde.compagnies[id].duplicate(true)
			c["id"] = id
			return c
	return {}

# Couronne montrée : celle que joue le joueur en mode couronne ; en mode
# compagnie, celle du lieu où se tient sa compagnie (lecture seule).
static func couronne_montree(monde, joueur: String, mode := "compagnie") -> Dictionary:
	var d := _domaine(monde, "couronne", "puissance_du_joueur")
	var p := str(d.call("puissance_du_joueur", monde, joueur)) if d and mode == "couronne" else ""
	if p != "":
		return {"id": p, "joueur": true}
	var lieu := str(compagnie_du_joueur(monde, joueur).get("lieu", ""))
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == lieu and cours().has(l.maitre):
			return {"id": l.maitre, "joueur": false}
	return {"id": "fra", "joueur": false}
