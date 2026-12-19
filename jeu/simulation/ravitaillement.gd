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

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Marche = preload("res://simulation/marche.gd")
const Intendance = preload("res://simulation/intendance.gd")

# ---- Constantes ----
const JOURS_DE_VIVRES := 20          # jours de vivres portés par régiment
const COEF_BAGAGES := 1.75           # capacité multipliée avec les bagages
const CONVOI_KM_JOUR := 18           # vitesse d'un convoi
const CONVOI_CHARGE := 250           # rations au plus par convoi
const LIGNE_KM := 260                # portée d'une ligne de ravitaillement
const PART_RENDUE_PAR_LIGNE := 0.4  # une ligne ouverte rend 40 % des pertes d'usure du jour
const PART_FOURRAGE := 0.7           # on fourrage en passant sous 70 % des vivres
const REGAIN_CHEZ_SOI := 0.006       # part de l'effectif plein regagnée par jour au repos chez soi
const REGAIN_GARNISON := 0.012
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
	"deja_bagages": "L'armée a déjà ses bagages",
	"deja_sans_bagages": "L'armée a déjà laissé ses bagages",
	"ration": "Vivres : 1 ration par régiment et par jour, × 1,45 l'hiver",
	"trains": {"rapide": "Train allégé", "normal": "Train ordinaire", "reserve": "Magasins mobiles"},
	"villages": {"ferme": "Domaine", "village": "Village", "bourg": "Bourg"},
}

# ---- Temps 2 : état de la partie ----
#
# monde.etat["ravitaillement"] (nombres, textes et booléens seulement) :
#   armees  id -> {vivres, bagages, affamee, pertes}
#           vivres en rations ; pertes = hommes perdus d'usure au dernier relevé.
#           Une armée inconnue (nouvelle levée) part pleine au relevé suivant.
# Tout se joue au relevé quotidien (Temps.nouveau_jour), après les troupes.

static func preparer(monde) -> void:
	monde.etat["ravitaillement"] = {"armees": {}}
	for id in Troupes.armees(monde):
		_fiche(monde, id)

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var fiches := _fiches(monde)
	for id in fiches.keys():
		if Troupes.armee(monde, id).is_empty():
			fiches.erase(id)
	if Temps.nouveau_mois(monde):
		Intendance.mensuel(monde)   # ravitaillements préparés au Gouvernement
	var saison := Temps.saison(monde)
	for id in Troupes.armees(monde).keys():
		_journee(monde, id, saison)

# Nouvelle armée : elle part pleine (sinon elle l'est au relevé suivant).
static func preparer_armee(monde, id: String) -> void:
	_fiche(monde, id)

# Fiches de toutes les armées (tolère une partie sauvegardée avant ce branchement).
static func _fiches(monde) -> Dictionary:
	var e: Dictionary = monde.etat.get_or_add("ravitaillement", {})
	return e.get_or_add("armees", {})

# Fiche lue sans rien écrire : une armée sans fiche se lit pleine, avec bagages.
static func _lire(monde, id: String) -> Dictionary:
	var f: Dictionary = monde.etat.get("ravitaillement", {}).get("armees", {}).get(id, {})
	if not f.is_empty():
		return f
	var n: int = Troupes.armee(monde, id).get("regiments", []).size()
	return {"vivres": capacite(n, true), "bagages": true, "affamee": false, "pertes": 0.0}

# Fiche de vivres d'une armée, créée pleine si elle manque (seulement depuis pas et les ordres).
static func _fiche(monde, id: String) -> Dictionary:
	var fiches := _fiches(monde)
	if not fiches.has(id):
		var n: int = Troupes.armee(monde, id).get("regiments", []).size()
		fiches[id] = {"vivres": capacite(n, true), "bagages": true, "affamee": false, "pertes": 0.0}
	return fiches[id]

static func _journee(monde, id: String, saison: String) -> void:
	var a := Troupes.armee(monde, id)
	var f := _fiche(monde, id)
	var n: int = a["regiments"].size()
	var s := _situation(monde, a, id)
	var locale := saison_locale(saison, s["latitude"])
	var ration := Couronne.vivres(_train(monde, a["camp"]), locale == "Hiver")
	var r := consommation_jour(n, f["bagages"], f["vivres"], s["situation"], s["route"], {}, ration)
	f["vivres"] = r["vivres"]
	f["affamee"] = r["affamee"]
	# Au repos chez soi : les hommes rejoignent (0,6 % de l'effectif plein par jour, 1,2 % en garnison).
	var chez_soi: bool = s["situation"] == CHEZ_SOI or s["situation"] == GARNISON
	f["pertes"] = 0.0
	if chez_soi:
		if not s["en_marche"]:
			Troupes.regagner(monde, id, REGAIN_GARNISON if s["situation"] == GARNISON else REGAIN_CHEZ_SOI)
		return
	# Usure : la saison du calendrier, comme l'ancien jeu (bloc 020).
	var hommes := Troupes.effectif(monde, id)
	var reste := usure_jour(hommes, hommes, false, s["en_marche"], false, s["situation"] == PAR_MER,
		not r["affamee"], s["col"], saison, s["terrain"])
	var pertes := maxf(0.0, hommes - reste) * multiplicateur_usure(s["en_marche"], s["allure"], false, s["fatigue"], false)
	if _ligne_ouverte(monde, id):
		pertes *= 1.0 - PART_RENDUE_PAR_LIGNE
	f["pertes"] = pertes
	if pertes > 0.0:
		Troupes.pertes(monde, id, pertes)
		if Troupes.armee(monde, id).is_empty():
			_fiches(monde).erase(id)

# Où en est l'armée, vu des autres domaines. La marche donne la position, le tronçon
# en cours, la fatigue et l'allure ; en route, l'armée est chez elle si le dernier lieu
# franchi est à son camp (en attendant le contrôle des provinces). Une armée de place
# est en garnison. La mer et le camp fortifié viendront avec leurs domaines.
static func _situation(monde, a: Dictionary, id := "") -> Dictionary:
	var m := Marche.armee(monde, id) if id != "" else {}
	var lieu: String = a.get("lieu", "")
	if not m.is_empty():
		lieu = Marche.lieu(monde, id)
		if lieu == "":
			lieu = Marche.dernier_lieu(monde, id)
	var situation := DEHORS
	if a.get("place", false) or (id != "" and Troupes.Garnison.en_garnison(monde, id)):
		situation = GARNISON
	elif Troupes.maitre(monde, lieu) == a["camp"]:
		situation = CHEZ_SOI
	var latitude := float(Carte.lieu(lieu).get("lat", 45.0))
	var pos := Marche.position(monde, id) if id != "" else []
	if pos.size() == 2:
		latitude = float(Carte.lon_lat(pos[0], pos[1])[1])
	var etapes: Array = m.get("etapes", [])
	var route := String(etapes[0].get("type", "")) if not etapes.is_empty() else ""
	return {"situation": situation, "latitude": latitude, "en_marche": not etapes.is_empty(),
		"route": route, "col": route == "col", "terrain": "plaine",
		"allure": "force" if m.get("allure", "") == "forcee" else "norm", "fatigue": float(m.get("fatigue", 0.0))}

# Train de campagne du camp, signé au Gouvernement (couronne.gd) ; "" pour une
# compagnie ou une puissance sans gouvernement.
static func _train(monde, camp: String) -> String:
	if not monde.etat.has("couronne"):
		return ""
	return String(Couronne.royaume(monde, camp).get("train", ""))

# Ligne de ravitaillement ouverte au relevé de la veille (domaine « lignes », qui joue
# après celui-ci). Appel protégé tant que lignes.gd n'a pas sa fonction.
static func _ligne_ouverte(monde, id: String) -> bool:
	var lignes = load("res://simulation/lignes.gd")
	return lignes != null and lignes.has_method("ligne_ouverte") and bool(lignes.call("ligne_ouverte", monde, id))

# ---- Écrit par les autres domaines ----

# Vivres livrés (ligne, convoi) : ajoutés dans la limite de la capacité.
# Rend les rations réellement prises ; le reste demeure chez l'expéditeur.
static func recevoir(monde, id: String, rations: float) -> float:
	var a := Troupes.armee(monde, id)
	if a.is_empty() or rations <= 0.0:
		return 0.0
	var f := _fiche(monde, id)
	var pris := clampf(capacite(a["regiments"].size(), f["bagages"]) - float(f["vivres"]), 0.0, rations)
	f["vivres"] = float(f["vivres"]) + pris
	return pris

# Vivres déposés ailleurs (grenier du camp) : retirés des vivres portés.
static func retirer(monde, id: String, rations: float) -> void:
	if Troupes.armee(monde, id).is_empty() or rations <= 0.0:
		return
	var f := _fiche(monde, id)
	f["vivres"] = maxf(0.0, float(f["vivres"]) - rations)

# ---- Lu par les autres domaines et l'affichage ----

static func vivres(monde, id: String) -> float:
	return float(_lire(monde, id)["vivres"]) if not Troupes.armee(monde, id).is_empty() else 0.0

static func jours(monde, id: String) -> int:
	return jours_de_vivres(Troupes.armee(monde, id).get("regiments", []).size(), vivres(monde, id))

# Lu par les troupes (moral, mutinerie) : l'armée n'avait plus de vivres au dernier relevé.
static func affamee(monde, id: String) -> bool:
	return bool(_lire(monde, id)["affamee"])

# Hommes perdus d'usure au dernier relevé (moral : pertes du jour).
static func pertes_du_jour(monde, id: String) -> float:
	return float(_lire(monde, id)["pertes"])

static func bagages(monde, id: String) -> bool:
	return bool(_lire(monde, id)["bagages"])

# Pour l'écran Compagnie : jours de vivres de toutes les armées de la compagnie id.
static func vue_compagnie(monde, id: String) -> Dictionary:
	var rations := 0.0
	var regiments := 0
	for a_id in Troupes.armees(monde):
		if Troupes.armee(monde, a_id)["camp"] != id:
			continue
		rations += vivres(monde, a_id)
		regiments += Troupes.armee(monde, a_id)["regiments"].size()
	if regiments == 0:
		return {}
	return {"vivres": jours_de_vivres(regiments, rations)}

# Ordre « bagages » : prendre ou laisser le train de bagages. Sans bagages, l'armée
# porte 20 jours au lieu de 35 ; les vivres en trop sont laissés sur place.
static func changer_bagages(monde, id: String, avec: bool) -> void:
	var f := _fiche(monde, id)
	f["bagages"] = avec
	f["vivres"] = minf(f["vivres"], capacite(Troupes.armee(monde, id)["regiments"].size(), avec))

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
