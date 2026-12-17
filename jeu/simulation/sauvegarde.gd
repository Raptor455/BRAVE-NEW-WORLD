extends RefCounted

# Sauvegarde et rechargement de la partie complète, en JSON lisible.

const Partie = preload("res://simulation/partie.gd")

static func en_texte(p: Partie) -> String:
	# JSON typé (JSON.from_native) : entiers et réels gardent leur type, et les clés
	# leur ordre d'insertion, donc l'ordre de parcours de l'état ne change pas.
	return JSON.stringify(JSON.from_native(p.vers_dict()), "\t", false)

# Retourne {"partie": Partie} ou {"refus": texte}.
static func depuis_texte(texte: String) -> Dictionary:
	var brut = JSON.parse_string(texte)
	var d = JSON.to_native(brut) if brut is Dictionary else null
	if not d is Dictionary:
		return {"refus": "Sauvegarde illisible"}
	var p := Partie.new()
	var refus := p.charger(d)
	return {"refus": refus} if refus != "" else {"partie": p}

static func ecrire(p: Partie, chemin: String) -> Error:
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(en_texte(p))
	return OK

static func lire(chemin: String) -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {"refus": "Sauvegarde absente : %s" % chemin}
	return depuis_texte(FileAccess.get_file_as_string(chemin))
