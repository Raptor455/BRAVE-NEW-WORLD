extends Control

# Ligne de tête de l'écran État-major : portrait gravé du chef (portraits.gd),
# son nom, ses étoiles, ses traits et son état. Reçoit « valeurs » =
# {nom, pays, etoiles, traits [textes], etat (texte), alerte (bool)}.

const H = preload("res://affichage/theme.gd")
const Portraits = preload("res://affichage/portraits.gd")
const COTE := 104.0

var valeurs := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	custom_minimum_size = Vector2(0, COTE + 8)

func _draw() -> void:
	var e := int(valeurs.get("etoiles", 0))
	var tex := Portraits.texture(String(valeurs.get("nom", "")), String(valeurs.get("pays", "")), mini(e, 3), e >= 4)
	if tex != null:
		draw_texture_rect(tex, Rect2(2, 2, COTE, COTE), false)
	var x := COTE + 14.0
	var large := size.x - x - 4
	draw_string(H.police("titre"), Vector2(x, 28), String(valeurs.get("nom", "")), HORIZONTAL_ALIGNMENT_LEFT, large, 24, H.IVOIRE)
	draw_string(H.police("gras"), Vector2(x, 52), "★".repeat(e) + "☆".repeat(5 - e), HORIZONTAL_ALIGNMENT_LEFT, large, 18, H.OR)
	draw_string(H.police("texte"), Vector2(x, 76), ", ".join(valeurs.get("traits", [])), HORIZONTAL_ALIGNMENT_LEFT, large, 15, H.PALE)
	draw_string(H.police("texte"), Vector2(x, 98), String(valeurs.get("etat", "")), HORIZONTAL_ALIGNMENT_LEFT, large, 15,
		H.ALERTE if valeurs.get("alerte", false) else H.IVOIRE)
