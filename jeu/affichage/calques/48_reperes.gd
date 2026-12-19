extends Node2D

# Repères de la carte, repris de l'ancien jeu :
# - cible de la mission déléguée de l'armée choisie : quatre arcs verts (missions200.gd, reperer) ;
# - convois du joueur en mer : pastille, « destination · n % », un clic pour les suivre
#   (etat_major.gd, expeditions) ; établissements en disette ou en exode : anneau orangé ;
# - chaloupes entre la flotte et le rivage pendant un embarquement ou un débarquement,
#   avec « Embarquement · n % » (065-naval-logistique, lgDraw).
# Lit lecture_reperes.gd ; ne modifie rien. Contrat : affichage/calques/LISEZMOI.md.

const L = preload("res://affichage/lecture_reperes.gd")
const LA = preload("res://affichage/lecture_armees.gd")
const Amb = preload("res://affichage/lecture_ambiance.gd")
const Lecture = preload("res://affichage/lecture.gd")
const H = preload("res://affichage/theme.gd")
const TM = preload("res://affichage/textes_mer.gd").T

const VERT := Color("92d7c5")
const ENCRE := Color("102834")
const OR := Color("e9c184")
const ALERTE := Color("ffa078")
const NUIT := Color("111e2d")
const BOIS := Color("7a5634")
const ECRAN := Rect2(15, 90, 1570, 787)
const ZOOM_ETIQUETTE := 1.3
const ZOOM_CHALOUPES := 1.0

var terrain
var pilote
var scene
var camp := ""
var cible := {}
var convois := []
var alertes := []
var chaloupes := []
var _debuts := {}        # flotte -> jours de chaloupes restants au premier relevé (pour le %)
var _zones := []         # [Rect2, p] des pastilles de convoi
var _signe: Texture2D
var _lu := -1000
var _vue_lieux := []     # sources de vision des places amies (km), relues une fois par jour
var _vue_cle := []
var _temps := 0.0
var _vue := []

func _ready() -> void:
	_signe = preload("res://gravures.gd").new().signe("marine")

func _choisi() -> String:
	var pions = scene.get("pions") if scene != null else null
	return str(pions.choisi) if pions != null else ""

func _process(dt: float) -> void:
	if terrain == null or pilote == null or pilote.get("partie") == null:
		return
	var monde = pilote.partie.monde
	var t := Time.get_ticks_msec()
	if t >= _lu + 250:
		_lu = t
		camp = Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode)
		cible = L.cible_de_mission(monde, _choisi())
		convois = L.convois(monde, camp)
		alertes = L.postes_en_alerte(monde, camp)
		var amis := Amb.camps_amis(monde, camp)
		var cle := [floori(Amb.Temps.jour(monde)), amis]
		if cle != _vue_cle:
			_vue_cle = cle
			_vue_lieux = LA.en_km(Amb.sources_lieux(monde, amis))
		chaloupes = L.chaloupes(monde, amis, LA.en_km(Amb.sources_mobiles(monde, amis)) + _vue_lieux)
		var presentes := {}
		for c in chaloupes:
			presentes[c.id] = true
			if not _debuts.has(c.id) or c.reste > _debuts[c.id]:
				_debuts[c.id] = c.reste
		for id in _debuts.keys():
			if not presentes.has(id):
				_debuts.erase(id)
	if not pilote.horloge.en_pause:
		_temps += dt
	var vue := [terrain.centre, terrain.zoom, cible, convois, alertes, chaloupes.size()]
	if vue != _vue or (not chaloupes.is_empty() and terrain.zoom >= ZOOM_CHALOUPES):
		_vue = vue
		queue_redraw()

# Un clic sur la pastille d'un convoi centre la carte dessus (« suivre_convoi »).
func clic(position: Vector2, droit: bool) -> bool:
	if droit:
		return false
	for z in _zones:
		if z[0].has_point(position):
			terrain.situer(z[1], maxf(3.0, terrain.zoom))
			return true
	return false

func _draw() -> void:
	_zones.clear()
	if terrain == null:
		return
	var z: float = terrain.zoom
	if not cible.is_empty():
		_reperer(terrain.ecran(cible.p), clampf((30.0 + 8.0 * cible.taille) * sqrt(z / 6.0), 16.0, 50.0))
	if z >= 0.7:
		for a in alertes:
			var p: Vector2 = terrain.ecran(a.p)
			if ECRAN.has_point(p):
				draw_arc(p, 14, 0, TAU, 28, ALERTE, 2.0, true)
	for c in convois:
		_convoi(c, z)
	if z >= ZOOM_CHALOUPES:
		for c in chaloupes:
			_chaloupes(c, z)

# Quatre arcs verts autour de la cible (missions200.gd:88-93).
func _reperer(p: Vector2, taille: float) -> void:
	var rayon := maxf(21.0, taille * 0.75)
	for i in 4:
		var angle := PI * (i * 0.5 + 0.25)
		draw_arc(p, rayon, angle - 0.34, angle + 0.34, 9, ENCRE, 5, true)
		draw_arc(p, rayon, angle - 0.34, angle + 0.34, 9, VERT, 2.5, true)

func _convoi(c: Dictionary, z: float) -> void:
	var p: Vector2 = terrain.ecran(c.p)
	if not ECRAN.has_point(p):
		return
	draw_circle(p, 14, NUIT, true, -1, true)
	draw_arc(p, 14, 0, TAU, 28, OR, 1.5, true)
	draw_texture_rect(_signe, Rect2(p - Vector2(8.5, 8.5), Vector2(17, 17)), false, OR)
	_zones.append([Rect2(p - Vector2(14, 14), Vector2(28, 28)), c.p])
	if z < ZOOM_ETIQUETTE:
		return
	var texte: String = TM.convoi_en_mer % [c.nom, c.avancement]
	var police := H.police("gras")
	var r := Rect2(p.x + 18, p.y - 14, ceilf(police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 20, 28)
	if r.end.x > ECRAN.end.x:
		return
	draw_rect(r, Color("16242ef2"))
	draw_rect(r, OR, false, 1.0)
	draw_string(police, r.position + Vector2(10, 19), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, H.IVOIRE)
	_zones.append([r, c.p])

# Chaloupes : pleines vers le navire à l'embarquement, vers la grève au débarquement,
# vides au retour ; le libellé et le pourcentage au-dessus du quai.
func _chaloupes(c: Dictionary, z: float) -> void:
	var a: Vector2 = terrain.ecran(c.rive)
	var b: Vector2 = terrain.ecran(c.navire)
	if not ECRAN.grow(60).intersects(Rect2(a, b - a).abs()):
		return
	var q := clampf(z * 2.5, 4.0, 14.0)
	# Au mouillage d'un port, le quai et le navire se touchent : la grève est posée
	# à quelques longueurs de chaloupe, du côté de la ville.
	if a.distance_to(b) < q * 5.0:
		var cote := (a - b).normalized() if a.distance_to(b) > 0.5 else Vector2(0.8, 0.6)
		a = b + cote * q * 5.0
	var quai := a.lerp(b, 0.45)
	var de: Vector2 = quai if c.embarque else b
	var vers: Vector2 = b if c.embarque else a.lerp(b, 0.08)
	var angle := (vers - de).angle()
	var normale := Vector2.from_angle(angle).orthogonal()
	var debut: float = _debuts.get(c.id, c.reste)
	var u := clampf(1.0 - c.reste / debut, 0.0, 1.0) if debut > 0.0 else 1.0
	var n := clampi(ceili(c.regiments / 2.0), 2, 8)
	for i in n:
		var phase := fposmod(_temps * 0.25 + float(i) / n, 1.0)
		var aller := phase < 0.5
		if u > 0.97 and not aller:
			continue
		var f := phase * 2.0 if aller else 2.0 - phase * 2.0
		var p := de.lerp(vers, f) + normale * ((i % 3) - 1) * q * 0.9
		_barque(p, angle if aller else angle + PI, q * 0.7, aller)
	if c.camp == camp or z > 0.8:
		var texte: String = (TM.embarquement if c.embarque else TM.debarquement) % roundi(u * 100.0)
		var police := H.police("gras")
		var o := quai + Vector2(-police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0, -q * 2.2)
		draw_string_outline(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color("14100ccc"))
		draw_string(police, o, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, H.IVOIRE)

func _barque(p: Vector2, angle: float, q: float, pleine: bool) -> void:
	draw_set_transform(p, angle, Vector2(1.0, 0.4))
	draw_circle(Vector2(0.8, 2.5), q * 0.9, Color(0, 0, 0, 0.22), true, -1, true)
	draw_circle(Vector2.ZERO, q * 0.9, BOIS, true, -1, true)
	draw_arc(Vector2.ZERO, q * 0.9, 0, TAU, 16, Color("140e08e6"), 0.8 / 0.4, true)
	draw_set_transform(p, angle)
	var rame := sin(_temps * 5.5) * q * 0.25
	for s in [-1, 1]:
		for o in [-0.4, 0.0, 0.4]:
			draw_line(Vector2(o * q, s * q * 0.34), Vector2(o * q + rame, s * q * 0.85), Color("281c10e6"), 1.0, true)
	if pleine:
		for o in [-0.45, -0.15, 0.15, 0.45]:
			draw_rect(Rect2(o * q - 1.1, -1.1, 2.2, 2.2), H.IVOIRE)
	draw_set_transform(Vector2.ZERO)
