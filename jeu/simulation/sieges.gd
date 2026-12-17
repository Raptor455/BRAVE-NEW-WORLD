extends RefCounted

# Domaine « sièges » : contrôle des provinces, sites secondaires, places et forts.
# Son état vivra dans monde.etat["sieges"] (temps 2). Ce fichier donne d'abord les règles
# pures, prouvées par jeu/tests/references/sieges.json (outils/regles/sieges.cjs).
# Cahier : docs/regles/sieges.md. Une seule règle pour les petits lieux (durée fixe,
# V190 à V220), quatre choix pour les places : attendre, assaut, travaux, lever.
#
# Un site secondaire est un dictionnaire de nombres et de textes :
#   {pays, niveau (0 à 3), reserve (bool), attaque (pays assiégeant ou ""), jours, coupe (bool)}
# Son genre (fort, pont, autre) vient des données : un fort a un niveau de 1 à 3.

const POIDS := {"chef": 6, "fort": 4, "pont": 2, "autre": 1}
const PRIX_NIVEAU := [0, 40, 70, 0] # passer du niveau n au niveau n + 1
const PRIX_RESERVE := 10
const RESERVES_MAX := 3

# Places (villes de campagne), par taille 0 à 3.
const BESOIN_PLACE := [5, 15, 30, 60]
const MURS := [1.35, 1.5, 1.7, 1.9]
const BUTIN := [15, 30, 60, 120]
const MORAL_PILLAGE := 8
const PERTES_ASSAUT_VIDE := [0.05, 0.08, 0.12, 0.18]
const MINE_JOURS := [5, 7, 9, 12]
const BRECHE_JOURS := [3, 6, 10, 16] # feu cumulé des canons pour ouvrir une brèche
const CANONS_DE_SIEGE := {"canlourd": 1.0, "canleg": 0.35}
const LIGNES_JOURS := {"contrevallation": 4, "circonvallation": 8}
# Machines du siège de 1607 : jours de chantier, matériel, effet sur les murs à l'assaut.
const MACHINES := {
	"echelles": {"jours": 2, "materiel": 6, "murs": 0.94},
	"gabions": {"jours": 4, "materiel": 12, "murs": 0.88},
	"approches": {"jours": 8, "materiel": 30, "murs": 0.8, "taille_min": 1},
	"batteries": {"jours": 6, "materiel": 20},
}
# Les trois niveaux de fort : niveau de la V210, construction par une armée du bloc 123.
const FORTS := [{},
	{"nom": "Blockhaus", "jours": 6, "materiel": 8, "or": 0, "defense": 1.25},
	{"nom": "Fort à palissade", "jours": 15, "materiel": 20, "or": 60, "defense": 1.5},
	{"nom": "Fort bastionné", "jours": 45, "materiel": 40, "or": 300, "defense": 2.0},
]
const CHOIX := ["attendre", "assaut", "travaux", "lever"]
const SORTS := ["piller", "epargner", "negocier"]
const PHASES := ["sure", "contestee", "occupee", "conquise"]

const TEXTES := {
	"pas_une_place": "Seules les places fortes secondaires peuvent recevoir un renfort.",
	"place_requise": "Une place libre sous votre contrôle est requise.",
	"niveau_max": "La place est déjà au niveau III.",
	"or_travaux": "Il faut %d or pour ces travaux.",
	"travaux_faits": "%s · fortifications de niveau %s.",
	"reserve_retiree": "Réserve retirée de %s.",
	"sans_effet": "Ordre de garnison sans effet.",
	"trois_reserves": "Trois réserves déjà déployées.",
	"or_reserve": "Il faut 10 or pour lever une réserve.",
	"reserve_posee": "%s reçoit 100 hommes de réserve.",
	"sure": "Sûre", "contestee": "Contestée", "occupee": "Occupée", "conquise": "Conquise",
}

static func preparer(monde) -> void:
	monde.etat["sieges"] = {}

static func pas(_monde) -> void:
	pass

# ---- Sites secondaires ----

static func site_initial(souverain: String, niveau := 0) -> Dictionary:
	return {"pays": souverain, "niveau": niveau, "reserve": false, "attaque": "", "jours": 0, "coupe": false}

static func poids(genre: String) -> int:
	return POIDS[genre]

static func garnison(genre: String, site: Dictionary) -> int:
	if genre == "fort":
		return 50 + 100 * int(site["niveau"]) + (100 if site["reserve"] else 0)
	return 50 if genre == "pont" else 20

# Jours de présence pour prendre le site. Une place du souverain coupée de ses
# lignes perd deux jours : la veille du siège fixe la coupure (relie = vrai si reliée).
static func duree(genre: String, site: Dictionary, souverain: String, relie := true) -> int:
	if genre != "fort":
		return 2
	var isole: bool = site["coupe"] if site["attaque"] != "" else not relie
	return 4 + 4 * int(site["niveau"]) + (4 if site["reserve"] else 0) \
		- (2 if site["pays"] == souverain and isole else 0)

static func prix_amelioration(niveau: int) -> int:
	return PRIX_NIVEAU[niveau]

# Ordre du joueur sur une place : « ameliorer », « renforcer » ou « retirer ».
# Rend {refus (texte vide si accepté), cout, site, message}.
static func ordre_de_place(action: String, genre: String, site: Dictionary, joueur: String,
		nom: String, or_disponible: float, reserves_posees: int) -> Dictionary:
	var r := {"refus": "", "cout": 0, "site": site.duplicate(), "message": ""}
	if genre != "fort":
		r["refus"] = TEXTES["pas_une_place"]
	elif site["pays"] != joueur or site["attaque"] != "":
		r["refus"] = TEXTES["place_requise"]
	elif action == "ameliorer":
		var prix := prix_amelioration(int(site["niveau"]))
		if prix == 0:
			r["refus"] = TEXTES["niveau_max"]
		elif or_disponible < prix:
			r["refus"] = TEXTES["or_travaux"] % prix
		else:
			r["cout"] = prix
			r["site"]["niveau"] = int(site["niveau"]) + 1
			r["message"] = TEXTES["travaux_faits"] % [nom, "II" if r["site"]["niveau"] == 2 else "III"]
	elif action == "retirer" and site["reserve"]:
		r["site"]["reserve"] = false
		r["message"] = TEXTES["reserve_retiree"] % nom
	elif action != "renforcer" or site["reserve"]:
		r["refus"] = TEXTES["sans_effet"]
	elif reserves_posees >= RESERVES_MAX:
		r["refus"] = TEXTES["trois_reserves"]
	elif or_disponible < PRIX_RESERVE:
		r["refus"] = TEXTES["or_reserve"]
	else:
		r["cout"] = PRIX_RESERVE
		r["site"]["reserve"] = true
		r["message"] = TEXTES["reserve_posee"] % nom
	if r["refus"] != "":
		r["site"] = site.duplicate()
	return r

# Un jour de pression sur un site. forces : hommes à l'arrêt à moins de 4 km, par pays
# (une armée ne pèse que sur le site le plus proche). en_guerre(a, b) dit si deux pays sont en guerre.
# appui : 50 si un fort voisin est relié, plus 10 par point d'influence amie (0 hors du souverain).
static func jour_de_site(genre: String, site: Dictionary, forces: Dictionary, en_guerre: Callable,
		souverain: String, appui: float, relie := true) -> Dictionary:
	var l := site.duplicate()
	var pays: String = l["pays"]
	var ennemi := ""
	for o in forces:
		if o == pays or not en_guerre.call(o, pays) or not (o == souverain or en_guerre.call(o, souverain)):
			continue
		if ennemi == "" or forces[o] > forces[ennemi] or (forces[o] == forces[ennemi] and o < ennemi):
			ennemi = o
	if ennemi != "" and forces[ennemi] > garnison(genre, l) + forces.get(pays, 0) + appui:
		if l["attaque"] != ennemi:
			l["coupe"] = genre == "fort" and pays == souverain and not relie
			l["attaque"] = ennemi
			l["jours"] = 0
		l["jours"] += 1
		if l["jours"] >= duree(genre, l, souverain, relie):
			l = site_initial(ennemi, int(l["niveau"]))
	elif l["attaque"] != "":
		l["jours"] = maxi(0, int(l["jours"]) - 2)
		if l["jours"] == 0:
			l["attaque"] = ""
			l["coupe"] = false
	return l

# La paix rend au souverain les sites occupés et lève les investissements sans guerre.
# À appliquer chaque jour à chaque site, avant jour_de_site (comme l'ancien donnees()).
static func apres_paix(site: Dictionary, en_guerre: Callable, souverain: String) -> Dictionary:
	if site["pays"] != souverain and not en_guerre.call(souverain, site["pays"]):
		return site_initial(souverain, int(site["niveau"]))
	var l := site.duplicate()
	if l["attaque"] != "" and not en_guerre.call(l["pays"], l["attaque"]):
		l["attaque"] = ""
		l["jours"] = 0
		l["coupe"] = false
	return l

# ---- Provinces ----

# sites : [{poids, pays, place (ville de campagne ou fort), siege}].
# Rend {phase, surcout (or par mois pour le souverain), pays (premier par poids), part (%), conteste}.
static func phase_de_province(sites: Array, souverain: String) -> Dictionary:
	var poids_par := {}
	var places := {}
	var siege := false
	var total := 0
	for s in sites:
		poids_par[s["pays"]] = poids_par.get(s["pays"], 0) + int(s["poids"])
		total += int(s["poids"])
		if s["place"]:
			places[s["pays"]] = true
		if s["siege"]:
			siege = true
	if total == 0:
		return {"phase": "sure", "surcout": 0, "pays": souverain, "part": 100, "conteste": false}
	var ordre := poids_par.keys()
	ordre.sort_custom(func(a, b): return poids_par[a] > poids_par[b] or (poids_par[a] == poids_par[b] and a < b))
	var r := {"phase": "sure" if not siege and poids_par.get(souverain, 0) == total else "contestee", "surcout": 0,
		"pays": ordre[0], "part": int(roundf(100.0 * poids_par[ordre[0]] / total)), "conteste": ordre.size() > 1 or siege}
	for p in poids_par:
		if p != souverain and 2 * poids_par[p] > total:
			var complete: bool = not siege and 4 * poids_par[p] >= 3 * total and places.keys().all(func(o): return o == p)
			r["phase"] = "conquise" if complete else "occupee"
			r["surcout"] = 2 if complete else 1
	return r

# ---- Places : attendre ----

static func besoin_de_place(taille: int, rationne := false) -> int:
	return int(roundf(BESOIN_PLACE[taille] * 1.3)) if rationne else BESOIN_PLACE[taille]

# Une garnison plus forte que les assiégeants ne se laisse pas affamer.
static func gel(garnison_puissance: float, assiegeants: float) -> bool:
	return garnison_puissance > 0 and garnison_puissance > assiegeants * 1.2

# Un jour d'attente. o : port, blocus, gel, contrevallation, batteries (prêtes), garnison (hommes),
# canons (puissance_des_canons), taille, bombardement (feu cumulé), breche.
# Rend {jours, tombe, garnison, bombardement, breche}.
static func jour_de_place(jours: float, besoin: float, o: Dictionary) -> Dictionary:
	var r := {"jours": jours, "tombe": false, "garnison": float(o.get("garnison", 0))}
	if not o.get("gel", false):
		r["garnison"] *= 0.99
		var pas_jour := 0.5 if o.get("port", false) and not o.get("blocus", false) else 1.0
		r["jours"] += pas_jour
		if r["jours"] >= besoin:
			r["tombe"] = true
		elif o.get("contrevallation", false):
			r["jours"] += pas_jour * 0.25
			r["tombe"] = r["jours"] >= besoin
	if not r["tombe"] and o.get("batteries", false):
		r["jours"] = minf(besoin, r["jours"] + 0.15)
		r["garnison"] *= 0.995
	# Canons de siège : avancent le siège, usent la garnison, ouvrent une brèche à force de feu.
	var canons: float = o.get("canons", 0.0)
	r["bombardement"] = float(o.get("bombardement", 0.0))
	r["breche"] = o.get("breche", false)
	if not r["tombe"] and canons >= 0.2:
		r["jours"] = minf(besoin, r["jours"] + minf(1.0, 0.2 * canons))
		r["garnison"] *= 1.0 - minf(0.006, 0.0015 * canons)
		if not r["breche"]:
			r["bombardement"] += canons
			if r["bombardement"] >= BRECHE_JOURS[int(o.get("taille", 0))]:
				r["breche"] = true
				r["bombardement"] = 0.0
				r["jours"] = minf(besoin, r["jours"] + besoin * 0.15)
	return r

# Batteries de siège d'une armée : un régiment de canons lourds complet compte 1, de canons légers 0,35.
# regiments : [{type, part}], part = hommes / effectif plein.
static func puissance_des_canons(regiments: Array) -> float:
	var g := 0.0
	for u in regiments:
		g += CANONS_DE_SIEGE.get(u["type"], 0.0) * float(u["part"])
	return g

# ---- Places : assaut ----

static func _borne(p: float) -> float:
	return clampf(p, 0.001, 0.999)

static func _murs_contre(p: float, m: float) -> float:
	var q := _borne(p)
	var r := q / (1.0 - q) / (m * m)
	return r / (1.0 + r)

# Chance de l'assaillant devant les murs, à partir de sa chance en rase campagne.
# o : breche, echelles, gabions, approches, canons (puissance_des_canons), contre_mur.
static func chance_d_assaut(chance: float, taille: int, o: Dictionary) -> float:
	var p := _murs_contre(chance, MURS[taille] * (0.7 if o.get("breche", false) else 1.0))
	p = _borne(p)
	var r := sqrt(p / (1.0 - p))
	p = r * r / (r * r + 1.0)
	var m := 1.0
	for k in ["gabions", "approches", "echelles"]:
		if o.get(k, false) and taille >= MACHINES[k].get("taille_min", 0):
			m *= MACHINES[k]["murs"]
	if o.get("canons", 0) > 0:
		m *= maxf(0.7, 1.0 - 0.12 * o["canons"])
	if m < 1.0:
		p = _murs_contre(p, m)
	if o.get("contre_mur", false):
		p = _murs_contre(p, 1.2)
	return p

# Part des hommes perdus quand l'assaut emporte une place sans garnison (tirage dans [0, 1[).
# L'ancien jeu tire une fois par régiment : appeler la règle pour chaque régiment.
static func pertes_assaut_vide(taille: int, tirage: float) -> float:
	return PERTES_ASSAUT_VIDE[taille] * (0.7 + tirage * 0.6)

# ---- Places : travaux ----

static func _jours_lignes(jours: float, regiments: int, poliorcete: bool) -> int:
	return maxi(1, int(roundf(jours * (0.65 if poliorcete else 1.0) * (1.4 if regiments < 6 else 1.0))))

static func _jours_genie(jours: float, regiments: int, ingenieur: bool) -> int:
	return maxi(1, int(roundf(jours * (1.5 if regiments < 4 else 1.0) * (0.7 if ingenieur else 1.0))))

static func duree_lignes(travaux: String, regiments: int, poliorcete := false) -> int:
	return _jours_lignes(LIGNES_JOURS[travaux], regiments, poliorcete)

static func duree_mine(taille: int, regiments: int, poliorcete := false) -> int:
	return _jours_lignes(MINE_JOURS[taille], regiments, poliorcete)

static func chantier_machine(machine: String, regiments: int, poliorcete := false, ingenieur := false) -> Dictionary:
	var m: Dictionary = MACHINES[machine]
	return {"jours": _jours_genie(_jours_lignes(m["jours"], regiments, poliorcete), regiments, ingenieur),
		"materiel": m["materiel"]}

# Mine à terme : une contre-mine prête la trouve trois fois sur quatre (tirage1), sinon
# la garnison la trouve trois fois sur dix (tirage2), sinon brèche et siège avancé d'un quart.
static func mine(jours: float, besoin: float, contre_mine: bool, garnison_presente: bool,
		tirage1: float, tirage2: float) -> Dictionary:
	if contre_mine and tirage1 < 0.75:
		return {"issue": "effondree", "jours": jours, "breche": false}
	if garnison_presente and tirage2 < 0.3:
		return {"issue": "contre_minee", "jours": jours, "breche": false}
	return {"issue": "breche", "jours": jours + besoin * 0.25, "breche": true}

# ---- Sort de la ville ----

# o : dedans (la garnison demande à partir), ecrasant (assiégeants trois fois plus forts),
# port, blocus, breche, contrevallation.
static func chance_de_reddition(jours: float, besoin: float, o: Dictionary) -> float:
	var f := jours / besoin
	var p: float
	if o.get("dedans", false):
		p = 0.45 + 0.45 * f
	else:
		p = 0.12 + 0.6 * f + (0.15 if o.get("ecrasant", false) else 0.0) \
			- (0.2 if o.get("port", false) and not o.get("blocus", false) else 0.0) \
			+ (0.15 if o.get("breche", false) else 0.0) + (0.08 if o.get("contrevallation", false) else 0.0)
	return clampf(p, 0.05, 0.95)

static func butin(taille: int) -> Dictionary:
	return {"or": BUTIN[taille], "moral": MORAL_PILLAGE}

# ---- Forts bâtis par une armée ----

# Coût du chantier d'un fort de niveau 1 à 3, depuis un fort existant (0 : à neuf).
static func chantier_fort(niveau: int, depuis: int, regiments: int, ingenieur := false) -> Dictionary:
	var k: Dictionary = FORTS[niveau]
	var p: Dictionary = FORTS[depuis] if depuis > 0 else {"jours": 0, "materiel": 0, "or": 0}
	return {"jours": _jours_genie(k["jours"] - roundf(p["jours"] * 0.5), regiments, ingenieur),
		"materiel": maxi(0, k["materiel"] - int(roundf(p["materiel"] * 0.6))),
		"or": maxi(0, k["or"] - int(roundf(p["or"] * 0.6)))}
