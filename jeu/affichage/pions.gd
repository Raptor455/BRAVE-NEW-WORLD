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
	for z in zones():
		var carre: Rect2 = z.carre
		draw_rect(carre.grow(2.0), Color(0.08, 0.06, 0.04, 0.85))
		draw_rect(carre, z.p.bord)
		draw_rect(carre.grow(-3.0), z.p.fond)
		if z.texte == "":
			continue
		draw_string_outline(police, z.o, z.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, 4, Color(0.08, 0.06, 0.04, 0.9))
		draw_string(police, z.o, z.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, Color(1.0, 0.95, 0.82))
