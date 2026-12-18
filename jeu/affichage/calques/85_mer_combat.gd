extends Node2D

# Combat naval sur la carte (simulation/mer_combat.gd), comme la V250 (bloc 064) :
# - le conseil d'une rencontre en mer s'ouvre seul et suspend le temps : Canonner, Aborder,
#   Combat prudent, Se dérober (ou Laisser filer quand c'est notre flotte qui rattrape) ;
# - puis le résultat : pertes des deux côtés, prises qui rejoignent le vainqueur ;
# - clic droit sur une flotte ennemie en mer, une de nos flottes choisie : elle lui donne la chasse ;
# - traces des batailles des derniers jours, lignes de poursuite, rencontres en cours.
# Le calque lit l'état et envoie des commandes ; la pause est celle de l'horloge locale.

const Lecture = preload("res://affichage/lecture.gd")
const LM = preload("res://affichage/lecture_mer_combat.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_mer_combat.gd").T

const RAYON_CIBLE := 16.0     # pixels : un clic droit si près d'une flotte ennemie la vise
const TAILLE := Vector2(780, 440)

var terrain
var pilote
var scene
var panneau: Panel = null
var rencontre := ""           # rencontre montrée au conseil
var _pause_mise := false
var _attendu := ""            # rencontre décidée dont l'issue n'est pas encore lue
var _attente := 0.0
var _vu := []

func _monde():
	return pilote.partie.monde

func _camp() -> String:
	return Lecture.camp_du_joueur(_monde(), pilote.joueur, pilote.mode)

func _process(dt: float) -> void:
	if pilote == null:
		return
	_attente -= dt
	if _attente > 0.0:
		return
	_attente = 0.25
	var monde = _monde()
	var c := LM.conseil(monde, _camp())
	if _attendu != "":
		# L'ordre part au pas suivant hors pause (ou sur un client) : attendre l'issue.
		if c.is_empty() or c.id != _attendu:
			montrer_resultat(_attendu)
	elif panneau == null and not c.is_empty():
		ouvrir_conseil(c)
	elif rencontre != "" and (c.is_empty() or c.id != rencontre):
		# Jugée sans nous (délai passé) : montrer l'issue.
		montrer_resultat(rencontre)
	var vu := [LM.traces(monde), LM.poursuites(monde, _camp()), LM.rencontres(monde),
		terrain.centre if terrain else Vector2.ZERO, terrain.zoom if terrain else 1.0]
	if vu != _vu:
		_vu = vu
		queue_redraw()

func _draw() -> void:
	if terrain == null or _vu.is_empty():
		return
	for t in _vu[0]:
		var s: Vector2 = terrain.ecran(t.p)
		var a := 1.0 - float(t.age)
		var c := Color(1.0, 0.94, 0.78, 0.9 * a)
		draw_circle(s, 9.0, Color(0.35, 0.24, 0.12, 0.6 * a))
		draw_line(s + Vector2(-6, -6), s + Vector2(6, 6), c, 2.0)
		draw_line(s + Vector2(6, -6), s + Vector2(-6, 6), c, 2.0)
	for p in _vu[1]:
		draw_dashed_line(terrain.ecran(p.de), terrain.ecran(p.vers), Color(0.86, 0.27, 0.2, 0.85), 2.0, 6.0)
	for p in _vu[2]:
		var s: Vector2 = terrain.ecran(p)
		draw_arc(s, 14.0, 0.0, TAU, 24, H.ALERTE, 2.0)
		draw_line(s + Vector2(-7, -7), s + Vector2(7, 7), H.OR, 2.0)
		draw_line(s + Vector2(7, -7), s + Vector2(-7, 7), H.OR, 2.0)

# ---- Clic droit : poursuivre une flotte ennemie ----

func clic(position: Vector2, droit: bool) -> bool:
	if panneau != null:
		return true
	if not droit or scene == null:
		return false
	var id := str(scene.pions.choisi)
	var camp := _camp()
	var mienne := false
	for f in scene.pions.flottes:
		if f.id == id and f.camp == camp:
			mienne = true
	if not mienne:
		return false
	var cible := ""
	var d := RAYON_CIBLE
	for f in scene.pions.flottes:
		if f.camp != camp and terrain.ecran(f.p).distance_to(position) < d:
			d = terrain.ecran(f.p).distance_to(position)
			cible = f.id
	if cible == "":
		return false
	var r: String = pilote.essayer("mer_poursuivre", {"flotte": id, "cible": cible})
	_annoncer(r if r != "" else T.poursuite % Lecture.Mer.flotte(_monde(), cible).get("nom", cible))
	return true

func _annoncer(texte: String) -> void:
	if scene != null and scene.get("interface") != null:
		scene.interface.annoncer(texte)

# ---- Conseil ----

func _vider() -> void:
	if panneau != null:
		panneau.queue_free()
		panneau = null

func _nouveau_panneau() -> void:
	_vider()
	panneau = Panel.new()
	panneau.add_theme_stylebox_override("panel", H.boite(H.NUIT, H.OR, 4, true, 2))
	panneau.size = TAILLE
	var vue := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	panneau.position = (vue - TAILLE) / 2.0
	panneau.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panneau)

func _texte(t: String, p: Vector2, l: float, taille: int, couleur: Color, centre := false) -> Label:
	var e := Label.new()
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	e.add_theme_font_size_override("font_size", taille)
	e.add_theme_color_override("font_color", couleur)
	e.text = t
	panneau.add_child(e)
	e.position = p
	e.size = Vector2(l, 0)
	return e

func _bouton(t: String, aide: String, p: Vector2, l: float, quoi: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.position = p
	b.size = Vector2(l, 40)
	H.habiller(b, 16)
	b.pressed.connect(quoi)
	panneau.add_child(b)
	return b

func _colonne(f: Dictionary, x: float, couleur: Color, cache := false) -> void:
	_texte(f.nom, Vector2(x, 96), 340, 20, couleur)
	var lignes := [T.voiles if cache else f.navires, f.allure, f.amiral, f.equipages]
	if f.troupes:
		lignes.append(T.troupes)
	_texte("\n".join(lignes.filter(func(s): return s != "")), Vector2(x, 126), 340, 15, H.PALE)

func ouvrir_conseil(c: Dictionary) -> void:
	_nouveau_panneau()
	rencontre = c.id
	if not pilote.horloge.en_pause:
		pilote.basculer_pause()
		_pause_mise = true
	_texte(T.rencontre, Vector2(0, 16), TAILLE.x, 15, H.OR, true)
	_texte(c.intro + ("  " + T.tempete if c.tempete else ""), Vector2(30, 44), TAILLE.x - 60, 18, H.IVOIRE, true)
	_colonne(c.moi, 40, H.OR)
	_colonne(c.eux, 410, H.ALERTE)
	var rapport: String = T.rapport % c.rapport
	if c.leur_fuite >= 0:
		rapport += " " + T.fuite_eux % c.leur_fuite
	_texte(rapport, Vector2(30, 250), TAILLE.x - 60, 17, H.IVOIRE, true)
	_texte(T.capitaines, Vector2(30, 290), TAILLE.x - 60, 14, H.PALE, true)
	var choix := [["canon", T.canon, T.canon_aide], ["abord", T.abord, T.abord_aide],
		["prudent", T.prudent, T.prudent_aide],
		["fuir", T.filer if c.init else T.derober % c.ma_fuite, T.fuir_aide]]
	for i in choix.size():
		_bouton(choix[i][1], choix[i][2], Vector2(30 + i * 182, 318), 172, decider.bind(choix[i][0]))
	_texte(T.note, Vector2(30, 372), TAILLE.x - 60, 12, H.PALE, true)

func decider(choix: String) -> void:
	var rid := rencontre
	var r: String = pilote.envoyer("mer_rencontre", {"rencontre": rid, "choix": choix})
	if r != "":
		_annoncer(r)
	rencontre = ""
	_attendu = rid
	_vider()
	if LM.conseil(_monde(), _camp()).get("id", "") != rid:
		montrer_resultat(rid)

func montrer_resultat(rid: String) -> void:
	var r := LM.resultat(_monde(), rid, _camp())
	rencontre = ""
	_attendu = ""
	if r.is_empty():
		fermer()
		return
	_nouveau_panneau()
	_texte(r.titre, Vector2(0, 22), TAILLE.x, 24, H.OR, true)
	_texte(r.texte, Vector2(40, 70), TAILLE.x - 80, 17, H.IVOIRE, true)
	_texte(T.vos_pertes, Vector2(80, 170), 280, 19, H.OR)
	_texte("\n".join([T.coules % r.mes.coules, T.pris_par % r.mes.pris]), Vector2(80, 200), 280, 16, H.PALE)
	_texte(T.leurs_pertes, Vector2(440, 170), 280, 19, H.ALERTE)
	_texte("\n".join([T.coules % r.leurs.coules, (T.rejoignent if r.gagne else T.captures) % r.leurs.pris]),
		Vector2(440, 200), 300, 16, H.PALE)
	_bouton(T.continuer, "", Vector2(TAILLE.x / 2.0 - 100, 360), 200, fermer)

# Referme la fenêtre ; le temps reprend s'il avait été suspendu par le conseil.
func fermer() -> void:
	_vider()
	if _pause_mise:
		_pause_mise = false
		if pilote.horloge.en_pause:
			pilote.basculer_pause()
