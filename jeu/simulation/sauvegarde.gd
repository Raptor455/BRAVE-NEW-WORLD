extends RefCounted

# Sauvegarde et rechargement de la partie complète, en JSON lisible.

const Partie = preload("res://simulation/partie.gd")

# Clé réservée : un réel est écrit par ses 64 bits exacts, car aucune forme
# texte de Godot ne relit un réel au bit près. « ~ » garde une valeur lisible.
const REEL := "reel64"

static func en_texte(p: Partie) -> String:
	# JSON typé (JSON.from_native) : entiers et réels gardent leur type, et les clés
	# leur ordre d'insertion, donc l'ordre de parcours de l'état ne change pas.
	return JSON.stringify(JSON.from_native(_coder(p.vers_dict())), "\t", false)

static func _coder(v):
	if v is float:
		var o := PackedByteArray()
		o.resize(8)
		o.encode_double(0, v)
		return {REEL: o.decode_s64(0), "~": String.num(v, 6)}
	if v is Array:
		return v.map(func(x): return _coder(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _coder(v[k])
		return d
	return v

static func _decoder(v):
	if v is Dictionary:
		if v.size() == 2 and v.has(REEL) and v.has("~") and v[REEL] is int:
			var o := PackedByteArray()
			o.resize(8)
			o.encode_s64(0, v[REEL])
			return o.decode_double(0)
		var d := {}
		for k in v:
			d[k] = _decoder(v[k])
		return d
	if v is Array:
		return v.map(func(x): return _decoder(x))
	return v

# Retourne {"partie": Partie} ou {"refus": texte}.
static func depuis_texte(texte: String) -> Dictionary:
	var brut = JSON.parse_string(texte)
	var d = _decoder(JSON.to_native(brut)) if brut is Dictionary else null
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
