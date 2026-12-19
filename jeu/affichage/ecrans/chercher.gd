extends Control

# Écran Chercher (bouton Loupe, Ctrl+F) : « Trouver un lieu », repris de
# cartographe.gd (liste). On tape un nom, sans se soucier des accents ;
# Entrée ou un clic centre la carte sur le lieu. Ne touche que la vue.

signal ferme

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_outils.gd").T
const Donnees = preload("res://simulation/donnees.gd")
const Lecture = preload("res://affichage/lecture.gd")
const CADRE := Rect2(475, 120, 650, 560)
const MAX := 8

var pilote
var champ: LineEdit
var lignes: Array[Button] = []
var reponses: Array = []
var selection := 0
static var _entrees := []

func _ready() -> void:
	position = CADRE.position
	size = CADRE.size
	var titre := Label.new()
	titre.text = T.chercher_titre
	titre.position = Vector2(35, 22)
	titre.add_theme_font_override("font", H.police("titre"))
	titre.add_theme_font_size_override("font_size", 28)
	titre.add_theme_color_override("font_color", H.IVOIRE)
	add_child(titre)
	champ = LineEdit.new()
	champ.placeholder_text = T.saisir
	champ.position = Vector2(35, 76)
	champ.size = Vector2(580, 46)
	champ.max_length = 24
	champ.add_theme_font_size_override("font_size", 19)
	champ.text_changed.connect(func(_t): filtrer())
	champ.text_submitted.connect(func(_t): rejoindre(selection))
	champ.gui_input.connect(_touches)
	add_child(champ)
	for i in MAX:
		var b := Button.new()
		b.position = Vector2(35, 136 + 46 * i)
		b.size = Vector2(580, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		H.habiller(b, 16)
		b.pressed.connect(rejoindre.bind(i))
		add_child(b)
		lignes.append(b)
	var aide := Label.new()
	aide.text = T.chercher_aide
	aide.position = Vector2(0, CADRE.size.y - 42)
	aide.size = Vector2(CADRE.size.x, 24)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.add_theme_color_override("font_color", H.PALE)
	add_child(aide)
	filtrer()
	champ.grab_focus.call_deferred()

func _draw() -> void:
	H.ecrin(self, Rect2(Vector2.ZERO, size))

# Nom sans accents ni tirets, en minuscules : « Évreux » se trouve par « evreux ».
static func simple(s: String) -> String:
	var a := s.to_lower().strip_edges()
	var de := "àâäáãåéèêëíìîïóòôöõøúùûüçñý-'’"
	var vers := "aaaaaaeeeeiiiioooooouuuucny   "
	for i in de.length():
		a = a.replace(de[i], vers[i])
	return a.replace("œ", "oe").replace("æ", "ae")

# Tous les lieux connus : villes et forts de 1607, sites à fonder, puis villes et bourgs d'Europe.
static func entrees(monde = null) -> Array:
	if _entrees.is_empty():
		var vus := {}
		var d := Donnees.lire("lieux")
		for l in d.get("lieux", []) + d.get("sites", []):
			vus[l.id] = true
			var m := str(l.get("maitre", l.get("fondateur", "")))
			var maitre := Lecture.nom_du_camp(monde, m) if monde != null and m != "" else m
			_entrees.append({"id": l.id, "nom": l.nom, "simple": simple(l.nom), "detail": maitre,
				"p": Lecture.vers_carte(l.lon, l.lat), "poids": int(l.get("taille", 0))})
		for l in Donnees.lire("localites").get("lieux", []):
			if not vus.has(l.id):
				_entrees.append({"id": l.id, "nom": l.nom, "simple": simple(l.nom), "detail": str(l.get("province", "")),
					"p": Lecture.vers_carte(l.lon, l.lat), "poids": 1 if l.get("genre") == "ville" else 0})
	return _entrees

# Les lieux dont le nom contient « texte » : ceux qui commencent par lui d'abord,
# puis les plus grands, puis par ordre alphabétique ; au plus MAX.
static func chercher(texte: String, liste: Array) -> Array:
	var cle := simple(texte)
	if cle.is_empty():
		return []
	var r := liste.filter(func(e): return e.simple.contains(cle))
	r.sort_custom(func(a, b):
		var sa: int = int(a.simple.begins_with(cle)) * 10 + a.poids
		var sb: int = int(b.simple.begins_with(cle)) * 10 + b.poids
		return sa > sb if sa != sb else a.nom < b.nom)
	return r.slice(0, MAX)

func filtrer() -> void:
	reponses = chercher(champ.text, entrees(pilote.partie.monde if pilote != null else null))
	selection = 0
	_montrer()

func _montrer() -> void:
	for i in MAX:
		var b := lignes[i]
		b.visible = i < reponses.size() or (i == 0 and champ.text.strip_edges() != "")
		if i >= reponses.size():
			b.text = "  " + T.aucun
			b.disabled = true
			H.allumer(b, false)
			continue
		b.disabled = false
		var e: Dictionary = reponses[i]
		b.text = "  %s%s" % [e.nom, ("   ·   " + e.detail) if e.detail != "" else ""]
		H.allumer(b, i == selection)

func _touches(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match e.keycode:
		KEY_UP: selection = maxi(0, selection - 1)
		KEY_DOWN: selection = mini(maxi(0, reponses.size() - 1), selection + 1)
		KEY_ESCAPE:
			ferme.emit()
			queue_free()
		_: return
	_montrer()
	champ.accept_event()

func rejoindre(i: int) -> void:
	if i >= reponses.size():
		return
	var o := get_tree().get_first_node_in_group("outils_carte")
	if o != null:
		o.situer(reponses[i].p, 5.0, str(reponses[i].get("id", "")))
		o._annoncer(T.rejoint % reponses[i].nom)
	ferme.emit()
	queue_free()
