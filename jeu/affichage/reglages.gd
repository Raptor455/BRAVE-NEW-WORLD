extends RefCounted

# Réglages du joueur qui ne sont pas l'état de la partie : rangés dans
# user://reglages.cfg, jamais dans la sauvegarde ni envoyés aux autres joueurs.
# Pour l'instant, les pauses automatiques à la réception d'une dépêche.

const Depeches = preload("res://affichage/lecture_depeches.gd")
# Par défaut, seules les nouvelles de guerre suspendent le temps.
const PAUSES := {"guerre": true, "troupes": false, "tresor": false, "affaires": false}

static var fichier := "user://reglages.cfg"
static var _cfg: ConfigFile

static func _lire() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(fichier)
	return _cfg

static func pause(rubrique: String) -> bool:
	return bool(_lire().get_value("pauses", rubrique, PAUSES.get(rubrique, false)))

static func basculer_pause(rubrique: String) -> void:
	_lire().set_value("pauses", rubrique, not pause(rubrique))
	_cfg.save(fichier)

# Drapeaux du joueur (par exemple le livre déjà ouvert au premier lancement).
static func drapeau(cle: String) -> bool:
	return bool(_lire().get_value("drapeaux", cle, false))

static func lever(cle: String) -> void:
	_lire().set_value("drapeaux", cle, true)
	_cfg.save(fichier)

# Pour les tests : relire depuis un autre fichier.
static func oublier(autre := "user://reglages.cfg") -> void:
	fichier = autre
	_cfg = null
