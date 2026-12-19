extends Control

# Atelier des régiments (touche T), repris de jeu/armees.gd (V250) : la couronne compose
# un modèle (corps, instruction, livrée, uniforme, officier, chevaux, enseigne), part d'un
# patron du XVIIe siècle, l'enregistre, puis le lève dans une de ses villes. La revue montre
# les figurines teintes à la tenue (tenues.gd) et le drapeau (drapeau.gd) ; « Voir le
# régiment au complet » fait défiler la troupe. Lit par lecture_atelier.gd, agit par
# pilote.essayer (atelier_modele, lever_modele).

signal ferme

const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/ecrans/textes_atelier.gd").T
const LA = preload("res://affichage/lecture_atelier.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Tenues = preload("res://affichage/tenues.gd")
const Drapeau = preload("res://affichage/drapeau.gd")
const Dessin = preload("res://affichage/ecrans/atelier_dessin.gd")
const NUANCIER := ["fff0cd", "df962e", "edac48", "b23235", "902840", "67376a", "212e44", "38689c", "126172", "235a48", "65703c", "69442f", "393c41"]
const PAR_PAGE := 5

var pilote             # fourni par la scène
var tenue := {}        # brouillon en cours
var ouvert := ""       # id du modèle ouvert, "" pour un brouillon neuf
var modifie := false
var volet := "Corps"
var page := 0
var pays := ""         # collection affichée
var saisie := ""       # champ en cours de saisie : name ou initiales
var remplacer := false
var fil_libre := ""    # couleur en saisie hexadécimale
var code_rgb := ""
var defile := false
var message := ""
var dossier := {}
var zones := {}
var survol := ""
var temps := 0.0
var _attente := 0.0
var _attendu := ""     # nom du modèle envoyé à l'enregistrement, ouvert dès qu'il paraît au registre
var troupe: Control    # figurines du rang, au matériau de la tenue
var officiers: Control # figurines des officiers (habit et écharpe)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 2:
		var c := Control.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.material = ShaderMaterial.new()
		c.material.shader = Tenues.SHADER
		c.draw.connect(Dessin.figurines.bind(self, c, i == 1))
		add_child(c)
		if i == 0:
			troupe = c
		else:
			officiers = c
	var c := camp()
	pays = c if Atelier.donnees()["patrons"].has(c) else "fra"
	var liste := Atelier.modeles(pilote.partie.monde, c) if pilote != null and c != "" else []
	if not liste.is_empty():
		ouvrir_modele(liste.back())
	elif c != "":
		tenue = Atelier.patrons(pays, c, "mousquet")[0].tenue
	relire()

func camp() -> String:
	return LA.camp(pilote.partie.monde, pilote.joueur) if pilote != null else ""

func relire() -> void:
	dossier = LA.dossier(pilote.partie.monde, pilote.joueur, tenue) if pilote != null and not tenue.is_empty() else {}
	# Partie en cours : le modèle paraît au pas suivant ; on l'ouvre alors.
	if _attendu != "" and not dossier.is_empty():
		for m in dossier.modeles:
			if str(m.tenue.name) == _attendu:
				ouvrir_modele(m)
				_attendu = ""
				dossier = LA.dossier(pilote.partie.monde, pilote.joueur, tenue)
	if not tenue.is_empty():
		var p := Tenues.revue_de(str(tenue.base))
		var marche := Tenues.carte_de(str(tenue.base))
		Tenues.regler(troupe.material, marche if defile and marche != "" else p, tenue)
		Tenues.regler(officiers.material, p, tenue, true)
	queue_redraw()
	troupe.queue_redraw()
	officiers.queue_redraw()

func _process(dt: float) -> void:
	temps += dt
	troupe.queue_redraw()
	officiers.queue_redraw()
	if saisie != "":
		queue_redraw()
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.5
		relire()

func fermer() -> void:
	ferme.emit()
	queue_free()

func ouvrir_modele(m: Dictionary) -> void:
	tenue = Atelier.normaliser(str(m.tenue.base), m.tenue)
	ouvert = m.id
	modifie = false

func changer(cle: String, valeur) -> void:
	tenue[cle] = valeur
	tenue = Atelier.normaliser(str(tenue.base), tenue)
	modifie = true
	relire()

# ---- Entrées ----

# Touches de l'atelier seulement : Espace, 1 à 3, F5, F9… restent à la scène,
# sauf pendant une saisie (nom, monogramme, code de couleur).
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if fil_libre != "":
		get_viewport().set_input_as_handled()
		match e.keycode:
			KEY_ESCAPE: fil_libre = ""
			KEY_ENTER, KEY_KP_ENTER: agir("appliquer")
			KEY_BACKSPACE, KEY_DELETE:
				code_rgb = "" if remplacer else code_rgb.left(-1)
				remplacer = false
			_:
				var ch := String.chr(e.unicode).to_upper() if e.unicode > 0 else ""
				if ch != "" and ch in "0123456789ABCDEF":
					code_rgb = (("" if remplacer else code_rgb) + ch).left(6)
					remplacer = false
		queue_redraw()
	elif saisie != "":
		get_viewport().set_input_as_handled()
		saisir(e)
	elif e.keycode == KEY_ESCAPE or e.keycode == KEY_T:
		get_viewport().set_input_as_handled()
		if defile:
			defile = false
			relire()
		else:
			fermer()

func saisir(e: InputEventKey) -> void:
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_TAB]:
		saisie = ""
		relire()
		return
	var nom: String = "" if remplacer else str(tenue[saisie])
	if e.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		nom = nom.left(maxi(0, nom.length() - 1))
	elif e.unicode >= 32 and e.unicode != 127:
		var lettre := String.chr(e.unicode)
		if saisie == "initiales":
			lettre = lettre.to_upper()
			if not lettre in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
				return
		elif lettre in "<>":
			return
		nom += lettre
	else:
		return
	remplacer = false
	tenue[saisie] = nom.left(3 if saisie == "initiales" else Atelier.NOM_MAX)
	modifie = true
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var s := cle_sous(e.position)
		if s != survol:
			survol = s
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var cle := cle_sous(e.position)
		if saisie != "" and cle != "mot:" + saisie:
			saisie = ""
		agir(cle)
	accept_event()

func cle_sous(p: Vector2) -> String:
	var r := ""
	for cle in zones:
		if zones[cle].has_point(p):
			r = cle      # la dernière zone posée est au-dessus
	return r

# Un geste de l'atelier ; rend le refus d'un ordre ("" sinon).
func agir(cle: String) -> String:
	var r := ""
	var mots := cle.split(":")
	var k := mots[0]
	message = ""
	match k:
		"fermer": fermer(); return ""
		"retour": defile = false
		"defile": defile = true
		"vue":
			volet = mots[1]
			page = 0
		"avant": page = maxi(0, page - 1)
		"apres": page += 1
		"rgb":
			fil_libre = mots[1]
			code_rgb = str(tenue[fil_libre]).right(6).to_upper()
			remplacer = true
		"ignorer": fil_libre = ""
		"appliquer":
			if code_rgb.length() == 6:
				changer(fil_libre, "#" + code_rgb.to_lower())
				fil_libre = ""
		"mot":
			saisie = mots[1]
			remplacer = true
		"opt":
			if mots[1] == "pays":
				pays = mots[2]
			else:
				changer(mots[1], mots[2])
		"livree": tenue = Atelier.livree(int(mots[1]), tenue); modifie = true
		"patron":
			tenue = Atelier.patrons(pays, camp(), str(tenue.base))[int(mots[1])].tenue
			ouvert = ""
			modifie = true
			volet = "Corps"
		"existant":
			ouvrir_modele(dossier.modeles[int(mots[1])])
			volet = "Corps"
		"nouveau":
			tenue = Atelier.normaliser(str(tenue.base), {"base": tenue.base})
			ouvert = ""
			modifie = true
			volet = "Corps"
		"copier":
			ouvert = ""
			tenue.name = Atelier.nom_de(tenue).left(Atelier.NOM_MAX - T.copie.length()) + T.copie
			modifie = true
		"supprimer": volet = "Retrait"
		"retirer":
			r = pilote.essayer("atelier_modele", {"camp": camp(), "id": ouvert, "retirer": true})
			if r == "":
				message = T.retire_avis
				ouvert = ""
				modifie = true
				volet = "Modèles"
		"enregistrer":
			var d := {"camp": camp(), "tenue": tenue}
			if ouvert != "":
				d["id"] = ouvert
			r = pilote.essayer("atelier_modele", d)
			if r == "":
				_attendu = Atelier.nom_de(tenue)
				message = T.enregistre_avis % _attendu
		"lever":
			if not modifie and ouvert != "":
				r = pilote.essayer("lever_modele", {"camp": camp(), "lieu": mots[1], "modele": ouvert})
				if r == "":
					var s := Atelier.stats(tenue)
					message = T.leve % [Atelier.Carte.lieu(mots[1]).get("nom", mots[1]), tenue.name, s.jours]
	if r != "":
		message = r
	relire()
	return r

# ---- Dessin (atelier_dessin.gd) ----

func _draw() -> void:
	zones = {}
	Dessin.ecran(self)
