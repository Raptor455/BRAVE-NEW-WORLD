extends Node2D

# Noms des lieux sur la carte, à taille fixe à l'écran. Les plus importants
# d'abord ; un nom qui chevaucherait un nom déjà écrit est omis. Plus on
# zoome, plus les petits lieux apparaissent (capitales toujours écrites).

const Lecture = preload("res://affichage/lecture.gd")

# Zoom à partir duquel chaque rang est écrit, taille du texte et point par rang.
const ZOOM_RANG := [0.0, 0.9, 2.2, 5.0]
const TAILLE_RANG := [19, 16, 14, 13]
const ENCRE := Color(0.17, 0.12, 0.08)
const HALO := Color(0.97, 0.92, 0.80, 0.85)

# Zones de l'interface où l'on n'écrit pas : barre du haut, colonne des boutons de carte.
const INTERDITS := [Rect2(0, 0, 1600, 60), Rect2(690, 0, 220, 95), Rect2(1480, 630, 120, 270)]
const VUE := Rect2(0, 0, 1600, 900)

var terrain
var pions          # pions.gd : leurs étiquettes passent avant les noms

var _vue := []
var _largeurs := {}     # largeur de chaque nom à sa taille, mesurée une fois

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var vue := [terrain.centre, terrain.zoom, pions.revision if pions != null else 0]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _draw() -> void:
	if terrain == null:
		return
	var police := ThemeDB.fallback_font
	var pris: Array[Rect2] = []          # noms déjà écrits (avec une marge)
	var occupe: Array[Rect2] = []        # interface et étiquettes des pions (sans marge)
	occupe.append_array(INTERDITS)
	if pions != null:
		for z in pions.zones():
			if z.has("boite"):
				occupe.append(z.boite)
		for b in pions.boites_mer():
			occupe.append(b)
	var ecran := Rect2(-80, -20, 1760, 940)
	for n in Lecture.noms_de_lieux():
		var r: int = n.rang
		if terrain.zoom < ZOOM_RANG[r]:
			break
		var s: Vector2 = terrain.ecran(n.p)
		if not ecran.has_point(s):
			continue
		var taille: int = TAILLE_RANG[r]
		if not _largeurs.has(n.nom + str(taille)):
			_largeurs[n.nom + str(taille)] = police.get_string_size(n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		var largeur: float = _largeurs[n.nom + str(taille)]
		# Le nom s'écrit au-dessus du lieu, pour laisser le lieu au pion qui s'y tient.
		var o := s + Vector2(-largeur / 2.0, -15.0)
		var boite := Rect2(o - Vector2(2, taille * 0.85), Vector2(largeur + 4, taille))
		if not VUE.encloses(boite):
			continue
		var libre := true
		for b in pris:
			if b.intersects(boite.grow(4.0)):
				libre = false
				break
		for b in occupe:
			if b.intersects(boite):
				libre = false
				break
		if not libre:
			continue
		pris.append(boite)
		if terrain.zoom < 4.0:
			draw_circle(s, 3.5 if r == 0 else 2.5, ENCRE)
		draw_string_outline(police, o, n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 4, HALO)
		draw_string(police, o, n.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, ENCRE)

