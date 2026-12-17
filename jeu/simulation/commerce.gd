extends RefCounted

# Domaine « commerce » de la simulation (fil V3-COM).
# Son état vivra dans monde.etat["commerce"] (temps 2 : branchement dans la partie).
# Temps 1 : règles pures, sans nœud ni état, prouvées sur les références de
# l'ancien jeu (jeu/tests/references/commerce.json, outils/regles/commerce.cjs),
# plus le modèle des zones et routes commerciales (nouveau, docs/regles/commerce.md).
# Les données (prix, saturation, production par taille) viennent de
# donnees/1607/marchandises.json, passé en paramètre `m`.
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES

const VENDUES := ["four", "sucre", "tabac", "argent", "morue", "bois"]
const VITESSE := {"mer": 85.0, "flota": 75.0, "canot": 30.0, "caravane": 20.0}
const COUT_COMPTOIR := 80.0
const RAYON_TRAITE := 320.0
const KM_MINE := 160.0
const RESERVE_TRAITE := 40.0      # or gardé au trésor quand la traite se paie en or
const MARGE_PRODUITS := 0.35      # part du prix des balles qui revient au trésor à la livraison
const PEAGE_FORT := 0.25
const ARGENT_ABSTRAIT := 45.0     # + tirage × 30, tant qu'aucune mine n'est sur la carte
const ARGENT_HIVER_1607 := 220.0
const AVANCE_FLOTTE_1607 := 0.55
const MOIS_FLOTTE := [2, 7]       # mars et août (0 = janvier)
const BONUS_ROUTE := 0.05         # zones : valeur gagnée en passant d'une zone à la suivante
const COLLECTE_LOIN := 0.5        # zones : part gardée en collectant hors d'Europe

static func preparer(monde) -> void:
	monde.etat["commerce"] = {}

static func pas(_monde) -> void:
	pass

# ---- Arrondis de l'ancien jeu (Math.round) ----

static func dixieme(x: float) -> float:
	return floor(x * 10.0 + 0.5) / 10.0

static func centieme(x: float) -> float:
	return floor(x * 100.0 + 0.5) / 100.0

static func ajouter(stock: Dictionary, g: String, q: float) -> void:
	stock[g] = centieme(float(stock.get(g, 0.0)) + q)

# ---- Production des lieux d'Amérique ----

# Sans couche de climat : classe de Köppen-Geiger et biome d'après la latitude.
static func climat_par_latitude(lat: float) -> Dictionary:
	var la := absf(lat)
	var kg := 1 if la < 15 else 3 if la < 23 else 14 if la < 38 else 25 if la < 45 else 26 if la < 55 else 27 if la < 62 else 29
	var bi := 1 if la < 23 else 4 if la < 38 else 5 if la < 55 else 6
	return {"kg": kg, "bi": bi}

# Aptitude (0 à 1) d'un lieu : kg classe de Köppen (1 à 30), bi biome (1 à 15).
static func aptitude(g: String, kg: int, bi: int, lat: float, port: bool, km_mine := INF) -> float:
	var la := absf(lat)
	var chaud := kg >= 1 and kg <= 3
	var froid := kg >= 17 and kg <= 28
	match g:
		"four":
			return 1.0 if froid else 0.7 if kg == 29 else 0.5 if kg == 15 or kg == 16 else 0.3 if kg == 14 and la > 36 else 0.0
		"tabac":
			return (1.0 if la < 40 else 0.5) if kg == 14 else 0.8 if kg == 11 else 0.6 if chaud else 0.3 if kg == 8 else 0.0
		"sucre":
			return (1.0 if la < 20 else 0.8) if chaud else 0.5 if (kg == 14 or kg == 11) and la < 32 else 0.0
		"argent":
			return maxf(0.0, 1.0 - km_mine / 320.0) if km_mine < KM_MINE else 0.0
		"morue":
			return 1.0 if port and lat >= 41 and kg != 14 else 0.3 if port and lat >= 38 else 0.0
		"bois":
			return 1.0 if bi in [4, 5, 6] else 0.5 if bi in [1, 2] else 0.4 if bi in [3, 14] else 0.0
	return 0.0

# Production mensuelle d'un lieu (taille 0 village à 3 capitale), sans la traite.
static func production(m: Dictionary, taille: int, kg: int, bi: int, lat: float, port: bool, km_mine := INF) -> Dictionary:
	var parts: Array = m["production_par_taille"]
	var s: float = parts[taille] if taille >= 0 and taille < parts.size() else 1.0
	var o := {}
	for g in VENDUES:
		var a := aptitude(g, kg, bi, lat, port, km_mine)
		if a < 0.05:
			continue
		o[g] = dixieme(s * float(m["marchandises"][g]["production"]) * a)
	return o

# Une colonie consomme 0,3 × (taille + 1) balles de produits d'Europe si elle les a.
static func besoin(taille: int, stock: Dictionary) -> bool:
	var q := dixieme(0.3 * (taille + 1))
	if float(stock.get("manuf", 0.0)) < q:
		return false
	ajouter(stock, "manuf", -q)
	return true

# Stock de produits d'Europe d'une puissance après un mois d'ateliers.
static func ateliers(stock: float, tailles: Array, multiplicateur: float) -> float:
	var q := 0.0
	for t in tailles:
		q += [0.5, 1.0, 2.0, 4.0][t] if t >= 0 and t < 4 else 0.0
	return minf(600.0, dixieme(stock + q * multiplicateur))

# ---- Marché d'Europe : marche = {inonde: {g: volume}, humeur: {g: ×}} ----

static func prix(m: Dictionary, marche: Dictionary, g: String, lot := 0.0) -> float:
	var d: Dictionary = m["marchandises"][g]
	var k := float(d.get("volume_de_saturation", 0))
	if k <= 0.0:
		return float(d["prix"])
	return float(d["prix"]) * float(marche["humeur"].get(g, 1.0)) / (1.0 + (float(marche["inonde"].get(g, 0.0)) + lot / 2.0) / k)

# Vend un lot : rend l'or reçu (arrondi au dixième) et inonde le marché.
static func vendre(m: Dictionary, marche: Dictionary, g: String, q: float) -> float:
	if not (q > 0.0):
		return 0.0
	var v := q * prix(m, marche, g, q)
	marche["inonde"][g] = float(marche["inonde"].get(g, 0.0)) + q
	return dixieme(v) if dixieme(v) > 0.0 else 0.0

static func valeur(m: Dictionary, marche: Dictionary, cargaison: Dictionary) -> float:
	var v := 0.0
	for g in cargaison:
		if m["marchandises"].has(g):
			v += float(cargaison[g]) * (float(m["marchandises"][g]["prix"]) if g == "manuf" else prix(m, marche, g))
	return v

# Chaque mois le marché se remet et l'humeur de chaque marchandise dérive :
# tirages dans [0, 1[, un par marchandise dans l'ordre de VENDUES.
static func marche_mensuel(marche: Dictionary, tirages: Array) -> void:
	for i in VENDUES.size():
		var g: String = VENDUES[i]
		var tirage := float(tirages[i])
		var h := float(marche["humeur"].get(g, 1.0))
		marche["inonde"][g] = dixieme(float(marche["inonde"].get(g, 0.0)) * 0.85)
		marche["humeur"][g] = maxf(0.8, minf(1.2, h + (tirage - 0.5) * 0.08 + (1.0 - h) * 0.1))

# ---- Traite des comptoirs avec les nations voisines ----

# Multiplicateur de traite selon la relation (-100 à 100) ; -1 en guerre.
static func relation_nation(relation: float, guerre: bool) -> float:
	return -1.0 if guerre else maxf(0.0, minf(1.2, (relation + 50.0) / 100.0))

# Toutes les puissances en un appel : un village voisin de plusieurs comptoirs partage sa traite.
# comptoirs : [{puissance, stock: {manuf…}, voisins: [{village, nation, taille, km, aptitudes: {four, tabac}, bon}]}]
# (voisins à moins de RAYON_TRAITE, dans l'ordre de la carte) ; relations : {nation: {puissance: valeur}} ;
# guerres : {puissance: [nations]} ; tresors : {puissance: or}. Change stocks, relations et trésors ;
# rend les achats de traite payés en or : {puissance: or}.
static func traite(m: Dictionary, comptoirs: Array, relations: Dictionary, guerres: Dictionary, tresors: Dictionary) -> Dictionary:
	var parts := {}
	var liste := []
	for c in comptoirs:
		var p: String = c["puissance"]
		for v in c["voisins"]:
			var rel := relation_nation(float(relations.get(v["nation"], {}).get(p, 0.0)), v["nation"] in guerres.get(p, []))
			if rel <= 0.0 or not (float(v.get("bon", 1.0)) > 0.0):
				continue
			liste.append([c, v, rel])
			parts[v["village"]] = int(parts.get(v["village"], 0)) + 1
	var achats := {}
	var tailles: Array = m["production_par_taille"]
	for e in liste:
		var p: String = e[0]["puissance"]
		var st: Dictionary = e[0]["stock"]
		var v: Dictionary = e[1]
		var t := int(v["taille"])
		var s: float = tailles[t] if t >= 0 and t < tailles.size() else 1.0
		for g in ["four", "tabac"]:
			var a := float(v["aptitudes"].get(g, 0.0)) * (0.6 if g == "tabac" else 1.0)
			if a < 0.05:
				continue
			var q: float = s * 2.0 * a * e[2] * float(v.get("bon", 1.0)) * (1.0 / parts[v["village"]]) \
				* (1.0 - minf(0.5, float(v["km"]) / RAYON_TRAITE * 0.5))
			if q < 0.05:
				continue
			# Une demi-balle de produits d'Europe par unité, sinon de l'or.
			var pm := minf(float(st.get("manuf", 0.0)), q * 0.5)
			ajouter(st, "manuf", -pm)
			var reste := q - pm * 2.0
			if reste > 0.0:
				var cout := reste * 0.9
				var or_ := float(tresors.get(p, 0.0))
				if or_ < cout + RESERVE_TRAITE:
					q -= reste
				else:
					tresors[p] = or_ - cout
					achats[p] = dixieme(float(achats.get(p, 0.0)) + cout)
			if q <= 0.0:
				continue
			ajouter(st, g, q)
		var r: Dictionary = relations.get(v["nation"], {})
		r[p] = minf(100.0, float(r.get(p, 0.0)) + 0.3)
		relations[v["nation"]] = r
	return achats

# ---- Convois : seule l'arrivée compte ----

static func vitesse(genre: String, hiver: bool, lat: float) -> float:
	var v: float = VITESSE.get(genre, 50.0)
	if hiver:
		v *= 0.35 if genre == "canot" and lat > 40 else 0.8
	return v

# Jours de voyage, comptés au départ ; le convoi n'existe ensuite qu'à son arrivée.
static func duree(km: float, genre: String, hiver: bool, lat: float) -> int:
	return maxi(1, ceili(maxf(1.0, km) / vitesse(genre, hiver, lat)))

# Chance par jour qu'une escadre de `vaisseaux` enlève la flotte de l'argent.
static func prise_flotte(vaisseaux: float, escorte: float) -> float:
	var r := vaisseaux / maxf(1.0, escorte)
	return 0.6 if r >= 1.5 else 0.35 if r >= 1.0 else 0.12 if r >= 0.5 else 0.03

# Arrivée en Europe : vend la cargaison ; rend {or, retour} (balles pour la colonie,
# prises dans l'entrepôt d'Europe `entrepot` = {manuf}).
static func arrivee_europe(m: Dictionary, marche: Dictionary, cargaison: Dictionary, taille_colonie: int, entrepot: Dictionary) -> Dictionary:
	var gagne := 0.0
	for g in cargaison:
		gagne += vendre(m, marche, g, float(cargaison[g]))
	var q := minf(float(entrepot.get("manuf", 0.0)), floor(8.0 * (taille_colonie + 1) + 0.5))
	if q < 1.0:
		return {"or": gagne, "retour": 0.0}
	entrepot["manuf"] = dixieme(float(entrepot["manuf"]) - q)
	return {"or": gagne, "retour": q}

# Arrivée de balles dans une colonie : la marge revient au trésor.
static func arrivee_colonie(m: Dictionary, stock: Dictionary, balles: float) -> float:
	ajouter(stock, "manuf", balles)
	var v := dixieme(balles * float(m["marchandises"]["manuf"]["prix"]) * MARGE_PRODUITS)
	return v if v > 0.0 else 0.0

# Un fort ennemi prélève le quart de la cargaison, une fois par fort. Rend l'or de prise.
static func passer_fort(m: Dictionary, marche: Dictionary, convoi: Dictionary, fort: String) -> float:
	var vus: Array = convoi.get("forts", [])
	if fort in vus:
		return 0.0
	vus.append(fort)
	convoi["forts"] = vus
	var cargaison: Dictionary = convoi["cargaison"]
	var coupe := {}
	for g in cargaison:
		coupe[g] = dixieme(float(cargaison[g]) * PEAGE_FORT)
		cargaison[g] = dixieme(float(cargaison[g]) - coupe[g])
	var v := dixieme(valeur(m, marche, coupe))
	return v if v > 0.0 else 0.0

# Une tempête jette 35 % de la cargaison à la mer (20 % pour la flotte), une fois par voyage.
static func tempete(convoi: Dictionary) -> void:
	if convoi.get("tempete", false):
		return
	convoi["tempete"] = true
	var k := 0.2 if convoi["genre"] == "flota" else 0.35
	for g in convoi["cargaison"]:
		convoi["cargaison"][g] = dixieme(float(convoi["cargaison"][g]) * (1.0 - k))

# Flotte de l'argent. colonies : [{lat, stock}] des colonies espagnoles d'Amérique ;
# retenue : cargaison retenue par un blocus ({} sinon). Rend {part, cargaison, retenue, avance}.
static func flotte_argent(mois: int, premiere: bool, colonies: Array, mine_sur_carte: bool,
		tirage: float, retenue: Dictionary, blocus: bool) -> Dictionary:
	if not (mois in MOIS_FLOTTE) and not premiere:
		return {"part": false, "cargaison": {}, "retenue": retenue, "avance": 0.0}
	var cargo := {}
	for c in colonies:
		var st: Dictionary = c["stock"]
		if float(st.get("argent", 0.0)) > 0.0:
			ajouter(cargo, "argent", st["argent"])
			st["argent"] = 0.0
		if float(c["lat"]) < 30.0:
			for g in ["sucre", "tabac"]:
				if float(st.get(g, 0.0)) > 0.0:
					ajouter(cargo, g, st[g])
					st[g] = 0.0
	if not mine_sur_carte:
		ajouter(cargo, "argent", ARGENT_ABSTRAIT + floor(tirage * 30.0 + 0.5))
	if premiere:
		ajouter(cargo, "argent", ARGENT_HIVER_1607)
	for g in retenue:
		ajouter(cargo, g, retenue[g])
	if blocus:
		return {"part": false, "cargaison": {}, "retenue": cargo, "avance": 0.0}
	return {"part": true, "cargaison": cargo, "retenue": {}, "avance": AVANCE_FLOTTE_1607 if premiere else 0.0}

# ---- Zones et routes commerciales (modèle nouveau, à la manière d'EU4) ----

# Zone qui couvre un point (km) : la plus proche dont le rayon le couvre, sinon "".
static func zone_de(x: float, y: float, zones: Dictionary) -> String:
	var meilleure := ""
	var dmin := INF
	for id in zones:
		var c: Array = zones[id]["centre"]
		var d := sqrt(pow(x - float(c[0]), 2.0) + pow(y - float(c[1]), 2.0))
		if d <= float(zones[id]["rayon"]) and (d < dmin or (d == dmin and String(id) < meilleure)):
			dmin = d
			meilleure = id
	return meilleure

# Ordre amont → aval des zones ; [] s'il y a une boucle ou un aval inconnu.
static func ordre_zones(zones: Dictionary) -> Array:
	var entrees := {}
	for id in zones:
		entrees[id] = entrees.get(id, 0)
		for b in zones[id].get("aval", []):
			if not zones.has(b):
				return []
			entrees[b] = int(entrees.get(b, 0)) + 1
	var pret := []
	for id in zones:
		if entrees[id] == 0:
			pret.append(id)
	var ordre := []
	while not pret.is_empty():
		pret.sort()
		var a = pret.pop_front()
		ordre.append(a)
		for b in zones[a].get("aval", []):
			entrees[b] -= 1
			if entrees[b] == 0:
				pret.append(b)
	return ordre if ordre.size() == zones.size() else []

# Une route a → b peut s'ouvrir si elle ne crée pas de boucle.
static func route_possible(zones: Dictionary, a: String, b: String) -> bool:
	if a == b or not zones.has(a) or not zones.has(b) or b in zones[a].get("aval", []):
		return false
	var essai := zones.duplicate(true)
	essai[a]["aval"] = essai[a].get("aval", []) + [b]
	return not ordre_zones(essai).is_empty()

# Fait couler la valeur des zones vers l'Europe. zones : {id: {valeur, aval: [ids], europe}} ;
# pouvoirs : {zone: {puissance: {pouvoir, choix}}}, choix = "collecte" ou une zone d'aval.
# En Europe chacun collecte sa part ; ailleurs on collecte à moitié, ou l'on dirige sa part
# vers l'aval choisi (+5 %). Rend {revenus: {puissance: or}, total: {zone: valeur}}.
static func flux(zones: Dictionary, pouvoirs: Dictionary) -> Dictionary:
	var ordre := ordre_zones(zones)
	var total := {}
	var revenus := {}
	for id in ordre:
		var z: Dictionary = zones[id]
		var v := float(z.get("valeur", 0.0)) + float(total.get(id, 0.0))
		total[id] = v
		var aval: Array = z.get("aval", [])
		var p: Dictionary = pouvoirs.get(id, {})
		var somme := 0.0
		for s in p:
			somme += float(p[s]["pouvoir"])
		if somme <= 0.0:
			for b in aval:
				total[b] = float(total.get(b, 0.0)) + v / aval.size()
			continue
		var noms := p.keys()
		noms.sort()
		for s in noms:
			var part := v * float(p[s]["pouvoir"]) / somme
			var choix: String = p[s].get("choix", "collecte")
			if z.get("europe", false) or aval.is_empty() or choix == "collecte":
				var k := 1.0 if z.get("europe", false) or aval.is_empty() else COLLECTE_LOIN
				revenus[s] = float(revenus.get(s, 0.0)) + part * k
			else:
				var b: String = choix if choix in aval else aval[0]
				total[b] = float(total.get(b, 0.0)) + part * (1.0 + BONUS_ROUTE)
	return {"revenus": revenus, "total": total}
