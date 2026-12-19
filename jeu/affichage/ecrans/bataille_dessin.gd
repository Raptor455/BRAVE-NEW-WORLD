extends RefCounted

# Dessin du champ de bataille, repris de l'ancien écran (jeu/bataille.gd : plaine,
# carre, formations) : sol texturé, collines et bois du lieu, carrés avec leur
# signe d'arme, enseigne de chaque régiment. Fonctions sans état : « c » est le
# nœud qui dessine, les positions sont déjà en points d'écran sauf pour le sol.

const Drapeau = preload("res://affichage/drapeau.gd")
const R = preload("res://simulation/bataille_regles.gd")
const Murs = preload("res://simulation/bataille_murs.gd")

const MARGE := 500.0
const IVOIRE := Color("f1e2c0")
const OR := Color("ffdd78")
const HAMPE := Color("29180e")

# Sol : un bruit en taches de prés, de chaumes et de labours, fait une fois.
static func sol(graine: int) -> NoiseTexture2D:
	var bruit := FastNoiseLite.new()
	bruit.seed = graine
	bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bruit.frequency = 0.009
	bruit.fractal_octaves = 4
	var teintes := Gradient.new()
	teintes.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.68, 0.85, 1.0])
	teintes.colors = PackedColorArray([Color("56683a"), Color("6f7d45"), Color("7f8a4c"), Color("949a58"), Color("a9a468"), Color("b9ad74")])
	var t := NoiseTexture2D.new()
	t.width = 640
	t.height = 448
	t.noise = bruit
	t.color_ramp = teintes
	return t

# Le terrain, en mètres : à appeler sous draw_set_transform(origine, 0, échelle k).
static func terrain(c: CanvasItem, texture: Texture2D, t: Dictionary, k: float) -> void:
	var tout := Rect2(-MARGE, -MARGE, R.LARGEUR + 2.0 * MARGE, R.HAUTEUR + 2.0 * MARGE)
	c.draw_rect(tout.grow(3000.0), Color("3d4a2c"))
	c.draw_rect(tout, Color("6f7d45"))
	if texture != null:
		c.draw_texture_rect(texture, tout, false)
	c.draw_rect(Rect2(0, 0, R.LARGEUR, R.HAUTEUR), Color("3c432b99"), false, 2.0 / k)
	eaux(c, t, k)
	for q in t.get("collines", []):
		var o := Vector2(float(q.x), float(q.y))
		var r := float(q.r)
		# Ombre au sud-est, lumière au nord-ouest, puis les hachures de la pente.
		c.draw_circle(o + Vector2(r, r) * 0.05, r, Color(0.16, 0.14, 0.06, 0.13))
		for i in 3:
			c.draw_circle(o - Vector2(r, r) * 0.06 * i, r * (0.95 - 0.25 * i), Color(0.98, 0.93, 0.7, 0.07))
		for i in 40:
			var d := Vector2.from_angle(TAU * i / 40.0)
			if d.x + d.y > 0.2:
				c.draw_line(o + d * r * 0.9, o + d * r * 1.02, Color(0.2, 0.17, 0.08, 0.28), 1.4 / k)
	for f in t.get("forets", []):
		var o := Vector2(float(f.x), float(f.y))
		var r := float(f.r)
		c.draw_circle(o, r, Color(0.16, 0.26, 0.13, 0.55))
		var n := clampi(int(r * r / 520.0), 12, 90)
		for i in n:
			# Semis régulier en spirale : toujours les mêmes arbres au même endroit.
			var p := o + Vector2.from_angle(i * 2.39996) * r * 0.95 * sqrt((i + 0.5) / n)
			c.draw_circle(p + Vector2(2, 3), 11.0, Color(0.09, 0.13, 0.07, 0.55))
			c.draw_circle(p, 10.0, Color("35552f"))
			c.draw_circle(p - Vector2(3, 3), 5.0, Color("4f7140"))
	if t.has("murs"):
		murs(c, t.murs, k)

# L'enceinte d'une place prise d'assaut (bataille_murs.gd), en mètres : rues et
# maisons, place du centre et sa jauge, rempart et tours, portes (bois fermé,
# passage ouvert), brèche en éboulis, postes de porte et leur jauge.
static func murs(c: CanvasItem, m: Dictionary, k: float) -> void:
	var pts := PackedVector2Array()
	for q in m.pts:
		pts.append(Vector2(float(q[0]), float(q[1])))
	var o := Vector2(float(m.cx), float(m.cy))
	c.draw_colored_polygon(pts, Color(0.62, 0.55, 0.42, 0.55))
	# îlots de maisons, toujours au même endroit
	for i in 70:
		var p := o + Vector2.from_angle(i * 2.39996) * (Murs.CENTRE_R + 20.0 + (o.distance_to(pts[0]) - 70.0) * sqrt((i + 0.5) / 70.0))
		if not Geometry2D.is_point_in_polygon(p, pts) or Murs.sur_rempart(m, p.x, p.y):
			continue
		var w := 18.0 + 10.0 * float(i % 3)
		c.draw_rect(Rect2(p - Vector2(w, 12) / 2.0, Vector2(w, 12)), Color("7a5a44"))
		c.draw_rect(Rect2(p - Vector2(w, 12) / 2.0, Vector2(w, 5)), Color("9b6f52"))
	c.draw_circle(o, Murs.CENTRE_R, Color(0.78, 0.72, 0.58, 0.8))
	c.draw_arc(o, Murs.CENTRE_R, 0.0, TAU, 48, Color(0.25, 0.2, 0.12, 0.8), 2.0 / k)
	var cap := float(m.cap) / Murs.CENTRE
	if cap > 0.0:
		c.draw_arc(o, Murs.CENTRE_R + 8.0, -PI / 2.0, -PI / 2.0 + TAU * cap, 48, Color("e0604c"), 7.0)
	# le rempart : un trait large, la face extérieure sombre
	var ferme := pts.duplicate()
	ferme.append(pts[0])
	for s in pts.size():
		var a := pts[s]
		var b := pts[(s + 1) % pts.size()]
		var n := Murs._normale(m, s)
		var coin := PackedVector2Array([a, b, b + n * Murs.REMPART, a + n * Murs.REMPART])
		c.draw_colored_polygon(coin, Color("9c9180"))
	c.draw_polyline(ferme, Color("4a4238"), 6.0)
	for q in pts:
		c.draw_circle(q, 17.0, Color("4a4238"))
		c.draw_circle(q, 13.0, Color("a89c88"))
	for g in m.portes:
		var s := int(g.s)
		var a := pts[s]
		var b := pts[(s + 1) % pts.size()]
		var p0 := a.lerp(b, float(g.t0))
		var p1 := a.lerp(b, float(g.t1))
		var n := Vector2(float(g.nx), float(g.ny))
		var trou := PackedVector2Array([p0 - n * 4.0, p1 - n * 4.0, p1 + n * (Murs.REMPART + 4.0), p0 + n * (Murs.REMPART + 4.0)])
		if g.genre == "breche":
			c.draw_colored_polygon(trou, Color("8d8270"))
			for i in 9:
				c.draw_circle(p0.lerp(p1, (i + 0.5) / 9.0) + n * (6.0 + 7.0 * float(i % 3)), 5.0, Color("5d5446"))
			continue
		c.draw_colored_polygon(trou, Color("b8ab8f"))
		if not bool(g.ouverte):
			var bat := clampf(float(g.pv) / Murs.PORTE_PV, 0.0, 1.0)
			c.draw_line(p0 + n * 3.0, p1 + n * 3.0, Color("6b4524").lerp(Color("2b1a0d"), 1.0 - bat), 9.0)
			var pp := Vector2(float(g.px), float(g.py))
			c.draw_circle(pp, 9.0, Color("2b2418"))
			c.draw_rect(Rect2(pp - Vector2(3, 4), Vector2(6, 7)), Color("ffdd78"))
			if float(g.tenue) > 0.0:
				c.draw_arc(pp, 12.0, -PI / 2.0, -PI / 2.0 + TAU * float(g.tenue) / Murs.POSTE, 32, Color("e0604c"), 4.0)

# Chemins de la carte, marais, cours d'eau, gués et ponts (bataille_champ.gd), en mètres.
static func eaux(c: CanvasItem, t: Dictionary, k: float) -> void:
	for ch in t.get("chemins", []):
		var q: Array = ch.p
		var pts := PackedVector2Array()
		for i in range(0, q.size(), 2):
			pts.append(Vector2(float(q[i]), float(q[i + 1])))
		if pts.size() >= 2:
			c.draw_polyline(pts, Color("8a7650"), 11.0 if ch.gros else 7.0)
			c.draw_polyline(pts, Color("bba77a"), 7.0 if ch.gros else 4.0)
	for m in t.get("marais", []):
		var o := Vector2(float(m.x), float(m.y))
		var r := float(m.r)
		c.draw_circle(o, r, Color(0.36, 0.42, 0.3, 0.55))
		for i in 26:
			# touffes de joncs et flaques, toujours au même endroit
			var p := o + Vector2.from_angle(i * 2.39996) * r * 0.9 * sqrt((i + 0.5) / 26.0)
			if i % 3 == 0:
				c.draw_circle(p, 13.0, Color(0.42, 0.55, 0.6, 0.55))
			else:
				for j in 3:
					c.draw_line(p + Vector2(j * 4 - 4, 0), p + Vector2(j * 5 - 5, -14), Color("2f3d22"), 1.6)
	var riv: Dictionary = t.get("riviere", {})
	if riv.is_empty():
		return
	var pts := PackedVector2Array()
	for q in riv.pts:
		pts.append(Vector2(float(q[0]), float(q[1])))
	var hw := float(riv.hw)
	c.draw_polyline(pts, Color("5d5434"), hw * 2.0 + 10.0)
	c.draw_polyline(pts, Color("3f6f86"), hw * 2.0)
	c.draw_polyline(pts, Color("5f93a8"), hw * 1.1)
	for g in riv.passages:
		var o := Vector2(float(g.x), float(g.y))
		var u := Vector2.from_angle(float(g.a))
		var n := u.orthogonal()
		var w := float(g.w)
		var l := hw + 30.0
		if g.k == "pont":
			var coin := [o - u * w / 2.0 - n * l, o + u * w / 2.0 - n * l, o + u * w / 2.0 + n * l, o - u * w / 2.0 + n * l]
			c.draw_colored_polygon(PackedVector2Array(coin), Color("8b6a44"))
			c.draw_line(coin[0], coin[3], Color("3a2815"), 3.0)
			c.draw_line(coin[1], coin[2], Color("3a2815"), 3.0)
		else:
			var pts_g := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				pts_g.append(o + u * cos(a) * w / 2.0 + n * sin(a) * l)
			c.draw_colored_polygon(pts_g, Color(0.87, 0.81, 0.62, 0.85))
			pts_g.append(pts_g[0])
			c.draw_polyline(pts_g, Color(0.27, 0.2, 0.11, 0.75), 2.0 / k)

# Un carré de 16 m (d points à l'écran), tourné vers ang. etat : choisi, montre
# (survolé), deroute, melee. Signe d'arme : croix pour l'infanterie, barre pour la
# cavalerie, disque pour le canon, trois points pour les tirailleurs.
static func carre(c: CanvasItem, pos: Vector2, ang: float, d: float, genre: String, teinte: Color, etat: Dictionary) -> void:
	var h := d * 0.5
	var r := Rect2(-h, -h, d, d)
	var clair := teinte.lerp(Color.WHITE, 0.6)
	if etat.get("deroute", false):
		teinte = teinte.lerp(Color("a3946d"), 0.75)
	c.draw_set_transform(pos, ang + PI / 2.0)
	c.draw_rect(r.grow(1.0), Color("281d14a8"))
	c.draw_rect(r, teinte)
	if d >= 10.0:
		c.draw_rect(r, Color("102433"), false, 1.0)
		var l := h * 0.73
		var signe := Color("fff5dee0")
		match genre:
			"cav", "lcav":
				c.draw_line(Vector2(-l, l), Vector2(l, -l), signe, maxf(1.4, d * 0.1), true)
			"art":
				c.draw_circle(Vector2.ZERO, l * 0.64, signe)
			"skirm":
				for i in 3:
					c.draw_circle(Vector2((i - 1) * l * 0.8, 0), d * 0.07, signe)
			_:
				c.draw_line(Vector2(-l, l), Vector2(l, -l), signe, maxf(1.1, d * 0.07), true)
				c.draw_line(Vector2(-l, -l), Vector2(l, l), signe, maxf(1.1, d * 0.07), true)
	if etat.get("choisi", false) or etat.get("montre", false):
		c.draw_rect(r, OR if etat.get("choisi", false) else IVOIRE, false, 1.6)
	# Le front : un trait clair et une pointe du côté où le carré regarde.
	c.draw_line(Vector2(-h, -h), Vector2(h, -h), clair, clampf(d * 0.1, 1.2, 4.0))
	if d >= 14.0:
		var m := clampf(d * 0.19, 2.0, 7.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-m, -h + m), Vector2(0, -h), Vector2(m, -h + m)]),
			IVOIRE if etat.get("choisi", false) else clair)
	if etat.get("melee", false):
		c.draw_circle(Vector2(0, -h), maxf(2.0, d * 0.12), Color("ff9358"))
	c.draw_set_transform(Vector2.ZERO)

# L'enseigne d'un régiment, plantée sur son carré le plus au nord : le champ
# aux couleurs du camp, la croix à sa seconde couleur ; le drapeau de l'atelier
# pour un régiment levé sur un modèle (ancien jeu, bataille.gd pavillons).
static func enseigne(c: CanvasItem, ancre: Vector2, d: float, fond: Color, croix: Color, tenue := {}) -> void:
	var haut := ancre - Vector2(0, clampf(d * 1.1, 14.0, 34.0))
	var k := clampf(d / 18.0, 0.7, 1.45)
	c.draw_line(ancre, haut, HAMPE, 3.0, true)
	c.draw_line(ancre, haut, OR, 1.0, true)
	c.draw_set_transform(haut, 0.0, Vector2.ONE * k)
	var tex: Texture2D = Drapeau.texture(tenue) if not tenue.is_empty() else null
	if tex != null:
		c.draw_texture_rect(tex, Rect2(0, 0, 22, 13), false)
		c.draw_rect(Rect2(0, 0, 22, 13), IVOIRE, false, 1.0)
		c.draw_set_transform(Vector2.ZERO)
		return
	var drap := PackedVector2Array([Vector2.ZERO, Vector2(19, 2), Vector2(16, 7), Vector2(19, 13), Vector2(0, 11)])
	c.draw_colored_polygon(drap, fond)
	drap.append(Vector2.ZERO)
	c.draw_polyline(drap, IVOIRE, 1.0, true)
	c.draw_line(Vector2(3, 6), Vector2(13, 7), croix, 1.5, true)
	c.draw_line(Vector2(8, 2), Vector2(8, 11), croix, 1.5, true)
	c.draw_set_transform(Vector2.ZERO)
