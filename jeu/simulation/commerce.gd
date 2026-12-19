extends RefCounted

# Domaine « commerce » de la simulation (fil V3-COM).
# Temps 2 : branché dans la partie, état dans monde.etat["commerce"] (voir « Partie »
# en bas du fichier). Temps 1 : règles pures, sans nœud ni état, prouvées sur les références de
# l'ancien jeu (jeu/tests/references/commerce.json, outils/regles/commerce.cjs),
# plus le modèle des zones et routes commerciales (nouveau, docs/regles/commerce.md).
# Les données (prix, saturation, production par taille) viennent de
# donnees/1607/marchandises.json, passé en paramètre `m`.
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES

const Possessions = preload("res://simulation/possessions.gd")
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

# ---- Marché d'Europe : marche = {inonde: {g: volume}, humeur: {g: ×}, saturation: ×} ----
# saturation multiplie le volume qui fait baisser les prix (1 dans l'ancien jeu).

static func prix(m: Dictionary, marche: Dictionary, g: String, lot := 0.0) -> float:
	var d: Dictionary = m["marchandises"][g]
	var k := float(d.get("volume_de_saturation", 0)) * float(marche.get("saturation", 1.0))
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

# ==== Partie (temps 2) ====
# État : marche {inonde, humeur} ; stocks {lieu: {g: q}} (lieux d'Amérique) ;
# entrepots {camp: balles} ; comptoirs {lieu: {camp, jour}} ; convois [{id, camp, genre,
# de, vers, origine, cargaison, depart, arrivee, escorte, retour}] ; fournies {lieu: jour} ;
# recettes {camp: or du mois} ; annee {camp: [12 mois]} ; argent {camp: [[jour, or]]} (flottes de l'argent) ; flotte {parties, perdues, retenue} ;
# relations {nation: {camp: valeur}} tant que le domaine « nations » ne les tient pas ; avis.
# Les convois ne bougent pas sur la carte : seule l'arrivée compte. Durée et risque viennent
# du domaine « mer » quand il les offre (Mer.duree_route, Mer.interception), sinon de la
# distance à vol d'oiseau et d'aucun risque.

const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const Mer = preload("res://simulation/mer.gd")
const Nations = preload("res://simulation/nations.gd")   # traité, monopole et guerre (bloc 141)
const Atlantique = preload("res://simulation/atlantique.gd")   # convoi de l'Atlantique (bloc 153)

const DETOUR_MER := 1.3        # route de mer ≈ 1,3 × la ligne droite, sans le domaine « mer »
const CALE := 400.0            # unités par navire marchand
const ENVOI_PORT := 10.0       # or de cargaison minimal pour qu'un port expédie
const ENVOI_INTERIEUR := 4.0   # idem pour l'intérieur vers son port
const PORT_KM := 900.0         # un lieu de l'intérieur expédie vers son port à moins de 900 km
const ESCORTE_FLOTTE := 8
# La carte de 1607 porte bien plus de colonies que l'ancienne (205 lieux d'Amérique) :
# sans recalage, le sucre tombait à 23 % de son prix en un an et le commerce espagnol
# dépassait la moitié du revenu ordinaire. Production des colonies × 0,4, marché × 6.
const PRODUCTION_1607 := 0.4
const SATURATION_1607 := 6.0
const AVIS_MAX := 30
const TEXTES := {
	"navire": "Un navire marchand quitte %s pour %s (≈ %d or en Europe).",
	"vente": "Arrivé à %s depuis %s : vendu %d or.",
	"pris": "Un navire marchand %s → %s est perdu en mer : %d %% de la cargaison.",
	"tempete": "Tempête sur un navire marchand %s → %s : une part de la cargaison passe par-dessus bord.",
	"embuscade": "Des guerriers %s tendent une embuscade aux %s %s → %s : la cargaison est perdue.",
	"canots": "canots",
	"caravanes": "caravanes",
	"peage": "%s prélève le quart d'un convoi %s → %s (%d or).",
	"flotte_part": "La flotte de l'argent appareille de %s : %d or de cargaison.",
	"flotte_arrive": "La flotte de l'argent est entrée à %s : %d or.",
	"flotte_retenue": "La flotte de l'argent ne peut pas appareiller : la cargaison attend.",
	"comptoir": "Comptoir ouvert à %s.",
	"refus_lieu": "Lieu inconnu",
	"refus_maitre": "Ce lieu n'est pas à vous",
	"refus_amerique": "Les comptoirs s'ouvrent en Amérique",
	"refus_deja": "Il y a déjà un comptoir ici",
	"refus_or": "Il faut %d or",
	"refus_port": "Seul un port d'Amérique expédie vers l'Europe",
	"refus_glaces": "Port pris par les glaces jusqu'au printemps",
	"refus_en_route": "Un navire de ce port est déjà en route",
	"refus_vide": "Le magasin est vide",
	"refus_soulevement": "La ville soulevée n'envoie plus rien",
	"refus_sans_port": "Aucun port d'Europe pour recevoir le navire",
}

static func preparer(monde) -> void:
	monde.etat["commerce"] = _neuf()
	_chauffer_mer(monde)

# Le premier trajet d'une paire de ports coûte 0,1 à 0,2 s (recherche et lissage, gardés ensuite
# par la mer), puis 10 ms par mois : on paie les douze mois au chargement, pour les seules routes
# des ports coloniaux vers leur port d'Europe, plutôt qu'en pleine partie. Ne touche pas l'état.
static func _chauffer_mer(monde) -> void:
	if not DUREE_PAR_LA_MER:
		return
	var jour := floorf(Temps.jour(monde))
	for id in _colonies(monde):
		var l := Carte.lieu(id)
		if not bool(l.port):
			continue
		var maison := _maison(monde, Economie.maitre(monde, id), l)
		if maison == "":
			continue
		for k in Temps.MOIS_PAR_AN:
			_duree_mer(monde, id, maison, jour + k * Temps.JOURS_PAR_MOIS)
			_duree_mer(monde, maison, id, jour + k * Temps.JOURS_PAR_MOIS)

static func _neuf() -> Dictionary:
	var e := {"marche": {"inonde": {}, "humeur": {}, "saturation": SATURATION_1607}, "stocks": {}, "entrepots": {}, "comptoirs": {},
		"convois": [], "fournies": {}, "recettes": {}, "annee": {}, "relations": {}, "produits": {}, "produits_an": {}, "manuels": {}, "chartes": {},
		"flotte": {"parties": 0, "perdues": 0, "retenue": {}}, "prochain": 1, "avis": []}
	for g in VENDUES:
		e.marche.inonde[g] = 0.0
		e.marche.humeur[g] = 1.0
	for camp in _puissances():
		e.entrepots[camp] = 0.0
	return e

# État du domaine ; une sauvegarde faite avant le branchement ({}) est complétée.
static func _e(monde) -> Dictionary:
	var e: Dictionary = monde.etat.get_or_add("commerce", {})
	if not e.has("flotte"):
		var n := _neuf()
		for k in n:
			e.get_or_add(k, n[k])
	e.marche.get_or_add("saturation", SATURATION_1607)
	for k in ["produits", "produits_an", "manuels", "chartes"]:
		e.get_or_add(k, {})
	return e

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var e := _e(monde)
	var jour := Temps.jour(monde)
	_arrivees(monde, e, jour)
	if Temps.nouveau_mois(monde):
		_mois(monde, e, jour)
	elif e.flotte.parties == 0 and e.flotte.perdues == 0 and jour < 1.5:
		# La flotte du printemps 1607 est déjà en mer au début de la partie.
		_flotte(monde, e, jour, true)

# ---- Lu par les autres domaines et l'affichage (copies : lecture seule) ----

# Colonie fournie en produits d'Europe depuis moins de 45 jours (+20 % de revenu).
static func fournie(monde, lieu: String) -> bool:
	var e := _e(monde)
	return e.fournies.has(lieu) and Temps.jour(monde) - float(e.fournies[lieu]) < 45.0

# Ligne « Commerce » de l'onglet Outre-mer : recettes des douze derniers mois (onze passés et le mois en cours), convois en mer,
# comptoirs, entrepôt d'Europe.
static func vue(monde, camp: String) -> Dictionary:
	var e := _e(monde)
	var an := float(e.recettes.get(camp, 0.0))
	for v in e.annee.get(camp, []):
		an += float(v)
	var en_mer := 0
	for c in e.convois:
		en_mer += 1 if c.camp == camp else 0
	var comptoirs := []
	for l in e.comptoirs:
		if e.comptoirs[l].camp == camp:
			comptoirs.append(l)
	return {"recettes_an": an, "convois": en_mer, "comptoirs": comptoirs, "entrepot": float(e.entrepots.get(camp, 0.0))}

# Prix d'Europe du jour par marchandise vendue, et volume qui inonde le marché.
static func marche(monde) -> Dictionary:
	var e := _e(monde)
	var m := Donnees.lire("marchandises")
	var o := {}
	for g in VENDUES:
		o[g] = {"prix": prix(m, e.marche, g), "base": float(m.marchandises[g].prix), "inonde": float(e.marche.inonde.get(g, 0.0)),
			"nom": String(m.marchandises[g].nom), "unite": String(m.marchandises[g].unite), "description": String(m.marchandises[g].description)}
	return o

# Lieux d'Amérique où le camp peut ouvrir un comptoir (sans comptoir), dans l'ordre de la carte.
static func lieux_pour_comptoir(monde, camp: String) -> Array:
	var e := _e(monde)
	return _colonies(monde).filter(func(id): return Economie.maitre(monde, id) == camp and not e.comptoirs.has(id))

static func convois(monde) -> Array:
	return _e(monde)["convois"].duplicate(true)

# Recettes des douze derniers mois par marchandise ({g: or}, « manuf » : marges sur les
# produits d'Europe livrés aux colonies), les plus fortes d'abord dans l'écran.
static func recettes_par_produit(monde, camp: String) -> Dictionary:
	var e := _e(monde)
	var o := {}
	for d in e.produits_an.get(camp, []) + [e.produits.get(camp, {})]:
		for g in d:
			o[g] = dixieme(float(o.get(g, 0.0)) + float(d[g]))
	return o

# Ports d'Amérique du camp : magasin, valeur en Europe, expédition automatique ou non,
# raison d'un départ impossible tout de suite (glaces, navire déjà en route, cale vide).
static func ports(monde, camp: String) -> Array:
	var e := _e(monde)
	var m := Donnees.lire("marchandises")
	var hiver := Temps.saison(monde) == "Hiver"
	var o := []
	for id in _colonies(monde):
		var l := Carte.lieu(id)
		if not bool(l.port) or Economie.maitre(monde, id) != camp:
			continue
		var st: Dictionary = e.stocks.get(id, {})
		var v := 0.0
		for g in VENDUES:
			if not (g == "argent" and camp == "esp"):
				v += float(st.get(g, 0.0)) * prix(m, e.marche, g)
		o.append({"lieu": id, "valeur": dixieme(v), "seul": e.manuels.get(id, "") != camp,
			"refus": refus_expedier(monde, camp, {"lieu": id})})
	return o

# La flotte de l'argent : en mer (convoi), retenue au port, arrivées et pertes.
static func flotte(monde) -> Dictionary:
	var e := _e(monde)
	var o: Dictionary = e.flotte.duplicate(true)
	o["convoi"] = {}
	for c in e.convois:
		if c.genre == "flota":
			o["convoi"] = c.duplicate(true)
	o["mois"] = MOIS_FLOTTE.duplicate()
	o["espagne"] = _puissances().has("esp")
	return o

# ---- Commandes : expédier seul (case) et expédier maintenant ({lieu}) ----

static func _refus_port(monde, camp: String, d: Dictionary) -> String:
	if not d.get("lieu") is String or Carte.lieu(d.lieu).is_empty():
		return TEXTES.refus_lieu
	var l := Carte.lieu(d.lieu)
	if Economie.maitre(monde, d.lieu) != camp:
		return TEXTES.refus_maitre
	if not _amerique(l) or not bool(l.port):
		return TEXTES.refus_port
	return ""

static func refus_seul(monde, camp: String, d: Dictionary) -> String:
	var r := _refus_port(monde, camp, d)
	return r if r != "" or d.get("seul") is bool else TEXTES.refus_lieu

static func expedier_seul(monde, d: Dictionary, camp := "") -> void:
	if bool(d.seul):
		_e(monde).manuels.erase(d.lieu)
	else:
		_e(monde).manuels[d.lieu] = camp

static func refus_expedier(monde, camp: String, d: Dictionary) -> String:
	var r := _refus_port(monde, camp, d)
	if r != "":
		return r
	var e := _e(monde)
	var l := Carte.lieu(d.lieu)
	if Temps.saison(monde) == "Hiver" and float(l.lat) >= 45.0:
		return TEXTES.refus_glaces
	if _en_route(e, d.lieu, camp):
		return TEXTES.refus_en_route
	if _maison(monde, camp, l) == "":
		return TEXTES.refus_sans_port
	if Possessions.part(monde, d.lieu) <= 0.0:
		return TEXTES.refus_soulevement
	var st: Dictionary = e.stocks.get(d.lieu, {})
	var m := Donnees.lire("marchandises")
	for g in VENDUES:
		if not (g == "argent" and camp == "esp") and float(st.get(g, 0.0)) >= 0.5 and prix(m, e.marche, g) > 0.0:
			return ""
	return TEXTES.refus_vide

# ---- Commande : affréter un convoi de l'Atlantique {vers, mission, escorte} (bloc 153) ----
# Le départ est le port d'Europe du camp le plus proche (le plus grand) de la destination.

static func depart_atlantique(monde, camp: String, vers: String) -> String:
	return _maison(monde, camp, Carte.lieu(vers))

# Ports d'Amérique du camp où envoyer un convoi.
static func ports_atlantique(monde, camp: String) -> Array:
	return _colonies(monde).filter(func(id): return bool(Carte.lieu(id).port) and Economie.maitre(monde, id) == camp)

static func devis_atlantique(monde, camp: String, d: Dictionary) -> Dictionary:
	var vers = d.get("vers")
	if not (vers is String and d.get("mission") is String and d.get("escorte") is bool) or Carte.lieu(vers).is_empty():
		return {"or": 0, "stock": 0, "erreur": TEXTES.refus_lieu}
	if Economie.maitre(monde, vers) != camp or not _amerique(Carte.lieu(vers)) or not bool(Carte.lieu(vers).port):
		return {"or": 0, "stock": 0, "erreur": TEXTES.refus_port}
	var de := depart_atlantique(monde, camp, vers)
	if de == "":
		return {"or": 0, "stock": 0, "erreur": Atlantique.TEXTES.indisponible}
	return Atlantique.devis(monde, _e(monde), camp, de, vers, d.mission, d.escorte)

static func affreter(monde, camp: String, d: Dictionary) -> void:
	var dv := devis_atlantique(monde, camp, d)
	if dv.erreur != "" or not Economie.payer(monde, camp, float(dv.or)):
		return
	var e := _e(monde)
	var de := depart_atlantique(monde, camp, d.vers)
	var hiver := Temps.saison(monde) == "Hiver"
	var c := _partir(monde, e, camp, "mer", de, d.vers, {"manuf": float(Atlantique.BALLES)}, 0.0, "",
		float(Carte.lieu(d.vers).lat), hiver)
	c.retour = true
	c.escorte = Atlantique.ESCORTE.vaisseaux if d.escorte else 0
	c["charte"] = {"k": d.mission, "f": Atlantique.partenaire(monde, camp, d.vers) if d.mission == "foire" else ""}
	e.entrepots[camp] = maxf(0.0, float(e.entrepots.get(camp, 0.0)) - dv.stock)
	e.chartes.get_or_add(camp, {})[d.vers] = floor(Temps.jour(monde)) + Atlantique.DELAI
	_avis(monde, camp, Atlantique.TEXTES.part % [Atlantique.MISSIONS[d.mission].nom, Carte.lieu(de).nom, Carte.lieu(d.vers).nom,
		Atlantique.BALLES, int(dv.or)])

static func expedier(monde, d: Dictionary) -> void:
	var e := _e(monde)
	_expeditions(monde, e, Donnees.lire("marchandises"), [d.lieu], d.lieu)

static func avis(monde, camp: String) -> Array:
	return _e(monde)["avis"].filter(func(a): return a.camp == camp).duplicate(true)

# ---- Commande : ouvrir un comptoir ({lieu}), 80 or ----

static func refus_comptoir(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("lieu") is String:
		return TEXTES.refus_lieu
	var id: String = d.lieu
	var l := Carte.lieu(id)
	if l.is_empty():
		return TEXTES.refus_lieu
	if Economie.maitre(monde, id) != joueur:
		return TEXTES.refus_maitre
	if not _amerique(l):
		return TEXTES.refus_amerique
	if _e(monde)["comptoirs"].has(id):
		return TEXTES.refus_deja
	if Economie.caisse(monde, joueur) < COUT_COMPTOIR:
		return TEXTES.refus_or % int(COUT_COMPTOIR)
	return ""

static func ouvrir_comptoir(monde, joueur: String, id: String) -> void:
	if not Economie.payer(monde, joueur, COUT_COMPTOIR):
		return
	_e(monde)["comptoirs"][id] = {"camp": joueur, "jour": floor(Temps.jour(monde))}
	_avis(monde, joueur, TEXTES.comptoir % Carte.lieu(id).nom)

# ---- Chaque mois ----

static func _mois(monde, e: Dictionary, jour: float) -> void:
	var m := Donnees.lire("marchandises")
	var tirages := []
	for g in VENDUES:
		tirages.append(monde.hasard.reel())
	marche_mensuel(e.marche, tirages)
	# Ateliers d'Europe.
	var tailles := {}
	if _villes_europe.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if l.get("genre", "v") == "v" and not _amerique(l):
				_villes_europe.append(id)
	for id in _villes_europe:
		var camp := Economie.maitre(monde, id)
		if e.entrepots.has(camp):
			tailles.get_or_add(camp, []).append(int(Carte.lieu(id).taille))
	for camp in e.entrepots:
		e.entrepots[camp] = ateliers(float(e.entrepots[camp]), tailles.get(camp, []), 1.0)
	# Colonies : production et consommation.
	var colonies := _colonies(monde)
	for id in colonies:
		var l := Carte.lieu(id)
		var st: Dictionary = e.stocks.get_or_add(id, {})
		var c := climat_par_latitude(float(l.lat))
		var p := production(m, int(l.taille), c.kg, c.bi, float(l.lat), bool(l.port), _km_mine(m, l))
		var part := Possessions.part(monde, id)   # institution de la ville (possessions)
		for g in p:
			ajouter(st, g, dixieme(p[g] * PRODUCTION_1607 * part))
		if besoin(int(l.taille), st):
			e.fournies[id] = floor(jour)
	_ia_comptoirs(monde, e, colonies)
	_traite(monde, e, m)
	_expeditions(monde, e, m, colonies)
	_flotte(monde, e, jour, false, colonies)
	# Recettes : le mois part dans l'année (douze mois).
	for camp in e.entrepots:
		var a: Array = e.annee.get_or_add(camp, [])
		a.append(float(e.recettes.get(camp, 0.0)))
		if a.size() > 11:
			a.pop_front()
	e.recettes = {}
	for camp in e.produits:
		var a: Array = e.produits_an.get_or_add(camp, [])
		a.append(e.produits[camp])
		if a.size() > 11:
			a.pop_front()
	e.produits = {}

# IA (V250, bloc 131 comAI) : chaque mois, une couronne de l'ordinateur ouvre un comptoir dans
# sa ville d'Amérique la mieux entourée de nations amies (somme des relations × (taille + 1)
# des villages à 320 km), s'il lui reste 200 or après les 80 du comptoir, au plus un comptoir
# plus un par trois villes d'Amérique. Relation : (attitude + 50) / 100 bornée à 0 et 1,2 ;
# -1 en guerre. Sans hasard.
static func _ia_comptoirs(monde, e: Dictionary, colonies: Array) -> void:
	if e.get("sans_ia_comptoirs", false):   # coupé par un test
		return
	var par_camp := {}
	for id in colonies:
		par_camp.get_or_add(Economie.maitre(monde, id), []).append(id)
	var villages := []
	for camp in _tries(par_camp):
		if not monde.DOMAINES["troupes"].ordinateur(monde, camp) or Economie.caisse(monde, camp) < COUT_COMPTOIR + 200.0:
			continue
		var miens: Array = par_camp[camp]
		var ouverts := 0
		for l in e.comptoirs:
			if e.comptoirs[l].camp == camp:
				ouverts += 1
		if ouverts >= 1 + miens.size() / 3:
			continue
		if villages.is_empty():
			villages = _villages_amerindiens()
		var meilleur := ""
		var valeur := 0.0
		for id in miens:
			if e.comptoirs.has(id):
				continue
			var p := _xy(Carte.lieu(id))
			var v := 0.0
			for w in villages:
				if absf(p[0] - w[0]) < RAYON_TRAITE and absf(p[1] - w[1]) < RAYON_TRAITE \
						and _km(p, [w[0], w[1]]) < RAYON_TRAITE:
					v += _relation(monde, w[2], camp) * (w[3] + 1)
			if v > valeur:
				valeur = v
				meilleur = id
		if meilleur != "" and valeur > 0.5:
			ouvrir_comptoir(monde, camp, meilleur)

static func _relation(monde, nation: String, camp: String) -> float:
	if Nations.en_guerre_contre(monde, nation, camp):
		return -1.0
	return clampf((Nations.attitude(monde, nation, camp) + 50.0) / 100.0, 0.0, 1.2)

# Villages amérindiens d'Amérique : [[x, y, nation, taille]…], relevés une fois.
static var _villages_n := []

static func _villages_amerindiens() -> Array:
	if _villages_n.is_empty():
		for id in Carte.ids():
			var v := Carte.lieu(id)
			if v.get("genre", "") == "n" and _amerique(v) and String(v.get("maitre", "")) != "":
				var q := _xy(v)
				_villages_n.append([float(q[0]), float(q[1]), String(v.maitre), int(v.get("taille", 0))])
	return _villages_n

static func _tries(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k

static func _traite(monde, e: Dictionary, m: Dictionary) -> void:
	if e.comptoirs.is_empty():
		return
	if _villages_amerique.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if l.get("genre", "") == "n" and _amerique(l):
				_villages_amerique.append(l)
	var villages := _villages_amerique
	var liste := []
	var tresors := {}
	for id in e.comptoirs:
		var camp: String = e.comptoirs[id].camp
		if Economie.maitre(monde, id) != camp:
			continue
		var n := Carte.lieu(id)
		var p := _xy(n)
		var voisins := []
		for v in villages:
			var q := _xy(v)
			var km := _km(p, q)
			if km >= RAYON_TRAITE:
				continue
			var c := climat_par_latitude(float(v.lat))
			if String(v.get("maitre", "")) == "":
				continue
			var nation := String(v.get("maitre", ""))
			if Nations.en_guerre_contre(monde, nation, camp):
				continue
			voisins.append({"village": v.id, "nation": nation, "taille": int(v.taille), "km": km,
				"bon": Nations.traite_de(monde, nation, camp),
				"aptitudes": {"four": aptitude("four", c.kg, c.bi, float(v.lat), false),
					"tabac": aptitude("tabac", c.kg, c.bi, float(v.lat), false)}})
		liste.append({"puissance": camp, "stock": e.stocks.get_or_add(id, {}), "voisins": voisins})
		tresors[camp] = Economie.caisse(monde, camp)
	for id in e.comptoirs.keys():
		if Economie.maitre(monde, id) != e.comptoirs[id].camp:
			e.comptoirs.erase(id)
	var avant := tresors.duplicate()
	traite(m, liste, e.relations, {}, tresors)
	for camp in tresors:
		var cout := float(avant[camp]) - float(tresors[camp])
		if cout > 0.0:
			Economie.payer(monde, camp, cout)

# Des lieux de l'intérieur vers leur port, des ports vers l'Europe. L'argent espagnol
# attend la flotte.
# seul : un port que le joueur fait partir tout de suite (« Expédier maintenant »), sans seuil.
static func _expeditions(monde, e: Dictionary, m: Dictionary, colonies: Array, seul := "") -> void:
	var hiver := Temps.saison(monde) == "Hiver"
	# Ports d'Amérique par camp, relevés une fois pour le mois.
	var ports := {}
	for id in colonies:
		if bool(Carte.lieu(id).port):
			ports.get_or_add(Economie.maitre(monde, id), []).append(id)
	for id in colonies:
		if seul != "" and id != seul:
			continue
		var st: Dictionary = e.stocks.get(id, {})
		var camp := Economie.maitre(monde, id)
		var exp := {}
		var v := 0.0
		for g in VENDUES:
			if g == "argent" and camp == "esp":
				continue
			if float(st.get(g, 0.0)) >= 0.5:
				exp[g] = floor(float(st[g]) * 10.0) / 10.0
				v += exp[g] * prix(m, e.marche, g)
		if v <= 0.0 or _en_route(e, id, camp) or Possessions.part(monde, id) <= 0.0:
			continue
		var l := Carte.lieu(id)
		if not bool(l.port):
			var port := _port_de(l, ports.get(camp, []))
			if v < ENVOI_INTERIEUR or port == "":
				continue
			for g in exp:
				ajouter(st, g, -exp[g])
			var genre := "canot" if float(l.lat) >= 36.0 else "caravane"
			_partir(monde, e, camp, genre, id, port, exp, _km(_xy(l), _xy(Carte.lieu(port))), "", float(l.lat), hiver)
			continue
		if seul == "" and (v < ENVOI_PORT or e.manuels.get(id, "") == camp):
			continue
		if hiver and float(l.lat) >= 45.0:
			continue
		var maison := _maison(monde, camp, l)
		if maison == "":
			continue
		var place := CALE
		for g in exp.keys():
			exp[g] = minf(exp[g], place)
			place -= exp[g]
			if exp[g] <= 0.0:
				exp.erase(g)
		for g in exp:
			ajouter(st, g, -exp[g])
		_partir(monde, e, camp, "mer", id, maison, exp, 0.0, id, float(l.lat), hiver)
		_avis(monde, camp, TEXTES.navire % [l.nom, Carte.lieu(maison).nom, roundi(valeur(m, e.marche, exp))])

static func _flotte(monde, e: Dictionary, jour: float, premiere: bool, colonies_ := []) -> void:
	if not _puissances().has("esp") or e.convois.any(func(c): return c.genre == "flota"):
		return
	var mois := int(Temps.calendrier(jour).mois) - 1   # 0 = janvier, comme MOIS_FLOTTE
	var colonies := []
	var havane := ""
	var mine := false
	var m := Donnees.lire("marchandises")
	for id in (colonies_ if not colonies_.is_empty() else _colonies(monde)):
		if Economie.maitre(monde, id) != "esp":
			continue
		var l := Carte.lieu(id)
		if _km_mine(m, l) < KM_MINE:
			mine = true
		if (mois in MOIS_FLOTTE or premiere) and e.stocks.has(id):
			colonies.append({"lat": float(l.lat), "stock": e.stocks[id]})
		if bool(l.port) and (havane == "" or id == "lahavane"):
			havane = id
	var sevilla := _maison(monde, "esp", Carte.lieu(havane)) if havane != "" else ""
	if sevilla == "":
		return
	var r := flotte_argent(mois, premiere, colonies, mine, monde.hasard.reel() if (mois in MOIS_FLOTTE or premiere) else 0.0,
		e.flotte.retenue, false)
	e.flotte.retenue = r.retenue
	if not r.part:
		return
	var c := _partir(monde, e, "esp", "flota", havane, sevilla, r.cargaison, 0.0, "", 23.0, false)
	c.escorte = ESCORTE_FLOTTE
	if premiere:
		c.arrivee = floor(jour) + ceil((float(c.arrivee) - floor(jour)) * (1.0 - AVANCE_FLOTTE_1607))
	e.flotte.parties += 1
	_avis(monde, "esp", TEXTES.flotte_part % [Carte.lieu(havane).nom, roundi(valeur(m, e.marche, r.cargaison))])

# ---- Chaque jour : arrivées ----

static func _arrivees(monde, e: Dictionary, jour: float) -> void:
	var m := Donnees.lire("marchandises")
	var restent := []
	var arrives := []
	for c in e.convois:
		(arrives if float(c.arrivee) <= jour else restent).append(c)
	e.convois = restent
	for c in arrives:
		if c.has("charte"):
			if _risque_charte(monde, e, c, jour) and Atlantique.livrer(monde, e, c, jour):
				c.arrivee = floor(jour) + 1.0   # au large, débarquement suspendu
				e.convois.append(c)
			continue
		_arriver(monde, e, m, c, jour)

static func _arriver(monde, e: Dictionary, m: Dictionary, c: Dictionary, jour: float) -> void:
	var camp: String = c.camp
	var vers: String = c.vers
	if c.genre == "mer" or c.genre == "flota":
		var perte := _risque(monde, c, jour)
		if perte > 0.0:
			for g in c.cargaison:
				c.cargaison[g] = dixieme(float(c.cargaison[g]) * (1.0 - perte))
			if perte >= 1.0:
				if c.genre == "flota":
					e.flotte.perdues += 1
				_avis(monde, camp, TEXTES.pris % [Carte.lieu(c.de).nom, Carte.lieu(vers).nom, roundi(perte * 100.0)])
				return
	if c.genre == "mer" or c.genre == "flota":
		if _tempete_en_route(monde, c):
			tempete(c)
			_avis(monde, camp, TEXTES.tempete % [Carte.lieu(c.de).nom, Carte.lieu(vers).nom])
	if c.genre == "canot" or c.genre == "caravane":
		for fort in _forts_ennemis_en_route(monde, c):
			var prise := passer_fort(m, e.marche, c, fort.id)
			if prise > 0.0:
				_gagner(monde, e, fort.camp, prise)
				_avis(monde, camp, TEXTES.peage % [fort.nom, Carte.lieu(c.de).nom,
					Carte.lieu(vers).nom, roundi(prise)])
		var embuscade := _embuscade(monde, c)
		if embuscade != "":
			_avis(monde, camp, TEXTES.embuscade % [monde.DOMAINES["nations"].nom_de(embuscade),
				TEXTES.canots if c.genre == "canot" else TEXTES.caravanes, Carte.lieu(c.de).nom, Carte.lieu(vers).nom])
			return
		if Economie.maitre(monde, vers) == camp:
			for g in c.cargaison:
				ajouter(e.stocks.get_or_add(vers, {}), g, float(c.cargaison[g]))
		return
	if c.get("retour", false):
		if Economie.maitre(monde, vers) == camp:
			var v := arrivee_colonie(m, e.stocks.get_or_add(vers, {}), float(c.cargaison.get("manuf", 0.0)))
			_gagner(monde, e, camp, v)
			_par_produit(e, camp, "manuf", v)
		return
	# En Europe : vente au marché, puis retour vers la colonie avec des produits d'Europe.
	if Economie.maitre(monde, vers) != camp:
		vers = _maison(monde, camp, Carte.lieu(vers))
		if vers == "":
			return
	var origine := String(c.get("origine", ""))
	var taille := int(Carte.lieu(origine).get("taille", 0)) if origine != "" else 0
	var entrepot := {"manuf": float(e.entrepots.get(camp, 0.0))}
	var parts := {}
	var total := 0.0
	for g in c.cargaison:
		if g in VENDUES:
			parts[g] = float(c.cargaison[g]) * prix(m, e.marche, g)
			total += parts[g]
	var r := arrivee_europe(m, e.marche, c.cargaison, taille, entrepot)
	_gagner(monde, e, camp, r["or"])
	for g in parts:
		if total > 0.0:
			_par_produit(e, camp, g, float(r["or"]) * parts[g] / total)
	if c.genre == "flota":
		# Argent des Indes, compté à part pour les buts (« premier revenu hors argent »).
		var ag: Array = e.get_or_add("argent", {}).get_or_add(camp, [])
		ag.append([floor(Temps.jour(monde)), float(r["or"])])
		while ag.size() > 12:
			ag.pop_front()
		_avis(monde, camp, TEXTES.flotte_arrive % [Carte.lieu(vers).nom, roundi(r["or"])])
		return
	_avis(monde, camp, TEXTES.vente % [Carte.lieu(vers).nom, Carte.lieu(c.de).nom, roundi(r["or"])])
	if origine == "" or c.genre == "flota" or Economie.maitre(monde, origine) != camp or r.retour <= 0.0:
		return
	e.entrepots[camp] = entrepot.manuf
	var hiver := Temps.saison(monde) == "Hiver"
	var b := _partir(monde, e, camp, "mer", vers, origine, {"manuf": r.retour}, 0.0, "", float(Carte.lieu(origine).lat), hiver)
	b.retour = true

# Pertes en route jugées à l'arrivée, sans tirage (bloc 131, comSea et comLand) : une tempête
# visible sur la ligne de route du convoi lui coûte une part de sa cargaison ; un fort ennemi
# à moins de FORT_KM de la piste prélève son péage.
const FORT_KM := 8.0

static func _points_de_route(c: Dictionary, n: int) -> Array:
	var a := _xy(Carte.lieu(c.de))
	var b := _xy(Carte.lieu(c.vers))
	var pts := []
	for i in n + 1:
		pts.append([lerpf(a[0], b[0], float(i) / n), lerpf(a[1], b[1], float(i) / n)])
	return pts

# Distance au carré du point (x, y) au segment de route du convoi.
static func _d2_route(c: Dictionary, x: float, y: float) -> float:
	var a := _xy(Carte.lieu(c.de))
	var b := _xy(Carte.lieu(c.vers))
	var p := Geometry2D.get_closest_point_to_segment(Vector2(x, y), Vector2(a[0], a[1]), Vector2(b[0], b[1]))
	return p.distance_squared_to(Vector2(x, y))

static func _tempete_en_route(monde, c: Dictionary) -> bool:
	for s in Mer.tempetes(monde):
		if _d2_route(c, s.x, s.y) < s.rayon * s.rayon:
			return true
	return false

static func _forts_ennemis_en_route(monde, c: Dictionary) -> Array:
	var r := []
	var forts: Dictionary = monde.DOMAINES["colonisation"].forts(monde)
	if forts.is_empty():
		return r
	var ids := forts.keys()
	ids.sort()
	var guerre := {}
	for id in ids:
		var f: Dictionary = forts[id]
		var camp := String(f.get("camp", ""))
		if camp == "" or camp == c.camp:
			continue
		if not guerre.has(camp):
			guerre[camp] = monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, c.camp)
		if guerre[camp] and _d2_route(c, float(f.x), float(f.y)) < FORT_KM * FORT_KM:
			r.append({"id": id, "camp": camp, "nom": String(f.get("nom", id))})
	return r

# Embuscade d'une nation en guerre contre le camp, sur les terres qu'elle tient le long de la
# piste (bloc 131, comLand : 3 % par jour de route passé sur ses terres). Sans tirage du monde :
# un nombre fixé par le convoi et la nation, pour ne pas changer le hasard des parties sans guerre.
const EMBUSCADE_JOUR := 0.03

static func _embuscade(monde, c: Dictionary) -> String:
	var Nations = monde.DOMAINES["nations"]
	if not Nations.en_guerre_avec(monde, c.camp):
		return ""
	var pts := _points_de_route(c, 10)
	var part := {}      # nation -> part de la piste sur ses terres
	for p in pts:
		var f: String = Nations.nation_en(p[0], p[1])
		if f != "" and Nations.en_guerre_contre(monde, f, c.camp):
			part[f] = float(part.get(f, 0.0)) + 1.0 / pts.size()
	var ids := part.keys()
	ids.sort()
	for f in ids:
		var jours := maxf(1.0, float(c.arrivee) - float(c.depart)) * float(part[f])
		var risque := 1.0 - pow(1.0 - EMBUSCADE_JOUR, jours)
		if float(absi(hash(str(c.id) + f)) % 10000) / 10000.0 < risque:
			return f
	return ""

# Fraction perdue en route, tirée une fois à l'arrivée par le domaine « mer » s'il l'offre.
static var _fonctions_mer := {}

static func _mer_offre(nom: String) -> bool:
	if _fonctions_mer.is_empty():
		var mer: Script = Mer
		_fonctions_mer["?"] = true
		for f in mer.get_script_method_list():
			_fonctions_mer[f.name] = true
	return _fonctions_mer.has(nom)

# Pertes en mer d'un convoi affrété (une fois, à la première arrivée) ; faux s'il est perdu.
static func _risque_charte(monde, e: Dictionary, c: Dictionary, jour: float) -> bool:
	if c.has("attente"):
		return true
	var perte := _risque(monde, c, jour)
	if perte <= 0.0:
		return true
	for g in c.cargaison:
		c.cargaison[g] = dixieme(float(c.cargaison[g]) * (1.0 - perte))
	if perte >= 1.0:
		_avis(monde, c.camp, TEXTES.pris % [Carte.lieu(c.de).nom, Carte.lieu(c.vers).nom, roundi(perte * 100.0)])
		return false
	return true

static func _risque(monde, c: Dictionary, jour: float) -> float:
	var mer: Script = Mer
	if _mer_offre("interception"):
		var charge := 0.0
		for g in c.cargaison:
			charge += float(c.cargaison[g])
		return clampf(float(mer.call("interception", monde, c.de, c.vers, int(c.get("escorte", 0)), roundi(charge), jour,
			monde.hasard.reel(), String(c.camp), c.genre == "flota")), 0.0, 1.0)
	return 0.0

# ---- Outils ----

static func _partir(monde, e: Dictionary, camp: String, genre: String, de: String, vers: String, cargaison: Dictionary,
		km: float, origine: String, lat: float, hiver: bool) -> Dictionary:
	var jour := floorf(Temps.jour(monde))
	var jours := 0.0
	if genre == "mer" or genre == "flota":
		jours = _duree_mer(monde, de, vers, jour)
		if jours <= 0.0:
			var a := Carte.lieu(de)
			var b := Carte.lieu(vers)
			jours = duree(_km(_xy(a), _xy(b)) * DETOUR_MER, genre, hiver, lat)
	else:
		jours = duree(km, genre, hiver, lat)
	var c := {"id": "cv%d" % int(e.prochain), "camp": camp, "genre": genre, "de": de, "vers": vers, "origine": origine,
		"cargaison": cargaison, "depart": jour, "arrivee": jour + jours, "escorte": 0, "retour": false}
	e.prochain = int(e.prochain) + 1
	e.convois.append(c)
	return c

static func _duree_mer(monde, a: String, b: String, jour: float) -> float:
	var mer: Script = Mer
	# Seulement sur une route maritime établie : un trajet cherché de port à port
	# peut coûter plusieurs secondes (Pacifique par le cap Horn).
	if DUREE_PAR_LA_MER and _mer_offre("duree_route") and _mer_offre("route_maritime") and bool(mer.call("route_maritime", monde, a, b)):
		# Le trajet ne dépend que des ports et des vents du mois : calculé une fois par mois de l'année.
		var cle := "%s|%s|%d" % [a, b, int(Temps.calendrier(jour).mois)]
		if not _durees_mer.has(cle):
			# Au premier jour du mois, quel que soit le jour du premier appel : même durée pour tous.
			var debut := floorf(jour / Temps.JOURS_PAR_MOIS) * Temps.JOURS_PAR_MOIS
			var j := float(mer.call("duree_route", monde, a, b, {}, debut))
			_durees_mer[cle] = ceilf(j) if is_finite(j) else 0.0
		return _durees_mer[cle]
	return 0.0

static var _durees_mer := {}
# Durée de Mer.duree_route sur les routes maritimes établies (trajet lissé gardé en cache par la mer) ;
# 1,3 × la ligne droite ailleurs.
const DUREE_PAR_LA_MER := true

# Or des flottes de l'argent entrées dans les 360 derniers jours (lu par les buts).
static func argent_an(monde, camp: String) -> float:
	var depuis := Temps.jour(monde) - Temps.JOURS_PAR_AN
	var t := 0.0
	for a in _e(monde).get("argent", {}).get(camp, []):
		if float(a[0]) > depuis:
			t += float(a[1])
	return t

static func _gagner(monde, e: Dictionary, camp: String, v: float) -> void:
	if v <= 0.0:
		return
	Economie.encaisser(monde, camp, v)
	e.recettes[camp] = float(e.recettes.get(camp, 0.0)) + v

static func _par_produit(e: Dictionary, camp: String, g: String, v: float) -> void:
	if v <= 0.0:
		return
	var d: Dictionary = e.produits.get_or_add(camp, {})
	d[g] = dixieme(float(d.get(g, 0.0)) + v)

static func _en_route(e: Dictionary, id: String, camp: String) -> bool:
	return e.convois.any(func(c): return c.camp == camp and c.de == id and not c.retour)

# Lieux d'Amérique tenus par une puissance européenne (villes, forts, comptoirs, missions).
static var _generation_carte := 0

static func _colonies(monde) -> Array:
	if _generation_carte != Carte.generation():   # une ville est née en cours de partie
		_generation_carte = Carte.generation()
		_amerique_ids = []
		_positions = {}
		_mines = {}
	if _amerique_ids.is_empty():
		for id in Carte.ids():
			var x := Carte.lieu(id)
			if _amerique(x) and x.get("genre", "v") != "n":
				_amerique_ids.append(id)
	var l := []
	var p := _puissances()
	for id in _amerique_ids:
		if p.has(Economie.maitre(monde, id)):
			l.append(id)
	return l

# Port d'Europe d'une puissance : le plus grand, le plus proche à taille égale.
static func _maison(monde, camp: String, de: Dictionary) -> String:
	var meilleur := ""
	var score := -INF
	var p := _xy(de) if not de.is_empty() else [0.0, 0.0]
	if _ports_europe.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if bool(l.get("port", false)) and not _amerique(l) and l.get("genre", "v") != "n":
				_ports_europe.append(id)
	for id in _ports_europe:
		var l := Carte.lieu(id)
		if Economie.maitre(monde, id) != camp:
			continue
		var s := float(l.taille) * 5000.0 - _km(p, _xy(l))
		if s > score:
			score = s
			meilleur = id
	return meilleur

static func _port_de(n: Dictionary, ports: Array) -> String:
	var meilleur := ""
	var dmin := PORT_KM
	for id in ports:
		var d := _km(_xy(n), _xy(Carte.lieu(id)))
		if d < dmin:
			dmin = d
			meilleur = id
	return meilleur

static func _km_mine(m: Dictionary, l: Dictionary) -> float:
	if _mines.has(l.id):
		return _mines[l.id]
	var d := INF
	for mine in m.get("mines_d_argent", []):
		d = minf(d, _km(_xy(l), Carte.km(float(mine.lon), float(mine.lat))))
	_mines[l.id] = d
	return d

static func _amerique(l: Dictionary) -> bool:
	return not l.is_empty() and float(l.lon) < float(Donnees.lire("marchandises").get("longitude_des_ameriques", -25))

# Données figées : positions, distance aux mines et ports d'Europe calculés une fois.
static var _positions := {}
static var _mines := {}
static var _ports_europe := []
static var _amerique_ids := []
static var _villes_europe := []        # villes d'Europe qui ont des ateliers, dans l'ordre des données
static var _villages_amerique := []    # villages amérindiens, dans l'ordre des données

static func _xy(l: Dictionary) -> Array:
	var id := String(l.get("id", ""))
	if id == "":
		return Carte.km(float(l.lon), float(l.lat))
	if not _positions.has(id):
		_positions[id] = Carte.km(float(l.lon), float(l.lat))
	return _positions[id]

static func _km(p: Array, q: Array) -> float:
	return sqrt(pow(float(p[0]) - float(q[0]), 2.0) + pow(float(p[1]) - float(q[1]), 2.0))

static func _puissances() -> Dictionary:
	return Donnees.lire("puissances")["puissances"]

static func _avis(monde, camp: String, texte: String) -> void:
	var a: Array = _e(monde)["avis"]
	a.append({"camp": camp, "jour": floor(Temps.jour(monde)), "texte": texte})
	if a.size() > AVIS_MAX:
		a.pop_front()
