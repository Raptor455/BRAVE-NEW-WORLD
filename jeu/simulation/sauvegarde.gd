extends RefCounted

# Sauvegarde et rechargement de la partie complète, en JSON lisible.

const Partie = preload("res://simulation/partie.gd")

# Clé réservée : un réel est écrit par ses 64 bits exacts, car aucune forme
# texte de Godot ne relit un réel au bit près. « ~ » garde une valeur lisible.
const REEL := "reel64"
# Copie de secours : l'avant-dernière sauvegarde du même emplacement.
const SECOURS := ".bak"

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

# Écriture sûre, comme la V250 (session.gd) : la partie va d'abord dans un
# fichier provisoire, relu et comparé (SHA-256) avant de prendre la place de
# l'ancien, qui devient la copie de secours « .bak » s'il était lisible.
# Une coupure en cours d'écriture laisse donc toujours une copie entière.
static func ecrire(p: Partie, chemin: String) -> Error:
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var contenu := en_texte(p)
	var provisoire := chemin + ".tmp"
	var f := FileAccess.open(provisoire, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(contenu)
	f.flush()
	var e := f.get_error()
	f.close()
	if e != OK:
		return e
	if FileAccess.get_sha256(provisoire) != contenu.sha256_text():
		return ERR_FILE_CORRUPT
	# L'ancienne copie ne devient le secours que si elle se relit : on ne
	# remplace jamais un secours valide par un fichier abîmé.
	if FileAccess.file_exists(chemin) and JSON.parse_string(FileAccess.get_file_as_string(chemin)) is Dictionary:
		e = DirAccess.rename_absolute(_absolu(chemin), _absolu(chemin + SECOURS))
		if e != OK:
			return e
	e = DirAccess.rename_absolute(_absolu(provisoire), _absolu(chemin))
	if e != OK and not FileAccess.file_exists(chemin) and FileAccess.file_exists(chemin + SECOURS):
		DirAccess.copy_absolute(_absolu(chemin + SECOURS), _absolu(chemin))   # l'ancienne reste en place
	return e

static func _absolu(chemin: String) -> String:
	return ProjectSettings.globalize_path(chemin)

static func lire(chemin: String) -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {"refus": "Sauvegarde absente : %s" % chemin}
	return depuis_texte(FileAccess.get_file_as_string(chemin))

# Comme lire, mais reprend la copie de secours si le fichier principal manque
# ou ne se relit pas. Ajoute "secours": vrai quand c'est elle qui a servi.
static func lire_avec_secours(chemin: String) -> Dictionary:
	var r := lire(chemin)
	if r.has("partie") or not FileAccess.file_exists(chemin + SECOURS):
		return r
	var s := lire(chemin + SECOURS)
	if s.has("partie"):
		s["secours"] = true
		return s
	return r
