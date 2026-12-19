extends Control

# Fiche d'un lieu (chantier AF-5), reprise de la fiche de cartographe.gd :
# un écrin à gauche sous la barre, la carte reste visible. En tête le genre,
# le nom et le maître ; puis garnison, fortifications, marché, ordre public,
# siège ; la distance à l'armée du joueur ; enfin les actions possibles ici.
# Lit l'état par lecture_lieu.gd, agit par pilote.essayer, ne modifie rien.

signal ferme
signal ouvrir(nom: String)   # la scène ouvre un autre écran (Contrats → Compagnie)

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/ecrans/textes_lieu.gd").T
const LL = preload("res://affichage/lecture_lieu.gd")
const Lecture = preload("res://affichage/lecture.gd")
const HAUT := 52.0
const LARGEUR := 380.0

var pilote             # fourni par la scène
var scene              # scène de partie, pour annoncer le résultat d'un ordre
var lieu := ""         # id du lieu montré
var fiche := {}        # dernière lecture
var ligne := false     # « Ligne » : chemin de ravitaillement et fronts (calque 45_fronts)
var _texte: RichTextLabel
var _actes: HFlowContainer
var _signature := ""
var _signature_actes := ""
var _attente := 0.0
var menu := ""         # action à choix ouverte (lever un régiment, travaux, sort), "" sinon

func _ready() -> void:
	position = Vector2(0, HAUT)
	size = Vector2(LARGEUR, 420)
	var col := VBoxContainer.new()
	col.position = Vector2(22, 18)
	col.size = Vector2(LARGEUR - 44, size.y - 36)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var tete := HBoxContainer.new()
	col.add_child(tete)
	_texte = RichTextLabel.new()
	_texte.bbcode_enabled = true
	_texte.fit_content = true
	_texte.scroll_active = false
	_texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texte.add_theme_font_override("normal_font", H.police("texte"))
	_texte.add_theme_font_override("bold_font", H.police("titre"))
	_texte.add_theme_color_override("default_color", H.IVOIRE)
	_texte.add_theme_font_size_override("normal_font_size", 16)
	_texte.add_theme_font_size_override("bold_font_size", 26)
	tete.add_child(_texte)
	var x := Button.new()
	x.text = "✕"
	x.tooltip_text = T.fermer
	x.custom_minimum_size = Vector2(36, 34)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	H.habiller(x, 18)
	x.pressed.connect(fermer)
	tete.add_child(x)
	_actes = HFlowContainer.new()
	_actes.add_theme_constant_override("h_separation", 6)
	_actes.add_theme_constant_override("v_separation", 6)
	col.add_child(_actes)
	rafraichir()

func _draw() -> void:
	H.ecrin(self, Rect2(4, 6, size.x - 6, size.y - 12))

func _process(dt: float) -> void:
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.5
		rafraichir()

func fermer() -> void:
	ferme.emit()
	queue_free()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		fermer()

# Relit la fiche ; ne reconstruit les nœuds que si elle a changé.
func rafraichir() -> void:
	if pilote == null or lieu == "":
		return
	var monde = pilote.partie.monde
	var camp := Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode)
	var choisie := str(scene.pions.choisi) if scene != null and scene.get("pions") != null else ""
	fiche = LL.fiche(monde, pilote.joueur, camp, lieu, choisie)
	if not fiche.get("a_moi", false):
		ligne = false
	else:
		fiche["actions"] = fiche.get("actions", []) + [{"cle": "ligne_fermer" if ligne else "ligne", "refus": ""}]
	if _texte == null:
		return
	var sig := texte(fiche)
	var actes := var_to_str(actions())
	if sig == _signature and actes == _signature_actes:
		return
	_signature = sig
	_texte.text = sig
	# Les boutons ne se refont que si les actions changent (pas à chaque km parcouru).
	if actes != _signature_actes:
		_signature_actes = actes
		for b in _actes.get_children():
			b.queue_free()
		for a in actions():
			_actes.add_child(_bouton(a))
	if is_inside_tree():
		_ajuster.call_deferred()

# Boutons montrés : ceux de la fiche, ou les choix de l'action ouverte et « Retour ».
func actions() -> Array:
	for a in fiche.get("actions", []):
		if a.cle == menu and a.has("choix"):
			return a.choix + [{"cle": "retour", "type": "", "donnees": {}, "refus": ""}]
	menu = ""
	return fiche.get("actions", [])

# La hauteur de l'écrin suit le contenu.
func _ajuster() -> void:
	size.y = get_child(0).get_combined_minimum_size().y + 40
	queue_redraw()

# Texte de la fiche (BBCode), sans les boutons.
static func texte(f: Dictionary) -> String:
	if f.is_empty():
		return ""
	var or_ := "[color=#%s]" % H.OR.to_html(false)
	var pale := "[color=#%s]" % H.PALE.to_html(false)
	var s := "%s[font_size=13]%s[/font_size][/color]\n[b]%s[/b]\n" % [or_, T[f.genre], f.nom]
	var qui: String = f.maitre_nom if f.maitre != "" else (T.a_fonder % f.annee if f.annee > 0 else T.sans_maitre)
	if f.a_moi:
		qui = T.a_vous % qui
	elif f.hostile:
		qui = T.en_guerre % qui
	s += "%s%s%s[/color]\n" % [pale, (f.province + "  ·  ") if f.province != "" else "", qui]
	var lignes := []
	lignes.append([T.garnison, T.garnison_vide if f.garnison <= 0 else T.garnison_seule % f.garnison
		if f.garnison_pleine <= 0 else T.garnison_val % [f.garnison, f.garnison_pleine]])
	if f.fort >= 0:
		var niveau: String = T.fort_val[clampi(f.fort, 0, 3)]
		if f.has("place") and int(f.place.cout) == 0:
			niveau += "  ·  " + T.place_max
		lignes.append([T.fort_niveau, niveau])
	if f.has("place"):
		if f.place.reserve:
			lignes.append([T.place_reserve, T.place_reserve_val % int(f.place.renfort)])
		lignes.append([T.place_tient, T.place_tient_val % int(f.place.duree)])
	if not f.marche.is_empty() and f.maitre != "":
		lignes.append([T.marche, T.marche_val % [f.marche.rations, f.marche.jour]])
	if f.ordre >= 0:
		lignes.append([T.ordre, T.ordre_val % f.ordre])
	if f.has("en_chantier"):
		lignes.append([T.chantier, T.en_chantier % f.en_chantier])
	if not f.siege.is_empty():
		lignes.append([T.siege, T.siege_val % [f.siege_nom, int(f.siege.get("jours", 0)), int(f.siege.get("besoin", 0))]])
		var travaux: Dictionary = f.siege.get("travaux", {})
		if f.get("siege_a_moi", false):
			if not travaux.is_empty():
				lignes.append([T.siege_travaux, ", ".join(travaux.keys().map(func(k):
					var nom: String = T.get("chantier_" + k, k)
					var reste := int(travaux[k]) - int(f.get("jour", 0))
					return T.travaux_jours % [nom, reste] if reste > 0 else T.travaux_pret % nom))])
			lignes.append([T.siege_sort, T.sorts.get(str(f.siege.get("sort", "")), T.sans_objet)])
	if f.get("levee", {}).has("type"):
		lignes.append([T.levee, T.levee_val % [f.levee.nom, int(f.levee.get("jours", 0))]])
	if not f.get("depot", {}).is_empty():
		var auto := str(f.depot.get("auto", ""))
		lignes.append([T.depot_titre, T.depot_auto % [int(f.depot.vivres), f.depot.get("auto_nom", auto)]
			if auto != "" else T.depot_val % int(f.depot.vivres)])
	for l in lignes:
		s += "\n%s%s[/color]   %s" % [pale, l[0], l[1]]
	s += "\n\n" + or_
	if f.armee == "":
		s += T.sans_armee
	elif f.get("ici", false):
		s += T.distance_ici % f.armee_nom
	elif f.get("refus_marche", "") != "":
		s += T.distance_refus % [f.armee_nom, f.refus_marche]
	else:
		s += T.distance % [f.armee_nom, f.km, maxi(1, f.jours)]
	return s + "[/color]"

func _bouton(a: Dictionary) -> Button:
	var b := Button.new()
	b.text = a.texte if a.has("texte") else T[a.cle] % a.n if a.has("n") else T[a.cle]
	if a.cle == "retour":
		b.text = T.retour
	b.custom_minimum_size = Vector2(0, 38)
	H.habiller(b, 15)
	b.disabled = a.refus != ""
	b.tooltip_text = a.refus if a.refus not in ["", "-", "?"] else ""
	b.pressed.connect(agir.bind(a))
	return b

# Une action de la fiche : un ordre par le pilote, ou l'écran Compagnie pour les contrats.
func agir(a: Dictionary) -> String:
	if a.cle in ["ligne", "ligne_fermer"]:
		ligne = not ligne
		_signature_actes = ""
		rafraichir()
		return ""
	if a.cle == "contrats":
		ouvrir.emit("gouvernement")
		return ""
	if a.has("choix") or a.cle == "retour":
		menu = a.cle if a.has("choix") else ""
		_signature_actes = ""
		_signature = ""
		rafraichir()
		return ""
	var r: String = pilote.essayer(a.type, a.donnees)
	if scene != null and scene.get("interface") != null:
		scene.interface.annoncer(T.refus % r if r != "" else (T.ordre_donne % [fiche.armee_nom, fiche.nom]
			if a.type == "marcher" else T.fait))
	menu = ""
	_signature_actes = ""
	rafraichir()
	return r
