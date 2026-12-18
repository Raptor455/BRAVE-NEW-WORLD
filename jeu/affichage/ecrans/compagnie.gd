extends Control

# Écran « Compagnie » : un volet de 450 px à gauche, la carte reste jouable à droite.
# Sans compagnie, il montre la création (nom, couleurs, lieu). Avec, quatre
# rubriques décrites par compagnie_table.gd : Troupe, Contrats, Caisse, Renom.
# Il lit l'état par la table et agit par le pilote ; il n'écrit jamais l'état.
# Ouvert par le blason de la barre (touche G) en mode compagnie ; la scène le ferme
# sur Échap, le bouton ✕ émet « ferme » puis le libère.

const Table = preload("res://affichage/ecrans/compagnie_table.gd")
const T = Table.T

# Habillage commun (theme.gd) : le texte est ivoire sur le bleu nuit du cabinet.
const H = preload("res://affichage/theme.gd")
const CUIR := H.NUIT
const CUIR_CLAIR := H.CASE
const OR := H.OR
const PAPIER := H.IVOIRE
const ENCRE := H.IVOIRE
const PALE := Color(H.PALE, 0.6)
const ROUGE := H.ALERTE
const HAUT := 52.0
const LARGEUR := 450.0

signal ferme

var pilote                      # affichage/pilote.gd, donné par la scène de partie
var rubrique := "troupe"
var onglets := {}
var corps: VBoxContainer
var titre: Label
var blason: Panel
var _vu = null                  # dernière lecture montrée : on ne refait le volet qu'au changement
var _attente := 0.0
# Création
var champ_nom: LineEdit
var choix_fond: OptionButton
var choix_filet: OptionButton
var choix_lieu: OptionButton
var refus: Label
var _lieux := []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var volet := Panel.new()
	volet.position = Vector2(0, HAUT)
	volet.size = Vector2(LARGEUR, 900 - HAUT)
	volet.add_theme_stylebox_override("panel", _style(Color(H.ARDOISE, 0.98), H.CUIVRE, 0, 0, 2, 0))
	add_child(volet)
	var boite := VBoxContainer.new()
	boite.position = Vector2(18, 12)
	boite.size = Vector2(LARGEUR - 36, 900 - HAUT - 24)
	boite.add_theme_constant_override("separation", 10)
	volet.add_child(boite)

	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 12)
	boite.add_child(tete)
	blason = Panel.new()
	blason.custom_minimum_size = Vector2(44, 44)
	tete.add_child(blason)
	titre = _texte(24, ENCRE)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.clip_text = true
	tete.add_child(titre)
	var fermer := _bouton("✕", T.fermer_aide, Vector2(40, 40))
	fermer.pressed.connect(fermer_ecran)
	tete.add_child(fermer)
	boite.add_child(_filet())

	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 6)
	boite.add_child(barre)
	for r in Table.RUBRIQUES:
		var b := _bouton(r.titre, "", Vector2(98, 38))
		b.pressed.connect(choisir.bind(r.cle))
		barre.add_child(b)
		onglets[r.cle] = b

	corps = VBoxContainer.new()
	corps.add_theme_constant_override("separation", 8)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boite.add_child(corps)
	rafraichir()

func _process(dt: float) -> void:
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.25
		rafraichir()

func fermer_ecran() -> void:
	ferme.emit()
	queue_free()

func choisir(cle: String) -> void:
	rubrique = cle
	_vu = null
	rafraichir()

func rafraichir() -> void:
	if pilote == null:
		return
	var vue := Table.lire(pilote.partie.monde, pilote.joueur)
	var cle := [vue, rubrique]
	if cle == _vu:
		return
	var creation_ouverte := champ_nom != null and is_instance_valid(champ_nom)
	if vue.compagnie.is_empty() and creation_ouverte:
		return  # garder ce que le joueur est en train de saisir
	_vu = cle
	for n in corps.get_children():
		n.queue_free()
	var c: Dictionary = vue.compagnie
	for b in onglets.values():
		b.visible = not c.is_empty()
	if c.is_empty():
		titre.text = T.creation
		blason.add_theme_stylebox_override("panel", _style(CUIR_CLAIR, OR, 1, 1, 1, 1))
		_creation()
		return
	champ_nom = null
	titre.text = c.nom
	blason.add_theme_stylebox_override("panel", _style(Color(c.couleurs[0]), Color(c.couleurs[1]), 5, 5, 5, 5))
	for k in onglets:
		var actif: bool = k == rubrique
		onglets[k].add_theme_stylebox_override("normal", _style(OR if actif else CUIR_CLAIR, OR, 1, 1, 1, 1))
		onglets[k].add_theme_stylebox_override("hover", _style(OR.lightened(0.1) if actif else CUIR_CLAIR.lightened(0.15), OR, 1, 1, 1, 1))
		onglets[k].add_theme_color_override("font_hover_color", CUIR if actif else PAPIER)
		onglets[k].add_theme_color_override("font_color", CUIR if actif else PAPIER)
	for r in vue.rubriques:
		if r.cle == rubrique:
			_montrer_rubrique(r)

func _montrer_rubrique(r: Dictionary) -> void:
	for l in r.lignes:
		var ligne := HBoxContainer.new()
		ligne.tooltip_text = l.aide
		ligne.mouse_filter = Control.MOUSE_FILTER_PASS
		var lib := _texte(18, PALE if l.grise else ENCRE)
		lib.text = l.libelle
		lib.custom_minimum_size = Vector2(190, 0)
		lib.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # en face de la première ligne d'une valeur sur plusieurs lignes
		lib.mouse_filter = Control.MOUSE_FILTER_PASS
		var val := _texte(18, PALE if l.grise else ENCRE)
		val.text = l.texte
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.mouse_filter = Control.MOUSE_FILTER_PASS
		ligne.add_child(lib)
		ligne.add_child(val)
		corps.add_child(ligne)
	if r.offres == null:
		return
	var o: Dictionary = r.offres
	corps.add_child(_filet())
	var t := _texte(20, ENCRE)
	t.text = o.titre
	corps.add_child(t)
	if o.liste.is_empty():
		var vide := _texte(16, PALE)
		vide.text = o.aide
		vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		corps.add_child(vide)
	for offre in o.liste:
		var ligne := HBoxContainer.new()
		var txt := _texte(17, ENCRE)
		txt.text = str(offre.get("texte", ""))
		txt.tooltip_text = str(offre.get("aide", ""))
		txt.mouse_filter = Control.MOUSE_FILTER_PASS
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ligne.add_child(txt)
		var b := _bouton(T.signer, "" if o.signable else T.signer_attend % o.commande, Vector2(96, 36))
		b.disabled = not o.signable
		b.pressed.connect(signer.bind(o.commande, offre.get("id")))
		ligne.add_child(b)
		corps.add_child(ligne)
	refus = _texte(16, ROUGE)
	refus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.add_child(refus)

# Signe une offre du lieu ; le refus éventuel s'affiche sous la liste.
func signer(commande: String, offre) -> String:
	var r: String = pilote.envoyer(commande, {"offre": offre})
	refus.text = "" if r == "" else T.refus % r
	return r

func _creation() -> void:
	var aide := _texte(16, ENCRE)
	aide.text = T.creation_aide
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.add_child(aide)
	champ_nom = LineEdit.new()
	champ_nom.text = T.nom_defaut
	champ_nom.max_length = 40
	champ_nom.add_theme_font_size_override("font_size", 18)
	champ_nom.add_theme_stylebox_override("normal", _style(H.NUIT, H.TRAIT, 1, 1, 1, 1))
	champ_nom.add_theme_stylebox_override("focus", _style(H.NUIT, OR, 1, 1, 1, 1))
	champ_nom.add_theme_color_override("font_color", ENCRE)
	champ_nom.add_theme_color_override("caret_color", ENCRE)
	_champ(T.nom, champ_nom)
	choix_fond = _choix_couleur(0)
	_champ(T.fond, choix_fond)
	choix_filet = _choix_couleur(1)
	_champ(T.filet, choix_filet)
	choix_lieu = OptionButton.new()
	choix_lieu.add_theme_font_size_override("font_size", 18)
	_lieux = Table.lieux_depart()
	for i in _lieux.size():
		choix_lieu.add_item(_lieux[i].nom)
		if _lieux[i].id == Table.LIEU_DEFAUT:
			choix_lieu.select(i)
	_champ(T.lieu_depart, choix_lieu)
	var lever := _bouton(T.lever, "", Vector2(0, 44))
	lever.pressed.connect(lever_compagnie)
	corps.add_child(lever)
	refus = _texte(16, ROUGE)
	refus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.add_child(refus)

# Envoie la création par le pilote ; le refus éventuel s'affiche sous le bouton.
func lever_compagnie() -> String:
	var donnees := {
		"nom": champ_nom.text,
		"couleurs": [Table.COULEURS[choix_fond.selected][1], Table.COULEURS[choix_filet.selected][1]],
		"lieu": _lieux[choix_lieu.selected].id if choix_lieu.selected >= 0 else "",
	}
	var r: String = pilote.lever_compagnie(donnees)
	refus.text = "" if r == "" else T.refus % r
	if r == "":
		champ_nom = null
		_vu = null
		rafraichir()
	return r

func _choix_couleur(defaut: int) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 18)
	for k in Table.COULEURS:
		var img := Image.create(18, 18, false, Image.FORMAT_RGB8)
		img.fill(Color(k[1]))
		o.add_icon_item(ImageTexture.create_from_image(img), k[0])
	o.select(defaut)
	return o

func _champ(libelle: String, champ: Control) -> void:
	var l := _texte(16, PALE)
	l.text = libelle
	corps.add_child(l)
	corps.add_child(champ)

func _filet() -> ColorRect:
	var f := ColorRect.new()
	f.color = Color(OR, 0.7)
	f.custom_minimum_size = Vector2(0, 2)
	return f

func _bouton(texte: String, aide: String, taille: Vector2) -> Button:
	var b := Button.new()
	b.text = texte
	b.tooltip_text = aide
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _style(CUIR_CLAIR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("hover", _style(CUIR_CLAIR.lightened(0.15), OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("pressed", _style(OR, OR, 1, 1, 1, 1))
	b.add_theme_stylebox_override("disabled", _style(Color(CUIR_CLAIR, 0.45), Color(OR, 0.35), 1, 1, 1, 1))
	b.add_theme_color_override("font_color", PAPIER)
	b.add_theme_color_override("font_hover_color", PAPIER)
	b.add_theme_color_override("font_disabled_color", Color(PAPIER, 0.45))
	return b

func _texte(taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l

static func _style(fond: Color, bord: Color, g: int, h: int, d: int, b: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.border_width_left = g
	s.border_width_top = h
	s.border_width_right = d
	s.border_width_bottom = b
	s.content_margin_left = 8
	s.content_margin_right = 8
	return s
