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
# Temps 2 (branchement) : monde.etat["marche"].armees, id d'armée (troupes) ->
#   {x, y, lieu, dernier, etapes, allure, fatigue, bagages, etape_entamee,
#    ordre ("" en colonne, "ag", "nuit"), camp ("", "travaux", "pret"), camp_pret (jour),
#    embuscade, refus, ordre_ia (ordre posé par l'ordinateur, qu'il peut changer),
#    eclaireurs {pret, vus, points}, veille}
#   (ces six dernières : marche_ordres.gd ; absentes d'une vieille sauvegarde, lues avec get)
#   lieu : lieu où l'armée se tient ("" en route) ; dernier : dernier lieu
#   franchi ; etapes : [{x, y, type, tf, detour, sommet, latitude, vers}].
# monde.etat["marche"].en_route : ids triés des armées qui ont des étapes.
# monde.etat["marche"].rencontres : paires [a, b] d'armées ennemies à moins de
# RAYON_RENCONTRE km, relevées à chaque pas (pour la bataille).
# Ordres : commandes/marcher.gd, halte.gd, marche_forcee.gd ; camp, ordre de
# marche, embuscade et refus de bataille : simulation/marche_ordres.gd.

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
# Ordre de marche (bloc 046) : avant-garde et arrière-garde, ou marche de nuit.
const ORDRE_VITESSE := {"ag": 0.92, "nuit": 1.2}
const FATIGUE_NUIT := 5.0         # en plus, chaque jour de marche de nuit (bloc 050)
const CAMP_TRAVAUX := 1.0         # jours de travaux avant que le camp fortifié soit prêt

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

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Ponts = preload("res://simulation/ponts.gd")

# Déplacement libre : une armée va à un lieu ou à un point [x, y] en km.
const ACCES_MAX := 4        # lieux essayés autour d'un point libre pour rejoindre les routes
const ACCES_KM := 1500.0    # au-delà, pas de route à rejoindre
const SONDE_KM := 6.0       # pas de la recherche de mer le long d'une ligne droite
const ABORD_KM := 18.0      # autour d'un lieu, la mer ne compte pas (ports)
const COUT_HORS := 2.0      # 1 km hors route pèse 2 km de route dans le choix du trajet
const SUR_PLACE_KM := 0.5

const RAYON_RENCONTRE := 6.0   # km, comme l'ancien jeu

const TEXTES := {
	"bloquee": "%s s'arrête : la neige ferme le passage.",
	"inconnue": "Armée inconnue",
	"pas_a_vous": "Cette armée n'est pas la vôtre",
	"place": "Une garnison ne quitte pas ses murs",
	"mutinee": "L'armée est mutinée : elle refuse d'avancer",
	"lieu_inconnu": "Lieu inconnu : %s",
	"deja_la": "L'armée y est déjà",
	"sans_chemin": "Aucun chemin par terre vers %s",
	"fermee": "La neige ferme le chemin vers %s",
	"mal_formee": "Commande mal formée",
	"a_bord": "L'armée est à bord d'une flotte",
	"en_mer": "Une armée ne marche pas sur la mer",
	"ce_point": "ce point",
	"etape": "Choisissez pour étape une autre ville de votre pays",
	"etape_fermee": "Cette étape est inaccessible",
}

static func preparer(monde) -> void:
	monde.etat["marche"] = {"armees": {}, "en_route": [], "rencontres": []}
	_suivre_les_troupes(monde)

# Une sauvegarde faite avant le branchement (état vide) repart avec les armées
# à leur lieu de départ.
static func verifier_donnees(monde) -> String:
	var e = monde.etat.get("marche")
	if not (e is Dictionary and e.get("armees") is Dictionary and e.get("en_route") is Array
			and e.get("rencontres") is Array):
		preparer(monde)
	return ""

# Un pas : avance de 1/64 de jour, puis fatigue au relevé quotidien, puis
# rencontres. Le temps a déjà avancé la date.
# Les rencontres sont relevées entre les armées qui ont bougé et toutes les
# autres, et chaque jour entre toutes (une guerre peut éclater entre deux
# armées arrêtées ou une paix être signée) : sinon la liste du pas précédent tient.
static func pas(monde) -> void:
	var etat: Dictionary = monde.etat["marche"]
	var jour := Temps.nouveau_jour(monde)
	if jour or not _a_jour(monde):
		_suivre_les_troupes(monde)
	if jour:
		_ponts_du_jour(monde, etat)
	if etat.en_route.is_empty() and not jour:
		return
	var saison := Temps.saison(monde)
	var dt := 1.0 / Temps.PAS_PAR_JOUR
	var bougees := []
	for id in etat.en_route.duplicate():
		var c: Dictionary = etat.armees[id]
		if Troupes.arretee(monde, id):
			continue
		_avancer_armee(monde, id, c, dt, saison)
		bougees.append(id)
		if c.etapes.is_empty():
			etat.en_route.erase(id)
	if jour:
		for id in etat.armees:
			_fatigue_du_jour(monde, id, etat.armees[id], saison)
		etat.rencontres = _rencontres(monde, [])
	elif not bougees.is_empty():
		etat.rencontres = _rencontres(monde, bougees)

# ---- Lu par les autres domaines et l'affichage ----

static func armee(monde, id: String) -> Dictionary:
	return monde.etat["marche"].armees.get(id, {})

# Entrée de marche d'une armée, ou celle qu'elle aura au pas suivant si elle
# vient d'être levée (sans l'écrire dans l'état).
static func _entree(monde, id: String) -> Dictionary:
	var c := armee(monde, id)
	if not c.is_empty():
		return c
	var a := Troupes.armee(monde, id)
	return {} if a.is_empty() else _nouvelle(a.lieu)

static func _nouvelle(l: String) -> Dictionary:
	var f := Carte.lieu(l)
	return {"x": float(f.get("x", 0.0)), "y": float(f.get("y", 0.0)), "lieu": l, "dernier": l,
		"etapes": [], "allure": "", "fatigue": 0.0, "bagages": true, "etape_entamee": false,
		"ordre": "", "camp": "", "camp_pret": 0.0, "embuscade": false, "refus": false}

# Lieu où l'armée se tient, "" si elle est en route.
static func lieu(monde, id: String) -> String:
	if _a_bord(monde, id):
		return ""
	return String(armee(monde, id).get("lieu", ""))

# Lieu, dernier lieu et position en une lecture (une seule recherche à bord) :
# les mêmes valeurs que lieu(), dernier_lieu() et position(), pour les relevés quotidiens.
static func ou(monde, id: String) -> Dictionary:
	var mer = monde.DOMAINES["mer"]
	var f: String = mer.a_bord(monde, id)
	if f != "":
		var fl: Dictionary = mer.flotte(monde, f)
		return {"lieu": "", "dernier": String(fl.port), "pos": [fl.x, fl.y]}
	var c: Dictionary = monde.etat["marche"].armees.get(id, {})
	if c.is_empty():
		return {"lieu": "", "dernier": "", "pos": []}
	return {"lieu": String(c.get("lieu", "")), "dernier": String(c.get("dernier", "")), "pos": [c.x, c.y]}

# Dernier lieu atteint (lieu actuel à l'arrêt).
static func dernier_lieu(monde, id: String) -> String:
	var f: String = monde.DOMAINES["mer"].a_bord(monde, id)
	if f != "":
		return String(monde.DOMAINES["mer"].flotte(monde, f).port)
	return String(armee(monde, id).get("dernier", ""))

static func position(monde, id: String) -> Array:
	var f: String = monde.DOMAINES["mer"].a_bord(monde, id)
	if f != "":
		return monde.DOMAINES["mer"].position(monde, f)
	var c := armee(monde, id)
	return [] if c.is_empty() else [c.x, c.y]

static func en_marche(monde, id: String) -> bool:
	return not armee(monde, id).get("etapes", []).is_empty()

# Vrai si l'armée marche sur un col (moral −8 dans l'ancien jeu, bloc 031).
static func dans_un_col(monde, id: String) -> bool:
	var e: Array = armee(monde, id).get("etapes", [])
	return not e.is_empty() and e[0].type == "col"

static func fatigue(monde, id: String) -> float:
	return float(armee(monde, id).get("fatigue", 0.0))

static func destination(monde, id: String) -> String:
	var e: Array = armee(monde, id).get("etapes", [])
	return "" if e.is_empty() else String(e.back().vers)

# Lieu au bout du tronçon de route que l'armée suit ("" à l'arrêt ou hors route).
static func prochain_lieu(monde, id: String) -> String:
	var c := armee(monde, id)
	return "" if c.is_empty() or c.etapes.is_empty() else _prochain(c)

static func rencontres(monde) -> Array:
	return monde.etat["marche"].rencontres

# Aperçu d'un trajet avant l'ordre, vers un lieu (identifiant) ou un point
# libre ([x, y] en km), à la saison et à l'allure du moment :
#   {lieux, km, jours, arrivee (jour de jeu), fatigue (à l'arrivée, estimée),
#    vivres (jours de vivres portés), ferme (neige), points [[x, y]…] du tracé
#    depuis l'armée, jours_points (jours cumulés à chaque point)}
# ou {refus} si l'ordre serait refusé.
static func apercu(monde, id: String, vers, via := "") -> Dictionary:
	var r := _itineraire(monde, id, vers, via)
	if r.has("refus"):
		return r
	var c := _entree(monde, id)
	var col := _colonne(monde, id, c)
	var saison := Temps.saison(monde)
	var jours := 0.0
	var fat: float = c.fatigue
	var ferme := false
	var points := [[c.x, c.y]]
	var cumul := [0.0]
	var x: float = c.x
	var y: float = c.y
	for e in r.etapes:
		var dx: float = e.x - x
		var dy: float = e.y - y
		x = e.x
		y = e.y
		var j: float = sqrt(dx * dx + dy * dy) * e.detour / vitesse_troncon(col, e.type, e.tf,
			_terrain(e), saison)
		jours += j
		fat += j * ((FATIGUE_FORCEE if c.allure == "forcee" else FATIGUE_MARCHE) + FATIGUE_TRONCON.get(e.type, 0.0)
			+ (FATIGUE_NUIT if c.get("ordre", "") == "nuit" else 0.0))
		points.append([x, y])
		cumul.append(jours)
		if e.has("sommet") and not (e == r.etapes[0] and c.etape_entamee) \
				and troncon_ferme(e.type, e.sommet, limite_des_neiges(e.latitude, saison)):
			ferme = true
	var ravit = monde.DOMAINES.get("ravitaillement")
	var vivres: int = ravit.jours(monde, id) if ravit != null and ravit.has_method("jours") \
		and Troupes.armees(monde).has(id) else 0
	return {"lieux": r.lieux, "km": r.km, "jours": jours, "arrivee": Temps.jour(monde) + jours,
		"fatigue": clampf(fat, 0.0, 100.0), "vivres": vivres, "ferme": ferme,
		"points": points, "jours_points": cumul}

# Point [x, y] visé par l'armée en marche ([] à l'arrêt).
static func destination_point(monde, id: String) -> Array:
	var e: Array = armee(monde, id).get("etapes", [])
	return [] if e.is_empty() else [e.back().x, e.back().y]

# ---- Ordres (appelés par commandes/) ----

# Un refus ne change rien à l'état. Une armée levée pendant ce pas peut déjà
# recevoir un ordre : l'exécution la place d'abord.
static func refus_ordre(monde, joueur: String, id: String) -> String:
	var a := Troupes.armee(monde, id)
	if a.is_empty():
		return TEXTES.inconnue
	if not Troupes.commande_par(monde, joueur, a.camp):
		return TEXTES.pas_a_vous
	if a.place:
		return TEXTES.place
	if _a_bord(monde, id):
		return TEXTES.a_bord
	return ""

static func refus_marcher(monde, joueur: String, id: String, vers, via := "") -> String:
	var r := refus_ordre(monde, joueur, id)
	if r != "":
		return r
	if Troupes.arretee(monde, id):
		return TEXTES.mutinee
	if via != "" and (not vers is String or Carte.lieu(via).is_empty() or via == vers
			or Troupes.maitre(monde, via) != _pays_de(monde, Troupes.armee(monde, id).camp)):
		return TEXTES.etape
	var it := _itineraire(monde, id, vers, via)
	if it.has("refus"):
		return it.refus
	var saison := Temps.saison(monde)
	for e in it.etapes.slice(1 if _entree(monde, id).etape_entamee else 0):
		if e.has("sommet") and troncon_ferme(e.type, e.sommet, limite_des_neiges(e.latitude, saison)):
			return TEXTES.fermee % _nom_de(vers)
	return ""

# vers : identifiant d'un lieu, ou point libre [x, y] en km.
static func marcher(monde, id: String, vers, via := "") -> void:
	_suivre_les_troupes(monde)
	var c := armee(monde, id)
	var it := _itineraire(monde, id, vers, via)
	c.etapes = it.etapes
	_arreter_devant_les_ponts(monde, id, c)
	lever_le_camp(c)
	_noter(monde, id, "depart", str(c.lieu if c.lieu != "" else c.get("dernier", "")),
		str(vers) if vers is String else "", float(it.get("km", 0.0)))
	var en_route: Array = monde.etat["marche"].en_route
	if not en_route.has(id):
		en_route.append(id)
		en_route.sort()

# Journal des marches, comme le registre de l'ancien jeu (jeu/registre.gd) : départs,
# haltes et arrivées de chaque armée, par camp, les plus récents à la fin.
# etat.marche.journal : camp -> [{jour, armee, nom, nature, de, vers, hommes, km}].
const JOURNAL_MAX := 40

static func _noter(monde, id: String, nature: String, de: String, vers: String, km := 0.0) -> void:
	var a := Troupes.armee(monde, id)
	if a.is_empty():
		return
	var j: Dictionary = monde.etat["marche"].get_or_add("journal", {})
	var l: Array = j.get_or_add(str(a.camp), [])
	l.append({"jour": floori(Temps.jour(monde)), "armee": id, "nom": str(a.get("nom", id)), "nature": nature,
		"de": de, "vers": vers, "hommes": roundi(Troupes.effectif(monde, id)), "km": roundi(km)})
	while l.size() > JOURNAL_MAX:
		l.pop_front()

# Lecture du journal des marches d'un camp (sans rien écrire).
static func journal(monde, camp: String) -> Array:
	return monde.etat.get("marche", {}).get("journal", {}).get(camp, [])

# En plein tronçon, l'armée retient les deux bouts pour repartir du plus proche.
# Une armée à bord ne marche pas et ne rencontre personne : la mer (domaine « mer »)
# la porte, puis la remet à terre par placer().
# Ponts (simulation/ponts.gd) : chantiers, gens du pays, ponts coupés devant l'ennemi,
# puis les colonnes qui allaient passer un pont coupé s'arrêtent devant.
static func _ponts_du_jour(monde, etat: Dictionary) -> void:
	var positions := {}
	for id in etat.armees:
		var c: Dictionary = etat.armees[id]
		if c.has("x") and not _a_bord(monde, id):
			positions[id] = [float(c.x), float(c.y)]
	Ponts.jour(monde, positions, etat.en_route)
	for id in etat.en_route:
		if positions.has(id):
			var c: Dictionary = etat.armees[id]
			Ponts.devant(monde, id, float(c.x), float(c.y), c.etapes)
	if not Ponts.coupes(monde).is_empty():
		for id in etat.en_route.duplicate():
			_arreter_devant_les_ponts(monde, id, etat.armees[id])

static func _arreter_devant_les_ponts(monde, id: String, c: Dictionary) -> void:
	var b := Ponts.barrage(monde, float(c.x), float(c.y), c.etapes)
	if b.is_empty():
		return
	var i: int = b[0]
	var e: Dictionary = c.etapes[i]
	var avant: Array = [float(c.x), float(c.y)] if i == 0 else [float(c.etapes[i - 1].x), float(c.etapes[i - 1].y)]
	var arret := Ponts.devant_le_pont(b[1], avant[0], avant[1])
	var etapes: Array = c.etapes.slice(0, i)
	if i > 0 or absf(arret[0] - c.x) + absf(arret[1] - c.y) > 0.01:
		var fin := e.duplicate()
		fin.x = arret[0]
		fin.y = arret[1]
		fin.vers = ""
		fin.erase("sommet")
		etapes.append(fin)
	c.etapes = etapes
	var a := Troupes.armee(monde, id)
	Troupes._avis(monde, String(a.get("camp", "")), Ponts.TEXTES.arret % [a.get("nom", id), Ponts.nom(b[1])])
	if etapes.is_empty():
		monde.etat["marche"].en_route.erase(id)

static func _a_bord(monde, id: String) -> bool:
	return monde.DOMAINES["mer"].a_bord(monde, id) != ""

# Met l'armée à un lieu, arrêtée (débarquement). Elle repart de là.
static func placer(monde, id: String, l: String) -> void:
	_suivre_les_troupes(monde)
	var etat: Dictionary = monde.etat["marche"]
	if not etat.armees.has(id):
		return
	var avant: Dictionary = etat.armees[id]
	etat.armees[id] = _nouvelle(l)
	for k in ["ordre", "ordre_ia", "refus"]:     # les ordres du général survivent à la traversée
		if avant.has(k):
			etat.armees[id][k] = avant[k]
	etat.en_route.erase(id)

static func halte(monde, id: String) -> void:
	_suivre_les_troupes(monde)
	var c := armee(monde, id)
	if not c.etapes.is_empty():
		_noter(monde, id, "halte", "", str(c.lieu if c.lieu != "" else c.get("dernier", "")))
	if not c.etapes.is_empty() and c.lieu == "":
		c.suivant = _prochain(c)
		c.origine = _origine(c)
		c.hors = _hors_route(c)
	c.etapes = []
	c.etape_entamee = false
	monde.etat["marche"].en_route.erase(id)

static func marche_forcee(monde, id: String, oui: bool) -> void:
	_suivre_les_troupes(monde)
	armee(monde, id).allure = "forcee" if oui else ""

# ---- Intérieur ----

static var _vu_id := -1
static var _vu_etat = null

static func _a_jour(monde) -> bool:
	var etat: Dictionary = monde.etat["marche"].armees
	var toutes := Troupes.armees(monde)
	if etat.size() != toutes.size():
		return false
	# Même nombre ne suffit pas : une armée dissoute (colons qui fondent) et une levée le même
	# jour. Revu seulement quand un identifiant a été donné depuis le dernier relevé.
	if monde.prochain_id != _vu_id or not is_same(etat, _vu_etat):
		for id in toutes:
			if not etat.has(id):
				return false
		_vu_id = monde.prochain_id
		_vu_etat = etat
	for id in monde.etat["marche"].en_route:
		if not toutes.has(id):
			return false
	return true

# Une entrée par armée des troupes, placée à son lieu ; les armées dissoutes
# sont oubliées. Les armées nouvelles (levées) entrent au pas suivant leur levée.
static func _suivre_les_troupes(monde) -> void:
	var etat: Dictionary = monde.etat["marche"].armees
	var toutes := Troupes.armees(monde)
	for id in etat.keys():
		if not toutes.has(id):
			etat.erase(id)
			monde.etat["marche"].en_route.erase(id)
	monde.etat["marche"].rencontres = monde.etat["marche"].rencontres.filter(
		func(r): return toutes.has(r[0]) and toutes.has(r[1]))
	for id in toutes:
		if etat.has(id):
			continue
		etat[id] = _nouvelle(toutes[id].lieu)

static func _colonne(monde, id: String, c: Dictionary) -> Dictionary:
	var genres := []
	for u in Troupes.armee(monde, id).get("regiments", []):
		var g = Regles.type_de(u.type).get("genre", "infanterie")
		if not genres.has(g):
			genres.append(g)
	if genres.is_empty():
		genres.append("infanterie")
	# Les bagages se commandent dans le ravitaillement (lu par Monde.DOMAINES :
	# ravitaillement.gd charge déjà marche.gd).
	var ravit = monde.DOMAINES.get("ravitaillement")
	var bag: bool = ravit.bagages(monde, id) if ravit != null and ravit.has_method("bagages") \
		and Troupes.armees(monde).has(id) else c.bagages
	return {"genres": genres, "bagages": bag, "allure": c.allure, "fatigue": c.fatigue, "ordre": c.get("ordre", ""),
		"etapes": c.etapes, "x": c.x, "y": c.y, "etape_entamee": c.etape_entamee}

static func _avancer_armee(monde, id: String, c: Dictionary, dt: float, saison: String) -> void:
	var col := _colonne(monde, id, c)
	var avant: Array = c.etapes.duplicate()
	var r := avancer(col, dt, saison, _sonde_des_forts(monde, id))
	c.x = col.x
	c.y = col.y
	c.etape_entamee = col.etape_entamee
	var franchies: int = col.get("franchies", 0)
	for i in franchies:
		if avant[i].vers != "":
			c.dernier = avant[i].vers
	if r == "bloquee":
		Troupes._avis(monde, Troupes.armee(monde, id).camp, TEXTES.bloquee % Troupes.armee(monde, id).nom)
	# Arrêtée pile sur le dernier lieu atteint (arrivée, ou neige au pied d'un col) : elle s'y tient.
	# Arrivée à un point libre : elle campe en rase campagne (lieu ""), et son
	# dernier lieu devient le lieu du réseau le plus proche, pour ceux qui lisent
	# où elle est (troupes, lignes, repli).
	if r == "en_route":
		c.lieu = ""
	elif franchies > 0 and avant[franchies - 1].vers == "":
		c.lieu = ""
		var pres := _acces(c.x, c.y)
		if not pres.is_empty():
			c.dernier = pres[0][1]
	elif r == "arrivee" or franchies > 0 or c.lieu != "":
		c.lieu = c.dernier
	if r == "bloquee":
		_noter(monde, id, "halte", "", str(c.lieu if c.lieu != "" else c.get("dernier", "")))
	elif r == "arrivee":
		_noter(monde, id, "arrivee", "", str(c.lieu if c.lieu != "" else c.get("dernier", "")))
	c.erase("suivant")
	c.erase("origine")
	c.erase("hors")

# Forts des colonies (V250, bloc 123 coFortCtl) : à 8 km d'un fort ennemi garni, la colonne
# marche à × 0,6. Sans fort sur la carte, pas de sonde (rien à calculer).
static func _sonde_des_forts(monde, id: String) -> Callable:
	var co = monde.DOMAINES.get("colonisation")
	if co == null or co.forts(monde).is_empty():
		return Callable()
	var camp: String = Troupes.armee(monde, id).get("camp", "")
	return func(x: float, y: float) -> Dictionary:
		return {"zone_fort_ennemi": co.fort_qui_controle(monde, x, y, camp) != ""}

# Camp fortifié (bloc 033) : un départ l'abandonne ; un jour de travaux, puis il est prêt.
static func _fatigue_du_jour(monde, id: String, c: Dictionary, saison: String) -> void:
	var a := Troupes.armee(monde, id)
	var camp: String = a.get("camp", "")
	var marche: bool = not c.etapes.is_empty() and not bool(a.get("mutinee", false))
	var bord := _a_bord(monde, id)
	if not c.etapes.is_empty() or bord:
		lever_le_camp(c)
	elif c.get("camp", "") == "travaux" and Temps.jour(monde) >= float(c.get("camp_pret", 0)):
		c.camp = "pret"
	var halte := "campagne"
	if c.get("camp", "") == "pret":
		halte = "camp"
	elif c.lieu != "" and Troupes.maitre(monde, c.lieu) == camp:
		halte = "ville_amie"
	elif c.get("camp", "") == "travaux":
		halte = "camp_travaux"
	var sol_ami := Troupes.maitre(monde, c.dernier) == camp
	if c.get("veille", false):
		load("res://simulation/marche_ordres.gd").veille_du_jour(monde, id)
	if Troupes.ordinateur(monde, camp) and not Troupes.armee(monde, id).get("place", false) \
			and not bord:
		_ordres_de_l_ia(monde, c, not c.etapes.is_empty(), sol_ami)
	c.fatigue = fatigue_jour(c.fatigue, marche, c.etapes[0].type if marche else "",
		c.allure == "forcee", saison, sol_ami, halte, c.get("ordre", "") == "nuit")

# L'ordinateur marche avec une avant-garde hors de ses terres (sauf ordre donné) et campe à l'arrêt
# hors de ses villes, sauf devant une place assiégée (blocs 033 et 050).
static func _ordres_de_l_ia(monde, c: Dictionary, marche: bool, sol_ami: bool) -> void:
	if c.get("ordre", "") == "" or c.get("ordre_ia", false):   # un ordre donné par commande reste
		c["ordre"] = "ag" if marche and not sol_ami else ""
		c["ordre_ia"] = true
	var assiege: bool = c.lieu != "" and not monde.DOMAINES["sieges"].siege(monde, c.lieu).is_empty()
	if not marche and c.get("camp", "") == "" and not sol_ami and not assiege:
		c["camp"] = "travaux"
		c["camp_pret"] = Temps.jour(monde) + CAMP_TRAVAUX

# Une armée qui se met en route quitte son camp et sort de son embuscade.
static func lever_le_camp(c: Dictionary) -> void:
	c["camp"] = ""
	c["embuscade"] = false

# Paires triées d'armées ennemies proches. seules : si non vide, ne regarde
# que les paires où l'une au moins en fait partie.
static func _rencontres(monde, seules: Array) -> Array:
	var etat: Dictionary = monde.etat["marche"].armees
	# Armées à bord relevées une fois : la mer les porte, elles ne rencontrent personne.
	var bord := {}
	var mer = monde.DOMAINES.get("mer")
	if mer != null and monde.etat.has("mer"):
		for f in mer.flottes(monde).values():
			for a in f.get("bord", []):
				bord[a] = true
	var ids := []
	for i in etat:
		if not bord.has(i):
			ids.append(i)
	ids.sort()
	var camps := {}
	var troupes := Troupes.armees(monde)
	for id in ids:
		camps[id] = String(troupes.get(id, {}).get("camp", ""))
	var paires := []
	if seules.is_empty():
		# Toutes les paires : positions lues une fois, la distance d'abord (la guerre ensuite).
		var n := ids.size()
		var xs := PackedFloat64Array()
		var ys := PackedFloat64Array()
		xs.resize(n)
		ys.resize(n)
		for i in n:
			xs[i] = etat[ids[i]].x
			ys[i] = etat[ids[i]].y
		var r2 := RAYON_RENCONTRE * RAYON_RENCONTRE
		for i in n:
			for j in range(i + 1, n):
				var dx := xs[i] - xs[j]
				var dy := ys[i] - ys[j]
				if dx * dx + dy * dy < r2:
					_paire(monde, etat, camps, ids[i], ids[j], paires)
		return paires
	# Seules les armées qui ont bougé sont comparées aux autres (une paire de
	# deux armées qui ont bougé n'est vue qu'une fois).
	var bougees := {}
	for id in seules:
		if camps.has(id):
			bougees[id] = true
	var r2 := RAYON_RENCONTRE * RAYON_RENCONTRE
	for s in bougees:
		var sx: float = etat[s].x
		var sy: float = etat[s].y
		for o in ids:
			if o != s and not (bougees.has(o) and o < s):
				var dx: float = sx - etat[o].x
				var dy: float = sy - etat[o].y
				if dx * dx + dy * dy < r2:   # trop loin : _paire ne la retiendrait pas
					_paire(monde, etat, camps, s if s < o else o, o if s < o else s, paires)
	paires.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	return paires

static func _paire(monde, etat: Dictionary, camps: Dictionary, a: String, b: String, paires: Array) -> void:
	var dx: float = etat[a].x - etat[b].x
	var dy: float = etat[a].y - etat[b].y
	if dx * dx + dy * dy >= RAYON_RENCONTRE * RAYON_RENCONTRE:
		return
	if camps[a] != camps[b] and Diplomatie.en_guerre_de(monde, camps[a], camps[b]):
		# Une armée en garnison est à l'abri des murs : un ennemi l'assiège, il ne la rencontre pas.
		if not Troupes.Garnison.abritee(monde, a) and not Troupes.Garnison.abritee(monde, b):
			paires.append([a, b])

static func _est_point(v) -> bool:
	return v is Array and v.size() == 2 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int)

# Vrai si la ligne droite passe par la mer. Près d'un bout qui est un lieu,
# la mer ne compte pas : un port touche l'eau.
static func mer_entre(ax: float, ay: float, bx: float, by: float, lieu_a := false, lieu_b := false) -> bool:
	var d := sqrt(pow(bx - ax, 2) + pow(by - ay, 2))
	var n := int(ceil(d / SONDE_KM))
	for i in range(1, n):
		var t := float(i) / n
		if (lieu_a and t * d < ABORD_KM) or (lieu_b and (1.0 - t) * d < ABORD_KM):
			continue
		if Grille.en_mer(ax + (bx - ax) * t, ay + (by - ay) * t):
			return true
	return false

# Lieux du réseau de routes : [[id, x, y]…], une fois pour toutes.
static var _noeuds: Array = []

static var _generation_carte := 0

# Un lieu né en cours de partie (Carte.generation) refait les listes gardées.
static func _carte_a_change() -> void:
	if _generation_carte != Carte.generation():
		_generation_carte = Carte.generation()
		_noeuds = []
		_reseaux = {}
		_chemins = {}
		_garde = {"cle": "", "trajet": {}}

static func _lieux_du_reseau() -> Array:
	_carte_a_change()
	if _noeuds.is_empty():
		for i in Carte.ids():
			if not Carte.voisins(i).is_empty():
				var f := Carte.lieu(i)
				_noeuds.append([i, float(f.x), float(f.y)])
	return _noeuds

# Numéro du réseau (composante reliée par terre) de chaque lieu.
static var _reseaux := {}

static func _reseau(id: String) -> int:
	_carte_a_change()
	if _reseaux.is_empty():
		var n := 0
		for depart in _lieux_du_reseau():
			if _reseaux.has(depart[0]):
				continue
			n += 1
			var pile := [depart[0]]
			_reseaux[depart[0]] = n
			while not pile.is_empty():
				for v in Carte.voisins(pile.pop_back()):
					if not _reseaux.has(v):
						_reseaux[v] = n
						pile.append(v)
	return _reseaux.get(id, 0)

# Chemins déjà cherchés (données fixes de la carte : rien ici ne va dans la sauvegarde).
static var _chemins := {}

static func _chemin(a: String, b: String) -> Dictionary:
	var k := a + "|" + b
	_carte_a_change()
	if not _chemins.has(k):
		if _chemins.size() > 4000:
			_chemins.clear()
		_chemins[k] = Carte.chemin(a, b, false, _fermes)
	return _chemins[k]

# Par où un point libre rejoint les routes : les lieux les plus proches que
# l'on atteint sans traverser la mer, [[km, id]…] du plus près au plus loin.
# « tenus » : lieux gardés d'office (les deux bouts du tronçon où l'armée s'est arrêtée).
# « reseaux » : si non vide, seuls les lieux de ces réseaux comptent (ceux du départ).
# « mouille » : le point lui-même touche l'eau (rivage), la mer ne compte pas à son abord.
static func _acces(x: float, y: float, tenus: Array = [], reseaux: Array = [], mouille := false) -> Array:
	var proches := []
	for n in _lieux_du_reseau():
		if not reseaux.is_empty() and not reseaux.has(_reseau(n[0])):
			continue
		var d := sqrt(pow(n[1] - x, 2) + pow(n[2] - y, 2))
		if d <= ACCES_KM or tenus.has(n[0]):
			proches.append([d, n[0]])
	proches.sort()
	var r := []
	var libres := 0
	for p in proches:
		var f := Carte.lieu(p[1])
		if tenus.has(p[1]):
			r.append(p)
		elif libres < ACCES_MAX and not mer_entre(x, y, f.x, f.y, mouille, true):
			r.append(p)
			libres += 1
	return r

static func _etape_hors(x: float, y: float, vers: String) -> Dictionary:
	return {"x": x, "y": y, "type": "hors", "tf": 1.0, "detour": 1.0, "vers": vers}

# Étapes de la position actuelle jusqu'à « vers » (lieu ou point [x, y]) :
# {etapes, lieux, km, x, y} ou {refus}. Hors route jusqu'à un lieu du réseau,
# les routes, puis hors route jusqu'au point ; ou tout droit à travers champs
# si c'est plus court. La mer ne se traverse pas. Entre deux lieux, on suit
# toujours les routes. En route, l'armée peut finir son tronçon ou le quitter.
# Le dernier calcul est gardé : un ordre le demande deux fois (refus, puis exécution).
static var _garde := {"cle": "", "trajet": {}}
# Ponts coupés au moment du calcul : tronçons évités et ponts à ne pas franchir.
static var _fermes := {}
static var _ponts_coupes := []

# « via » : une ville étape (outils/itineraires.cjs:181-240), le trajet passe par elle.
static func _itineraire(monde, id: String, vers, via := "") -> Dictionary:
	var c := _entree(monde, id)
	if c.is_empty():
		return {"refus": TEXTES.inconnue}
	var fermes := Ponts.troncons_coupes(monde)
	if fermes != _fermes:
		_fermes = fermes
		_chemins = {}
	_ponts_coupes = Ponts.liste_coupes(monde)
	var cle := var_to_str([vers, via, c, Ponts.coupes(monde).keys()])
	_carte_a_change()
	if _garde.cle != cle:
		_garde = {"cle": cle, "trajet": _chercher(c, vers) if via == "" else _par_etape(c, via, vers)}
	return _garde.trajet.duplicate(true)

# Pays dont une armée parcourt les villes : le sien, ou celui du contrat pour une compagnie.
static func _pays_de(monde, camp: String) -> String:
	var c: Dictionary = monde.DOMAINES["compagnie"].fiche(monde, camp)
	return camp if c.is_empty() else str(c.get("contrat", {}).get("pays", ""))

static func _par_etape(c: Dictionary, via: String, vers) -> Dictionary:
	var a := _chercher(c, via)
	if a.has("refus"):
		return {"refus": TEXTES.etape_fermee}
	var b := _chercher(_nouvelle(via), vers)
	if b.has("refus"):
		return b
	return {"etapes": a.etapes + b.etapes, "lieux": a.lieux + b.lieux.slice(1), "km": a.km + b.km, "x": c.x, "y": c.y}

static func _chercher(c: Dictionary, vers) -> Dictionary:
	var but := ""
	var bx := 0.0
	var by := 0.0
	if vers is String:
		var f := Carte.lieu(vers)
		if f.is_empty():
			return {"refus": TEXTES.lieu_inconnu % vers}
		but = vers
		bx = float(f.x)
		by = float(f.y)
		if c.lieu == vers:
			return {"refus": TEXTES.deja_la}
	elif _est_point(vers):
		bx = float(vers[0])
		by = float(vers[1])
		if Grille.case(bx, by) < 0 or Grille.en_mer(bx, by):
			return {"refus": TEXTES.en_mer}
		if sqrt(pow(bx - c.x, 2) + pow(by - c.y, 2)) < SUR_PLACE_KM:
			return {"refus": TEXTES.deja_la}
	else:
		return {"refus": TEXTES.mal_formee}
	var mouille: bool = c.lieu == "" and Grille.en_mer(c.x, c.y)
	# Départs : [coût, lieu, étapes pour y être, km réels].
	var departs := []
	if c.lieu != "":
		departs.append([0.0, c.lieu, [], 0.0])
	else:
		# Sur une route : la suivre jusqu'à l'un ou l'autre bout du tronçon.
		var suivant := _prochain(c)
		var de := _origine(c)
		if suivant != "" and de != "" and de != suivant and not _hors_route(c):
			departs.append_array(_sur_troncon(c.x, c.y, de, suivant))
		var tenus := [c.dernier, suivant] if suivant != "" else []
		for p in _acces(c.x, c.y, tenus, [], mouille):
			var f := Carte.lieu(p[1])
			departs.append([p[0] * COUT_HORS, p[1], [_etape_hors(float(f.x), float(f.y), p[1])], p[0]])
	# Arrivées : [coût, lieu, étape finale ou rien, km réels].
	var arrivees := []
	if but != "":
		arrivees.append([0.0, but, [], 0.0])
	else:
		var reseaux := []
		for d in departs:
			if not reseaux.has(_reseau(d[1])):
				reseaux.append(_reseau(d[1]))
		for p in _acces(bx, by, [], reseaux):
			arrivees.append([p[0] * COUT_HORS, p[1], [_etape_hors(bx, by, "")], p[0]])
	var paires := []
	# Borne basse du coût : la route fait au moins 0,9 fois la ligne droite.
	for d in departs:
		for a in arrivees:
			if _reseau(d[1]) == _reseau(a[1]):
				paires.append([d[0] + a[0] + 0.9 * Carte.distance(d[1], a[1]), d[1], a[1], d, a])
	paires.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and (p[1] < q[1] or (p[1] == q[1] and p[2] < q[2]))))
	var meilleur := {}
	var cout := INF
	# Tout droit, à travers champs, quand un des deux bouts n'est pas un lieu.
	if (c.lieu == "" or but == "") and not mer_entre(c.x, c.y, bx, by, c.lieu != "" or mouille, but != ""):
		var droit := sqrt(pow(bx - c.x, 2) + pow(by - c.y, 2))
		cout = droit * COUT_HORS
		meilleur = {"etapes": [_etape_hors(bx, by, but)], "lieux": [but] if but != "" else [], "km": droit}
	for p in paires:
		if p[0] >= cout:
			break
		var d: Array = p[3]
		var a: Array = p[4]
		var etapes: Array = d[2].duplicate()
		var lieux := [d[1]]
		var km: float = d[3] + a[3]
		var total: float = d[0] + a[0]
		if d[1] != a[1]:
			var ch := _chemin(d[1], a[1])
			if ch.is_empty():
				continue
			total += float(ch.km)
			if total >= cout:
				continue
			km += float(ch.km)
			lieux = ch.lieux
			for i in ch.troncons.size():
				etapes.append_array(_etapes_troncon(ch.lieux[i], ch.lieux[i + 1], ch.troncons[i]))
		elif total >= cout:
			continue
		etapes.append_array(a[2])
		if etapes.is_empty():
			continue
		if not _ponts_coupes.is_empty() and not Ponts.parmi(_ponts_coupes, c.x, c.y, etapes).is_empty():
			continue
		cout = total
		meilleur = {"etapes": etapes, "lieux": lieux, "km": km}
	if meilleur.is_empty():
		return {"refus": TEXTES.sans_chemin % _nom_de(vers)}
	meilleur.x = c.x
	meilleur.y = c.y
	return meilleur

# Points du tracé d'un tronçon, de « de » vers « vers », bouts compris ([[x, y]…]).
# Le tracé (« trace » de routes.json) est celui que la carte dessine ; sans tracé, la ligne droite.
static func points_troncon(de: String, vers: String, t: Dictionary) -> Array:
	var fa := Carte.lieu(de)
	var fb := Carte.lieu(vers)
	var milieu := []
	var tr: Array = t.get("trace", [])
	for i in range(0, tr.size() - 1, 2):
		milieu.append([float(tr[i]), float(tr[i + 1])])
	if t.a != de:
		milieu.reverse()
	return [[float(fa.x), float(fa.y)]] + milieu + [[float(fb.x), float(fb.y)]]

static func _longueur(pts: Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += sqrt(pow(pts[i][0] - pts[i - 1][0], 2) + pow(pts[i][1] - pts[i - 1][1], 2))
	return l

# Étapes d'un tronçon : un point par coude du tracé, le dernier au lieu d'arrivée
# (« vers » vide aux coudes : seul le bout compte comme lieu atteint ; « sur » : le
# bout visé). La longueur relevée du tronçon (km) se répartit sur le tracé (detour),
# si bien que la durée de marche reste celle du tronçon. Le sommet (neige) est porté
# par la première étape : la route se ferme à son entrée.
static func _etapes_troncon(de: String, vers: String, t: Dictionary) -> Array:
	var pts := points_troncon(de, vers, t)
	var long := _longueur(pts)
	var detour := float(t.get("km", long)) / long if long > 1e-9 else 1.0
	var etapes := _etapes_points(pts.slice(1), t, de, vers, detour)
	_sommet(etapes, t, pts)
	return etapes

# Le sommet (neige) va sur la première étape : la route se ferme à son entrée.
static func _sommet(etapes: Array, t: Dictionary, pts: Array) -> void:
	if t.has("sommet") and float(t.sommet) > 0.0 and not etapes.is_empty():
		var a: Array = pts[0]
		var b: Array = pts[-1]
		etapes[0].sommet = float(t.sommet)
		etapes[0].latitude = float(Carte.lon_lat((a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0)[1])

static func _etapes_points(pts: Array, t: Dictionary, de: String, vers: String, detour: float) -> Array:
	var etapes := []
	for i in pts.size():
		etapes.append({"x": float(pts[i][0]), "y": float(pts[i][1]), "type": String(t.type),
			"tf": float(t.get("tf", 1.0)), "detour": detour, "vers": vers if i == pts.size() - 1 else "",
			"sur": vers, "de": de})
	return etapes

# Lieu au bout du tronçon que la colonne suit, "" hors route (ou arrêtée hors tronçon).
static func _prochain(c: Dictionary) -> String:
	var etapes: Array = c.get("etapes", [])
	if etapes.is_empty():
		return String(c.get("suivant", ""))
	var e: Dictionary = etapes[0]
	return String(e.get("sur", e.vers))

# Autre bout du tronçon suivi (« de » des étapes, sinon le dernier lieu atteint).
static func _origine(c: Dictionary) -> String:
	var etapes: Array = c.get("etapes", [])
	if etapes.is_empty():
		return String(c.get("origine", c.get("dernier", "")))
	return String(etapes[0].get("de", c.get("dernier", "")))

static func _hors_route(c: Dictionary) -> bool:
	var etapes: Array = c.get("etapes", [])
	return bool(c.get("hors", false)) if etapes.is_empty() else etapes[0].type == "hors"

# Départs le long du tronçon a–b depuis un point posé sur son tracé : vers a et
# vers b, en suivant la route ([coût, lieu, étapes, km], comme dans _chercher).
static func _sur_troncon(x: float, y: float, a: String, b: String) -> Array:
	var t := Carte.troncon(a, b)
	if t.is_empty() or t.type == "mer":
		return []
	var pts := points_troncon(a, b, t)
	var long := _longueur(pts)
	var detour := float(t.get("km", long)) / long if long > 1e-9 else 1.0
	# Segment du tracé le plus proche du point.
	var k := 0
	var meilleure := INF
	for i in range(1, pts.size()):
		var d := _distance_segment(x, y, pts[i - 1], pts[i])
		if d < meilleure:
			meilleure = d
			k = i
	var ici := [[x, y]]
	var vers_b: Array = pts.slice(k)
	var vers_a: Array = pts.slice(0, k)
	vers_a.reverse()
	var r := []
	for bout in [[b, a, vers_b], [a, b, vers_a]]:
		var km := _longueur(ici + bout[2]) * detour
		var etapes := _etapes_points(bout[2], t, bout[1], bout[0], detour)
		_sommet(etapes, t, pts)
		r.append([km, bout[0], etapes, km])
	return r

static func _distance_segment(x: float, y: float, p: Array, q: Array) -> float:
	var dx: float = q[0] - p[0]
	var dy: float = q[1] - p[1]
	var l2 := dx * dx + dy * dy
	var u := 0.0 if l2 < 1e-12 else clampf(((x - p[0]) * dx + (y - p[1]) * dy) / l2, 0.0, 1.0)
	return sqrt(pow(p[0] + u * dx - x, 2) + pow(p[1] + u * dy - y, 2))

static func _terrain(_e: Dictionary) -> String:
	return "plaine"

static func _nom(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))

static func _nom_de(vers) -> String:
	return _nom(vers) if vers is String else TEXTES.ce_point

# ---------------------------------------------------------------- vitesse

# Pas du régiment le plus lent de la colonne.
static func vitesse_de_base(genres: Array) -> float:
	var v := 99.0
	for g in genres:
		v = minf(v, VITESSE_GENRE.get(g, 20.0))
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
	v *= ORDRE_VITESSE.get(colonne.get("ordre", ""), 1.0)
	if colonne.get("zone_fort_ennemi", false):
		v *= ZONE_FORT_ENNEMI
	return v

# ---------------------------------------------------------------- fatigue

# Fatigue après un jour, entre 0 et 100. type : tronçon en cours si la
# colonne marche ; halte : clé de REPOS si elle est arrêtée.
static func fatigue_jour(fatigue: float, en_marche: bool, type: String, forcee: bool,
		saison: String, sol_ami: bool, halte: String, nuit := false) -> float:
	var f := fatigue
	if en_marche:
		f += FATIGUE_FORCEE if forcee else FATIGUE_MARCHE
		if nuit:
			f += FATIGUE_NUIT
		f += FATIGUE_TRONCON.get(type, 0.0)
		if saison == "Hiver" and not sol_ami:
			f += FATIGUE_HIVER_HORS_DE_SES_TERRES
	else:
		f -= REPOS[halte]
	return clampf(f, 0.0, 100.0)

# ---------------------------------------------------------------- avance

# Fait avancer la colonne de « duree » jours le long de ses étapes
# ({x, y, type, tf, terrain, sommet, latitude, detour}). detour : longueur
# du tronçon sur la ligne droite (1 par défaut). La vitesse est recalculée au
# début de chaque morceau de tronçon, jamais au milieu. sonde(x, y), si elle
# est donnée, rend ce qui dépend du point où se trouve la colonne : terrain
# (marche hors route) et zone_fort_ennemi ; sinon l'étape porte son terrain.
# À l'entrée d'une étape qui a un sommet, la neige peut la fermer : la colonne
# s'arrête et perd ses étapes.
# Rend « arrivee », « bloquee » (route fermée) ou « en_route ». Compte dans
# colonne.franchies les étapes atteintes.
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
		var dist := sqrt(dx * dx + dy * dy) * float(e.get("detour", 1.0))
		var besoin := dist / vitesse_troncon(colonne, e.type, e.get("tf", 1.0), terrain, saison)
		if besoin <= reste:
			colonne.x = e.x
			colonne.y = e.y
			reste -= besoin
			etapes.pop_front()
			colonne.etape_entamee = false
			colonne.franchies = int(colonne.get("franchies", 0)) + 1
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
