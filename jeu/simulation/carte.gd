extends RefCounted

# Domaine « carte » de la simulation : projection, catalogue des lieux et graphe des routes.
# Les données statiques (lieux, localités, tronçons) sont lues par donnees.gd et gardées
# en cache ; elles ne vont pas dans la sauvegarde. monde.etat["carte"] note leurs versions
# (« donnees ») et le maître de chaque lieu (« proprietaires » : id du lieu -> id du maître).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Positions en kilomètres sur la projection azimutale équivalente de Lambert de l'ancien jeu
# (bloc 008b, centre 40° O 20° N), la même que jeu/geographie.gd. Les positions sont des
# réels double précision rangés dans des tableaux [x, y] : Vector2 (simple précision)
# perdrait le mètre à cette échelle.

const Donnees = preload("res://simulation/donnees.gd")

const R := 6371.0
const L0 := -40.0
const P0 := 20.0
const X0 := 6700.0
const Y0 := 6600.0

static var _lieux := {}       # id -> fiche du lieu (lecture seule)
static var _ordre: Array = [] # ids dans l'ordre des fichiers : lieux, sites, localités
static var _troncons: Array = []
static var _voisins := {}     # id -> [indices de tronçons], triés par id du voisin

# Maîtres au printemps 1607 : le « maitre » de lieux.json (puissance, État neutre ou nation
# amérindienne) et le « pays » des localités d'Europe. Les sites à fonder n'ont pas de maître.
static func preparer(monde) -> void:
	var proprietaires := {}
	for id in ids():
		var f := lieu(id)
		if f.origine == "lieux":
			proprietaires[id] = f.maitre
		elif f.origine == "localites":
			proprietaires[id] = f.pays
	monde.etat["carte"] = {"donnees": Donnees.versions(), "proprietaires": proprietaires, "nouveaux": {}}

# Maître actuel d'un lieu, "" s'il n'en a pas (site pas encore fondé, lieu inconnu).
static func proprietaire(monde, id: String) -> String:
	return monde.etat["carte"]["proprietaires"].get(id, "")

# Lieux tenus par un maître, triés.
static func lieux_de(monde, maitre: String) -> Array:
	var liste := []
	var p: Dictionary = monde.etat["carte"]["proprietaires"]
	for id in p:
		if p[id] == maitre:
			liste.append(id)
	liste.sort()
	return liste

# Vrai si le maître tient au moins un lieu (sans dresser ni trier la liste).
static func tient_un_lieu(monde, maitre: String) -> bool:
	var p: Dictionary = monde.etat["carte"]["proprietaires"]
	for id in p:
		if p[id] == maitre:
			return true
	return false

# Nature d'un maître : « puissance », « etat » (État neutre d'Europe), « nation »
# (nation amérindienne), ou "" si inconnu.
static func genre_de_maitre(maitre: String) -> String:
	var p := Donnees.lire("puissances")
	if p.puissances.has(maitre):
		return "puissance"
	if p.etats_neutres.has(maitre):
		return "etat"
	if Donnees.lire("nations").nations.has(maitre):
		return "nation"
	return ""

# Change le maître d'un lieu (siège, traité, fondation). Seule porte d'écriture pour les
# autres domaines. Rend "" si fait, sinon la raison du refus, sans rien changer.
static func ceder(monde, id: String, maitre: String) -> String:
	if lieu(id).is_empty():
		return "Lieu inconnu : %s" % id
	if genre_de_maitre(maitre) == "":
		return "Maître inconnu : %s" % maitre
	monde.etat["carte"]["proprietaires"][id] = maitre
	return ""

static func pas(monde) -> void:
	synchroniser(monde)

# Refus si la partie a été faite avec d'autres versions des données ("" sinon).
static func verifier_donnees(monde) -> String:
	if not monde.etat.get("carte", {}).has("proprietaires"):
		return "Sauvegarde antérieure aux maîtres des lieux"
	var notees = monde.etat.get("carte", {}).get("donnees", {})
	var actuelles := Donnees.versions()
	for nom in actuelles:
		if int(notees.get(nom, -1)) != actuelles[nom]:
			return "Données « %s » en version %s, partie faite en version %s" % [
				nom, actuelles[nom], str(notees.get(nom, "inconnue"))]
	return ""

# ---- Projection ----

# (longitude, latitude) en degrés -> [x, y] en km.
static func km(lon: float, lat: float) -> Array:
	var l := deg_to_rad(lon - L0)
	var p := deg_to_rad(lat)
	var p0 := deg_to_rad(P0)
	var k := R * sqrt(2.0 / (1.0 + sin(p0) * sin(p) + cos(p0) * cos(p) * cos(l)))
	return [X0 + k * cos(p) * sin(l), Y0 - k * (cos(p0) * sin(p) - sin(p0) * cos(p) * cos(l))]

# [x, y] en km -> [longitude, latitude] en degrés.
static func lon_lat(x: float, y: float) -> Array:
	var dx := x - X0
	var dy := Y0 - y
	var rho := sqrt(dx * dx + dy * dy)
	if rho < 1e-9:
		return [L0, P0]
	var p0 := deg_to_rad(P0)
	var c := 2.0 * asin(minf(1.0, rho / (2.0 * R)))
	var lat := asin(clampf(cos(c) * sin(p0) + dy * sin(c) * cos(p0) / rho, -1.0, 1.0))
	var lon := atan2(dx * sin(c), rho * cos(p0) * cos(c) - dy * sin(p0) * sin(c))
	return [rad_to_deg(lon) + L0, rad_to_deg(lat)]

# Distance à vol d'oiseau sur la projection, en km, entre deux lieux.
static func distance(a: String, b: String) -> float:
	var la := lieu(a)
	var lb := lieu(b)
	if la.is_empty() or lb.is_empty():
		return INF
	var dx: float = la.x - lb.x
	var dy: float = la.y - lb.y
	return sqrt(dx * dx + dy * dy)

# ---- Catalogue ----

# Fiche d'un lieu : id, nom, lon, lat, x, y, genre, origine (« lieux », « sites »,
# « localites »), et les champs de son fichier. {} si inconnu.
static func lieu(id: String) -> Dictionary:
	_construire()
	return _lieux.get(id, {})

# Tous les identifiants, dans l'ordre des fichiers (copie, que l'appelant peut trier).
static func ids() -> Array:
	_construire()
	return _ordre.duplicate()

# ---- Graphe des routes ----

# Identifiants des lieux reliés à `id` par un tronçon, triés.
static func voisins(id: String, par_mer := false) -> Array:
	_construire()
	var v := []
	for k in _voisins.get(id, []):
		var t: Dictionary = _troncons[k]
		if t.type == "mer" and not par_mer:
			continue
		v.append(t.b if t.a == id else t.a)
	return v

# Tronçon entre deux lieux voisins : {a, b, km, type, tf, sommet, reseau}, {} sinon.
static func troncon(a: String, b: String) -> Dictionary:
	_construire()
	for k in _voisins.get(a, []):
		var t: Dictionary = _troncons[k]
		if (t.a == a and t.b == b) or (t.a == b and t.b == a):
			return t
	return {}

# Plus court chemin en km : {lieux: [a, …, b], km, troncons: [tronçons dans l'ordre]}.
# {} si b est hors d'atteinte. Sans mer par défaut, comme l'ancien jeu.
# Déterministe : à distance égale, le lieu d'identifiant le plus petit passe d'abord.
# « fermes » : tronçons à éviter (ponts coupés), clés « a|b » du plus petit au plus grand.
static func chemin(a: String, b: String, par_mer := false, fermes := {}) -> Dictionary:
	_construire()
	if not _lieux.has(a) or not _lieux.has(b):
		return {}
	var dist := {a: 0.0}
	var avant := {}
	var fait := {}
	var tas := [[0.0, a]]
	while not tas.is_empty():
		var u: String = _extraire(tas)[1]
		if fait.has(u):
			continue
		fait[u] = true
		if u == b:
			break
		for k in _voisins.get(u, []):
			var t: Dictionary = _troncons[k]
			if t.type == "mer" and not par_mer:
				continue
			if not fermes.is_empty() and fermes.has(t.a + "|" + t.b if t.a < t.b else t.b + "|" + t.a):
				continue
			var v: String = t.b if t.a == u else t.a
			var d: float = dist[u] + float(t.km)
			if not dist.has(v) or d < dist[v]:
				dist[v] = d
				avant[v] = k
				_inserer(tas, [d, v])
	if not fait.has(b):
		return {}
	var liste := [b]
	var parcours := []
	var u := b
	while u != a:
		var t: Dictionary = _troncons[avant[u]]
		parcours.push_front(t)
		u = t.b if t.a == u else t.a
		liste.push_front(u)
	return {"lieux": liste, "km": dist[b], "troncons": parcours}

# ---- Construction (une fois, à la première lecture) ----

static func _construire() -> void:
	if not _lieux.is_empty():
		return
	var donnees_lieux := Donnees.lire("lieux")
	for l in donnees_lieux.get("lieux", []):
		_ajouter(l, "lieux")
	for l in donnees_lieux.get("sites", []):
		_ajouter(l, "sites")
	# Un « chef » de localites.json est un lieu de lieux.json : la position de lieux.json fait foi,
	# la localité lui apporte son pays, sa région, sa province, son bien et son fort.
	for l in Donnees.lire("localites").get("lieux", []):
		if _lieux.has(l.id):
			var f: Dictionary = _lieux[l.id]
			for c in ["pays", "region", "province", "bien", "fort"]:
				if l.has(c):
					f[c] = l[c]
			f["localite"] = l.genre
		else:
			_ajouter(l, "localites")
	for f in _lieux.values():
		f.make_read_only()
	_troncons = Donnees.lire("routes").get("troncons", []).duplicate()
	for k in _troncons.size():
		var t: Dictionary = _troncons[k]
		if not _lieux.has(t.a) or not _lieux.has(t.b):
			push_error("Tronçon vers un lieu inconnu : %s / %s" % [t.a, t.b])
			continue
		for id in [t.a, t.b]:
			if not _voisins.has(id):
				_voisins[id] = []
			_voisins[id].append(k)
	for id in _voisins:
		var liste: Array = _voisins[id]
		liste.sort_custom(func(i, j):
			var ti: Dictionary = _troncons[i]
			var tj: Dictionary = _troncons[j]
			return (ti.b if ti.a == id else ti.a) < (tj.b if tj.a == id else tj.a))
	_base_lieux = _ordre.size()
	_base_troncons = _troncons.size()

static func _ajouter(l: Dictionary, origine: String) -> void:
	if _lieux.has(l.id):
		push_error("Lieu en double : %s" % l.id)
		return
	var f := l.duplicate()
	var p := km(float(l.lon), float(l.lat))
	f["x"] = p[0]
	f["y"] = p[1]
	f["origine"] = origine
	_lieux[l.id] = f
	_ordre.append(l.id)

# ---- Lieux nés en cours de partie (V250, bloc 122 : bourg colonial promu ville) ----
# monde.etat.carte.nouveaux : id -> {fiche: {id, nom, lon, lat, maitre, taille, port, genre,
# fondation…}, troncons: [{a, b, km, type, tf}]}. Ils vont dans la sauvegarde ; le catalogue
# (statique, partagé) est remis d'accord avec la partie jouée à chaque pas, à chaque commande
# (registre.gd) et quand l'affichage relit les lieux (lecture_lieux.gd) ; jamais à la seule
# lecture d'une sauvegarde (résumés du menu). Les listes de lieux gardées en cache par les
# autres domaines comparent generation(). Ces lieux portent « nouveau » : ni lieux de 1607
# (buts), ni lieux des fichiers (affichage).

static var _base_lieux := -1
static var _base_troncons := -1
static var _installes = null      # le dictionnaire « nouveaux » installé (même objet)
static var _installes_n := 0
static var _generation := 0
const _VIDE := {}

# Change à chaque fois que des lieux sont ajoutés ou retirés du catalogue.
static func generation() -> int:
	return _generation

static func nouveaux(monde) -> Dictionary:
	return monde.etat.get("carte", {}).get("nouveaux", {})

# Ajoute un lieu et ses tronçons (fait par la colonisation). Rend "" ou la raison du refus.
static func ajouter_lieu(monde, fiche: Dictionary, troncons: Array) -> String:
	_construire()
	var id := str(fiche.get("id", ""))
	if id == "" or _lieux.has(id) or nouveaux(monde).has(id):
		return "Lieu déjà connu : %s" % id
	if genre_de_maitre(str(fiche.get("maitre", ""))) == "":
		return "Maître inconnu : %s" % str(fiche.get("maitre", ""))
	for t in troncons:
		if t.a != id and t.b != id or not _lieux.has(t.b if t.a == id else t.a):
			return "Tronçon mal formé"
	var f := fiche.duplicate(true)
	f["nouveau"] = true
	monde.etat["carte"].get_or_add("nouveaux", {})[id] = {"fiche": f, "troncons": troncons.duplicate(true)}
	monde.etat["carte"]["proprietaires"][id] = fiche.maitre
	synchroniser(monde)
	return ""

static func synchroniser(monde) -> void:
	var nv: Dictionary = monde.etat["carte"].get("nouveaux", _VIDE)
	if nv.size() == _installes_n and (_installes_n == 0 or is_same(nv, _installes)):
		return
	_construire()
	# Retire ceux d'une autre partie, puis installe ceux-ci dans leur ordre d'ajout.
	for i in range(_base_lieux, _ordre.size()):
		_lieux.erase(_ordre[i])
		_voisins.erase(_ordre[i])
	_ordre.resize(_base_lieux)
	_troncons.resize(_base_troncons)
	for id in _voisins:
		_voisins[id] = _voisins[id].filter(func(k): return k < _base_troncons)
	for id in nv:
		_ajouter(nv[id].fiche, "lieux")
		_lieux[id].make_read_only()
	for id in nv:
		for t in nv[id].troncons:
			var tf: Dictionary = t.duplicate(true)
			tf.make_read_only()
			_troncons.append(tf)
			for bout in [t.a, t.b]:
				_voisins.get_or_add(bout, []).append(_troncons.size() - 1)
				var liste: Array = _voisins[bout]
				liste.sort_custom(func(i, j):
					var ti: Dictionary = _troncons[i]
					var tj: Dictionary = _troncons[j]
					return (ti.b if ti.a == bout else ti.a) < (tj.b if tj.a == bout else tj.a))
	_installes = nv
	_installes_n = nv.size()
	_generation += 1

# Tas binaire de [distance, id], le plus petit d'abord (distance puis id).
static func _avant(p: Array, q: Array) -> bool:
	return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1])

static func _inserer(tas: Array, e: Array) -> void:
	tas.append(e)
	var i := tas.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if not _avant(tas[i], tas[parent]):
			break
		var x = tas[i]
		tas[i] = tas[parent]
		tas[parent] = x
		i = parent

static func _extraire(tas: Array) -> Array:
	var haut: Array = tas[0]
	var dernier = tas.pop_back()
	if tas.is_empty():
		return haut
	tas[0] = dernier
	var i := 0
	while true:
		var g := 2 * i + 1
		var m := i
		if g < tas.size() and _avant(tas[g], tas[m]):
			m = g
		if g + 1 < tas.size() and _avant(tas[g + 1], tas[m]):
			m = g + 1
		if m == i:
			break
		var x = tas[i]
		tas[i] = tas[m]
		tas[m] = x
		i = m
	return haut
