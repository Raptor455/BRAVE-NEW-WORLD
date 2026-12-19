extends Control

# Écran Vues (bouton Carte, M) : petit cartouche au-dessus des boutons de carte,
# repris de la barre d'outils de cartographe.gd. Mode Auto / Relief / Pays,
# routes, mesure, cadrages (l'Europe reste sur la touche A). Il agit par le calque 80_outils (groupe « outils_carte »)
# et ne touche que la vue, jamais l'état du jeu.

signal ferme

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_outils.gd").T
const CADRE := Rect2(1160, 452, 322, 388)

var pilote
var boutons := {}
var _attente := 0.0

func _ready() -> void:
	position = CADRE.position
	size = CADRE.size
	var titre := Label.new()
	titre.text = T.vues_titre
	titre.position = Vector2(16, 10)
	titre.add_theme_font_override("font", H.police("titre"))
	titre.add_theme_font_size_override("font_size", 21)
	titre.add_theme_color_override("font_color", H.IVOIRE)
	add_child(titre)
	_bouton("fermer", "✕", T.fermer_aide, Rect2(CADRE.size.x - 42, 10, 30, 30))
	var y := 50.0
	for rubrique in [[T.mode, ["auto", "relief", "pays"]], [T.outils, ["routes", "mesurer", "courbes"]],
			[T.cadrages, ["ameriques", "compagnie", "capitale"]], [T.zoom, ["region", "local"]],
			[T.royaume, ["pays_vue", "provinces", "fronts"]]]:
		var l := Label.new()
		l.text = rubrique[0]
		l.position = Vector2(16, y)
		l.add_theme_font_override("font", H.police("gras"))
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", H.OR)
		add_child(l)
		var cles: Array = rubrique[1]
		var w := (CADRE.size.x - 32 - 6 * (cles.size() - 1)) / cles.size()
		for i in cles.size():
			var c: String = cles[i]
			var k := "mesure" if c == "mesurer" else c
			_bouton(c, T[k], T.get(k + "_aide", ""), Rect2(16 + i * (w + 6), y + 20, w, 36))
		y += 66
	rafraichir()

func _draw() -> void:
	H.ecrin(self, Rect2(Vector2.ZERO, size))

func _bouton(cle: String, texte: String, aide: String, r: Rect2) -> Button:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = aide
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	H.habiller(b, 14)
	b.pressed.connect(_agir.bind(cle))
	add_child(b)
	boutons[cle] = b
	return b

func outils() -> Node:
	return get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null

func _agir(cle: String) -> void:
	if cle == "fermer":
		ferme.emit()
		queue_free()
		return
	var o := outils()
	if o == null:
		return
	var texte: String
	if cle in ["pays_vue", "provinces", "fronts"]:
		var p := get_tree().get_first_node_in_group("provinces_carte")
		texte = p.action("pays" if cle == "pays_vue" else cle) if p != null else ""
	else:
		texte = o.action(cle)
	o._annoncer(texte)
	# La mesure se fait sur la carte : le cartouche s'efface pour la laisser libre.
	if cle == "mesurer" and o.mesurer:
		ferme.emit()
		queue_free()
		return
	rafraichir()

# Allume le mode choisi, les routes si elles sont montrées, la mesure en cours.
func rafraichir() -> void:
	var o := outils()
	if o == null:
		return
	for c in ["auto", "relief", "pays"]:
		H.allumer(boutons[c], o.mode() == c)
	H.allumer(boutons.routes, o.routes())
	H.allumer(boutons.mesurer, o.mesurer)
	H.allumer(boutons.courbes, o.courbes)
	var p := get_tree().get_first_node_in_group("provinces_carte")
	if p != null:
		H.allumer(boutons.pays_vue, p.actif and p.vue == "pays")
		H.allumer(boutons.provinces, p.actif and p.vue == "provinces")
		H.allumer(boutons.fronts, p.actif and p.vue == "fronts")

func _process(dt: float) -> void:
	_attente += dt
	if _attente >= 0.25:
		_attente = 0.0
		rafraichir()
