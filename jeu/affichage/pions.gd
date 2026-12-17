extends Node2D

# Pions de la carte : compagnies (et armées quand les troupes seront branchées).
# Petits carrés de taille fixe à l'écran, lisibles à faible zoom, nord en haut.
# Ne lit que la liste préparée par lecture.gd.

const COTE := 16.0
const TAILLE_TEXTE := 15

var terrain        # terrain.gd, pour passer des positions de carte à l'écran
var liste: Array = []
var joueur := ""

func montrer(pions: Array) -> void:
	liste = pions
	queue_redraw()

func _draw() -> void:
	if terrain == null:
		return
	var police := ThemeDB.fallback_font
	for p in liste:
		var s: Vector2 = terrain.ecran(p.p)
		if not Rect2(-40, -40, 1680, 980).has_point(s):
			continue
		var a_moi: bool = p.joueur == joueur
		var cote := COTE + (4.0 if a_moi else 0.0)
		var carre := Rect2(s - Vector2(cote, cote) / 2.0, Vector2(cote, cote))
		draw_rect(carre.grow(2.0), Color(0.08, 0.06, 0.04, 0.85))
		draw_rect(carre, p.bord)
		draw_rect(carre.grow(-3.0), p.fond)
		var texte: String = p.nom
		var o := s + Vector2(cote / 2.0 + 6.0, TAILLE_TEXTE * 0.35)
		draw_string_outline(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, 4, Color(0.08, 0.06, 0.04, 0.9))
		draw_string(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, TAILLE_TEXTE, Color(1.0, 0.95, 0.82))
