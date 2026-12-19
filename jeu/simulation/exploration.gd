extends RefCounted

# Domaine « exploration » : ce que chaque camp a reconnu de l'Amérique (bloc 124).
# En 1607 on connaît l'Ancien Monde, les mers et les côtes de l'Atlantique
# (carte de départ, donnees/exploration.png, lue par l'affichage). Chaque jour,
# les armées et les flottes découvrent autour d'elles ; tous les trente jours, les
# lieux tenus en font autant. Seul l'Ouest du méridien 25° O est noté : l'Europe
# est connue de tous, et la sauvegarde reste petite.
#
# monde.etat["exploration"] : camp -> {indice de case: 1}, cases de 20 km de la
# grille de la carte (570 × 735, indice = j × 570 + i), en km de la projection.

const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")

const CASE := 20.0
const LARGEUR := 570
const HAUTEUR := 735
const OUEST := -25.0          # longitude au-delà de laquelle on note
const X_OUEST := 8400.0       # x au-delà duquel on est partout à l'est de 25° O (calcul rapide)
# Portées de découverte en km (EX_R du bloc 124).
const PORTEE := {"armee": 25.0, "explorateurs": 60.0, "flotte": 35.0, "ville": 60.0, "par_taille": 10.0}

static func preparer(monde) -> void:
	monde.etat["exploration"] = {}

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var nations: Dictionary = monde.DOMAINES["nations"].fiches()
	for id in monde.DOMAINES["troupes"].armees(monde):
		var a: Dictionary = monde.DOMAINES["troupes"].armee(monde, id)
		# Position à terre (une armée embarquée découvre avec sa flotte).
		var p: Dictionary = monde.DOMAINES["marche"].armee(monde, id)
		# (à l'est de X_OUEST, decouvrir() ne fait rien : on ne cherche pas la portée)
		if p.has("x") and p.x <= X_OUEST and not nations.has(str(a.get("camp", ""))):
			var r: float = PORTEE.explorateurs if a.get("regiments", []).any(func(u): return u.type == "explorateurs") else PORTEE.armee
			decouvrir(monde, str(a.camp), p.x, p.y, r)
	var flottes: Dictionary = monde.DOMAINES["mer"].flottes(monde)
	for id in flottes:
		if flottes[id].x <= X_OUEST:
			decouvrir(monde, str(flottes[id].camp), flottes[id].x, flottes[id].y, PORTEE.flotte)
	if int(Temps.jour(monde)) % 30 != 0:
		return
	for l in _lieux_de_l_ouest():
		var m: String = monde.DOMAINES["sieges"].maitre(monde, l[0])
		var r: float = PORTEE.ville + PORTEE.par_taille * l[3]
		# Un lieu déjà reconnu tout autour (centre et quatre points cardinaux) est passé.
		if m != "" and not nations.has(m) and not _autour(monde, m, l[1], l[2], r * 0.8):
			decouvrir(monde, m, l[1], l[2], r)

static func _autour(monde, camp: String, x: float, y: float, r: float) -> bool:
	for d in [[0.0, 0.0], [r, 0.0], [-r, 0.0], [0.0, r], [0.0, -r]]:
		if not connue(monde, camp, x + d[0], y + d[1]):
			return false
	return true

static var _ouest := []

# Lieux à l'ouest de 25° O : [id, x, y, taille], relevés une fois.
static var _generation_carte := 0

static func _lieux_de_l_ouest() -> Array:
	if _generation_carte != Carte.generation():   # une ville est née en cours de partie
		_generation_carte = Carte.generation()
		_ouest = []
	if _ouest.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if not l.is_empty() and float(l.lon) <= OUEST:
				_ouest.append([id, float(l.x), float(l.y), float(l.get("taille", 0))])
	return _ouest

# Marque les cases d'un disque de rayon r km autour de (x, y). Rend le nombre de cases nouvelles.
static func decouvrir(monde, camp: String, x: float, y: float, r: float) -> int:
	if camp == "" or x > X_OUEST or float(Carte.lon_lat(x, y)[0]) > OUEST:
		return 0
	if not monde.etat.has("exploration"):
		preparer(monde)      # sauvegarde d'avant l'exploration
	var e: Dictionary = monde.etat["exploration"]
	if not e.has(camp):
		e[camp] = {}
	var g: Dictionary = e[camp]
	var n := 0
	for j in range(maxi(0, floori((y - r) / CASE)), mini(HAUTEUR - 1, floori((y + r) / CASE)) + 1):
		for i in range(maxi(0, floori((x - r) / CASE)), mini(LARGEUR - 1, floori((x + r) / CASE)) + 1):
			var dx := (i + 0.5) * CASE - x
			var dy := (j + 0.5) * CASE - y
			var k := str(j * LARGEUR + i)
			if dx * dx + dy * dy <= r * r and not g.has(k):
				g[k] = 1
				n += 1
	return n

# ---- Lu par l'affichage ----

# Cases reconnues par un camp depuis 1607 (indices j × 570 + i), en plus de la carte de départ.
static func cases(monde, camp: String) -> Dictionary:
	return monde.etat.get("exploration", {}).get(camp, {})

static func connue(monde, camp: String, x: float, y: float) -> bool:
	return cases(monde, camp).has(str(floori(y / CASE) * LARGEUR + floori(x / CASE)))
