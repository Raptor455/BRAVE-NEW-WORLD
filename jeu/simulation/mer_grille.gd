extends RefCounted

# Grille de mer (donnees/1607/mer.json, fabriquée par outils/donnees/mer.py) :
# cases de 12 km où les flottes naviguent librement, mouillage de chaque port,
# et recherche de trajet (A* sur 8 voisins, puis lissage en lignes droites).
# Lecture seule, gardée en cache ; rien ici ne va dans la sauvegarde.

const Donnees = preload("res://simulation/donnees.gd")
# Heuristique gonflée : le trajet trouvé fait au plus deux fois plus long que le plus court
# (en pratique quelques %), et la recherche autour d'un continent reste rapide.
const POIDS := 2.0

static var _mer := PackedByteArray()   # 1 mer, 0 terre
static var _l := 0
static var _h := 0
static var _pas := 12.0
static var _mouillages := {}
# Tampons de recherche, réutilisés (génération pour ne pas les vider).
static var _g := PackedFloat32Array()
static var _prec := PackedInt32Array()
static var _gen := PackedInt32Array()
static var _ferme := PackedInt32Array()
static var _numero := 0
static var _deja := {}   # trajets déjà cherchés, « départ:arrivée:bouts » -> trajet lissé (copié à la sortie)
# Tas binaire (les tableaux Packed se passent par copie : ils restent ici).
static var _tk := PackedFloat64Array()
static var _tv := PackedInt32Array()

static func _charger() -> void:
	if not _mer.is_empty():
		return
	var d := Donnees.lire("mer")
	_l = int(d.get("l", 0))
	_h = int(d.get("h", 0))
	_pas = float(d.get("pas", 12))
	_mouillages = d.get("mouillages", {})
	_mer.resize(_l * _h)
	var k := 0
	for rang in d.get("lignes", []):
		var v := 0
		for n in rang:
			for _i in int(n):
				_mer[k] = v
				k += 1
			v = 1 - v
	var n := _l * _h
	_g.resize(n)
	_prec.resize(n)
	_gen.resize(n)
	_ferme.resize(n)

static func pas_km() -> float:
	_charger()
	return _pas

static func case(x: float, y: float) -> int:
	_charger()
	var i := int(floor(x / _pas))
	var j := int(floor(y / _pas))
	return -1 if i < 0 or j < 0 or i >= _l or j >= _h else j * _l + i

static func centre(c: int) -> Array:
	return [(c % _l + 0.5) * _pas, (c / _l + 0.5) * _pas]

static func en_mer(x: float, y: float) -> bool:
	var c := case(x, y)
	return c >= 0 and _mer[c] > 0

# Le long d'une côte : case de mer qui touche la terre.
static func cote(x: float, y: float) -> bool:
	var c := case(x, y)
	if c < 0 or _mer[c] == 0:
		return false
	var i := c % _l
	var j := c / _l
	for q in range(maxi(0, j - 1), mini(_h, j + 2)):
		for p in range(maxi(0, i - 1), mini(_l, i + 2)):
			if _mer[q * _l + p] == 0:
				return true
	return false

# Ports qui ont un mouillage, triés.
static func ports() -> Array:
	_charger()
	var r := _mouillages.keys()
	r.sort()
	return r

# Mouillage d'un port : [x, y] de sa case de mer, [] si le port n'en a pas.
static func mouillage(port: String) -> Array:
	_charger()
	if _mouillages.has(port):
		return centre(int(_mouillages[port]))
	# Port né en cours de partie (bourg colonial promu, carte.gd) : la case de mer à 12 km au plus.
	var l: Dictionary = load("res://simulation/carte.gd").lieu(port)
	if l.get("nouveau", false) and l.get("port", false):
		var k := mer_proche(float(l.x), float(l.y), 12.0)
		return centre(k) if k >= 0 else []
	return []

# Case de mer la plus proche d'un point (au plus rayon km), -1 sinon.
static func mer_proche(x: float, y: float, rayon := 60.0) -> int:
	_charger()
	var c := case(x, y)
	if c >= 0 and _mer[c] > 0:
		return c
	var r := int(ceil(rayon / _pas))
	var ci := int(floor(x / _pas))
	var cj := int(floor(y / _pas))
	var meilleur := -1
	var court := INF
	for j in range(maxi(0, cj - r), mini(_h, cj + r + 1)):
		for i in range(maxi(0, ci - r), mini(_l, ci + r + 1)):
			var k := j * _l + i
			if _mer[k] == 0:
				continue
			var d := pow((i + 0.5) * _pas - x, 2) + pow((j + 0.5) * _pas - y, 2)
			if d < court:
				court = d
				meilleur = k
	return meilleur

# Trajet par mer de (x0, y0) à (x1, y1) : points [x, y] après le départ, le dernier
# étant l'arrivée ; [] si aucune route. Les deux bouts doivent être en mer (ou tout près).
# cabotage : la route longe les côtes (le large coûte LARGE_CABOTAGE fois plus), pour faire
# de l'eau en chemin (V250, marine.gd, mode « cote »).
const LARGE_CABOTAGE := 1.6

static func trajet(x0: float, y0: float, x1: float, y1: float, cabotage := false) -> Array:
	_charger()
	var s := mer_proche(x0, y0)
	var t := mer_proche(x1, y1)
	if s < 0 or t < 0:
		return []
	# Le lissage coûte plus que la recherche : on garde le trajet lissé, bouts compris.
	var cle := "%d:%d:%s%s" % [s, t, var_to_bytes([x0, y0, x1, y1]).hex_encode(), ":c" if cabotage else ""]
	if not _deja.has(cle):
		if _deja.size() > 400:
			_deja.clear()
		var cases := _astar(s, t, cabotage)
		var pts := [[x0, y0]]
		for c in cases:
			pts.append(centre(c))
		pts.append([x1, y1])
		_deja[cle] = [] if cases.is_empty() else _lisser(pts, cabotage)
	return _deja[cle].duplicate(true)

static func _astar(s: int, t: int, cabotage := false) -> Array:
	_numero += 1
	var num := _numero
	_tk.clear()
	_tv.clear()
	var ti := t % _l
	var tj := t / _l
	_g[s] = 0.0
	_gen[s] = num
	_prec[s] = -1
	_pousser(s, 0.0)
	var diag := sqrt(2.0)
	while not _tv.is_empty():
		var k := _tirer()
		if _ferme[k] == num:
			continue
		_ferme[k] = num
		if k == t:
			break
		var i := k % _l
		var j := k / _l
		for d in 8:
			var di: int = [1, -1, 0, 0, 1, 1, -1, -1][d]
			var dj: int = [0, 0, 1, -1, 1, -1, 1, -1][d]
			var p := i + di
			var q := j + dj
			if p < 0 or q < 0 or p >= _l or q >= _h:
				continue
			var n := q * _l + p
			if _mer[n] == 0 or _ferme[n] == num:
				continue
			var g := _g[k] + (diag if d >= 4 else 1.0) * (LARGE_CABOTAGE if cabotage and not _cote_case(p, q) else 1.0)
			if _gen[n] != num or g < _g[n]:
				_g[n] = g
				_gen[n] = num
				_prec[n] = k
				var ax := absi(p - ti)
				var ay := absi(q - tj)
				_pousser(n, g + POIDS * (maxi(ax, ay) + (diag - 1.0) * mini(ax, ay)))
	if _ferme[t] != num:
		return []
	var chemin := []
	var c := t
	while c != -1:
		chemin.push_front(c)
		c = _prec[c]
	return chemin

static func _pousser(v: int, k: float) -> void:
	_tk.append(k)
	_tv.append(v)
	var i := _tk.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if _tk[p] <= k:
			break
		_tk[i] = _tk[p]
		_tv[i] = _tv[p]
		i = p
	_tk[i] = k
	_tv[i] = v

static func _tirer() -> int:
	var haut := _tv[0]
	var n := _tk.size() - 1
	var k := _tk[n]
	var v := _tv[n]
	_tk.resize(n)
	_tv.resize(n)
	if n == 0:
		return haut
	var i := 0
	while true:
		var c := 2 * i + 1
		if c >= n:
			break
		if c + 1 < n and _tk[c + 1] < _tk[c]:
			c += 1
		if _tk[c] >= k:
			break
		_tk[i] = _tk[c]
		_tv[i] = _tv[c]
		i = c
	_tk[i] = k
	_tv[i] = v
	return haut

static func _cote_case(i: int, j: int) -> bool:
	for q in range(maxi(0, j - 1), mini(_h, j + 2)):
		for p in range(maxi(0, i - 1), mini(_l, i + 2)):
			if _mer[q * _l + p] == 0:
				return true
	return false

# Ligne droite entièrement en mer (vérifiée tous les 3 km) ? En cabotage, elle reste
# aussi le long de la côte, sauf sur un tronçon court.
static func _a_vue(a: Array, b: Array, cabotage := false) -> bool:
	var dx: float = b[0] - a[0]
	var dy: float = b[1] - a[1]
	var lg := sqrt(dx * dx + dy * dy)
	var n := maxi(1, int(ceil(lg / 3.0)))
	for i in range(1, n):
		var x: float = a[0] + dx * i / n
		var y: float = a[1] + dy * i / n
		if not en_mer(x, y) or (cabotage and lg > 3.0 * _pas and not cote(x, y)):
			return false
	return true

# Garde le point le plus loin visible depuis le précédent : peu de caps, pas d'escalier.
# Le premier et le dernier tronçon (port ↔ mouillage) sont gardés tels quels.
static func _lisser(pts: Array, cabotage := false) -> Array:
	var r := [pts[1]]
	var a := 1
	while a < pts.size() - 2:
		var b := a + 1
		var pas := 1
		while b + pas < pts.size() - 1 and _a_vue(pts[a], pts[b + pas], cabotage):
			b += pas
			pas *= 2
		while b + 1 < pts.size() - 1 and _a_vue(pts[a], pts[b + 1], cabotage):
			b += 1
		r.append(pts[b])
		a = b
	r.append(pts.back())
	return r
