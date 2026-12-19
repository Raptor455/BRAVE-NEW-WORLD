extends Node2D

# Calque des fronts (V250 : fronts220.gd tracer/segment/signaler, ligne230.gd tracer).
# - Fiche d'un lieu ouverte : sa liaison turquoise fléchée jusqu'au chef-lieu qui
#   le ravitaille. Avec « Ligne » : le rempart doré vers le fort en appui et
#   l'anneau du lieu (turquoise relié, rouge coupé).
# - Onglet Missions de l'État-major ou « Ligne » : les coupures rouges barrées entre
#   lieux tenus et lieux perdus, et les cercles ambrés des lieux isolés.
# Lit lecture_fronts.gd ; ne modifie rien. Contrat : affichage/calques/LISEZMOI.md.

const LF = preload("res://affichage/lecture_fronts.gd")
const LL = preload("res://affichage/lecture_lieu.gd")
const Lecture = preload("res://affichage/lecture.gd")

const ENCRE := Color("102733")
const VERT := Color("83e4cb")
const ROUGE := Color("ff9974")
const AMBRE := Color("ffcc6d")
const OR := Color("edc27c")
const NUIT := Color("102633")

var terrain
var pilote
var scene
var _vue := []

func _camp() -> String:
	if pilote == null or pilote.get("partie") == null:
		return ""
	return LF.pays_du_joueur(pilote.partie.monde, pilote.joueur, pilote.mode)

func _ecran():
	return scene.ecran if scene != null and is_instance_valid(scene.get("ecran")) else null

# Lieu dont la fiche est ouverte, "" sinon.
func lieu_montre() -> String:
	var e = _ecran()
	return String(e.get("lieu")) if e != null and e.get("lieu") is String else ""

func ligne_montree() -> bool:
	var e = _ecran()
	return e != null and e.get("ligne") == true

func fronts_montres() -> bool:
	var e = _ecran()
	return ligne_montree() or (e != null and e.get("onglet") == "missions" and e.has_method("choisir"))

func _process(_dt: float) -> void:
	if terrain == null:
		return
	var m = pilote.partie.monde if pilote != null and pilote.get("partie") != null else null
	var actif := m != null and (fronts_montres() or lieu_montre() != "")
	var vue := [terrain.centre, terrain.zoom, lieu_montre(), ligne_montree(), fronts_montres(),
		LF.version(m, _camp()) if actif else []]
	if vue != _vue:
		_vue = vue
		queue_redraw()

func _p(id: String) -> Vector2:
	var q := LL.position(id)
	return terrain.ecran(q) if q != Vector2.INF else Vector2.INF

func _draw() -> void:
	if terrain == null or pilote == null or not (fronts_montres() or lieu_montre() != ""):
		return
	var m = pilote.partie.monde
	var camp := _camp()
	var infos := LF.reseau(m, camp)
	if infos.is_empty():
		return
	var id := lieu_montre()
	var d: Dictionary = infos.get(id, {})
	if fronts_montres():
		for paire in LF.coupures(m, camp):
			segment(_p(paire[0]), _p(paire[1]), ROUGE, true)
		for k in infos:
			var e: Dictionary = infos[k]
			if not e.relie and not e.ferme and e.attaque == "":
				signaler(_p(k), 16.0)
	if d.get("relie", false):
		var ids: Array = d.ligne
		for i in range(1, ids.size()):
			segment(_p(ids[i - 1]), _p(ids[i]), VERT, false)
	if ligne_montree() and not d.is_empty():
		var r: Array = d.rempart
		for i in range(1, r.size()):
			var p := _p(r[i - 1])
			var q := _p(r[i])
			if p == Vector2.INF or q == Vector2.INF:
				continue
			draw_line(p, q, NUIT, 8, true)
			draw_line(p, q, OR, 4, true)
			draw_dashed_line(p, q, NUIT, 1.8, 5)
		var o := _p(id)
		if o != Vector2.INF:
			var c := VERT if d.relie else ROUGE
			draw_arc(o, 32, 0, TAU, 44, NUIT, 5, true)
			draw_arc(o, 32, 0, TAU, 44, c, 2, true)

func segment(p: Vector2, q: Vector2, couleur: Color, rompu: bool) -> void:
	if p == Vector2.INF or q == Vector2.INF or not Rect2(p, q - p).abs().grow(5).intersects(get_viewport_rect()):
		return
	draw_line(p, q, Color("142332de"), 5.5, true)
	if rompu:
		draw_dashed_line(p, q, couleur, 2.7, 7)
	else:
		draw_line(p, q, couleur, 2.6, true)
	var dir := p.direction_to(q)
	var centre := (p + q) * 0.5
	if p.distance_to(q) > 52:
		for s in [-1, 1]:
			var bout: Vector2 = centre + dir.orthogonal() * 5 * s
			if rompu:
				var fin: Vector2 = centre - dir * 5 - dir.orthogonal() * 5 * s
				draw_line(bout + dir * 5, fin, ENCRE, 5, true)
				draw_line(bout + dir * 5, fin, couleur, 2.6, true)
			else:
				draw_line(centre + dir * 4, bout - dir * 4, couleur, 3, true)

func signaler(p: Vector2, taille: float) -> void:
	if p == Vector2.INF or not get_viewport_rect().grow(20).has_point(p):
		return
	var rayon := maxf(12.0, taille * 0.61)
	for i in 6:
		draw_arc(p, rayon, i * PI / 3.0, i * PI / 3.0 + 0.76, 10, ENCRE, 4, true)
		draw_arc(p, rayon, i * PI / 3.0, i * PI / 3.0 + 0.76, 10, AMBRE, 2.2, true)
