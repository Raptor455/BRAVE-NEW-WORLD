extends Control

# Histogramme des jours de grains des marchés (Greniers du royaume, touche X) :
# une barre par tranche, aux tons de la carte (pénurie, moins de 30 jours, bon).
# Reçoit « valeurs » = lecture_vivres.bilan().

const H = preload("res://affichage/theme.gd")
const LV = preload("res://affichage/lecture_vivres.gd")
const TV = preload("res://affichage/ecrans/textes_vivres.gd").T
const TONS := [LV.PENURIE, LV.FRAGILE, LV.FRAGILE, LV.BON, LV.BON]

var valeurs := {}

func _init() -> void:
	custom_minimum_size = Vector2(0, 132)
	mouse_filter = Control.MOUSE_FILTER_PASS

func _draw() -> void:
	var n: Array = valeurs.get("tranches", [])
	if n.is_empty():
		return
	var texte := H.police("texte")
	var gras := H.police("gras")
	draw_string(texte, Vector2(4, 16), TV.histogramme, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(H.IVOIRE, 0.75))
	var haut := maxf(1.0, float(n.max()))
	var large := (size.x - 8) / n.size()
	var bas := 104.0
	for i in n.size():
		var h := 72.0 * float(n[i]) / haut
		var x := 4 + i * large
		draw_rect(Rect2(x + 6, bas - h, large - 12, h), TONS[i])
		draw_string(gras, Vector2(x, bas - h - 4), str(n[i]), HORIZONTAL_ALIGNMENT_CENTER, large, 14, H.IVOIRE)
		draw_string(texte, Vector2(x, bas + 18), TV.jours.replace("%d", TV.tranches[i]), HORIZONTAL_ALIGNMENT_CENTER, large, 13,
			Color(H.IVOIRE, 0.7))
	draw_line(Vector2(4, bas), Vector2(size.x - 4, bas), H.TRAIT)
