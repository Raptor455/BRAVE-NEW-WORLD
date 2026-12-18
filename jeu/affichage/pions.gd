extends Node2D

# Pions de la carte : armées de campagne et compagnies, aux couleurs de leur camp.
# Petits carrés de taille fixe à l'écran, lisibles à faible zoom, nord en haut.
# Ne lit que la liste préparée par lecture.gd.

const COTE := 16.0
const TAILLE_TEXTE := 15
const ZOOM_NOMS := 2.0
const ZOOM_EFFECTIFS := 3.0
const Interface = preload("res://affichage/interface.gd")

var terrain        # terrain.gd, pour passer des positions de carte à l'écran
var liste: Array = []
var camp := ""          # camp du joueur : ses pions sont plus grands, nommés et par-dessus
var revision := 0       # change quand la liste change (le calque des noms s'y fie)
var _vue := []
var flottes: Array = []   # Lecture.flottes
var tempetes: Array = []  # Lecture.tempetes
var choisi := ""          # armée ou flotte du joueur choisie d'un clic

func montrer(pions: Array) -> void:
	# Les pions du joueur se dessinent en dernier, par-dessus les autres.
	var nouvelle := pions.filter(func(p): return p.camp != camp) + pions.filter(func(p): return p.camp == camp)
	if nouvelle != liste:
		liste = nouvelle
		revision += 1
		queue_redraw()

# Ne redessiner que si la caméra a bougé.
func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom]
	if vue != _vue:
		_vue = vue
		queue_redraw()

# Ce que chaque pion occupe à l'écran : [{p, carre, texte, o}] (texte "" si non écrit).
# Sert au dessin et au calque des noms, qui évite ces zones.
func zones() -> Array:
	var r := []
	if terrain == null:
		return r
	var police := ThemeDB.fallback_font
	for p in liste:
		var s: Vector2 = terrain.ecran(p.p)
		if not Rect2(-40, -40, 1680, 980).has_point(s):
			continue
		var a_moi: bool = p.camp == camp
		var cote := COTE + (4.0 if a_moi else 0.0)
		var z := {"p": p, "carre": Rect2(s - Vector2(cote, cote) / 2.0, Vector2(cote, cote)), "texte": ""}
		# Le nom des autres armées n'apparaît qu'en zoomant, pour garder la carte lisible.
		if a_moi or terrain.zoom >= ZOOM_NOMS:
			var texte: String = p.nom
			if p.has("hommes") and (a_moi or terrain.zoom >= ZOOM_EFFECTIFS):
				texte += " · %s" % Interface.nombre(p.hommes)
			z.texte = texte
			z.o = s + Vector2(cote / 2.0 + 6.0, TAILLE_TEXTE * 0.35)
			var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE).x
			z.boite = Rect2(z.o - Vector2(2, TAILLE_TEXTE * 0.8), Vector2(l + 4, TAILLE_TEXTE))
		r.append(z)
	return r

func _draw() -> void:
	var police := ThemeDB.fallback_font
	_dessiner_mer(police)
	for z in zones():
		var carre: Rect2 = z.carre
		if z.p.id == choisi:
			draw_rect(carre.grow(5.0), Color(0.79, 0.64, 0.29), false, 2.0)
		draw_rect(carre.grow(2.0), Color(0.08, 0.06, 0.04, 0.85))
		draw_rect(carre, z.p.bord)
		draw_rect(carre.grow(-3.0), z.p.fond)
		if z.texte == "":
			continue
		draw_string_outline(police, z.o, z.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, 4, Color(0.08, 0.06, 0.04, 0.9))
		draw_string(police, z.o, z.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, Color(1.0, 0.95, 0.82))

# ---- Mer ----

func montrer_mer(f: Array, t: Array) -> void:
	if f != flottes or t != tempetes:
		flottes = f
		tempetes = t
		revision += 1
		queue_redraw()

func choisir(id: String) -> void:
	if id != choisi:
		choisi = id
		queue_redraw()

# Flotte, puis armée, sous un point de l'écran (à 12 px près), "" sinon ; celles du joueur d'abord.
func pion_sous(s: Vector2, seulement_camp := "") -> String:
	var meilleur := ""
	var d := 12.0
	for f in flottes:
		if (seulement_camp == "" or f.camp == seulement_camp) and terrain.ecran(f.p).distance_to(s) < d:
			d = terrain.ecran(f.p).distance_to(s)
			meilleur = f.id
	if meilleur != "":
		return meilleur
	for z in zones():
		if (seulement_camp == "" or z.p.camp == seulement_camp) and z.p.get("genre") == "armee" and (z.carre.grow(8.0).has_point(s) or z.get("boite", Rect2()).has_point(s)):
			meilleur = z.p.id
	return meilleur

# Tempêtes (disques gris), route de la flotte choisie, puis les navires :
# une coque et une voile aux couleurs du camp, nommées pour le joueur.
func _dessiner_mer(police: Font) -> void:
	for t in tempetes:
		var r: float = maxf(t.r * terrain.zoom, 10.0)
		var c: Vector2 = terrain.ecran(t.p)
		draw_circle(c, r, Color(0.25, 0.27, 0.32, 0.35))
		draw_arc(c, r, 0, TAU, 48, Color(0.85, 0.88, 0.92, 0.6), 2.0)
		draw_arc(c, r * 0.55, 0.5, 4.5, 24, Color(0.85, 0.88, 0.92, 0.6), 2.0)
	for f in flottes:
		if f.id != choisi or f.chemin.is_empty():
			continue
		var pts := PackedVector2Array([terrain.ecran(f.p)])
		for q in f.chemin:
			pts.append(terrain.ecran(q))
		draw_polyline(pts, Color(0.08, 0.06, 0.04, 0.7), 4.0)
		draw_polyline(pts, Color(0.95, 0.85, 0.55), 2.0)
	var miens := flottes.filter(func(f): return f.camp == camp)
	for f in flottes.filter(func(f): return f.camp != camp) + miens:
		var s: Vector2 = terrain.ecran(f.p)
		if not Rect2(-40, -40, 1680, 980).has_point(s):
			continue
		var k := 1.25 if f.camp == camp else 1.0
		var coque := PackedVector2Array([s + Vector2(-10, 2) * k, s + Vector2(10, 2) * k, s + Vector2(6, 8) * k, s + Vector2(-6, 8) * k])
		var voile := PackedVector2Array([s + Vector2(-1, -11) * k, s + Vector2(-1, 0) * k, s + Vector2(-9, 0) * k])
		var voile2 := PackedVector2Array([s + Vector2(1, -13) * k, s + Vector2(1, 0) * k, s + Vector2(9, 0) * k])
		if f.id == choisi:
			draw_circle(s + Vector2(0, -2) * k, 17.0 * k, Color(0.79, 0.64, 0.29, 0.45))
		for forme in [coque, voile, voile2]:
			draw_colored_polygon(forme, f.bord if forme == coque else f.fond)
			draw_polyline(forme + PackedVector2Array([forme[0]]), Color(0.08, 0.06, 0.04, 0.9), 1.5)
		var e := _etiquette(f, s, k, police)
		if not e.is_empty():
			var o: Vector2 = e.o
			var texte: String = e.texte
			draw_string_outline(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, 4, Color(0.08, 0.06, 0.04, 0.9))
			draw_string(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, Color(0.85, 0.93, 1.0))

# Étiquette d'une flotte : {texte, o, boite}, vide si elle n'est pas écrite à ce zoom.
func _etiquette(f: Dictionary, s: Vector2, k: float, police: Font) -> Dictionary:
	if f.camp != camp and terrain.zoom < ZOOM_NOMS:
		return {}
	var texte: String = f.nom + (" · %d" % f.navires if f.camp == camp else "")
	var o := s + Vector2(13 * k, TAILLE_TEXTE * 0.35)
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE).x
	return {"texte": texte, "o": o, "boite": Rect2(o - Vector2(26 * k, TAILLE_TEXTE * 1.2), Vector2(l + 30 * k, TAILLE_TEXTE * 1.6))}

# Ce qu'occupent les flottes et leurs noms à l'écran, pour que le calque des noms les évite.
func boites_mer() -> Array:
	var r := []
	if terrain == null:
		return r
	for f in flottes:
		var e := _etiquette(f, terrain.ecran(f.p), 1.25 if f.camp == camp else 1.0, ThemeDB.fallback_font)
		if not e.is_empty():
			r.append(e.boite)
	return r
