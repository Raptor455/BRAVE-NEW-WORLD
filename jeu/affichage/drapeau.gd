extends RefCounted

# Drapeau d'un régiment de l'atelier (pavillon1607 de la V250, src/commun/figurines-1607) :
# champ, motif, emblèmes dans leurs sceaux et liseré, dessinés en SVG par Godot.
# Le monogramme se pose par-dessus avec la police du jeu (le SVG de Godot ne trace pas
# de texte) : dessiner() le fait, texture() rend le drapeau sans lettres.

const Atelier = preload("res://simulation/atelier.gd")
const H = preload("res://affichage/theme.gd")

const SCEAU := "#202333"
const CACHE_MAX := 96
static var _cache := {}

static func _cle(t: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s" % [t.get("fond"), t.get("motif"), t.get("metal"), t.get("pattern"), t.get("embleme"), t.get("place")]

static func svg(t: Dictionary) -> String:
	var d: Dictionary = Atelier.donnees()["drapeaux"]
	var s := '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100" viewBox="0 0 200 100">'
	s += '<rect width="200" height="100" fill="%s"/>' % t.fond
	var motif: String = d.motifs.get(str(t.pattern), "")
	if motif != "":
		s += '<path d="%s" fill="%s"/>' % [motif, t.motif]
	if str(t.embleme) != "aucun":
		for x in d.sceaux.get(str(t.place), d.sceaux.centre):
			s += '<g transform="translate(%s %s) scale(%s) translate(-50 -50)">' % [x[0], x[1], float(x[2]) / 100.0]
			s += '<circle cx="50" cy="50" r="49" fill="%s" stroke="%s" stroke-width="3"/>' % [SCEAU, t.metal]
			var arme: String = d.armes.get(str(t.embleme), "")
			if arme != "":
				s += '<path d="%s" fill="%s"/>' % [arme, t.metal]
			s += '</g>'
	s += '<rect x="0" y="0" width="200" height="100" fill="none" stroke="%s" stroke-width="4"/></svg>' % t.metal
	return s

# Texture du drapeau (400 × 200 px), gardée en cache par jeu de couleurs et de pièces.
static func texture(t: Dictionary) -> Texture2D:
	var cle := _cle(t)
	if not _cache.has(cle):
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		var im := Image.new()
		var ok := im.load_svg_from_string(svg(t), 2.0) == OK
		if ok:
			im.generate_mipmaps()   # montré de 22 à 50 px sur la carte et en bataille
		_cache[cle] = ImageTexture.create_from_image(im) if ok else null
	return _cache[cle]

# Monogramme dans chaque sceau, en coordonnées du drapeau (200 × 100) ramenées au rectangle.
static func lettres(ci: CanvasItem, t: Dictionary, r: Rect2) -> void:
	if str(t.get("embleme", "")) != "lettres" or str(t.get("initiales", "")) == "":
		return
	var k := r.size.x / 200.0
	var police: Font = H.police("titre")
	for x in Atelier.donnees()["drapeaux"]["sceaux"].get(str(t.place), []):
		var taille := maxi(6, int(float(x[2]) * 0.5 * k))
		var centre := r.position + Vector2(float(x[0]), float(x[1])) * k
		var largeur := police.get_string_size(t.initiales, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		ci.draw_string(police, centre + Vector2(-largeur * 0.5, taille * 0.34), t.initiales,
			HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color(t.metal))

# Drapeau à plat dans un rectangle.
static func dessiner(ci: CanvasItem, t: Dictionary, r: Rect2) -> void:
	var tex := texture(t)
	if tex != null:
		ci.draw_texture_rect(tex, r, false)
	lettres(ci, t, r)

# Drapeau au vent (drap1607) : vingt bandes ondulées et ombrées, accrochées à la hampe en p.
static func au_vent(ci: CanvasItem, t: Dictionary, p: Vector2, w: float, h: float, temps: float, force := 1.0) -> void:
	var tex := texture(t)
	if tex == null:
		return
	var n := 20
	for i in n:
		var f := float(i) / n
		var y := h * f * (0.24 - 0.15 * force + 0.12 * force * sin(f * 6.0 - temps))
		var x := i * w / n
		ci.draw_texture_rect_region(tex, Rect2(p + Vector2(x, y), Vector2(w / n + 0.78, h)), Rect2(i * 20, 0, 20, 200))
		ci.draw_rect(Rect2(p + Vector2(x, y), Vector2(w / n + 0.2, h)), Color(0.075, 0.04, 0.024, 0.1 + 0.1 * cos(f * 6.0 - temps)))
	lettres(ci, t, Rect2(p + Vector2(0, h * 0.5 * (0.24 - 0.15 * force)), Vector2(w, h)))
