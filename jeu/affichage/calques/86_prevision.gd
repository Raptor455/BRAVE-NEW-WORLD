extends Node2D

# Pause prévue (V250 : etat_major.gd:668-670 et agenda.gd:145-157) :
# - quand le temps file vers une date choisie dans le Journal (« Jusqu'à demain »,
#   « Sept jours »), un bandeau « Pause prévue le … » sous les rangées d'outils ;
# - si l'armée choisie marche, un repère « Prévision · date » là où elle sera ce jour-là.
# Le calque lit l'état sans l'écrire. Contrat des calques : LISEZMOI.md.

const Temps = preload("res://simulation/temps.gd")
const Marche = preload("res://simulation/marche.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Ordres = preload("res://affichage/lecture_ordres.gd")
const Pauses = preload("res://affichage/calques/85_temps.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_temps.gd").T

const MARCHE := Color("a5f6db")
const BANDEAU := Rect2(628, 104, 344, 35)

var terrain
var pilote
var scene
var bandeau := ""          # texte du bandeau, "" sans pause prévue
var repere := Vector2.INF  # point de la carte où sera l'armée choisie à la date prévue
var _lu := []
var _vue := []

func _process(_dt: float) -> void:
	if pilote == null or pilote.get("partie") == null:
		return
	var monde = pilote.partie.monde
	var choisi: String = str(scene.pions.choisi) if scene != null and scene.get("pions") != null else ""
	# Relu une fois par jour de la partie : l'aperçu d'itinéraire coûte.
	var cle := [Pauses.cible, pilote.horloge.en_pause, choisi, floori(Temps.jour(monde))]
	if cle != _lu:
		_lu = cle
		lire(monde, choisi)
		queue_redraw()
	var vue := [terrain.centre, terrain.zoom] if terrain != null else []
	if vue != _vue:
		_vue = vue
		queue_redraw()

func lire(monde, choisi: String) -> void:
	bandeau = ""
	repere = Vector2.INF
	if Pauses.cible < 0.0:
		return
	if not pilote.horloge.en_pause:
		bandeau = T.pause_prevue % Temps.texte_date(Pauses.cible)
	if choisi != "" and not Ordres.est_flotte(monde, choisi) and Marche.en_marche(monde, choisi):
		repere = position_le(monde, choisi, Pauses.cible)

# Où sera l'armée au jour « jour », le long de son trajet à l'allure du moment.
static func position_le(monde, id: String, jour: float) -> Vector2:
	var vers = Marche.destination(monde, id)
	if str(vers) == "":
		vers = Marche.destination_point(monde, id)
	if vers is Array and vers.is_empty():
		return Vector2.INF
	var a := Marche.apercu(monde, id, vers)
	if a.has("refus") or a.points.size() < 2:
		return Vector2.INF
	var t := clampf(jour - Temps.jour(monde), 0.0, float(a.jours))
	var cumul: Array = a.jours_points
	for i in range(1, a.points.size()):
		if t <= cumul[i] or i == a.points.size() - 1:
			var d: float = cumul[i] - cumul[i - 1]
			var f := clampf((t - cumul[i - 1]) / d, 0.0, 1.0) if d > 0.0 else 1.0
			var p := Vector2(a.points[i - 1][0], a.points[i - 1][1]).lerp(Vector2(a.points[i][0], a.points[i][1]), f)
			return Lecture.depuis_km(p.x, p.y)
	return Vector2.INF

func _draw() -> void:
	var police := H.police("gras")
	if repere != Vector2.INF and terrain != null:
		var p: Vector2 = terrain.ecran(repere)
		draw_arc(p, 16, 0, TAU, 48, H.NUIT, 5, true)
		draw_arc(p, 16, 0, TAU, 48, MARCHE, 2, true)
		H.losange(self, p, H.NUIT, 9)
		H.losange(self, p, H.OR, 6)
		var texte := T.prevision % Temps.texte_date(Pauses.cible)
		var r := Rect2(p - Vector2(101, 64), Vector2(202, 35))
		draw_style_box(H.boite(H.NUIT, MARCHE, 6), r)
		_centre(police, texte, Vector2(p.x, p.y - 41), 15, MARCHE)
	if bandeau != "":
		draw_style_box(H.boite(H.NUIT, H.OR, 6), BANDEAU)
		_centre(police, bandeau, Vector2(BANDEAU.get_center().x, BANDEAU.position.y + 23), 16, H.OR)

func _centre(police: Font, texte: String, p: Vector2, corps: int, couleur: Color) -> void:
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	draw_string(police, Vector2(p.x - l / 2.0, p.y), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, couleur)
