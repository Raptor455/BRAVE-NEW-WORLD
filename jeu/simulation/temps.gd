extends RefCounted

# Domaine « temps » : calendrier de la campagne et pas de temps.
# Cahier : docs/regles/temps.md ; références : tests/references/temps.json.
#
# Le temps est un seul nombre, le jour, qui part de 0 (1er mars 1607) et
# avance par pas fixes de 1/64 de jour. L'année compte douze mois de trente
# jours. Tout le reste (date, saison, relevé quotidien, clôture du mois)
# s'en déduit. Fonctions pures et statiques : ni nœud, ni état caché.

const AN_DEPART := 1607
const JOURS_PAR_MOIS := 30
const MOIS_PAR_AN := 12
const JOURS_PAR_AN := JOURS_PAR_MOIS * MOIS_PAR_AN
const MOIS_DEPART := 2                 # le jour 0 tombe en mars (0 = janvier)
const PAS_PAR_JOUR := 64               # pas fixes de la simulation, comme la V250
const SECONDES_PAR_JOUR := 18          # temps réel d'un jour à la vitesse 1 (DAY_S)
const AN_FIN := 1815                   # fin du plan ; aucune règle de fin ici

# Textes visibles, regroupés pour la traduction.
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
	"août", "septembre", "octobre", "novembre", "décembre"]
const SAISONS := ["Printemps", "Été", "Automne", "Hiver"]
const PREMIER := "1er"

# Saison opposée au sud de l'équateur.
const SAISON_INVERSE := {"Printemps": "Automne", "Été": "Hiver", "Automne": "Printemps", "Hiver": "Été"}

# Jour (réel) correspondant à un nombre de pas depuis le départ. Exact :
# 1/64 s'écrit sans arrondi en virgule flottante.
static func jour_du_pas(pas_ecoules: int) -> float:
	return float(pas_ecoules) / PAS_PAR_JOUR

# Calendrier d'un jour : {jour_du_mois 1-30, mois 1-12, annee, saison}.
# Le jour fractionnaire compte pour le jour commencé.
static func calendrier(jour: float) -> Dictionary:
	var j := floori(jour)
	var m := floori(float(j) / JOURS_PAR_MOIS) + MOIS_DEPART
	var mois := posmod(m, MOIS_PAR_AN)
	return {
		"jour_du_mois": posmod(j, JOURS_PAR_MOIS) + 1,
		"mois": mois + 1,
		"annee": AN_DEPART + floori(float(m) / MOIS_PAR_AN),
		"saison": saison_du_mois(mois + 1),
	}

# Mois du jour, de 0 (janvier) à 11 : calendrier(jour).mois - 1, sans construire la fiche.
static func mois_de(jour: float) -> int:
	return posmod(floori(float(floori(jour)) / JOURS_PAR_MOIS) + MOIS_DEPART, MOIS_PAR_AN)

# Saison du calendrier (hémisphère nord) pour un mois de 1 à 12.
# Mars à mai, juin à août, septembre à novembre, décembre à février.
static func saison_du_mois(mois: int) -> String:
	return SAISONS[floori(float(posmod(mois - 3, MOIS_PAR_AN)) / 3)]

static func saison_du_jour(jour: float) -> String:
	return calendrier(jour).saison

# Saison vécue sur place : opposée au sud de l'équateur (latitude < 0).
static func saison_locale(saison_calendrier: String, latitude: float) -> String:
	return SAISON_INVERSE[saison_calendrier] if latitude < 0.0 else saison_calendrier

# « 1er mars 1607 », « 2 mars 1607 »…
static func texte_date(jour: float) -> String:
	var c := calendrier(jour)
	var quantieme := PREMIER if c.jour_du_mois == 1 else str(c.jour_du_mois)
	return "%s %s %d" % [quantieme, MOIS[c.mois - 1], c.annee]

# Un pas de « duree » jours à partir de « jour ». Rend le nouveau jour, les
# jours entiers franchis (relevé quotidien de chacun, dans l'ordre) et parmi
# eux ceux qui closent un mois (multiples de 30, après le relevé du jour).
# Contrairement à l'ancien jeu, aucun jour franchi n'est sauté.
static func avancer(jour: float, duree: float) -> Dictionary:
	var apres := jour + duree
	var quotidiens: Array[int] = []
	var clotures: Array[int] = []
	for d in range(floori(jour) + 1, floori(apres) + 1):
		quotidiens.append(d)
		if d % JOURS_PAR_MOIS == 0:
			clotures.append(d)
	return {"jour": apres, "quotidiens": quotidiens, "clotures": clotures}

# --- Branchement dans la partie : état dans monde.etat["temps"] ---
# {jour: réel, nouveau_jour: bool, nouveau_mois: bool}. Le temps joue en
# premier à chaque pas : les autres domaines lisent, pendant le même pas,
# la date déjà avancée et savoir si un jour ou un mois commence.
# etat.temps.jour fait foi pour la date ; monde.tick n'est qu'un compteur de pas
# (les deux coïncident tant qu'aucune règle ne saute de date).

static func preparer(monde) -> void:
	monde.etat["temps"] = {"jour": 0.0, "nouveau_jour": false, "nouveau_mois": false}

# Refuse une sauvegarde dont l'état du temps est incomplet ou mal typé.
static func verifier_donnees(monde) -> String:
	var t = monde.etat.get("temps")
	if not (t is Dictionary and t.get("jour") is float and t.get("nouveau_jour") is bool
			and t.get("nouveau_mois") is bool):
		return "Sauvegarde sans date lisible (état du temps)"
	return ""

static func pas(monde) -> void:
	# Comme avancer(t.jour, 1/64), sans construire les listes : ce pas revient 64 fois par jour.
	var t: Dictionary = monde.etat["temps"]
	var avant: float = t.jour
	var apres := avant + 1.0 / PAS_PAR_JOUR
	var mois := false
	for d in range(floori(avant) + 1, floori(apres) + 1):
		mois = mois or d % JOURS_PAR_MOIS == 0
	t.jour = apres
	t.nouveau_jour = floori(apres) > floori(avant)
	t.nouveau_mois = mois

# Fonctions lues par les autres domaines et par l'affichage.
static func jour(monde) -> float:
	return monde.etat["temps"].jour

static func date_texte(monde) -> String:
	return texte_date(jour(monde))

static func saison(monde) -> String:
	return saison_du_jour(jour(monde))

# Vrai pendant le pas où un jour entier est franchi (relevé quotidien).
static func nouveau_jour(monde) -> bool:
	return monde.etat["temps"].nouveau_jour

# Vrai pendant le pas qui ouvre un mois (clôture mensuelle, après le relevé).
static func nouveau_mois(monde) -> bool:
	return monde.etat["temps"].nouveau_mois

# Fin du plan atteinte (après décembre 1815). Notée seulement : la règle de
# fin de partie relève des buts.
static func fin_du_plan(monde) -> bool:
	return calendrier(jour(monde)).annee > AN_FIN
