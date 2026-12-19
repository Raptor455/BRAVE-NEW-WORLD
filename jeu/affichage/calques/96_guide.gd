extends Node2D

# Partie guidée Québec 1608 sur la carte : l'étape en cours en tête, comme la
# ligne ★ de la liste « À faire » de la V250 (clic : journal de Champlain, F6).
# La question des Innus affamés et le printemps 1609 arrêtent le temps et ouvrent
# le journal une fois, comme les fenêtres de la V250. Choisir Champlain sur la
# carte acquiert la première étape. Lit l'état ; la pause est celle de l'horloge locale.

const LQ = preload("res://affichage/lecture_quebec.gd")
const Quebec = preload("res://simulation/quebec.gd")
const Couronne = preload("res://simulation/couronne.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_quebec.gd").T

const CADRE := Rect2(10, 168, 470, 40)   # sous la rangée Départ · Buts… et le cartouche des étapes (E)

var pilote
var scene
var ligne := ""
var _ouvert := ""      # cas déjà ouvert d'office : innus ou fin
var _attente := 0.0
var _partie = null
var _choisi_envoye := false

func _process(dt: float) -> void:
	if pilote == null:
		return
	if pilote.partie != _partie:
		_partie = pilote.partie
		_ouvert = ""
		_choisi_envoye = false
	_attente -= dt
	if _attente > 0.0:
		return
	_attente = 0.5
	var m = pilote.partie.monde
	var a_moi := LQ.actif(m) and Couronne.puissance_du_joueur(m, pilote.joueur) == Quebec.CAMP
	var l := LQ.a_faire(m) if a_moi else ""
	if l != ligne:
		ligne = l
		queue_redraw()
	if not a_moi:
		return
	var e := Quebec.etat(m)
	var cas := "fin" if int(e.fin) > 0 else "innus" if int(e.inn) == 1 else ""
	if cas != "" and cas != _ouvert:
		_ouvert = cas
		pilote.horloge.en_pause = true
		_journal()
		if scene != null and scene.get("interface") != null:
			scene.interface.annoncer(T.annonce, 10.0)
	# Champlain choisi sur la carte : première étape acquise.
	if not _choisi_envoye and int(e.etape) == 0 and int(e.fin) == 0 and scene != null and scene.get("pions") != null \
			and scene.pions.choisi != "" and scene.pions.choisi == Quebec.champlain(m):
		_choisi_envoye = true
		pilote.essayer("quebec_choisir", {})

func _journal() -> void:
	if scene == null:
		return
	var ouvert = scene.get("ecran")
	if not (is_instance_valid(ouvert) and ouvert.scene_file_path.ends_with("/guide.tscn")):
		scene.ouvrir_ecran("guide")

func _draw() -> void:
	if ligne == "":
		return
	draw_style_box(H.boite(H.ARDOISE, H.OR, 5, true), CADRE)
	draw_string(H.police("gras"), CADRE.position + Vector2(14, 26), ligne, HORIZONTAL_ALIGNMENT_LEFT, CADRE.size.x - 24, 16, H.OR)

func clic(p: Vector2, _droit: bool) -> bool:
	if ligne == "" or not CADRE.has_point(p):
		return false
	_journal()
	return true
