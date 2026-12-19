extends RefCounted

# Figurines teintes à la tenue d'un modèle de l'atelier : planches de affichage/tenues/
# (outils/atelier/planches.cjs) et matériau tenue.gdshader. Une figurine se dessine sur
# un nœud qui porte le matériau (un nœud par jeu de couleurs).

const SHADER = preload("res://affichage/tenue.gdshader")
const DOSSIER := "res://affichage/tenues/"
const TAILLE := 160

static var _planches := {}

# Planche de la revue d'un corps : miniature1607 ne distingue que la pique et le genre.
static func revue_de(base: String) -> String:
	match base:
		"piquiers", "tercio": return "revue-piquiers"
		"cuirass", "reitres": return "revue-" + base
		"chevleg", "dragons": return "revue-chevleg"
		"canleg", "canlourd": return "revue-canon"
	return "revue-mousquet"

# Planche de marche (17 poses : 16 pas et le repos), comme lecture_armees.gd.
static func carte_de(base: String) -> String:
	match revue_de(base):
		"revue-piquiers": return "carte-piquiers"
		"revue-cuirass", "revue-reitres": return "carte-cuirassiers"
		"revue-chevleg": return "carte-legers"
		"revue-canon": return ""
	return "carte-infanterie"

# [dessin, masque] d'une planche, ou [] si elle manque.
static func planche(nom: String) -> Array:
	if not _planches.has(nom):
		var r := []
		for suffixe in ["", "-m"]:
			var im := _image(nom + suffixe)
			if im == null:
				r = []
				break
			im.generate_mipmaps()
			r.append(ImageTexture.create_from_image(im))
		_planches[nom] = r
	return _planches[nom]

static func _image(nom: String) -> Image:
	var im := Image.new()
	var octets := FileAccess.get_file_as_bytes(DOSSIER + nom + ".webp")
	return im if not octets.is_empty() and im.load_webp_from_buffer(octets) == OK else null

static func _vec(c: String) -> Vector3:
	var k := Color(c)
	return Vector3(k.r, k.g, k.b)

# Matériau des hommes du rang (veste, chausses, galon) ou des officiers (habit, chausses, écharpe).
static func materiau(nom: String, t: Dictionary, officier := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	regler(m, nom, t, officier)
	return m

static func regler(m: ShaderMaterial, nom: String, t: Dictionary, officier := false) -> void:
	var p := planche(nom)
	if not p.is_empty():
		m.set_shader_parameter("masque", p[1])
	m.set_shader_parameter("veste", _vec(t.habit if officier else t.veste))
	m.set_shader_parameter("bas", _vec(t.bas))
	m.set_shader_parameter("galon", _vec(t.echarpe if officier else t.passement))

# Une figurine : case (colonne, ligne) de la planche, pieds en pos, retournée si face < 0.
static func figurine(ci: CanvasItem, nom: String, colonne: int, ligne: int, pos: Vector2, largeur: float, face := 1) -> void:
	var p := planche(nom)
	if p.is_empty():
		return
	ci.draw_set_transform(pos, 0, Vector2(face, 1))
	ci.draw_texture_rect_region(p[0], Rect2(-largeur * 0.5, -largeur * 0.9, largeur, largeur),
		Rect2(colonne * TAILLE, ligne * TAILLE, TAILLE, TAILLE))
	ci.draw_set_transform(Vector2.ZERO)

# Planche de marche empilée pour la carte : le dessin en haut, le masque en bas
# (tenue_carte.gdshader lit les deux dans la même texture). Une case de la moitié haute
# se demande avec region_empilee().
static var _empilees := {}

static func empilee(nom: String) -> Texture2D:
	if not _empilees.has(nom):
		# Lues du WebP sans passer par planche() : pas de copie gardée ni de relecture GPU.
		var a := _image(nom)
		var m := _image(nom + "-m")
		var t: Texture2D = null
		if a != null and m != null:
			m.convert(Image.FORMAT_RGBA8)
			a.convert(Image.FORMAT_RGBA8)
			var im := Image.create(a.get_width(), a.get_height() * 2, false, Image.FORMAT_RGBA8)
			im.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
			im.blit_rect(m, Rect2i(Vector2i.ZERO, m.get_size()), Vector2i(0, a.get_height()))
			im.generate_mipmaps()
			t = ImageTexture.create_from_image(im)
		_empilees[nom] = t
	return _empilees[nom]

# Palette des tenues (une ligne par tenue : veste, chausses, galon).
static func palette(liste: Array) -> ImageTexture:
	var im := Image.create(3, maxi(1, liste.size()), false, Image.FORMAT_RGB8)
	for i in liste.size():
		var t: Dictionary = liste[i]
		for j in 3:
			im.set_pixel(j, i, Color(str([t.veste, t.bas, t.passement][j])))
	return ImageTexture.create_from_image(im)
