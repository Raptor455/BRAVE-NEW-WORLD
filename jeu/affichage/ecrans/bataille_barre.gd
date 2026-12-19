extends Control

# Barre du bas de l'écran de bataille, reprise de l'ancien (commandes,
# ordres_speciaux, indications) : Vue d'ensemble, Suivre, Halte, puis les ordres
# spéciaux qui s'appliquent aux régiments choisis (modes de feu, hérisson,
# retranchement, caracole), allumés quand toute la sélection les suit, avec
# l'avancement du hérisson et des travaux ; dessous, l'aide du moment.

const Dessin = preload("res://affichage/ecrans/bataille_dessin.gd")
const R = preload("res://simulation/bataille_regles.gd")
const TB = preload("res://affichage/ecrans/textes_bataille.gd")
const T = TB.T

const CUIR := Color("2a1c12")
const OR := Color("c9a24a")
const IVOIRE := Color("f1e2c0")
const PALE := Color("8fa3a0")

var ecran: Control
var zones := {}
var survol := ""

func _process(_dt: float) -> void:
	survol = cle_sous(get_local_mouse_position())
	queue_redraw()

func cle_sous(p: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(p):
			return cle
	return ""

# Les carrés choisis auxquels une manœuvre s'applique (ancien écran : compatible).
static func concernes(carres: Array, cle: String) -> Array:
	return carres.filter(func(u):
		var t := R.T(u)
		match cle:
			"roul", "salve", "hold": return t.arme_a_feu
			"h": return R.peut_herisson(u)
			"dig": return R.peut_creuser(u)
			"carac": return t.get("caracole", false)
		return false)

# [texte, allumé] d'une manœuvre pour ces carrés : allumée si tous la suivent,
# avec l'avancement moyen du hérisson ou des travaux.
static func etat_manoeuvre(cibles: Array, m: Array) -> Array:
	var cle: String = m[0]
	var texte: String = m[1]
	var actif: bool
	match cle:
		"roul", "salve", "hold": actif = cibles.all(func(u): return str(u.feu) == cle)
		"h": actif = cibles.all(func(u): return u.veut_h)
		"dig": actif = cibles.all(func(u): return u.veut_creuser)
		_: actif = cibles.all(func(u): return u.veut_carac)
	if actif and cle in ["h", "dig"]:
		var total := 0.0
		for u in cibles:
			total += float(u.herisson if cle == "h" else u.creuse)
		var avance := roundi(total / cibles.size() * 100.0)
		if avance > 0 and avance < 100:
			texte = (T.herisson_n if cle == "h" else T.travaux_n) % avance
		elif avance >= 100 and cle == "dig":
			texte = T.retranches
	return [texte, actif]

func _bouton(r: Rect2, cle: String, texte: String, allume := false, corps := 15) -> void:
	var fond := Color("7a5a2a") if allume else Color("4a3220")
	if survol == cle:
		fond = fond.lightened(0.15)
	draw_rect(r, fond)
	draw_rect(r, OR, false, 1.0)
	draw_string(get_theme_default_font(), r.position + Vector2(0, r.size.y / 2.0 + corps * 0.36), texte, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, corps, IVOIRE)
	zones[cle] = r

func _draw() -> void:
	zones.clear()
	draw_rect(Rect2(Vector2.ZERO, size), CUIR)
	draw_line(Vector2.ZERO, Vector2(size.x, 0), OR, 2.0)
	if ecran == null:
		return
	var y := 8.0
	_bouton(Rect2(16, y, 140, 34), "ensemble", T.ensemble)
	_bouton(Rect2(162, y, 110, 34), "suivre", T.suivre, ecran.suivre)
	var aide := ""
	var x := 278.0
	if ecran.commande_en_cours():
		_bouton(Rect2(x, y, 80, 34), "halte", T.halte)
		x += 86.0
		var choix: Array = ecran.carres_choisis()
		for m in TB.MANOEUVRES:
			var cibles := concernes(choix, m[0])
			if cibles.is_empty():
				continue
			var e := etat_manoeuvre(cibles, m)
			_bouton(Rect2(x, y, 136, 34), "ps:" + m[0], e[0], e[1], 14)
			x += 142.0
			if survol == "ps:" + m[0]:
				aide = (T.concernes % cibles.size() if cibles.size() > 1 else T.concerne) + "  ·  " + m[2]
	if aide == "":
		aide = ecran.indication()
	draw_string(get_theme_default_font(), Vector2(16, size.y - 10), aide, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 14, Color(IVOIRE, 0.85))

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var cle := cle_sous(e.position)
	match cle:
		"ensemble": ecran.ensemble()
		"suivre": ecran.basculer_suivre()
		"halte": ecran.cmd.envoyer("halte")
		_:
			if cle.begins_with("ps:"):
				ecran.cmd.manoeuvre(cle.substr(3))
	accept_event()
