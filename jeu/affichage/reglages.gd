extends RefCounted

# Réglages du joueur qui ne sont pas l'état de la partie : rangés dans
# user://reglages.cfg, jamais dans la sauvegarde ni envoyés aux autres joueurs.
# Les pauses automatiques (dépêches par rubrique, et les arrêts du temps de
# la V250 : arrivée d'une armée, vivres, levée, début de mois, fenêtre ouverte),
# la sauvegarde automatique et le plein écran.

const Depeches = preload("res://affichage/lecture_depeches.gd")
# Par défaut, seules les nouvelles de guerre suspendent le temps.
# Comme la V250 : une arrivée d'armée arrête toujours la marche ; les autres
# arrêts sont au choix du joueur.
const PAUSES := {"guerre": true, "troupes": false, "tresor": false, "affaires": false,
	"arrivee": true, "vivres": false, "levees": false, "mois": false, "ecran": false}
# Autres réglages, section « jeu ».
const JEU := {"sauvegarde_auto": true, "plein_ecran": false}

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

static func jeu(cle: String) -> bool:
	return bool(_lire().get_value("jeu", cle, JEU.get(cle, false)))

static func basculer_jeu(cle: String) -> void:
	_lire().set_value("jeu", cle, not jeu(cle))
	_cfg.save(fichier)
	if cle == "plein_ecran":
		appliquer_ecran()

# Plein écran ou fenêtre, selon le réglage (F11, ou le Menu).
static func appliquer_ecran() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if jeu("plein_ecran")
		else DisplayServer.WINDOW_MODE_WINDOWED)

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
