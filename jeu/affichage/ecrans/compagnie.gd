extends Control

# Écran « Compagnie » : un volet de 450 px à gauche, la carte reste jouable à droite.
# Sans compagnie, il montre la création (nom, couleurs, lieu). Avec, quatre
# rubriques décrites par compagnie_table.gd : Troupe, Contrats, Caisse, Renom, Maison.
# Il lit l'état par la table et agit par le pilote ; il n'écrit jamais l'état.
# Ouvert par le blason de la barre (touche G) en mode compagnie ; la scène le ferme
# sur Échap, le bouton ✕ émet « ferme » puis le libère.

const Table = preload("res://affichage/ecrans/compagnie_table.gd")
const T = Table.T
const Lecture = preload("res://affichage/lecture.gd")
const Caisse = preload("res://affichage/lecture_caisse.gd")
const Courbe = preload("res://affichage/ecrans/courbe_tresor.gd")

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
var champ_capitaine: LineEdit
var champ_age: SpinBox
var champ_maison: LineEdit
var champ_devise: LineEdit
var choix_origine: OptionButton
var choix_famille: OptionButton
var aide_origine: Label
var _arme := ""                 # action à confirmer d'un second clic (Rompre)
var refus: Label
var _lieux := []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Même écrin que les autres fenêtres (fenetre.gd) : cadre, double filet, rivets.
	var volet := Panel.new()
	volet.position = Vector2(4, HAUT + 6)
	volet.size = Vector2(LARGEUR - 6, 900 - HAUT - 12)
	volet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	volet.draw.connect(func(): H.ecrin(volet, Rect2(Vector2.ZERO, volet.size)))
	add_child(volet)
	var boite := VBoxContainer.new()
	boite.position = Vector2(14, 10)
	boite.size = Vector2(LARGEUR - 34, 900 - HAUT - 34)
	boite.add_theme_constant_override("separation", 10)
	volet.add_child(boite)

	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 12)
	boite.add_child(tete)
	blason = Panel.new()
	blason.custom_minimum_size = Vector2(44, 44)
	tete.add_child(blason)
	titre = _texte(24, ENCRE)
	titre.add_theme_font_override("font", H.police("titre"))
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titre.clip_text = true
	tete.add_child(titre)
	var fermer := _bouton("✕", T.fermer_aide, Vector2(40, 40))
	fermer.pressed.connect(fermer_ecran)
	tete.add_child(fermer)
	boite.add_child(_filet())

	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 4)
	boite.add_child(barre)
	for r in Table.RUBRIQUES:
		var b := _bouton(r.titre, "", Vector2(0, 38))
		H.habiller(b, 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	_arme = ""
	_vu = null
	rafraichir()

func rafraichir() -> void:
	if pilote == null:
		return
	var vue := Table.lire(pilote.partie.monde, pilote.joueur)
	var actions := Table.actions(pilote.partie.monde, pilote.joueur, rubrique)
	var cle := [vue, rubrique, actions, _arme]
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
		blason.add_theme_stylebox_override("panel", _ecu(H.CASE, H.CUIVRE))
		_creation()
		return
	champ_nom = null
	titre.text = c.nom
	blason.add_theme_stylebox_override("panel", _ecu(Color(c.couleurs[0]), Color(c.couleurs[1])))
	var dispersee: bool = actions.size() == 1 and actions[0].type == "rallier"
	for k in onglets:
		var actif: bool = k == rubrique
		H.allumer(onglets[k], actif)
		onglets[k].visible = not dispersee
	if dispersee:
		_ralliement(actions[0])
		return
	for r in vue.rubriques:
		if r.cle == rubrique:
			_montrer_rubrique(r)
	_actions(actions)

# Compagnie dispersée : tout l'écran sert à rallier les survivants (bloc 233, relever).
func _ralliement(a: Dictionary) -> void:
	var t := _texte(22, ENCRE)
	t.add_theme_font_override("font", H.police("titre"))
	t.text = T.dispersee
	corps.add_child(t)
	var p := _texte(17, ENCRE)
	p.text = a.aide
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.add_child(p)
	_actions([a])

# Boutons d'action sous les lignes ; un refus grise le bouton et s'explique en infobulle.
func _actions(liste: Array) -> void:
	if liste.is_empty():
		return
	corps.add_child(_filet())
	for a in liste:
		var arme: bool = a.confirmer != "" and _arme == a.type
		var b := _bouton(a.confirmer if arme else a.texte, a.aide if a.refus == "" else a.refus, Vector2(0, 38))
		b.disabled = a.refus != ""
		b.pressed.connect(agir.bind(a))
		corps.add_child(b)
	refus = _texte(16, ROUGE)
	refus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.add_child(refus)

# Exécute une action de l'écran. Rompre demande un second clic.
func agir(a: Dictionary) -> String:
	if a.type == "centrer":
		centrer()
		return ""
	if a.confirmer != "" and _arme != a.type:
		_arme = a.type
		_vu = null
		rafraichir()
		return ""
	_arme = ""
	var r: String = pilote.essayer(a.type, a.donnees)   # le refus de la règle tout de suite, même hors pause
	_vu = null
	rafraichir()
	if refus != null and is_instance_valid(refus):
		refus.text = "" if r == "" else T.refus % r
	if r == "" and a.type == "marcher":
		# Comme l'ancien « Marcher vers l'objectif » : le temps reprend, la carte revient.
		if pilote.horloge.en_pause:
			pilote.basculer_pause()
		centrer()
		fermer_ecran()
	return r

# Ma compagnie : recentre la carte sur la troupe (bloc 233, cfFind).
func centrer() -> void:
	var c := Lecture.compagnie_du_joueur(pilote.partie.monde, pilote.joueur)
	var p := Lecture.Marche.position(pilote.partie.monde, str(c.get("armee", "")))
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null and not p.is_empty():
		o.situer(Lecture.depuis_km(p[0], p[1]), 5.0)

func _montrer_rubrique(r: Dictionary) -> void:
	_lignes(r)
	if r.cle == "caisse":
		_courbe()

# Sous la Caisse, le trésor à 90 jours comme dans l'ancien Conseil.
func _courbe() -> void:
	var c := Lecture.compagnie_du_joueur(pilote.partie.monde, pilote.joueur)
	var p := Caisse.prevision(pilote.partie.monde, str(c.get("id", "")), true)
	if p.is_empty():
		return
	corps.add_child(_filet())
	var t := _texte(20, ENCRE)
	t.add_theme_font_override("font", H.police("titre"))
	t.text = Caisse.TC.titre
	corps.add_child(t)
	var courbe := Courbe.new()
	courbe.valeurs = p
	corps.add_child(courbe)
	var v := _texte(17, ROUGE if p.sous_zero >= 0 and p.sous_zero <= 90 else OR)
	v.text = Caisse.verdict(p)
	corps.add_child(v)

func _lignes(r: Dictionary) -> void:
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
	champ_nom = _ligne(T.nom_defaut, 40)
	_champ(T.nom, champ_nom)
	champ_capitaine = _ligne(Table.Compagnie.CAPITAINE, 40)
	champ_age = SpinBox.new()
	champ_age.min_value = 18
	champ_age.max_value = 60
	champ_age.value = 30
	champ_age.get_line_edit().add_theme_font_size_override("font_size", 18)
	_paire(T.capitaine, champ_capitaine, T.age, champ_age)
	champ_maison = _ligne(Table.Compagnie.MAISON, 26)
	champ_devise = _ligne(Table.Compagnie.DEVISE, 32)
	_paire(T.maison_nom, champ_maison, T.devise, champ_devise)
	choix_origine = OptionButton.new()
	choix_origine.add_theme_font_size_override("font_size", 16)
	for o in Table.Compagnie.ORIGINES:
		choix_origine.add_item(o[0])
	choix_famille = OptionButton.new()
	choix_famille.add_theme_font_size_override("font_size", 16)
	for f in T.familles:
		choix_famille.add_item(f[0])
	_paire(T.origine, choix_origine, T.famille_depart, choix_famille)
	aide_origine = _texte(15, PALE)
	aide_origine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide_origine.text = Table.Compagnie.ORIGINES[0][1]
	choix_origine.item_selected.connect(func(i): aide_origine.text = Table.Compagnie.ORIGINES[i][1])
	corps.add_child(aide_origine)
	choix_fond = _choix_couleur(0)
	choix_filet = _choix_couleur(1)
	_paire(T.fond, choix_fond, T.filet, choix_filet)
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
		"capitaine": champ_capitaine.text,
		"age": int(champ_age.value),
		"maison": {"nom": champ_maison.text, "devise": champ_devise.text,
			"origine": choix_origine.selected, "enfants": T.familles[choix_famille.selected][1]},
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

func _ligne(texte: String, longueur: int) -> LineEdit:
	var l := LineEdit.new()
	l.text = texte
	l.max_length = longueur
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_stylebox_override("normal", _style(H.NUIT, H.TRAIT, 1, 1, 1, 1))
	l.add_theme_stylebox_override("focus", _style(H.NUIT, OR, 1, 1, 1, 1))
	l.add_theme_color_override("font_color", ENCRE)
	l.add_theme_color_override("caret_color", ENCRE)
	return l

# Deux champs côte à côte, pour que la création tienne dans le volet.
func _paire(l1: String, c1: Control, l2: String, c2: Control) -> void:
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", 10)
	for x in [[l1, c1], [l2, c2]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := _texte(16, PALE)
		l.text = x[0]
		col.add_child(l)
		x[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if x[1] is OptionButton:   # le texte du choix ne doit pas élargir le volet
			x[1].fit_to_longest_item = false
			x[1].clip_text = true
		col.add_child(x[1])
		rang.add_child(col)
	corps.add_child(rang)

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
	H.habiller(b, 16)
	return b

# L'écu de la compagnie à ses couleurs, comme dans la barre du haut.
static func _ecu(fond: Color, filet: Color) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = H.ecu(fond, filet)
	return s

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
