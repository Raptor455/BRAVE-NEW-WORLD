extends Node2D

# Billets de dépêches à droite de la carte, comme l'ancien registre
# (jeu/depeches.gd) : chaque nouvelle du joueur arrive en billet, quatre au plus,
# et s'efface après quelques secondes de jeu. Une rubrique cochée dans le Journal
# suspend le temps à la réception. Clic : ouvrir le Journal ; clic droit : écarter.
# Le calque lit l'état et ne l'écrit jamais ; la pause est celle de l'horloge locale.

const Depeches = preload("res://affichage/lecture_depeches.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Reglages = preload("res://affichage/reglages.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_depeches.gd").T

const LARGEUR := 340.0
const HAUTEUR := 66.0
const ECART := 8.0
const HAUT := 64.0
const MAX := 4
const VIE := 10.0      # secondes réelles, temps en marche seulement

var terrain
var pilote
var scene
var billets := []      # [{depeche, reste, suspendu}] le plus récent en haut
var _vues := {}        # clés des dépêches déjà reçues
var _pret := false     # au premier relevé, l'historique est tenu pour lu
var _attente := 0.0
var _partie = null     # partie lue : une partie chargée repart sans billet ni historique

func _process(dt: float) -> void:
	if pilote == null:
		return
	if pilote.partie != _partie:
		_partie = pilote.partie
		_vues.clear()
		_pret = false
		billets.clear()
	var en_pause: bool = pilote.horloge.en_pause
	var avant := billets.size()
	if not en_pause:
		for b in billets:
			b.reste -= dt
		billets = billets.filter(func(b): return b.reste > 0.0)
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.5
		recevoir(Depeches.depeches(pilote.partie.monde, Lecture.camp_du_joueur(pilote.partie.monde, pilote.joueur, pilote.mode), 20))
	if avant != billets.size() or not billets.is_empty():
		queue_redraw()

# Reçoit les dépêches lues (plus récentes d'abord) ; les nouvelles deviennent des billets.
func recevoir(liste: Array) -> void:
	var nouvelles := []
	for d in liste:
		if not _vues.has(d.cle):
			_vues[d.cle] = true
			nouvelles.append(d)
	if not _pret:
		_pret = true
		return
	nouvelles.reverse()   # la plus ancienne d'abord : la plus récente finit en haut
	for d in nouvelles:
		var suspend := Reglages.pause(d.rubrique)
		if suspend and not pilote.horloge.en_pause:
			pilote.horloge.en_pause = true
		billets.push_front({"depeche": d, "reste": VIE, "suspendu": suspend})
	billets = billets.slice(0, MAX)

func cadre(i: int) -> Rect2:
	return Rect2(1600 - LARGEUR - 14, HAUT + i * (HAUTEUR + ECART), LARGEUR, HAUTEUR)

func _draw() -> void:
	var titre := H.police("titre")
	var gras := H.police("gras")
	for i in billets.size():
		var b: Dictionary = billets[i]
		var d: Dictionary = b.depeche
		var r := cadre(i)
		var a := clampf(b.reste, 0.0, 1.0)
		draw_style_box(H.boite(Color(H.ARDOISE, H.ARDOISE.a * a), Color(H.CUIVRE, a), 5, true), r)
		var s := H.signe(Depeches.SIGNES[d.rubrique])
		if s != null:
			draw_texture_rect(s, Rect2(r.position + Vector2(12, 19), Vector2(28, 28)), false, Color(H.OR, a))
		var tete: String = (T.billet_suspendu if b.suspendu else T.billet_tete) % [Depeches.date(d), T.rubriques[d.rubrique]]
		draw_string(gras, r.position + Vector2(52, 24), tete, HORIZONTAL_ALIGNMENT_LEFT, LARGEUR - 62, 13, Color(H.OR, a))
		draw_string(titre, r.position + Vector2(52, 50), court(d.texte, titre, 16, LARGEUR - 64), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(H.IVOIRE, a))

# Coupe un texte trop long d'un « … », comme armees.court de l'ancien jeu.
static func court(t: String, police: Font, taille: int, largeur: float) -> String:
	if police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x <= largeur:
		return t
	while t.length() > 1 and police.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
		t = t.left(t.length() - 1)
	return t.strip_edges() + "…"

func billet_sous(p: Vector2) -> int:
	for i in billets.size():
		if cadre(i).has_point(p):
			return i
	return -1

func clic(p: Vector2, droit: bool) -> bool:
	var i := billet_sous(p)
	if i < 0:
		return false
	billets.remove_at(i)
	queue_redraw()
	if not droit and scene != null and scene.has_method("ouvrir_ecran"):
		var ouvert = scene.get("ecran")
		if not (is_instance_valid(ouvert) and ouvert.scene_file_path.ends_with("/journal.tscn")):
			scene.ouvrir_ecran("journal")
	return true
