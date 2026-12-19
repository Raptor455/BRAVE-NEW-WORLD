extends Node2D

# Pirates sur la carte : bandes en vue (sloops noirs et leur nombre), bandes signalées il y a
# quelques jours, repaires connus (palissade, ou ruines fumantes). Clic gauche : fiche de la
# bande ou du repaire. Clic droit avec une flotte à soi choisie : lui donner la chasse.
# Lit l'état, ne le modifie jamais ; les ordres passent par le pilote.

const Lecture = preload("res://affichage/lecture.gd")
const LP = preload("res://affichage/lecture_pirates.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_mer_combat.gd").T

const RAYON := 16.0
const NOIR := Color(0.1, 0.08, 0.07, 0.95)
const LIN := Color(0.93, 0.89, 0.8)

var terrain
var pilote
var scene
var fiche: Panel = null
var _vu := []
var _attente := 0.0

func _monde():
	return pilote.partie.monde

func _camp() -> String:
	return Lecture.camp_du_joueur(_monde(), pilote.joueur, pilote.mode)

func _process(dt: float) -> void:
	if pilote == null or terrain == null:
		return
	_attente -= dt
	var vue := [terrain.centre, terrain.zoom]
	if _attente > 0.0 and not _vu.is_empty() and _vu.slice(2) == vue:
		return
	_attente = 0.25
	var monde = _monde()
	var v := [LP.bandes(monde, _camp()), LP.repaires(monde, _camp())] + vue
	if v != _vu:
		_vu = v
		queue_redraw()

func _draw() -> void:
	if _vu.is_empty():
		return
	var police := ThemeDB.fallback_font
	for r in _vu[1]:
		var s: Vector2 = terrain.ecran(r.p)
		if r.mort:
			draw_circle(s, 9.0, Color(0.24, 0.2, 0.16, 0.8))
			for k in 3:
				draw_circle(s + Vector2(k * 4 - 4, -12 - k * 7), 4.0 + k * 1.5, Color(0.78, 0.74, 0.67, 0.55))
			_etiquette(police, s + Vector2(16, 5), T.ruines % LP.Pirates._de(r.site))
			continue
		# Palissade : un cercle de pieux autour de la crique.
		draw_circle(s, 13.0, Color(0.16, 0.12, 0.09, 0.92))
		for k in 12:
			var a := TAU * k / 12.0
			draw_line(s + Vector2(cos(a), sin(a)) * 8.0, s + Vector2(cos(a), sin(a)) * 15.0, LIN, 2.5)
		draw_circle(s, 4.0, Color(0.72, 0.18, 0.12))
		_etiquette(police, s + Vector2(20, 5), T.repaire % LP.Pirates._de(r.site))
	for b in _vu[0]:
		var s: Vector2 = terrain.ecran(b.p)
		var a := 1.0 if b.vue else 0.55
		draw_circle(s + Vector2(0, -3), 21.0, Color(LIN, 0.4 * a))
		draw_arc(s + Vector2(0, -3), 21.0, 0.0, TAU, 32, Color(0.6, 0.12, 0.08, 0.9 * a), 2.0)
		var coque := PackedVector2Array([s + Vector2(-16, 4), s + Vector2(16, 4), s + Vector2(11, 12), s + Vector2(-11, 12)])
		draw_colored_polygon(coque, Color(NOIR, a))
		draw_line(s + Vector2(0, 4), s + Vector2(0, -20), Color(NOIR, a), 2.5)
		draw_colored_polygon(PackedVector2Array([s + Vector2(2, -19), s + Vector2(15, -3), s + Vector2(2, 0)]),
			Color(NOIR, a))
		draw_colored_polygon(PackedVector2Array([s + Vector2(-2, -16), s + Vector2(-12, 0), s + Vector2(-2, 0)]),
			Color(NOIR, a))
		var t: String = T.bande_vue.split(",")[0] % b.n if b.vue else T.bande_signalee.split(",")[0] % b.age
		_etiquette(police, s + Vector2(26, 2), t)

func _etiquette(police: Font, p: Vector2, t: String) -> void:
	var l := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_rect(Rect2(p + Vector2(-6, -16), Vector2(l + 12, 22)), Color(0.1, 0.08, 0.06, 0.86))
	draw_rect(Rect2(p + Vector2(-6, -16), Vector2(l + 12, 22)), Color(0.85, 0.7, 0.42, 0.9), false, 1.0)
	draw_string(police, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, LIN)

# ---- Clics ----

func _sous(position: Vector2) -> Dictionary:
	if _vu.is_empty():
		return {}
	var mieux := {}
	var d := RAYON
	for b in _vu[0]:
		var e: float = terrain.ecran(b.p).distance_to(position)
		if e < d:
			d = e
			mieux = {"bande": b.id}
	for r in _vu[1]:
		var e: float = terrain.ecran(r.p).distance_to(position)
		if e < d:
			d = e
			mieux = {"repaire": r.groupe}
	return mieux

func clic(position: Vector2, droit: bool) -> bool:
	_fermer_fiche()
	if pilote == null or terrain == null:
		return false
	var s := _sous(position)
	if s.is_empty():
		return false
	if droit:
		if not s.has("bande") or scene == null:
			return false
		var id := str(scene.pions.choisi)
		var flotte: Dictionary = Lecture.Mer.flotte(_monde(), id)
		if flotte.is_empty() or flotte.camp != _camp():
			return false
		var r: String = pilote.essayer("mer_poursuivre", {"flotte": id, "cible": s.bande})
		_annoncer(r if r != "" else T.poursuite % LP.Pirates.bande(_monde(), s.bande).get("nom", ""))
		return true
	var lignes := LP.fiche_bande(_monde(), _camp(), s.bande) if s.has("bande") \
		else LP.fiche_repaire(_monde(), _camp(), s.repaire)
	if lignes.is_empty():
		return false
	_ouvrir_fiche(lignes, position)
	return true

func _annoncer(texte: String) -> void:
	if scene != null and scene.get("interface") != null:
		scene.interface.annoncer(texte)

func _fermer_fiche() -> void:
	if fiche != null:
		fiche.queue_free()
		fiche = null

func _ouvrir_fiche(lignes: Array, p: Vector2) -> void:
	fiche = Panel.new()
	fiche.add_theme_stylebox_override("panel", H.boite(H.NUIT, H.OR, 4, true, 2))
	fiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := 380.0
	var y := 12.0
	for i in lignes.size():
		var e := Label.new()
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.add_theme_font_size_override("font_size", 18 if i == 0 else 14)
		e.add_theme_color_override("font_color", H.OR if i == 0 else H.IVOIRE if i == 1 else H.PALE)
		e.text = lignes[i]
		fiche.add_child(e)
		e.position = Vector2(14, y)
		var fs := 18 if i == 0 else 14
		var n := ceili(String(lignes[i]).length() * fs * 0.52 / (l - 28.0))
		e.size = Vector2(l - 28, n * fs * 1.4)
		y += n * fs * 1.4 + 6.0
	fiche.size = Vector2(l, y + 8.0)
	var vue := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	fiche.position = Vector2(clampf(p.x + 18.0, 8.0, vue.x - l - 8.0), clampf(p.y - 20.0, 8.0, vue.y - fiche.size.y - 8.0))
	add_child(fiche)
