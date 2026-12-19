extends RefCounted

# Lecture des repères du calque 48_reperes.gd : cible de la mission d'une armée,
# convois du joueur en mer, établissements en alerte, chaloupes au travail.
# Rien ici n'écrit dans le monde.

const Lecture = preload("res://affichage/lecture.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Mer = preload("res://simulation/mer.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Missions = preload("res://simulation/missions.gd")
const LA = preload("res://affichage/lecture_armees.gd")

# Lieu visé par la mission déléguée d'une armée (missions200.gd, reperer) : {id, p} ou {}.
static func cible_de_mission(monde, armee: String) -> Dictionary:
	if armee == "" or not monde.etat.get("ia", {}).has("missions"):
		return {}
	var id := str(Missions.mission(monde, armee).get("cible", ""))
	var l := Carte.lieu(id)
	if l.is_empty():
		return {}
	return {"id": id, "p": Lecture.depuis_km(l.x, l.y), "taille": int(l.get("taille", 0))}

# Convois du camp en mer (affrètements de l'ancien jeu, etat_major.gd, expeditions) :
# [{id, nom, p, avancement (0-100)}]. Les convois ne bougent pas dans la simulation
# (seule l'arrivée compte) : le point est posé sur la route de mer entre les deux ports
# (mer_grille.gd), au prorata du temps passé.
static var _routes := {}

static func convois(monde, camp: String) -> Array:
	var r := []
	if camp == "" or not monde.etat.has("commerce"):
		return r
	var jour := Temps.jour(monde)
	for c in Commerce.convois(monde):
		if str(c.get("camp", "")) != camp or not str(c.get("genre", "mer")) in ["mer", "flota"]:
			continue
		var route := _route(str(c.get("de", "")), str(c.get("vers", "")))
		if route.is_empty():
			continue
		var debut := float(c.get("depart", jour))
		var fin := float(c.get("arrivee", jour))
		var f := clampf((jour - debut) / (fin - debut), 0.0, 1.0) if fin > debut else 1.0
		var q := _le_long(route, f)
		r.append({"id": str(c.get("id", "")), "nom": str(Carte.lieu(str(c.vers)).get("nom", c.vers)),
			"p": Lecture.depuis_km(q.x, q.y), "avancement": roundi(100.0 * f)})
	return r

# Points (km) de la route de mer d'un port à l'autre, gardés d'un relevé à l'autre.
static func _route(de: String, vers: String) -> Array:
	var cle := de + ">" + vers
	if not _routes.has(cle):
		var a := Mer.Grille.mouillage(de)
		var b := Mer.Grille.mouillage(vers)
		if a.is_empty():
			var l := Carte.lieu(de)
			a = [] if l.is_empty() else [float(l.x), float(l.y)]
		if b.is_empty():
			var l := Carte.lieu(vers)
			b = [] if l.is_empty() else [float(l.x), float(l.y)]
		var pts := []
		if not a.is_empty() and not b.is_empty():
			for q in Mer.Grille.trajet(a[0], a[1], b[0], b[1]):
				pts.append(Vector2(q[0], q[1]))
		# Sans route de mer connue, pas de pastille : une ligne droite passerait par les terres.
		_routes[cle] = pts
	return _routes[cle]

static func _le_long(pts: Array, f: float) -> Vector2:
	if pts.size() == 1:
		return pts[0]
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var reste := total * f
	for i in range(1, pts.size()):
		var d: float = pts[i - 1].distance_to(pts[i])
		if reste <= d:
			return pts[i - 1].lerp(pts[i], reste / maxf(d, 1e-9))
		reste -= d
	return pts.back()

# Établissements du camp en disette ou en exode : [{id, p}] (pastille orangée de l'ancien jeu).
static func postes_en_alerte(monde, camp: String) -> Array:
	var r := []
	if camp == "" or not monde.etat.has("colonisation"):
		return r
	var liste: Dictionary = Colonisation.etablissements(monde)
	for id in liste:
		var v: Dictionary = liste[id]
		if str(v.get("camp", "")) == camp and (bool(v.get("famine", false)) or bool(v.get("exode", false))):
			r.append({"id": id, "p": Lecture.depuis_km(v.x, v.y)})
	return r

# Flottes dont les chaloupes travaillent (embarquement ou débarquement en cours, mer.gd « pret ») :
# [{id, camp, navire (p), rive (p), embarque, regiments, reste (jours)}]. Celles des autres camps
# seulement en pleine vue (visAt ≥ 2, lgDraw) : amis et sources comme lecture_armees.vues.
static func chaloupes(monde, amis := [], sources := []) -> Array:
	var r := []
	if not monde.etat.has("mer"):
		return r
	var jour := Temps.jour(monde)
	var flottes: Dictionary = Mer.flottes(monde)
	var armees: Dictionary = monde.DOMAINES["troupes"].armees(monde)
	for id in flottes:
		var f: Dictionary = flottes[id]
		if float(f.get("pret", 0.0)) <= jour:
			continue
		if not amis.is_empty() and not amis.has(str(f.camp)) and LA.niveau_vu(Vector2(f.x, f.y), sources) < 2:
			continue
		var rive := Carte.lieu(Mer.rivage(monde, id))
		if rive.is_empty():
			continue
		var n := 0
		for a in f.get("bord", []):
			n += armees.get(a, {}).get("regiments", []).size()
		r.append({"id": id, "camp": str(f.camp), "navire": Lecture.depuis_km(f.x, f.y),
			"rive": Lecture.depuis_km(rive.x, rive.y), "embarque": not f.get("bord", []).is_empty(),
			"regiments": maxi(n, 2), "reste": float(f.pret) - jour})
	return r
