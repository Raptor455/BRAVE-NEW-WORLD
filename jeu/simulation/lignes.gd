extends RefCounted

# Domaine « lignes » : lignes d'approvisionnement, dépôts, convois terrestres, relais.
# Cahier : docs/regles/lignes.md. Références : tests/references/lignes.json.
# Temps 1 : règles pures, sans état. Le branchement (dépôts et convois dans
# monde.etat["lignes"], vivres pris dans le domaine « ravitaillement ») vient au temps 2.
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES

const LIGNE_KM := 260.0         # portée d'une ligne, par la route et à vol d'oiseau
const MENACE_KM := 8.0          # un ennemi à moins de 8 km d'une étape coupe la ligne
const CANDIDATES := 6           # villes amies regardées, des plus proches en jours
const APPORT_SANS_DEPOT := 0.5  # ration par régiment et par jour sans dépôt à la source
const PART_RENDUE := 0.4        # part des pertes du jour rendue par une ligne ouverte
const CONVOI_KM_JOUR := 18.0
const CONVOI_CHARGE := 250.0
const CONVOI_MINIMUM := 10.0    # un dépôt sous 10 rations n'envoie rien ; un reste sous 10 se perd
const AUTO_STOCK := 30.0        # stock minimal pour un envoi d'office
const AUTO_MANQUE := 40.0       # manque qui déclenche l'envoi d'office (ou 35 % de la capacité)
const AUTO_PART := 0.35
const AUTO_DISTANCE_KM := 3.5   # une armée plus proche est déjà au dépôt

# Ce que devient un convoi à la date de son arrivée (seule l'arrivée compte).
const LIVRE := "livre"
const PERDU := "perdu"          # ligne coupée à l'arrivée : chariots pris
const RENDU := "rendu"          # armée disparue : la charge rentre au dépôt
const ATTEND := "attend"        # armée embarquée : le convoi attend qu'elle débarque

static func preparer(monde) -> void:
	monde.etat["lignes"] = {}

static func pas(_monde) -> void:
	pass

# ---- Ligne d'une armée ----

# Voisins de chaque lieu, dans l'ordre des tronçons : [voisin, km, coût en jours].
# Ne filtre rien : l'appelant ne passe que les tronçons de terre ouverts (ni mer ni col fermé).
static func voisins_depuis_troncons(troncons: Array) -> Dictionary:
	var v := {}
	for t in troncons:
		for sens in [[t[0], t[1]], [t[1], t[0]]]:
			if not v.has(sens[0]):
				v[sens[0]] = []
			v[sens[0]].append([sens[1], float(t[2]), float(t[3])])
	return v

# Lieux à moins de 8 km d'une armée ennemie (positions [x, y] en km).
static func lieux_menaces(lieux: Dictionary, ennemis: Array) -> Dictionary:
	var menaces := {}
	for id in lieux:
		var p: Array = lieux[id]
		for e in ennemis:
			if _distance(p, e) < MENACE_KM:
				menaces[id] = true
				break
	return menaces

# Chemin le plus court en jours depuis les points d'entrée de l'armée.
# lieux : {id: [x, y]} dans un ordre fixe, qui départage les égalités.
static func _dijkstra(lieux: Dictionary, voisins: Dictionary, departs: Array) -> Dictionary:
	var rang := {}
	for id in lieux:
		rang[id] = rang.size()
	var dist := {}
	var prec := {}
	var km := {}
	var tas := []
	for d in departs:
		if not dist.has(d[0]) or d[1] < dist[d[0]]:
			dist[d[0]] = float(d[1])
			_empiler(tas, [dist[d[0]], rang[d[0]], d[0]])
	var faits := {}
	while not tas.is_empty():
		var u: String = _depiler(tas)[2]
		if faits.has(u):
			continue
		faits[u] = true
		for e in voisins.get(u, []):
			var c: float = dist[u] + e[2]
			if c < dist.get(e[0], INF):
				dist[e[0]] = c
				prec[e[0]] = u
				km[e[0]] = e[1]
				_empiler(tas, [c, rang[e[0]], e[0]])
	return {"dist": dist, "prec": prec, "km": km}

# situation : "chez_soi", "par_mer", "aucune" (armée embarquée, en garnison, en renfort) ou "" (ailleurs).
# sources : villes amies qui peuvent nourrir (à soi, pas coloniales, pas assiégées par un autre).
# hostiles : villes hostiles. menaces : lieux_menaces().
# Rend {etat: chez_soi | par_mer | ouverte | coupee} et, ouverte, depuis, km, chemin (de la source à l'armée).
static func chercher_ligne(situation: String, graphe: Dictionary, position: Array, departs: Array,
		sources: Dictionary, hostiles: Dictionary, menaces: Dictionary) -> Dictionary:
	if situation != "":
		return {"etat": situation}
	var lieux: Dictionary = graphe["lieux"]
	var d := _dijkstra(lieux, graphe["voisins"], departs)
	var candidates := []
	for id in lieux:
		var p: Array = lieux[id]
		if sources.has(id) and d.dist.has(id) and _distance(p, position) < LIGNE_KM:
			candidates.append(id)
	var rang := {}
	for id in lieux:
		rang[id] = rang.size()
	# Tri stable comme en JS : à coût égal, l'ordre des lieux départage.
	candidates.sort_custom(func(a, b): return d.dist[a] < d.dist[b] or (d.dist[a] == d.dist[b] and rang[a] < rang[b]))
	for n in candidates.slice(0, CANDIDATES):
		var chemin := []
		var total := 0.0
		var ok := true
		var u: String = n
		while true:
			chemin.append(u)
			if (u != n and hostiles.has(u)) or menaces.has(u):
				ok = false
				break
			if not d.prec.has(u):
				break
			total += d.km[u]
			u = d.prec[u]
		if ok and total <= LIGNE_KM:
			return {"etat": "ouverte", "depuis": n, "km": roundi(total), "chemin": chemin}
	return {"etat": "coupee"}

# Un jour de ligne ouverte. stock : rations du dépôt de la ville source, null sans dépôt.
static func apport_de_la_ligne(regiments: int, vivres: float, capacite: float, stock) -> Dictionary:
	if stock != null and stock >= regiments:
		return {"vivres": minf(capacite, vivres + regiments), "stock": stock - regiments}
	return {"vivres": minf(capacite, vivres + regiments * APPORT_SANS_DEPOT), "stock": stock}

# Effectif d'un régiment après les pertes du jour, une ligne ouverte en rendant 40 %.
static func pertes_rendues(hommes_avant: float, hommes_apres: float) -> float:
	if hommes_avant > hommes_apres:
		return hommes_apres + (hommes_avant - hommes_apres) * PART_RENDUE
	return hommes_apres

# ---- Convois ----

# Charge d'un convoi au départ du dépôt (0 : pas de départ).
static func charge_de_convoi(stock: float, demande: float, route: bool) -> float:
	if stock < CONVOI_MINIMUM or not route:
		return 0.0
	return minf(minf(stock, demande), CONVOI_CHARGE)

# Envoi d'office d'un dépôt vers l'armée désignée (à terre), après la production du jour.
static func envoi_automatique(capacite: float, vivres: float, stock: float, distance: float, en_route: bool,
		route := true) -> float:
	var manque := capacite - vivres
	if not route or en_route or distance <= AUTO_DISTANCE_KM or stock < AUTO_STOCK \
			or manque < minf(AUTO_MANQUE, capacite * AUTO_PART):
		return 0.0
	return charge_de_convoi(stock, manque, true)

# Jours de route. troncons : [[km, facteur]], facteur = vitesse du tronçon (route, boue
# de la saison) rapportée à la vitesse de base, celle du domaine « marche ».
static func duree_de_convoi(troncons: Array) -> float:
	var jours := 0.0
	for t in troncons:
		jours += t[0] / (CONVOI_KM_JOUR * t[1])
	return jours

# Livraison : l'armée prend ce qu'elle peut porter, un reste de 10 rations et plus rentre au dépôt.
# Si le dépôt n'existe plus, l'appelant ignore le stock rendu.
static func livraison(charge: float, vivres: float, capacite: float, stock: float, capacite_depot: float) -> Dictionary:
	var pris := minf(charge, capacite - vivres)
	var reste := charge - pris
	if reste >= CONVOI_MINIMUM:
		stock = minf(capacite_depot, stock + reste)
	return {"vivres": vivres + pris, "stock": stock}

# Seule l'arrivée compte : le convoi ne se déplace pas sur la carte, il est jugé à sa date.
# ligne : résultat de chercher_ligne() pour l'armée ce jour-là ; null si l'armée a disparu.
# Livré si l'armée est chez elle, ravitaillée par mer, ou reliée à CE dépôt ; ATTEND si
# elle est embarquée ; perdu si sa ligne est coupée ou part d'une autre ville.
static func sort_a_l_arrivee(ligne, depot: String) -> String:
	if ligne == null:
		return RENDU
	match ligne["etat"]:
		"chez_soi", "par_mer":
			return LIVRE
		"aucune":
			return ATTEND
		"ouverte":
			return LIVRE if ligne["depuis"] == depot else PERDU
	return PERDU

# ---- Réseau des relais : lieux reliés, isolés, verrous ----

# voisins : {id: [ids]} dans un ordre fixe. ordre : tous les lieux. sources : chefs-lieux
# ouverts. fermes : lieux occupés ou assiégés. chefs, forts : ensembles {id: true}.
# Rend {id: {relie, source, ligne, front, impact, priorite, rempart}}.
static func reseau(voisins: Dictionary, ordre: Array, sources: Array, fermes: Dictionary,
		chefs: Dictionary, forts: Dictionary) -> Dictionary:
	var lignes := {}
	var file := sources.duplicate()
	for id in file:
		lignes[id] = [id]
	var i := 0
	while i < file.size():
		var id: String = file[i]
		i += 1
		for v in voisins[id]:
			if not fermes.has(v) and not lignes.has(v):
				lignes[v] = lignes[id] + [v]
				file.append(v)
	var impact := _verrous(voisins, sources, fermes)
	var priorite := {}
	var vus := {}
	for id in ordre:
		if chefs.has(id) or fermes.has(id) or lignes.has(id) or vus.has(id):
			continue
		var poche := [id]
		var bord := {}
		vus[id] = true
		var k := 0
		while k < poche.size():
			for v in voisins[poche[k]]:
				if fermes.has(v):
					bord[v] = true
				elif not vus.has(v):
					vus[v] = true
					poche.append(v)
			k += 1
		for v in bord:
			if chefs.has(v) or voisins[v].any(func(u): return lignes.has(u)):
				priorite[v] = priorite.get(v, 0) + poche.size()
	var infos := {}
	for id in ordre:
		var ligne: Array = lignes.get(id, [])
		infos[id] = {"relie": not ligne.is_empty(), "source": ligne[0] if ligne else "", "ligne": ligne,
			"front": fermes.has(id) or voisins[id].any(func(v): return fermes.has(v)),
			"impact": impact.get(id, 0), "priorite": priorite.get(id, 0),
			"rempart": _rempart(id, voisins, lignes, forts)}
	return infos

# Nombre de lieux qui perdraient toute voie vers une source si ce lieu tombait
# (points d'articulation, parcours en profondeur sans récursion).
static func _verrous(voisins: Dictionary, sources: Array, fermes: Dictionary) -> Dictionary:
	var num := {}
	var bas := {}
	var impact := {}
	var depots := {}
	for s in sources:
		depots[s] = true
	# Cadre : [lieu, parent, voisins, prochain indice, retour, taille, perdus].
	var pile := [["", "#", sources, 0, 0, 1, 0]]
	num[""] = 0
	while not pile.is_empty():
		var f: Array = pile.back()
		if f[3] < f[2].size():
			var v: String = f[2][f[3]]
			f[3] += 1
			if v == f[1] or fermes.has(v):
				continue
			if num.has(v):
				f[4] = mini(f[4], num[v])
			else:
				num[v] = num.size()
				pile.append([v, f[0], voisins[v], 0, 0 if depots.has(v) else num[v], 1, 0])
			continue
		pile.pop_back()
		bas[f[0]] = f[4]
		impact[f[0]] = f[6]
		if not pile.is_empty():
			var p: Array = pile.back()
			p[5] += f[5]
			p[4] = mini(p[4], f[4])
			if f[4] >= num[p[0]]:
				p[6] += f[5]
	return impact

# Fort voisin le plus proche par les relais (trois étapes au plus), pour l'appui des forts.
static func _rempart(id: String, voisins: Dictionary, lignes: Dictionary, forts: Dictionary) -> Array:
	if not forts.has(id) or not lignes.has(id):
		return []
	var file := [[id]]
	var vus := {id: true}
	var i := 0
	while i < file.size():
		var chemin: Array = file[i]
		i += 1
		if chemin.size() > 3:
			continue
		for v in voisins[chemin.back()]:
			if vus.has(v) or not lignes.has(v):
				continue
			var suite: Array = chemin + [v]
			if forts.has(v):
				return suite
			file.append(suite)
			vus[v] = true
	return []

# Distance en km entre deux points [x, y], en réels doubles (pas de Vector2).
static func _distance(p: Array, q: Array) -> float:
	return sqrt((p[0] - q[0]) * (p[0] - q[0]) + (p[1] - q[1]) * (p[1] - q[1]))

# ---- Tas binaire pour Dijkstra, ordonné par [coût, rang] ----

static func _avant(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])

static func _empiler(tas: Array, e: Array) -> void:
	tas.append(e)
	var i := tas.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if not _avant(tas[i], tas[p]):
			break
		var t = tas[i]
		tas[i] = tas[p]
		tas[p] = t
		i = p

static func _depiler(tas: Array) -> Array:
	var haut: Array = tas[0]
	var dernier: Array = tas.pop_back()
	if tas.is_empty():
		return haut
	tas[0] = dernier
	var i := 0
	while true:
		var m := i
		for f in [2 * i + 1, 2 * i + 2]:
			if f < tas.size() and _avant(tas[f], tas[m]):
				m = f
		if m == i:
			break
		var t = tas[i]
		tas[i] = tas[m]
		tas[m] = t
		i = m
	return haut
