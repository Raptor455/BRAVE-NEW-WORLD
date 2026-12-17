extends RefCounted

# Données statiques de 1607 (jeu/donnees/1607/*.json), lues une fois puis gardées
# en cache, en lecture seule : un domaine qui tenterait de les modifier échoue.
# Elles ne vont pas dans la sauvegarde ; seule leur version y est notée (versions()).

const DOSSIER := "res://donnees/1607/"
const FICHIERS := ["puissances", "lieux", "localites", "routes", "nations", "cultures",
	"marchandises", "effectifs"]

static var _cache := {}

# Contenu d'un fichier, par son nom sans extension (« lieux », « routes »…).
# Un fichier absent ou illisible rend un dictionnaire vide et une erreur.
static func lire(nom: String) -> Dictionary:
	if _cache.has(nom):
		return _cache[nom]
	var d := {}
	var texte := FileAccess.get_file_as_string(DOSSIER + nom + ".json")
	var lu = JSON.parse_string(texte) if texte != "" else null
	if lu is Dictionary:
		d = lu
	else:
		push_error("Données illisibles : %s%s.json" % [DOSSIER, nom])
	_figer(d)
	_cache[nom] = d
	return d

# Version de chaque fichier, à noter dans la sauvegarde.
static func versions() -> Dictionary:
	var v := {}
	for nom in FICHIERS:
		v[nom] = int(lire(nom).get("version", 0))
	return v

static func _figer(v) -> void:
	if v is Dictionary:
		for k in v:
			_figer(v[k])
		v.make_read_only()
	elif v is Array:
		for x in v:
			_figer(x)
		v.make_read_only()
