extends RefCounted

# Marchés de 1607 (mode pays) : grains, bois et draps. Règles pures du domaine
# « couronne », prouvées par jeu/tests/references/marches.json (cahier docs/regles/marches.md).
# Un lot est compté en dixièmes entiers ; un prix en centièmes d'or par lot.
# Chaque mois, chaque ville d'Europe produit et consomme ; les villes en excès vendent
# à celles qui manquent, par les routes et par cabotage entre ports ouverts. Trois édits
# règlent la politique d'une couronne ; une priorité royale sert une ville d'abord ;
# un atelier (moulins, scierie, tissages) augmente une production. Le calcul rend un
# nouveau registre, sans débit ni tirage : on peut chiffrer un édit avant de le signer.
#
# Une ville du calcul : {id, maitre, origine, taille, port, terrain, lon, lat, x, y,
# col, amerique, siege, blocus, marche, port_amenage, greniers}. x, y en km sur la carte.
# Les villes se donnent dans l'ordre fixe des lieux : il départage les égalités.
# Une liaison : [a, b, km, type, fermee] (type route, piste, mer ou detroit).
# Relations : {guerres: [[a, b]], allies: [[a, b]], embargos: [[a, b]]}.
# Partie finie : l'appelant ne règle plus les marchés et refuse les ordres.

const BASE := [200, 150, 340]          # prix de référence d'un lot
const PRIX_TRAVAUX := [60, 55, 75]     # moulins, scierie, tissages
const EDITS := ["libre", "reserve", "foire"]
const VILLES_DRAPIERES := ["anvers", "bruxelles", "lille", "dunkerque", "ostende"]
const SAISON_BLE := {"Printemps": 0.76, "Été": 1.20, "Automne": 1.55, "Hiver": 0.49}

const TEXTES := {
	"biens": ["Grains", "Bois", "Draps"],
	"travaux": ["Moulins", "Scierie", "Tissages"],
	"edits": {
		"libre": ["Libre circulation", "Les villes échangent leurs excédents et conservent un mois de grains."],
		"reserve": ["Réserves royales", "Les villes visent deux mois de grains. La Couronne paie une partie des achats de grains et suspend les ventes de blé à l’étranger."],
		"foire": ["Foires franches", "Les négociants peuvent vendre dès un demi-mois de réserve. Les droits de sortie diminuent et les produits sont proposés en priorité aux voisins."],
	},
	"refus_edit": "Édit inconnu.",
	"refus_ville": "Ville hors de vos marchés.",
	"refus_bien": "Atelier inconnu.",
	"refus_chantier": "Un chantier est déjà ouvert dans cette ville.",
	"refus_siege": "Ville assiégée.",
	"refus_tresor": "Trésor insuffisant.",
	"refus_ordre": "Ordre inconnu.",
}

static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func _borne(v: float, a: float, b: float) -> float:
	return maxf(a, minf(b, v))

static func _taille(v: Dictionary) -> int:
	return clampi(int(v.taille), 0, 3)

# Saison de l'ancien calendrier : mois de 30 jours, jour 0 = 1er mars 1607.
static func saison(jour: int) -> String:
	var mo := (jour / 30 + 2) % 12
	return "Printemps" if mo >= 2 and mo <= 4 else "Été" if mo >= 5 and mo <= 7 \
		else "Automne" if mo >= 8 and mo <= 10 else "Hiver"

# Une ville compte dans les marchés d'Europe (pas les cols, pas l'Amérique).
static func en_europe(v: Dictionary) -> bool:
	return not v.get("col", false) and not v.get("amerique", false) and float(v.lon) <= 36 and float(v.lat) >= 0

# ---- 1. Besoins, profil, ouverture, prix ----

static func besoins(v: Dictionary) -> Array:
	var i := _taille(v)
	return [[20, 32, 50, 78][i], [9, 14, 21, 33][i] + (5 if v.get("port", false) else 0), [8, 13, 21, 34][i]]

# Les spécialisations tiennent au lieu (puissance d'origine) et restent après une conquête.
static var _profils := {}

static func profil(v: Dictionary) -> Array:
	var cle := "%s|%s|%s|%s|%s|%s|%s" % [v.get("id", ""), v.get("origine"), v.get("maitre", ""), v.taille,
		v.get("terrain", "plaine"), v.lat, v.get("port", false)]
	var garde = _profils.get(cle)
	if garde == null:
		garde = _profil(v)
		if _profils.size() > 4000:
			_profils.clear()
		_profils[cle] = garde
	return garde

static func _profil(v: Dictionary) -> Array:
	var f := str(v.get("origine") if v.get("origine") is String else v.get("maitre", ""))
	var k := _taille(v)
	var terrain: String = v.get("terrain", "plaine")
	var foret := terrain == "foret"
	var relief := terrain == "montagne"
	var nord := float(v.lat) > 54
	var sec := float(v.lat) < 37
	var ble: float = [1.74, 1.39, 1.06, 0.59][k] * (0.73 if foret else 0.64 if relief else 1.0) \
		* (0.78 if nord else 0.72 if sec else 1.0) * (1.29 if f == "fra" else 0.65 if f == "hol" else 1.26 if f == "dan" else 1.0)
	var bois: float = (1.97 if foret else 1.35 if relief else 0.95) * (1.52 if nord else 0.69 if sec else 1.0) \
		* (1.48 if f == "sue" else 0.70 if f == "hol" else 0.9 if v.get("port", false) else 1.0)
	var drap: float = [0.64, 0.87, 1.16, 1.34][k] * (1.52 if f in ["ang", "hol"] or v.get("id", "") in VILLES_DRAPIERES
		else 0.91 if f == "por" else 0.83 if nord else 1.0)
	return [ble, bois, drap]

static func ouverture(v: Dictionary) -> Array:
	var b := besoins(v)
	var p := profil(v)
	var r := []
	for i in 3:
		r.append(arrondi(b[i] * _borne(0.41 + p[i] * 0.9, 0.8, 2.35)))
	return r

static func prix(i: int, stock: float, besoin: float, manque: float = 0) -> int:
	var couverture := stock / maxf(1, besoin)
	return arrondi(BASE[i] * _borne(1.68 / (0.57 + couverture) + manque / maxf(1, besoin), 0.52, 2.65))

# ---- 2. Aléa agricole (même graine que l'ancien jeu, sans tirage de la simulation) ----

static func _int32(x: int) -> int:
	x = x & 0xFFFFFFFF
	return x - 0x100000000 if x >= 0x80000000 else x

static func _hachage(x: int, y: int) -> float:
	var h := _int32(_int32(x * 374761393) + _int32(y * 668265263))
	h = _int32((h ^ ((h & 0xFFFFFFFF) >> 13)) * 1274126177)
	h = h ^ ((h & 0xFFFFFFFF) >> 16)
	return float(h & 0xFFFFFFFF) / 4294967295.0

static func bruit(x: float, y: float) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3 - 2 * xf)
	var v := yf * yf * (3 - 2 * yf)
	var a := _hachage(xi, yi)
	var b := _hachage(xi + 1, yi)
	var c := _hachage(xi, yi + 1)
	var d := _hachage(xi + 1, yi + 1)
	return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v

# Les terroirs voisins partagent le même aléa pendant trois clôtures.
static var _rendements := {}

static func rendement(lon: float, lat: float, jour: int) -> float:
	var trimestre := int(floor((jour - 1) / 90.0))
	var cle := Vector3(lon, lat, trimestre)
	var garde = _rendements.get(cle)
	if garde == null:
		garde = _rendement(lon, lat, trimestre)
		if _rendements.size() > 4000:
			_rendements.clear()
		_rendements[cle] = garde
	return garde

static func _rendement(lon: float, lat: float, trimestre: int) -> float:
	var meteo := bruit(lon / 6 + trimestre * 47, lat / 5 - trimestre * 11)
	if meteo < 0.31:
		return 0.55 + 0.45 * meteo / 0.31
	if meteo > 0.71:
		return 1 + 0.23 * (meteo - 0.71) / 0.29
	return 1.0

# ---- 3. Production du mois ----

# chantier : {g, fin} ou {} ; rend {besoin, prod, siege, blocus, rendement (en %)}.
static func fabrication(v: Dictionary, jour: int, chantier: Dictionary) -> Dictionary:
	var p := profil(v)
	var besoin := besoins(v)
	var hiver := saison(jour) == "Hiver"
	var siege: bool = v.get("siege", false)
	var blocus: bool = v.get("blocus", false)
	var r := rendement(float(v.lon), float(v.lat), jour)
	var prod := []
	for i in 3:
		var saisonnier: float = SAISON_BLE[saison(jour)] * r if i == 0 else 1.17 if i == 1 and hiver else 1.0
		var atelier := 1.55 if not chantier.is_empty() and int(chantier.g) == i and int(chantier.fin) <= jour else 1.0
		var marche := 1 + int(v.get("marche", 0)) * 0.09 if i == 2 else 1.0
		prod.append(arrondi(besoin[i] * p[i] * saisonnier * atelier * marche * (0.18 if siege else 0.80 if blocus else 1.0)))
	if hiver:
		besoin[1] = arrondi(besoin[1] * 1.27)
	return {"besoin": besoin, "prod": prod, "siege": siege, "blocus": blocus, "rendement": arrondi(r * 100)}

# ---- 4. Le règlement du mois ----

static func choix(registre: Dictionary, puissance: String) -> Dictionary:
	var c = registre.get("choix", {}).get(puissance)
	if not c is Dictionary:
		return {"edit": "libre", "priorite": null}
	var p = c.get("priorite")
	return {"edit": c.get("edit") if c.get("edit") in EDITS else "libre", "priorite": p if p is String and p != "" else null}

static func _preparer(v: Dictionary, jour: int, avant: Dictionary, c := {}) -> Dictionary:
	var id: String = v.id
	var fab := fabrication(v, jour, avant.get("chantiers", {}).get(id, {}))
	var ancien = avant.get("villes", {}).get(id)
	var depart: Array = ancien.stock.duplicate() if ancien is Dictionary else ouverture(v)
	if c.is_empty():
		c = choix(avant, v.maitre)
	var prio: bool = c.priorite == id
	var stock := []
	var cible := []
	var capacite := []
	for i in 3:
		stock.append(depart[i] + fab.prod[i])
		var part := 2.0 if c.edit == "reserve" and i == 0 else 0.5 if c.edit == "foire" else 1.0 if i == 0 else 0.82
		cible.append(arrondi(fab.besoin[i] * (part + (0.8 if prio else 0.0))))
		capacite.append(arrondi(fab.besoin[i] * (0.46 + 0.16 * int(v.get("marche", 0))
			+ (0.1 + 0.14 * int(v.get("port_amenage", 0)) if v.get("port", false) and not fab.blocus else 0.0)
			+ (0.32 if prio else 0.0) + (0.18 if c.edit == "foire" else 0.0))))
	return {"id": id, "side": v.maitre, "depart": depart, "prod": fab.prod, "besoin": fab.besoin, "stock": stock,
		"cible": cible, "sousSiege": fab.siege, "blocus": fab.blocus, "rendement": fab.rendement, "capacite": capacite,
		"recu": [0, 0, 0], "vendu": [0, 0, 0], "perdu": [0, 0, 0], "manque": [0, 0, 0], "prix": [0, 0, 0], "ordre": 0, "perte": 0}

# Deux couronnes ne commercent pas en guerre ni sous embargo.
static func _ferme(relations: Dictionary, a: String, b: String) -> bool:
	if a == b:
		return false
	for cle in ["guerres", "embargos"]:
		if [a, b] in relations.get(cle, []) or [b, a] in relations.get(cle, []):
			return true
	return false

static func _allies(relations: Dictionary, a: String, b: String) -> bool:
	return [a, b] in relations.get("allies", []) or [b, a] in relations.get("allies", [])

# Distances par les routes et par cabotage. Les trajets passent seulement par des villes
# du vendeur ou de l'acheteur ; les trajets nationaux sont résolus avant les échanges frontaliers.
static func reseau(V: Array, coords: Dictionary, liaisons: Array, relations: Dictionary) -> Dictionary:
	var m := V.size()
	var idx := {}
	var ports := []
	for i in m:
		idx[V[i].id] = i
		if coords[V[i].id].port and not V[i].blocus and not V[i].sousSiege:
			ports.append(i)
	# Tableaux typés : mêmes réels double précision, lecture bien plus rapide.
	var dist := PackedFloat64Array()
	dist.resize(m * m)
	dist.fill(INF)
	var mer := PackedInt32Array()
	mer.resize(m * m)
	mer.fill(0)
	for i in m:
		dist[i * m + i] = 0.0
	# Fermetures (guerre, embargo) lues une fois par couple de couronnes.
	var noms := []
	var cote := PackedInt32Array()
	for v in V:
		var k: int = noms.find(v.side)
		if k < 0:
			k = noms.size()
			noms.append(v.side)
		cote.append(k)
	var nn := noms.size()
	var ferme := PackedByteArray()
	for a in noms:
		for b in noms:
			ferme.append(1 if _ferme(relations, a, b) else 0)
	var assiege := PackedByteArray()
	for v in V:
		assiege.append(1 if v.sousSiege else 0)
	var relier := func(i: int, j: int, km: float, eau: int) -> void:
		if km >= dist[i * m + j] or assiege[i] or assiege[j] or ferme[cote[i] * nn + cote[j]]:
			return
		dist[i * m + j] = km
		dist[j * m + i] = km
		mer[i * m + j] = eau
		mer[j * m + i] = eau
	for e in liaisons:
		var type: String = e[3] if e.size() > 3 else "route"
		if not (idx.has(e[0]) and idx.has(e[1])) or type == "mer" or type == "detroit" or (e.size() > 4 and e[4]):
			continue
		relier.call(idx[e[0]], idx[e[1]], float(e[2]) * (1.4 if type == "piste" else 1.0), 0)
	var px := PackedFloat64Array()
	var py := PackedFloat64Array()
	for i in ports:
		px.append(coords[V[i].id].x)
		py.append(coords[V[i].id].y)
	for k in ports.size():
		var i: int = ports[k]
		for l in k:
			var j: int = ports[l]
			if assiege[i] or assiege[j] or ferme[cote[i] * nn + cote[j]]:
				continue
			var dx: float = px[k] - px[l]
			var dy: float = py[k] - py[l]
			var km: float = 110 + 0.57 * sqrt(dx * dx + dy * dy)
			if km >= dist[i * m + j]:
				continue
			dist[i * m + j] = km
			dist[j * m + i] = km
			mer[i * m + j] = 1
			mer[j * m + i] = 1
	var nat := dist.duplicate()
	var eau := mer.duplicate()
	var groupes := {}
	for i in m:
		if not groupes.has(V[i].side):
			groupes[V[i].side] = []
		groupes[V[i].side].append(i)
	for liste in groupes.values():
		for k in liste:
			for i in liste:
				var a: float = nat[i * m + k]
				if is_inf(a):
					continue
				for j in liste:
					var b: float = a + nat[k * m + j]
					if b < nat[i * m + j]:
						nat[i * m + j] = b
						eau[i * m + j] = eau[i * m + k] | eau[k * m + j]
	var D := nat.duplicate()
	var M := eau.duplicate()
	# Un seul passage de frontière : pour chaque couple de couronnes, d'abord le meilleur
	# chemin de i jusqu'à chaque ville frontière b d'en face (T), puis de b jusqu'à j.
	var cotes: Array = groupes.keys()
	for x in cotes.size():
		for y in range(x + 1, cotes.size()):
			var A: Array = groupes[cotes[x]]
			var B: Array = groupes[cotes[y]]
			var ba := PackedInt32Array()     # bords reliés directement : a, rang de b, distance
			var bk := PackedInt32Array()
			var bd := PackedFloat64Array()
			var bouts := PackedInt32Array()  # villes b touchées, sans doublon
			for a in A:
				for b in B:
					var ab: float = dist[a * m + b]
					if is_inf(ab):
						continue
					var k := bouts.find(b)
					if k < 0:
						k = bouts.size()
						bouts.append(b)
					ba.append(a)
					bk.append(k)
					bd.append(ab)
			if ba.is_empty():
				continue
			var nb := bouts.size()
			var ne := ba.size()
			var T := PackedFloat64Array()
			T.resize(nb)
			var par := PackedInt32Array()
			par.resize(nb)
			for i in A:
				var im: int = i * m
				T.fill(INF)
				for t in ne:
					var l: float = nat[im + ba[t]] + bd[t]
					var k: int = bk[t]
					if l < T[k]:
						T[k] = l
						par[k] = ba[t]
				for j in B:
					var best: float = D[im + j]
					var kb := -1
					for k in nb:
						var d: float = T[k] + nat[bouts[k] * m + j]
						if d < best:
							best = d
							kb = k
					if kb < 0:
						continue
					var a: int = par[kb]
					var b: int = bouts[kb]
					D[im + j] = best
					D[j * m + i] = best
					M[im + j] = eau[im + a] | mer[a * m + b] | eau[b * m + j]
					M[j * m + i] = M[im + j]
	return {"D": D, "M": M, "m": m}

# Le réseau ne change qu'avec les maîtres, les sièges, les blocus ou les guerres :
# le dernier calculé est gardé (le calcul reste pur ; le registre ne change pas).
static var _reseaux := {}     # clé -> réseau ; quelques états (saisons, guerres) gardés
static var _ordre_reseaux := []

static func _reseau_retenu(V: Array, coords: Dictionary, liaisons: Array, relations: Dictionary) -> Dictionary:
	var ids := {}
	var cle := [relations.hash()]
	for v in V:
		ids[v.id] = true
		cle.append([v.id, v.side, v.sousSiege, v.blocus, coords[v.id].x, coords[v.id].y, coords[v.id].port])
	for e in liaisons:
		if ids.has(e[0]) and ids.has(e[1]):
			cle.append(e)
	var h := cle.hash()
	var garde = _reseaux.get(h)
	if garde is Array and garde[0] == cle:
		return garde[1]
	var r := reseau(V, coords, liaisons, relations)
	_reseaux[h] = [cle, r]
	_ordre_reseaux.append(h)
	if _ordre_reseaux.size() > 6:
		_reseaux.erase(_ordre_reseaux.pop_front())
	return r

static func _bilan() -> Dictionary:
	return {"droits": 0.0, "redevances": 0, "aide": 0.0, "entretien": 0, "entree": [0, 0, 0], "sortie": [0, 0, 0],
		"besoin": [0, 0, 0], "stock": [0, 0, 0], "manque": [0, 0, 0], "prod": [0, 0, 0], "cours": [0, 0, 0],
		"historique": [], "crises": 0}

static func _repartir(R: Dictionary, V: Array, routes: Dictionary, relations: Dictionary, g: int) -> void:
	var D: PackedFloat64Array = routes.D
	var M: PackedInt32Array = routes.M
	var m: int = routes.m
	# Choix et alliances lus une fois : ils ne changent pas pendant le règlement.
	var ch := {}
	var allie := {}
	for v in V:
		if not ch.has(v.side):
			ch[v.side] = choix(R, v.side)
	for a in ch:
		for b in ch:
			allie[a + "|" + b] = _allies(relations, a, b)
	# Copies locales du bien g (tableaux typés), recopiées dans les villes à la fin.
	var stock := PackedInt32Array()
	var besoin := PackedInt32Array()
	var cible := PackedInt32Array()
	var cap := PackedInt32Array()
	var vendu := PackedInt32Array()
	var recu := PackedInt32Array()
	var cout := PackedInt32Array()      # prix du vendeur, refait après chaque vente
	for v in V:
		stock.append(v.stock[g])
		besoin.append(v.besoin[g])
		cible.append(v.besoin[g] + v.cible[g])
		cap.append(v.capacite[g])
		vendu.append(v.vendu[g])
		recu.append(v.recu[g])
		cout.append(prix(g, v.stock[g] - v.besoin[g], v.besoin[g]))
	var vendeurs := []
	var clients := []
	for i in m:
		if V[i].sousSiege:
			continue
		if stock[i] > cible[i]:
			vendeurs.append(i)
		elif stock[i] < cible[i]:
			clients.append(i)
	# Les besoins du mois passent avant les réserves ; la priorité royale départage.
	var rang := {}
	for i in clients:
		var v: Dictionary = V[i]
		rang[i] = float(stock[i]) / besoin[i] - (0.6 if ch[v.side].priorite == v.id else 0.0)
	clients.sort_custom(func(a, b): return rang[a] < rang[b] or (rang[a] == rang[b] and a < b))
	# Côtés en entiers : alliances et édits lus dans des tableaux, pas des chaînes.
	var cotes: Array = ch.keys()
	var nc := cotes.size()
	var cote := PackedInt32Array()
	for v in V:
		cote.append(cotes.find(v.side))
	var reserve := PackedByteArray()
	var foire := PackedByteArray()
	var frais_ext := PackedFloat64Array()
	for a in cotes:
		reserve.append(1 if ch[a].edit == "reserve" else 0)
		foire.append(1 if ch[a].edit == "foire" else 0)
	# Traités entre deux côtés (bloc 171) : accord commercial, livraisons promises à t.a.
	var traites: Dictionary = relations.get("traites", {})
	var commerce := PackedByteArray()
	var promis := {}      # côté acheteur * nc + côté vendeur -> [clé, lots]
	var contrats := false
	for a in cotes:
		for b in cotes:
			var t = traites.get(a + "|" + b if a < b else b + "|" + a) if a != b else null
			commerce.append(1 if t != null and t.get("commerce", false) else 0)
			frais_ext.append(0.02 if t != null and t.get("commerce", false) else 0.04 if allie[a + "|" + b] else 0.14)
			if t != null and int(t.get("bien", -1)) == g and t.a == a:
				promis[cotes.find(a) * nc + cotes.find(b)] = [a + "|" + b if a < b else b + "|" + a, int(t.lots)]
	for t in traites.values():
		contrats = contrats or int(t.get("bien", -1)) == g
	var contrat := PackedByteArray()
	var note := PackedFloat64Array()
	var offres := PackedInt32Array()
	var qui := PackedInt32Array()
	var pris := PackedByteArray()
	# Après les besoins vitaux, les livraisons des traités passent avant les réserves ordinaires.
	for phase in ([0, 1, 2] if contrats else [0, 2]):
		var vital: bool = phase == 0
		for i in clients:
			var v: Dictionary = V[i]
			var ci: int = cote[i]
			var im: int = i * m
			var reste: int = mini(cap[i] - recu[i], (besoin[i] if vital else cible[i]) - stock[i])
			if reste <= 0:
				continue
			var plafond := 0.0
			if not vital:
				plafond = prix(g, stock[i] - besoin[i], besoin[i]) * (1.38 if reserve[ci] and g == 0 else 1.0)
			note.resize(0)
			offres.resize(0)
			qui.resize(0)
			contrat.resize(0)
			for j in vendeurs:
				var d: float = D[im + j]
				if stock[j] <= cible[j] or is_inf(d):
					continue
				var cj: int = cote[j]
				var externe: bool = cj != ci
				if externe and g == 0 and reserve[cj]:
					continue
				var promesse: bool = phase == 1 and externe and promis.has(ci * nc + cj)
				if phase == 1 and not promesse:
					continue
				var frais := 1 + minf(0.6, d / 3000) + (frais_ext[cj * nc + ci] if externe else 0.0)
				var offre := int(floor(cout[j] * frais + 0.5))
				if not vital and not promesse and offre > plafond:
					continue
				var accord: bool = externe and commerce[cj * nc + ci]
				note.append(offre * (0.9 if accord else 1.0) * (0.83 if externe and foire[cj] else 1.0))
				offres.append(offre)
				qui.append(j)
				contrat.append(1 if promesse else 0)
			# Meilleure offre d'abord (à égalité, la ville la plus haut rangée) : choix pas à pas,
			# car quelques offres suffisent presque toujours.
			var n := note.size()
			pris.resize(n)
			pris.fill(0)
			for _k in n:
				var o := -1
				for t in n:
					if pris[t]:
						continue
					if o < 0 or note[t] < note[o] or (note[t] == note[o] and qui[t] < qui[o]):
						o = t
				pris[o] = 1
				var j: int = qui[o]
				var q: int = mini(reste, mini(stock[j] - cible[j], cap[j] - vendu[j]))
				var cle_promis := ""
				if contrat[o]:
					var pr: Array = promis[ci * nc + cote[j]]
					cle_promis = pr[0]
					q = mini(q, int(pr[1]) - int(R.contrats.get(cle_promis, 0)))
				if q <= 0:
					continue
				if cle_promis != "":
					R.contrats[cle_promis] = int(R.contrats.get(cle_promis, 0)) + q
				var u: Dictionary = V[j]
				stock[i] += q
				recu[i] += q
				stock[j] -= q
				vendu[j] += q
				cout[j] = prix(g, stock[j] - besoin[j], besoin[j])
				reste -= q
				var montant: float = q * offres[o] / 1000.0
				if cote[j] != ci:
					var pa: Dictionary = R.pays[u.side]
					var pb: Dictionary = R.pays[v.side]
					pa.sortie[g] += q
					pb.entree[g] += q
					var accord: bool = commerce[cote[j] * nc + ci]
					pa.droits += montant * (0.5 if accord else 1.0) * (0.10 if foire[cote[j]] else 0.16)
					pb.droits += montant * (0.02 if accord else 0.04)
				if g == 0 and reserve[ci]:
					R.pays[v.side].aide += montant * 0.32
				R.liens.append([u.id, v.id, g, q, offres[o], M[im + j]])
				if reste == 0:
					break
	for i in m:
		var v: Dictionary = V[i]
		v.stock[g] = stock[i]
		v.vendu[g] = vendu[i]
		v.recu[g] = recu[i]

# Règlement d'un mois clos au jour donné. villes : liste de villes (voir en tête),
# avant : registre du mois précédent ({} au départ), puissances : couronnes qui ont un marché.
# relations : {guerres: [[a, b]], allies: [[a, b]], embargos: [[a, b]], traites: {"a|b": {a, b, commerce,
# bien, lots, fin}}} ; t.b livre jusqu'à lots dixièmes du bien à t.a. Rend le nouveau registre,
# dont contrats {"a|b": dixièmes livrés au titre du traité}.
static func calcul(jour: int, villes: Array, liaisons: Array, avant: Dictionary, puissances: Array,
		relations: Dictionary) -> Dictionary:
	var R := {"jour": jour, "villes": {}, "pays": {}, "liens": [], "contrats": {},
		"choix": avant.get("choix", {}).duplicate(true), "chantiers": avant.get("chantiers", {}).duplicate(true)}
	for s in puissances:
		R.pays[s] = _bilan()
	var coords := {}
	var greniers := {}
	var anciens_choix := {}
	for v in villes:
		if not en_europe(v) or not v.maitre in puissances:
			continue
		if not anciens_choix.has(v.maitre):
			anciens_choix[v.maitre] = choix(avant, v.maitre)
		R.villes[v.id] = _preparer(v, jour, avant, anciens_choix[v.maitre])
		coords[v.id] = {"x": float(v.x), "y": float(v.y), "port": v.get("port", false)}
		greniers[v.id] = v.get("greniers", false)
	var V: Array = R.villes.values()
	var routes := _reseau_retenu(V, coords, liaisons, relations)
	# Traités en vigueur ce mois (clé « a|b » triée) ; un traité échu ne livre plus.
	var en_vigueur := {}
	for k in relations.get("traites", {}):
		var t: Dictionary = relations.traites[k]
		if jour <= int(t.get("fin", jour)):
			en_vigueur[k] = t
	relations = relations.duplicate()
	relations["traites"] = en_vigueur
	for g in 3:
		_repartir(R, V, routes, relations, g)
	for v in V:
		var b: Dictionary = R.pays[v.side]
		var ch: Dictionary = R.chantiers.get(v.id, {})
		var acheve := not ch.is_empty() and int(ch.fin) <= jour
		if acheve:
			b.entretien += 1
		for i in 3:
			var manque := maxi(0, v.besoin[i] - v.stock[i])
			var capacite: int = v.besoin[i] * (6 if i == 0 and greniers[v.id] else 4)
			var solde := maxi(0, v.stock[i] - v.besoin[i])
			v.perdu[i] = maxi(0, solde - capacite)
			v.stock[i] = mini(capacite, solde)
			v.manque[i] = manque
			v.prix[i] = prix(i, v.stock[i], v.besoin[i], manque)
			b.cours[i] += v.prix[i] * v.besoin[i]
			b.besoin[i] += v.besoin[i]
			b.manque[i] += manque
			b.prod[i] += v.prod[i]
			b.stock[i] += v.stock[i]
		var taux := []
		for i in 3:
			taux.append(float(v.manque[i]) / v.besoin[i])
		v.ordre = arrondi(12 * taux[0] + 4 * taux[1] + 2 * taux[2])
		v.perte = arrondi(22 * taux[0] + 9 * taux[1] + 7 * taux[2])
		if v.manque[0]:
			b.crises += 1
		# Une exploitation qui a pu nourrir ses ouvriers verse sa redevance.
		if acheve and not v.manque[0] and not v.sousSiege:
			b.redevances += 2
	for s in puissances:
		var b: Dictionary = R.pays[s]
		b.droits = arrondi(b.droits)
		b.aide = arrondi(b.aide)
		for i in 3:
			b.cours[i] = arrondi(float(b.cours[i]) / b.besoin[i]) if b.besoin[i] else BASE[i]
		var h: Array = avant.get("pays", {}).get(s, {}).get("historique", [])
		b.historique = h.slice(maxi(0, h.size() - 11)) + [b.cours.duplicate()]
		var p := choix(R, s)
		if p.priorite != null and R.villes.get(p.priorite, {}).get("side") != s:
			R.choix[s] = {"edit": p.edit, "priorite": null}
	return R

# ---- 5. Décisions des marchés ----

# ordre : {action: "edit", valeur} | {action: "priorite", id} | {action: "batir", id, g}.
# lieux : id -> ville (pour le maître, l'Europe et le siège) ; puissances : celles qui ont
# un marché (une autre paierait un atelier jamais réglé). Rend {refus} ou
# {refus: "", registre, tresor}.
static func decider(registre: Dictionary, puissance: String, ordre: Dictionary, jour: int, tresor: float,
		lieux: Dictionary, puissances: Array) -> Dictionary:
	if not puissance in puissances:
		return {"refus": TEXTES.refus_ville}
	var R := registre.duplicate(true)
	if not R.has("choix"):
		R.choix = {}
	if not R.has("chantiers"):
		R.chantiers = {}
	var a := choix(R, puissance)
	var action = ordre.get("action")
	if action == "edit":
		if not ordre.get("valeur") in EDITS:
			return {"refus": TEXTES.refus_edit}
		R.choix[puissance] = {"edit": ordre.valeur, "priorite": a.priorite}
		return {"refus": "", "registre": R, "tresor": tresor}
	var id = ordre.get("id")
	var v = lieux.get(id) if id is String else null
	if not v is Dictionary or not en_europe(v) or v.maitre != puissance:
		return {"refus": TEXTES.refus_ville}
	if action == "priorite":
		R.choix[puissance] = {"edit": a.edit, "priorite": null if a.priorite == id else id}
	elif action == "batir":
		var g = ordre.get("g")
		if not ((g is int or (g is float and g == floor(g))) and g >= 0 and g < 3):
			return {"refus": TEXTES.refus_bien}
		if R.chantiers.has(id):
			return {"refus": TEXTES.refus_chantier}
		if v.get("siege", false):
			return {"refus": TEXTES.refus_siege}
		if not tresor >= PRIX_TRAVAUX[int(g)]:
			return {"refus": TEXTES.refus_tresor}
		tresor -= PRIX_TRAVAUX[int(g)]
		R.chantiers[id] = {"g": int(g), "fin": 30 * (1 + jour / 30)}
	else:
		return {"refus": TEXTES.refus_ordre}
	return {"refus": "", "registre": R, "tresor": tresor}

# ---- 6. Effets sur le reste du royaume ----

# Revenu d'une ville après les pénuries (bloc 169, townIncome).
static func revenu_apres_penurie(revenu: int, ville: Dictionary, maitre: String) -> int:
	if ville.get("perte", 0) and ville.get("side") == maitre:
		return maxi(0, arrondi(revenu * (1 - ville.perte / 100.0)))
	return revenu

# Recettes et charges du mois tirées des marchés d'une couronne.
static func comptes(pays: Dictionary) -> Dictionary:
	return {"recettes": int(pays.droits) + int(pays.redevances), "charges": int(pays.entretien) + int(pays.aide)}

# Les ateliers tournent moins quand les draps manquent.
static func ateliers(pays: Dictionary) -> float:
	return 1 - 0.55 * pays.manque[2] / pays.besoin[2] if pays.besoin[2] else 1.0
