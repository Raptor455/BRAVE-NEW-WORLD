extends RefCounted

# Domaine « ravitaillement » : vivres des armées, usure des hommes, dépôts et villages.
# Son état vit dans monde.etat["ravitaillement"] (dictionnaire sauvegardé avec la partie).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Temps 1 : règles pures, sans état, recopiées de l'ancien jeu (blocs 012, 020, 032, 033, 173)
# et prouvées par jeu/tests/references/ravitaillement.json. Cahier : docs/regles/ravitaillement.md.
# Une ration nourrit un régiment un jour. Saisons : "Printemps", "Été", "Automne", "Hiver".

# ---- Constantes ----
const JOURS_DE_VIVRES := 20          # jours de vivres portés par régiment
const COEF_BAGAGES := 1.75           # capacité multipliée avec les bagages
const CONVOI_KM_JOUR := 18           # vitesse d'un convoi
const CONVOI_CHARGE := 250           # rations au plus par convoi
const LIGNE_KM := 260                # portée d'une ligne de ravitaillement
const PART_FOURRAGE := 0.7           # on fourrage en passant sous 70 % des vivres
const SEUIL_DISSOLUTION := 0.1       # un régiment sous 10 % de son effectif plein est dissous

# Situations d'une armée pour la journée.
const DEHORS := "dehors"             # hors de ses terres, ni garnison ni mer
const CHEZ_SOI := "chez_soi"
const GARNISON := "garnison"
const PAR_MER := "par_mer"           # port ami non bloqué à 60 km, ou flotte amie chargée à 25 km

# Vivres mangés par jour selon le tronçon en cours (1 ailleurs, et à l'arrêt).
const VIVRES_PAR_ROUTE := {"via": 0.7, "route": 0.85}

# Train de campagne (gouvernement de 1607) : ration et frais.
const TRAINS := {
	"rapide": {"ration": 1.25, "frais": 0},
	"normal": {"ration": 1.0, "frais": 1},
	"reserve": {"ration": 0.72, "frais": 2},
}

const VILLAGES := {
	"ferme": {"capacite": 25, "butin": 3, "revenu": 0.4},
	"village": {"capacite": 60, "butin": 6, "revenu": 0.8},
	"bourg": {"capacite": 160, "butin": 16, "revenu": 2},
}
const REPOUSSE_SAISON := {"Printemps": 1.0, "Été": 2.0, "Automne": 1.2, "Hiver": 0.3}
const DEPOT_SAISON := {"Printemps": 1.0, "Été": 1.4, "Automne": 1.1, "Hiver": 0.5}
const SAISON_INVERSE := {"Printemps": "Automne", "Été": "Hiver", "Automne": "Printemps", "Hiver": "Été"}

# Textes visibles du domaine, regroupés pour la traduction.
const TEXTES := {
	"affamee": "%s n'a plus de vivres : l'armée fond. Fourragez, pillez ou rentrez sur vos terres.",
	"dissoute": "%s s'est dissoute.",
	"jours_de_vivres": "%d jours de vivres",
	"ration": "Vivres : 1 ration par régiment et par jour, × 1,45 l'hiver",
	"trains": {"rapide": "Train allégé", "normal": "Train ordinaire", "reserve": "Magasins mobiles"},
	"villages": {"ferme": "Domaine", "village": "Village", "bourg": "Bourg"},
}

# ---- Contrat du domaine (branchement au temps 2) ----

static func preparer(monde) -> void:
	monde.etat["ravitaillement"] = {}

static func pas(_monde) -> void:
	pass

# ---- 1. Vivres portés ----

static func capacite(regiments: int, bagages: bool) -> float:
	return regiments * JOURS_DE_VIVRES * (COEF_BAGAGES if bagages else 1.0)

static func jours_de_vivres(regiments: int, vivres: float) -> int:
	if regiments <= 0:
		return 0
	return int(floor(vivres / regiments))

# ---- 2. Consommation d'un jour ----

# Saison vécue par l'armée : inversée dans l'hémisphère sud.
static func saison_locale(saison: String, latitude: float) -> String:
	return SAISON_INVERSE[saison] if latitude < 0.0 else saison

# Multiplicateur de la consommation hors de ses terres, selon le train et la saison locale.
static func ration_de_campagne(train: String, saison_locale_: String) -> float:
	return (1.45 if saison_locale_ == "Hiver" else 1.0) * float(TRAINS[train]["ration"])

# Vivres après un jour. route : type du tronçon en cours, "" à l'arrêt.
# village : le plus proche à 5 km et non ruiné, {} sinon ; {"vivres", "relation" ("soi", "neutre", "hostile")}.
# Rend {"vivres", "village" (réserve restante, ou null), "pris", "affamee"}.
static func consommation_jour(regiments: int, bagages: bool, vivres: float, situation: String,
		route := "", village := {}, ration := 1.0) -> Dictionary:
	var maxi := capacite(regiments, bagages)
	var reserve = village.get("vivres", null)
	var pris := 0.0
	if situation == CHEZ_SOI or situation == GARNISON:
		vivres = minf(maxi, vivres + regiments * 4)
	elif situation == PAR_MER:
		vivres = minf(maxi, vivres + regiments * 1.5)
	else:
		vivres -= regiments * float(VIVRES_PAR_ROUTE.get(route, 1.0)) * ration
		if vivres < maxi * PART_FOURRAGE and not village.is_empty() and village["relation"] != "soi":
			var voulu := regiments * (3.0 if route == "chemin" else 1.5)
			pris = maxf(0.0, minf(minf(reserve, voulu), maxi - vivres))
			reserve -= pris
			vivres += pris
	var affamee := vivres <= 0.0
	if affamee:
		vivres = 0.0
	return {"vivres": minf(maxi, vivres), "village": reserve, "pris": pris, "affamee": affamee}

# ---- 3. Frais du train, payés à la clôture du mois ----

static func frais_de_train(regiments_dehors: int, dont_en_hiver: int, train: String, loi_d_intendance: bool) -> int:
	var brut := ceili((regiments_dehors + dont_en_hiver * 2) / 5.0)
	return ceili(brut * int(TRAINS[train]["frais"]) * (0.5 if loi_d_intendance else 1.0))

# ---- 4. Usure d'un jour ----

# Hommes d'un régiment après un jour (avant le multiplicateur d'usure).
# L'ancien jeu passe ici la saison du calendrier, pas la saison locale (choix à revoir au temps 2),
# et saute les armées fixes de départ (garnisons de scénario) : c'est à l'appelant de les écarter.
static func usure_jour(hommes: float, plein: float, chez_soi: bool, en_marche: bool, garnison: bool,
		par_mer: bool, nourrie: bool, col: bool, saison: String, terrain: String) -> float:
	if chez_soi and not en_marche:
		hommes = minf(plein, hommes + plein * (0.012 if garnison else 0.006))
	elif not chez_soi:
		var taux := 0.0012 * (2.5 if saison == "Hiver" else 1.0) * (2.0 if terrain == "desert" else 1.0)
		if par_mer:
			taux *= 0.4
		taux *= 0.6 if nourrie else 5.0
		if col:
			taux += 0.012 if saison == "Hiver" else 0.003
		hommes -= hommes * taux
	return maxf(0.0, hommes)

# Coefficient appliqué aux pertes du jour. allure : "norm", "force" ou "prud".
static func multiplicateur_usure(en_marche: bool, allure: String, camp_pret: bool, fatigue: float, endurci: bool) -> float:
	var k := 1.0
	if endurci:
		k *= 0.65
	if en_marche:
		if allure == "force":
			k *= 1.5
		elif allure == "prud":
			k *= 0.8
	if camp_pret:
		k *= 0.7
	return k * (1.0 + fatigue / 200.0)

static func dissous(hommes: float, plein: float) -> bool:
	return hommes < plein * SEUIL_DISSOLUTION

# ---- 5. Dépôts ----

static func depot_capacite(taille: int) -> float:
	return 200.0 + 200.0 * taille

static func depot_production(taille: int, saison: String) -> float:
	return (2.0 + taille * 2.0) * float(DEPOT_SAISON[saison])

# ---- 6. Villages ----

static func village_capacite(type: String) -> float:
	return float(VILLAGES[type]["capacite"])

static func village_reserve_de_depart(type: String) -> float:
	return village_capacite(type) * 0.8

static func village_repousse(type: String, vivres: float, saison: String) -> float:
	var cap := village_capacite(type)
	return minf(cap, vivres + cap / 100.0 * float(REPOUSSE_SAISON[saison]))

# Achat au village : 1 or les 10 rations, arrondi au-dessus ; refusé si le trésor ne suffit pas.
static func achat_au_village(reserve: float, manque: float, tresor: float) -> Dictionary:
	var recus := minf(reserve, manque)
	var cout := ceili(recus / 10.0)
	if recus < 1.0 or tresor < cout:
		return {"cout": 0, "vivres_recus": 0.0, "tresor": tresor}
	return {"cout": cout, "vivres_recus": recus, "tresor": tresor - cout}
