extends Node

# Le temps comme dans la V250 (campagne.gd, depeches.gd, session.gd) :
# - 1, 2, 3 choisissent la vitesse ET relancent le temps ;
# - le temps s'arrête de lui-même à l'arrivée d'une armée du joueur, quand une
#   armée passe à sept jours de vivres ou moins, à la fin d'une levée, au début
#   du mois, à l'ouverture d'une fenêtre, et à la date choisie dans le Journal
#   (« Jusqu'à demain », « Sept jours ») — chaque arrêt se règle (reglages.gd) ;
# - sauvegarde automatique au début de chaque mois ;
# - F5 enregistre, F9 propose de reprendre le point, F11 bascule le plein écran.
# Le calque lit l'état sans l'écrire ; il ne touche qu'à l'horloge locale.

const Lecture = preload("res://affichage/lecture.gd")
const Reglages = preload("res://affichage/reglages.gd")
const Archives = preload("res://affichage/archives.gd")
const Marche = preload("res://simulation/marche.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Temps = preload("res://simulation/temps.gd")
const T = preload("res://affichage/textes_temps.gd").T

const VIVRES_BAS := 7
const RELEVE := 0.1        # secondes réelles entre deux relevés

# Jour où le temps doit s'arrêter (Journal), -1 sans date choisie.
static var cible := -1.0

var terrain
var pilote
var scene
var _partie = null
var _avant := {}           # dernier relevé : {marche: {id: vers}, vivres: {id: jours}, levees: {lieu: vrai}, mois}
var _attente := 0.0
var _ecran_vu = null
var _en_pause := true

func _ready() -> void:
	Reglages.appliquer_ecran()
	# La croix de la fenêtre et Alt+F4 passent par la question du Menu.
	if scene != null:
		get_tree().set_auto_accept_quit(false)

func _notification(quoi: int) -> void:
	if quoi != NOTIFICATION_WM_CLOSE_REQUEST or scene == null:
		return
	var ouvert = scene.get("ecran")
	if not (is_instance_valid(ouvert) and ouvert.has_method("demander_quitter")):
		scene.ouvrir_ecran("menu")
		ouvert = scene.get("ecran")
	if is_instance_valid(ouvert) and ouvert.has_method("demander_quitter"):
		ouvert.demander_quitter()
	else:
		get_tree().quit()

func _process(dt: float) -> void:
	if pilote == null:
		return
	if pilote.partie != _partie:
		_partie = pilote.partie
		_avant = {}
		cible = -1.0
	var monde = pilote.partie.monde
	var camp := Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode)
	if Archives.depart == "" and camp != "":
		Archives.noter_depart(pilote)
	# Une pause du joueur annule la date choisie, comme dans la V250.
	if pilote.horloge.en_pause and not _en_pause:
		cible = -1.0
	_en_pause = pilote.horloge.en_pause
	var ouvert = scene.get("ecran") if scene != null else null
	if is_instance_valid(ouvert) and ouvert != _ecran_vu and Reglages.pause("ecran"):
		_suspendre("")
	_ecran_vu = ouvert if is_instance_valid(ouvert) else null
	_attente -= dt
	if _attente > 0.0:
		return
	_attente = RELEVE
	for a in arrets(monde, camp):
		if a.get("mois", false) and Reglages.jeu("sauvegarde_auto"):
			var e := Archives.enregistrer(pilote, Archives.automatique(), terrain)
			_annoncer(T.auto if e == OK else T.auto_echec, 4.0)
		if a.pause:
			_suspendre(a.texte)

# Ce qui a changé depuis le dernier relevé et doit arrêter le temps (ou
# seulement s'annoncer) : [{texte, pause}]. Le premier relevé ne fait que noter.
func arrets(monde, camp: String) -> Array:
	var maintenant := {"marche": {}, "vivres": {}, "levees": {}, "mois": floori(Temps.jour(monde) / Temps.JOURS_PAR_MOIS)}
	for a in Lecture.armees_du_camp(monde, camp):
		if Marche.en_marche(monde, a.id):
			maintenant.marche[a.id] = true
		if not a.place:
			maintenant.vivres[a.id] = Ravitaillement.jours(monde, a.id)
	var levees: Dictionary = monde.etat.get("troupes", {}).get("levees", {})
	for l in levees:
		if str(levees[l].get("camp", "")) == camp:
			maintenant.levees[l] = true
	var liste := []
	if not _avant.is_empty():
		for id in _avant.marche:
			if not maintenant.marche.has(id) and not Troupes.armee(monde, id).is_empty():
				liste.append({"texte": T.arrivee % [_nom(monde, id), Lecture.lieu(Troupes.ou_est(monde, id)).get("nom", T.en_campagne)],
					"pause": Reglages.pause("arrivee")})
		for id in maintenant.vivres:
			if maintenant.vivres[id] <= VIVRES_BAS and _avant.vivres.get(id, VIVRES_BAS + 1) > VIVRES_BAS:
				liste.append({"texte": T.vivres % [_nom(monde, id), maintenant.vivres[id]], "pause": Reglages.pause("vivres")})
		for l in _avant.levees:
			if not maintenant.levees.has(l):
				liste.append({"texte": T.levee % Lecture.lieu(l).get("nom", l), "pause": Reglages.pause("levees")})
		if maintenant.mois != _avant.mois:
			liste.append({"texte": T.mois % Temps.date_texte(monde), "pause": Reglages.pause("mois"), "mois": true})
	if cible >= 0.0 and Temps.jour(monde) >= cible:
		cible = -1.0
		liste.append({"texte": T.date_atteinte % Temps.date_texte(monde), "pause": true})
	_avant = maintenant
	return liste

static func _nom(monde, id: String) -> String:
	return str(Troupes.armee(monde, id).get("nom", id))

func _suspendre(texte: String) -> void:
	if not pilote.horloge.en_pause:
		pilote.horloge.en_pause = true
		_en_pause = true
	if texte != "":
		_annoncer(texte + T.espace, 8.0)

func _annoncer(texte: String, secondes: float) -> void:
	if scene != null and scene.get("interface") != null:
		scene.interface.annoncer(texte, secondes)

# Avancer jusqu'à une date : le temps repart et s'arrêtera ce jour-là à minuit.
static func avancer_de(p, jours: int) -> void:
	cible = floorf(Temps.jour(p.partie.monde)) + jours
	p.horloge.en_pause = false

func _unhandled_input(e: InputEvent) -> void:
	if pilote == null or not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: int = e.keycode
	if k in [KEY_1, KEY_2, KEY_3, KEY_KP_1, KEY_KP_2, KEY_KP_3]:
		pilote.choisir_vitesse(k - (KEY_KP_0 if k >= KEY_KP_0 else KEY_0))
		pilote.horloge.en_pause = false
	elif k == KEY_F5:
		var r := Archives.enregistrer(pilote, "", terrain)
		_annoncer(T.enregistre if r == OK else T.echec % error_string(r), 4.0)
	elif k == KEY_F9:
		if scene == null:
			return
		var ouvert = scene.get("ecran")
		if not (is_instance_valid(ouvert) and ouvert.has_method("demander_reprise")):
			scene.ouvrir_ecran("menu")
			ouvert = scene.get("ecran")
		if is_instance_valid(ouvert) and ouvert.has_method("demander_reprise"):
			ouvert.demander_reprise()
	elif k == KEY_F11:
		Reglages.basculer_jeu("plein_ecran")
	else:
		return
	get_viewport().set_input_as_handled()
