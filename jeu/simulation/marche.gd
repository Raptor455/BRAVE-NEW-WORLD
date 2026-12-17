extends RefCounted

# Domaine « marche » de la simulation : vitesse d'une colonne sur un tronçon,
# fatigue quotidienne, avance pas à pas le long d'un itinéraire, neige et
# routes fermées. Cahier : docs/regles/marche.md ; références :
# tests/references/marche.json (ancien jeu, blocs 002, 011, 014, 016, 020,
# 031, 032, 033, 058, 123).
#
# Temps 1 : règles pures, sans état ni nœud. Une « colonne » est un
# dictionnaire de données : genres de ses régiments, bagages, allure, fatigue,
# traits du général, position (x, y en km) et étapes restantes. Les fonctions
# ci-dessous la lisent ; seule avancer() la modifie (position et étapes).
#
# État dans monde.etat["marche"] : branché au temps 2 (après temps, carte,
# troupes).

# Vitesse de base par genre, en km par jour sur une piste de plaine (KSPEED).
const VITESSE_GENRE := {
	"infanterie": 20.0, "tirailleurs": 22.0, "cavalerie": 32.0,
	"cavalerie légère": 38.0, "artillerie": 12.0,
}

# Types de tronçon (ROAD) : m = facteur de vitesse, boue par saison,
# marge = mètres au-dessus de la limite des neiges avant fermeture.
# « via » est la chaussée pavée (grand chemin), pas une voie romaine.
const ROUTES := {
	"via": {"m": 1.35, "boue": {"Automne": 1.0, "Hiver": 0.95}, "marge": 500.0},
	"route": {"m": 1.15, "boue": {"Automne": 0.95, "Hiver": 0.85}, "marge": 350.0},
	"piste": {"m": 1.0, "boue": {"Automne": 0.8, "Hiver": 0.65}, "marge": 200.0},
	"chemin": {"m": 0.8, "boue": {"Automne": 0.7, "Hiver": 0.5}, "marge": 0.0},
	"col": {"m": 0.45, "boue": {"Automne": 0.8, "Hiver": 0.55}, "marge": 0.0},
	"hors": {"m": 0.5, "boue": {"Automne": 0.85, "Hiver": 0.7}, "marge": 0.0},
}

# Facteur de terrain pour la marche hors route (TERR, bloc 011).
const TERRAINS := {
	"plaine": 1.0, "foret": 0.7, "desert": 0.75, "marais": 0.65, "montagne": 0.55,
}

const VITESSE_MER := 55.0          # km par jour, sans aucune couche
const SEUIL_FATIGUE_LENTE := 70.0  # au-dessus : vitesse × 0,85

# Multiplicateurs de vitesse, dans l'ordre de l'ancien jeu.
const REPIT := 1.2               # après une bataille, un débarquement, un siège levé
const RENFORT := 1.1             # colonne de renfort qui rejoint son armée
const BAGAGES := 0.85
const MARCHE_FORCEE := 1.25
const FATIGUE_LENTE := 0.85
const GENERAL := {"march": 1.12, "lent": 0.9, "age": 0.9}
const ZONE_FORT_ENNEMI := 0.6

# Fatigue gagnée par jour de marche, perdue par jour de halte.
const FATIGUE_MARCHE := 4.0
const FATIGUE_FORCEE := 9.0
const FATIGUE_TRONCON := {"col": 4.0, "hors": 1.5, "chemin": 1.5}
const FATIGUE_HIVER_HORS_DE_SES_TERRES := 1.5
const REPOS := {
	"garnison": 20.0, "ville_amie": 20.0, "camp": 15.0,
	"camp_travaux": 6.0, "campagne": 8.0,
}

# Neige (bloc 014) : limite des neiges et plafond de la marche hors route.
const NEIGE := {"Printemps": 2000.0, "Été": 3000.0, "Automne": 2300.0, "Hiver": 1500.0}
const PLAFOND := {"Printemps": 1800.0, "Été": 2400.0, "Automne": 1900.0, "Hiver": 1150.0}
const SAISON_INVERSE := {
	"Printemps": "Automne", "Été": "Hiver", "Automne": "Printemps", "Hiver": "Été",
}

static func preparer(monde) -> void:
	monde.etat["marche"] = {}

static func pas(_monde) -> void:
	pass

# ---------------------------------------------------------------- vitesse

# Pas du régiment le plus lent de la colonne.
static func vitesse_de_base(genres: Array) -> float:
	var v := 99.0
	for g in genres:
		v = minf(v, VITESSE_GENRE[g])
	return v

# km par jour sur un tronçon. colonne : genres, bagages, allure (« forcee »
# ou autre), fatigue, repit (vrai juste après une bataille, un débarquement
# ou un siège levé), renfort, traits (du général), zone_fort_ennemi (au point
# où elle se trouve). tf : facteur de terrain du tronçon (fait par la carte).
# terrain : sous la colonne, pour la marche hors route. Un type inconnu
# compte comme une piste, facteur et boue.
static func vitesse_troncon(colonne: Dictionary, type: String, tf: float,
		terrain: String, saison: String) -> float:
	if type == "mer":
		return VITESSE_MER
	var m := 1.0
	if type != "detroit":   # détroit franchi à pied : ni facteur ni boue
		var r: Dictionary = ROUTES.get(type, ROUTES.piste)
		if type == "hors":
			m = r.m * TERRAINS[terrain]
		else:
			m = r.m * (1.0 if type == "col" or type == "chemin" else tf)
		m *= r.boue.get(saison, 1.0)
	if colonne.get("repit", false):
		m *= REPIT
	var v := vitesse_de_base(colonne.genres) * m
	var traits: Array = colonne.get("traits", [])
	if traits.has("march"):
		v *= GENERAL.march
	if traits.has("lent"):
		v *= GENERAL.lent
	if colonne.get("renfort", false):
		v *= RENFORT
	if colonne.get("bagages", false):
		v *= BAGAGES
	if colonne.get("allure", "") == "forcee":
		v *= MARCHE_FORCEE
	if colonne.get("fatigue", 0.0) > SEUIL_FATIGUE_LENTE:
		v *= FATIGUE_LENTE
	if traits.has("age"):
		v *= GENERAL.age
	if colonne.get("zone_fort_ennemi", false):
		v *= ZONE_FORT_ENNEMI
	return v

# ---------------------------------------------------------------- fatigue

# Fatigue après un jour, entre 0 et 100. type : tronçon en cours si la
# colonne marche ; halte : clé de REPOS si elle est arrêtée.
static func fatigue_jour(fatigue: float, en_marche: bool, type: String, forcee: bool,
		saison: String, sol_ami: bool, halte: String) -> float:
	var f := fatigue
	if en_marche:
		f += FATIGUE_FORCEE if forcee else FATIGUE_MARCHE
		f += FATIGUE_TRONCON.get(type, 0.0)
		if saison == "Hiver" and not sol_ami:
			f += FATIGUE_HIVER_HORS_DE_SES_TERRES
	else:
		f -= REPOS[halte]
	return clampf(f, 0.0, 100.0)

# ---------------------------------------------------------------- avance

# Fait avancer la colonne de « duree » jours le long de ses étapes
# ({x, y, type, tf, terrain, sommet, latitude}). La vitesse est recalculée au
# début de chaque morceau de tronçon, jamais au milieu. sonde(x, y), si elle
# est donnée, rend ce qui dépend du point où se trouve la colonne : terrain
# (marche hors route) et zone_fort_ennemi ; sinon l'étape porte son terrain.
# À l'entrée d'une étape qui a un sommet, la neige peut la fermer : la colonne
# s'arrête et perd ses étapes.
# Rend « arrivee », « bloquee » (route fermée) ou « en_route ».
static func avancer(colonne: Dictionary, duree: float, saison: String,
		sonde := Callable()) -> String:
	var etapes: Array = colonne.etapes
	var reste := duree
	while reste > 0.0 and not etapes.is_empty():
		var e: Dictionary = etapes[0]
		if not colonne.get("etape_entamee", false):
			if e.has("sommet") and troncon_ferme(e.type, e.sommet,
					limite_des_neiges(e.get("latitude", 45.0), saison)):
				etapes.clear()
				return "bloquee"
			colonne.etape_entamee = true
		var terrain: String = e.get("terrain", "plaine")
		if sonde.is_valid():
			var ici: Dictionary = sonde.call(colonne.x, colonne.y)
			terrain = ici.get("terrain", terrain)
			colonne.zone_fort_ennemi = ici.get("zone_fort_ennemi", false)
		var dx: float = e.x - colonne.x
		var dy: float = e.y - colonne.y
		var dist := sqrt(dx * dx + dy * dy)
		var besoin := dist / vitesse_troncon(colonne, e.type, e.get("tf", 1.0), terrain, saison)
		if besoin <= reste:
			colonne.x = e.x
			colonne.y = e.y
			reste -= besoin
			etapes.pop_front()
			colonne.etape_entamee = false
		else:
			colonne.x += dx * reste / besoin
			colonne.y += dy * reste / besoin
			reste = 0.0
	return "arrivee" if etapes.is_empty() else "en_route"

# Saison d'un jour de jeu (douze mois de trente jours depuis le 1er mars
# 1607). À remplacer par la fonction du domaine « temps » quand il sera branché.
static func saison_du_jour(jour: int) -> String:
	var mois := (floori(jour / 30.0) + 2) % 12
	if mois >= 2 and mois <= 4:
		return "Printemps"
	if mois >= 5 and mois <= 7:
		return "Été"
	if mois >= 8 and mois <= 10:
		return "Automne"
	return "Hiver"

# Trajet complet en ligne droite, joué pas à pas comme la boucle de jeu :
# avance, puis fatigue de chaque jour franchi. troncons : [km, type, tf].
# Rend la durée en jours, arrivee (faux si la colonne marche encore après
# 400 jours), la fatigue à l'arrivée, et la position et la fatigue à la fin
# de chaque jour de marche.
static func trajet(colonne: Dictionary, troncons: Array, depart: float,
		sol_ami: bool, pas_par_jour: int) -> Dictionary:
	var c := colonne.duplicate(true)
	var x := 0.0
	c.x = 0.0
	c.y = 0.0
	c.etapes = []
	for t in troncons:
		x += t[0]
		c.etapes.append({"x": x, "y": 0.0, "type": t[1], "tf": t[2] if t.size() > 2 else 1.0})
	var releves := []
	var n := 0
	var jour := depart
	while not c.etapes.is_empty() and n < pas_par_jour * 400:
		n += 1
		var avant := floori(jour)
		jour = depart + float(n) / pas_par_jour
		var saison := saison_du_jour(floori(jour))
		avancer(c, 1.0 / pas_par_jour, saison)
		for _j in floori(jour) - avant:
			var en_marche: bool = not c.etapes.is_empty()
			c.fatigue = fatigue_jour(c.get("fatigue", 0.0), en_marche,
				c.etapes[0].type if en_marche else "", c.get("allure", "") == "forcee",
				saison, sol_ami, "campagne")
		if n % pas_par_jour == 0 and not c.etapes.is_empty():
			releves.append([roundf(c.x * 1e6) / 1e6, c.get("fatigue", 0.0)])
	return {"jours": float(n) / pas_par_jour, "km": x, "arrivee": c.etapes.is_empty(),
		"fatigue_a_l_arrivee": c.get("fatigue", 0.0), "releves": releves}

# ---------------------------------------------------------------- neige

# Saison au lieu : inversée dans l'hémisphère sud.
static func saison_locale(saison: String, latitude: float) -> String:
	return SAISON_INVERSE[saison] if latitude < 0.0 else saison

# Limite des neiges en été selon la latitude.
static func limite_ete(latitude: float) -> float:
	var la := absf(latitude)
	if la < 20.0:
		return 5000.0
	if la < 35.0:
		return 5000.0 - (la - 20.0) * 67.0
	if la < 46.0:
		return 4000.0 - (la - 35.0) * 91.0
	if la < 60.0:
		return 3000.0 - (la - 46.0) * 107.0
	return maxf(300.0, 1500.0 - (la - 60.0) * 90.0)

# Limite des neiges (m) au lieu, pour la saison du calendrier.
static func limite_des_neiges(latitude: float, saison: String) -> float:
	var la := absf(latitude)
	var se := saison_locale(saison, latitude)
	var k := clampf((la - 15.0) / 30.0, 0.0, 1.0)
	return maxf(0.0, limite_ete(latitude) - k * (NEIGE["Été"] - NEIGE[se]))

# Plafond de la marche hors route (m). Corrige l'ancien jeu, qui au sud
# inversait la saison deux fois : ici la saison locale sert partout.
static func plafond_hors_route(latitude: float, saison: String) -> float:
	var se := saison_locale(saison, latitude)
	return maxf(600.0, limite_des_neiges(latitude, saison) - (NEIGE[se] - PLAFOND[se]))

# Vrai si la neige ferme le tronçon. sommet : altitude de son point le plus
# haut (celle du col pour un col) ; limite : limite des neiges en son milieu.
static func troncon_ferme(type: String, sommet: float, limite: float) -> bool:
	if type == "mer" or type == "detroit":
		return false
	if type == "col":
		return sommet > limite
	return sommet > limite + ROUTES.get(type, {}).get("marge", 0.0)
