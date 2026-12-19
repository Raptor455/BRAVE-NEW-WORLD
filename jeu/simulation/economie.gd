extends RefCounted

# Domaine « economie » de la simulation. Ce fichier appartient au chantier du
# même nom (voir STUDIO/CHANTIERS.md). Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Règles pures (plus bas) : prouvées par jeu/tests/references/economie.json
# (cahier docs/regles/economie.md). Chaque puissance a un trésor ; une fois par
# mois ses villes rapportent, ses troupes et généraux coûtent.
# L'impôt monte le revenu et baisse l'ordre public, qui fait varier le revenu.
#
# monde.etat["economie"] (textes, nombres, booléens, listes seulement) :
#   tresors  camp -> or (puissances au départ ; une compagnie y entre à son premier encaissement)
#   impots   puissance -> "bas", "norm" ou "haut"
#   ordre    lieu -> ordre public (0 à 100) des villes tenues par une puissance
#   maitres  lieu -> maître noté à la dernière clôture (pour voir les conquêtes)
#   conquetes lieu -> jour de la conquête
#   revoltes lieu -> jour de la dernière révolte (la ville ne rapporte rien pendant un mois)
#   mouvements camp -> {entrees, sorties} hors budget du mois en cours (payer, encaisser)
#   comptes  camp -> {recettes, depenses, solde, entrees, sorties} du dernier mois clos
#   avis     [{jour, camp, texte}] derniers messages
#
# Branché : clôture le jour où le temps ouvre un mois. Impôt et ordre public
# pour toutes les puissances (une seule règle, cahier « À trancher » 1).
# Pas encore lus : position des armées (marche), guerres (diplomatie), flottes (mer),
# bâtiments, blocus, razzias. Sans eux : « troupes en ville » = armée à soi dont le lieu
# est la ville, et aucun ennemi tout près.

const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Provinces = preload("res://simulation/couronne_provinces.gd")
const Tresor = preload("res://simulation/couronne_tresor.gd")
const Batiments = preload("res://simulation/couronne_batiments.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marches = preload("res://simulation/couronne_marches.gd")
const Depart = preload("res://simulation/depart.gd")

const AVIS_MAX := 50
const ORDRE_APRES_CONQUETE := 35

static func preparer(monde) -> void:
	var e := {"tresors": {}, "impots": {}, "ordre": {}, "maitres": {}, "conquetes": {},
		"revoltes": {}, "mouvements": {}, "comptes": {}, "avis": []}
	var p: Dictionary = Donnees.lire("puissances")["puissances"]
	for camp in p:
		e["tresors"][camp] = float(p[camp]["tresor"])
		e["impots"][camp] = IMPOT_PAR_DEFAUT
	monde.etat["economie"] = e
	for id in _villes(monde):
		e["maitres"][id] = maitre(monde, id)
		if p.has(e["maitres"][id]):
			e["ordre"][id] = ordre_cible(_situation_ordre(monde, id))

static func pas(monde) -> void:
	if Temps.nouveau_jour(monde):
		_conquetes_du_jour(monde)
	if Temps.nouveau_mois(monde):
		cloture_du_mois(monde)

# ---- Fonctions lues par les autres domaines et par l'affichage ----

static func caisse(monde, camp: String) -> float:
	return float(monde.etat["economie"]["tresors"].get(camp, 0.0))

# Prélève montant si la caisse le permet ; sinon ne prend rien et rend faux.
static func payer(monde, camp: String, montant: float) -> bool:
	if montant < 0.0 or caisse(monde, camp) < montant:
		return false
	monde.etat["economie"]["tresors"][camp] = caisse(monde, camp) - montant
	_mouvement(monde, camp, "sorties", montant)
	return true

static func encaisser(monde, camp: String, montant: float) -> void:
	if montant > 0.0:
		monde.etat["economie"]["tresors"][camp] = caisse(monde, camp) + montant
		_mouvement(monde, camp, "entrees", montant)

# Tout or hors budget est compté dans les comptes du mois (cahier, « À trancher » 4).
static func _mouvement(monde, camp: String, sens: String, montant: float) -> void:
	var m: Dictionary = monde.etat["economie"]["mouvements"]
	if not m.has(camp):
		m[camp] = {"entrees": 0.0, "sorties": 0.0}
	m[camp][sens] = float(m[camp][sens]) + montant

static func impot(monde, camp: String) -> String:
	return String(monde.etat["economie"]["impots"].get(camp, IMPOT_PAR_DEFAUT))

static func fixer_impot(monde, camp: String, taux: String) -> void:
	monde.etat["economie"]["impots"][camp] = taux

# Ordre public d'une ville tenue par une puissance, -1 sinon.
static func ordre(monde, lieu: String) -> int:
	return int(monde.etat["economie"]["ordre"].get(lieu, -1))

static func puissance(camp: String) -> bool:
	return Donnees.lire("puissances")["puissances"].has(camp)

# Recettes et dépenses du mois en cours, telles que la clôture les comptera.
static func budget(monde, camp: String) -> Dictionary:
	if not puissance(camp):
		return {"recettes": 0, "depenses": 0, "solde": 0}
	var revenus := []
	for id in _lieux_de(monde, camp):
		if _est_ville(id):
			var sr := _situation_revenu(monde, id, camp)
			var r := revenu_de_ville(sr)
			# Fiscalité locale et comptoir de la couronne (couronne_tresor.gd).
			r = Tresor.recette_locale(r, _profil_local(monde, id, camp), not (sr.get("bloquee", false)
				or sr.get("razziee", false) or not monde.DOMAINES["sieges"].siege(monde, id).is_empty()))
			r = Marches.revenu_apres_penurie(r, _penurie(monde, id, camp), camp)
			revenus.append(r * part_versee(id))
	var armees := []
	var gages := []
	for id in Troupes.armees(monde):
		var a: Dictionary = Troupes.armee(monde, id)
		if a["camp"] != camp:
			continue
		var prix := []
		for r in a["regiments"]:
			prix.append(float(Troupes.Regles.type_de(r["type"])["prix"]))
		armees.append({"prix": prix, "garnison": a["place"] or Troupes.Garnison.en_garnison(monde, id)})
		if String(a.get("general", "")) != "":
			gages.append(gages_du_general(0))
	var mult := float(Donnees.lire("puissances")["puissances"][camp].get("revenu_des_villes", 1.0))
	mult *= Depart.coef_revenus(monde, camp)
	return budget_du_mois(revenus, mult, armees, gages, monde.DOMAINES["mer"].solde_des_flottes(monde, camp))

# Ligne « Or » de l'écran Compagnie (contrat de affichage/ecrans/compagnie_table.gd).
static func vue_compagnie(monde, id: String) -> Dictionary:
	return {"or": caisse(monde, id)}

# Part du revenu d'une ville versée au trésor de sa couronne. Outre-mer (à l'ouest de
# la longitude des Amériques), le quart seulement : le reste paie sur place le
# gouverneur, les presidios et les escortes. L'argent des mines arrive par la flotte
# des Indes, avec le commerce, pas par l'impôt des villes. Écart voulu avec l'ancien
# jeu, où l'Espagne touchait près de 1 300 or par mois dès 1607.
static func part_versee(id: String) -> float:
	var lon := float(Carte.lieu(id).get("lon", 0.0))
	return PART_OUTRE_MER if lon < float(Donnees.lire("marchandises").get("longitude_des_ameriques", -25.0)) else 1.0

static func comptes(monde, camp: String) -> Dictionary:
	return monde.etat["economie"]["comptes"].get(camp, {})

# ---- Clôture du mois ----

# Conquêtes du jour : l'ordre retombe à 35 et la conquête pèse un an.
static func _conquetes_du_jour(monde) -> void:
	var e: Dictionary = monde.etat["economie"]
	var maitres: Dictionary = e["maitres"]
	for id in _villes(monde):
		var m := maitre(monde, id)
		if m == maitres.get(id, m):
			continue
		maitres[id] = m
		e["conquetes"][id] = int(Temps.jour(monde))
		e["revoltes"].erase(id)
		if puissance(m):
			e["ordre"][id] = ORDRE_APRES_CONQUETE
		else:
			e["ordre"].erase(id)

static func cloture_du_mois(monde) -> void:
	var e: Dictionary = monde.etat["economie"]
	var garnies := _villes_garnies(monde)
	# Ordre public, troubles et révoltes, ville par ville dans l'ordre des données.
	for id in _villes(monde):
		var m := maitre(monde, id)
		if not puissance(m):
			continue
		var s := _situation_ordre(monde, id, garnies)
		var o := ordre_du_mois(e["ordre"].get(id), ordre_cible(s))
		e["ordre"][id] = o
		if o < SEUIL_TROUBLES and not s["troupes_proches"]:
			var nom := String(Carte.lieu(id).get("nom", id))
			if troubles(o, int(Carte.lieu(id).get("taille", 0)), false, monde.hasard.reel()):
				_avis(monde, m, TEXTES["troubles"] % nom)
			if o < SEUIL_REVOLTE and revolte(o, false, monde.hasard.reel()):
				_revolte(monde, id, m, nom)
	# Budget et trésor de chaque puissance.
	for camp in Donnees.lire("puissances")["puissances"]:
		var b := budget(monde, camp)
		var c := cloture_du_tresor(caisse(monde, camp), b["recettes"], b["depenses"])
		e["tresors"][camp] = c["tresor"]
		var m: Dictionary = e["mouvements"].get(camp, {"entrees": 0.0, "sorties": 0.0})
		e["comptes"][camp] = {"recettes": b["recettes"], "depenses": b["depenses"], "solde": b["solde"],
			"entrees": m["entrees"], "sorties": m["sorties"]}
		if c["solde_impayee"]:
			Troupes.solde_impayee(monde, camp)
			_avis(monde, camp, TEXTES["solde_impayee"])
	# Les compagnies n'ont pas de clôture ici : leurs mouvements repartent aussi de zéro.
	e["mouvements"] = {}

# Une ville révoltée revient à son maître de 1607 s'il était autre ; son ordre est
# alors inconnu (compté 60) jusqu'à la clôture suivante, comme dans l'ancien jeu.
# Sinon (ville de 1607 du même maître) elle chasse ses officiers : elle ne rapporte
# rien pendant un mois et son ordre reste où il est. L'ancien jeu la rendait libre,
# mais une ville sans maître n'existe pas encore sur la carte.
# Une ville se soulève sur ordre d'un autre domaine (fin d'une guerre civile).
static func soulever(monde, id: String, camp: String) -> void:
	_revolte(monde, id, camp, String(Carte.lieu(id).get("nom", id)))

static func _revolte(monde, id: String, m: String, nom: String) -> void:
	var e: Dictionary = monde.etat["economie"]
	_avis(monde, m, TEXTES["revolte"] % nom)
	var avant := String(Carte.lieu(id).get("maitre", ""))
	if avant != "" and avant != m and _ceder(monde, id, avant) == "":
		e["maitres"][id] = avant
		e["conquetes"].erase(id)
		e["ordre"].erase(id)
	else:
		e["revoltes"][id] = int(Temps.jour(monde))

# ---- Situation d'une ville, lue dans les autres domaines ----

# Maîtres des lieux : tenus par la carte (fil K, temps 2) quand elle les fournit ;
# d'ici là, ceux de 1607 (lieux.json), et une ville ne change pas de main.
static var _fonctions_de_la_carte := {}

static func _carte_tient(nom: String) -> bool:
	if _fonctions_de_la_carte.is_empty():
		var carte: Script = Carte
		for m in carte.get_script_method_list():
			_fonctions_de_la_carte[m.name] = true
	return _fonctions_de_la_carte.has(nom)

static func maitre(monde, id: String) -> String:
	if _carte_tient("proprietaire"):
		var carte: Script = Carte
		return String(carte.call("proprietaire", monde, id))
	return String(Carte.lieu(id).get("maitre", ""))

static func _lieux_de(monde, camp: String) -> Array:
	var l := []
	for id in _villes(monde):
		if maitre(monde, id) == camp:
			l.append(id)
	return l

static func _ceder(monde, id: String, m: String) -> String:
	if _carte_tient("ceder"):
		var carte: Script = Carte
		return String(carte.call("ceder", monde, id, m))
	return "La carte ne tient pas encore les maîtres des lieux"


static var _liste_des_villes: Array = []

# Les villes qui rapportent, dans l'ordre des données (calculées une fois : données figées).
static var _generation_carte := 0

static func _villes(_monde) -> Array:
	if _generation_carte != Carte.generation():   # une ville est née en cours de partie
		_generation_carte = Carte.generation()
		_liste_des_villes = []
	if _liste_des_villes.is_empty():
		for id in Carte.ids():
			if _est_ville(id):
				_liste_des_villes.append(id)
	return _liste_des_villes

# Les lieux de lieux.json rapportent ; villages amérindiens, sites et localités non.
static func _est_ville(id: String) -> bool:
	var l := Carte.lieu(id)
	return l.get("origine", "") == "lieux" and l.get("genre", "") != "n"

static func _troupes_en_ville(monde, id: String, camp: String, garnies := {}) -> bool:
	if garnies.is_empty():
		garnies = _villes_garnies(monde)
	return garnies.has(camp + "|" + id)

# « camp|lieu » de chaque armée : une seule lecture des troupes par clôture.
static func _villes_garnies(monde) -> Dictionary:
	var g := {"": true}
	for a in Troupes.armees(monde).values():
		g[String(a["camp"]) + "|" + String(a["lieu"])] = true
	return g

static func _situation_ordre(monde, id: String, garnies := {}) -> Dictionary:
	var m := maitre(monde, id)
	var s := {"impot": impot(monde, m), "troupes_proches": _troupes_en_ville(monde, id, m, garnies),
		"tresor_vide": caisse(monde, m) <= 0.0}
	# Greniers et église bâtis (couronne_batiments.gd).
	s["greniers"] = Batiments.niveau(monde, id, "greniers") > 0
	s["eglise"] = Batiments.niveau(monde, id, "temple")
	var e: Dictionary = monde.etat["economie"]
	var penurie := int(_penurie(monde, id, m).get("ordre", 0))
	# Faim, fièvre et soulèvement de la ville (fiche civile du domaine couronne).
	var z = monde.etat.get("couronne", {}).get("villes", {}).get(id)
	if z is Dictionary and z.get("maitre", "") == m:
		penurie += Provinces.malus_d_ordre(z)
	penurie -= Tresor.ordre_local(_profil_local(monde, id, m))
	# Ville qui refuse l'impôt pendant une guerre civile (couronne_maison.gd) : −20.
	var g = monde.etat.get("couronne", {}).get("royaumes", {}).get(m, {}).get("guerre", {})
	if g is Dictionary and id in g.get("villes", []):
		penurie += 20
	if penurie:
		s["penurie"] = penurie
	if e["conquetes"].has(id):
		s["jours_depuis_conquete"] = int(Temps.jour(monde)) - int(e["conquetes"][id])
	return s

# Manque de la ville au dernier règlement des marchés (domaine couronne) :
# {ordre, perte} quand la ville était déjà à ce maître, {} sinon.
# Réglages de la ville par sa couronne (fiscalité, comptoir), {} sinon.
static func _profil_local(monde, id: String, camp: String) -> Dictionary:
	var c = monde.etat.get("couronne", {}).get("tresor", {}).get(camp)
	return c.get("local", {}).get(id, {}) if c is Dictionary else {}

static func _penurie(monde, id: String, camp: String) -> Dictionary:
	var v = monde.etat.get("couronne", {}).get("marches", {}).get("villes", {}).get(id)
	return v if v is Dictionary and v.get("side") == camp else {}

static func _situation_revenu(monde, id: String, camp: String) -> Dictionary:
	var l := Carte.lieu(id)
	var base := revenu_de_base(int(l.get("taille", 0)), bool(l.get("port", false)))
	var r = monde.etat["economie"]["revoltes"].get(id)
	if r != null and int(Temps.jour(monde)) - int(r) < JOURS_PAR_MOIS:
		base = 0
	var v := {"base": base,
		"impot": impot(monde, camp)}
	# Marché et port marchand bâtis (couronne_batiments.gd).
	v["marche"] = Batiments.niveau(monde, id, "marche")
	v["port_amenage"] = Batiments.niveau(monde, id, "port")
	# Blocus et course des flottes ennemies (mer_ordres.gd) : revenu côtier réduit.
	var MerOrdres = monde.DOMAINES["mer"].Ordres
	if bool(l.get("port", false)):
		v["bloquee"] = MerOrdres.bloque(monde, id)
		v["razziee"] = MerOrdres.pille(monde, id)
	var o := ordre(monde, id)
	if o >= 0:
		v["ordre"] = o
	return v

static func _avis(monde, camp: String, texte: String) -> void:
	var a: Array = monde.etat["economie"]["avis"]
	a.append({"jour": int(Temps.jour(monde)), "camp": camp, "texte": texte})
	while a.size() > AVIS_MAX:
		a.pop_front()

# ---- Constantes de la règle ----

# Or par mois selon la taille : 0 village, 1 bourg, 2 ville, 3 capitale.
const REVENU_PAR_TAILLE := [1, 4, 9, 20]
const BONUS_PORT := 2

# Trois taux d'impôt : effet sur le revenu, et sur la cible de l'ordre public.
const IMPOTS := {
	"bas": {"revenu": 0.8, "ordre": 8},
	"norm": {"revenu": 1.0, "ordre": 0},
	"haut": {"revenu": 1.3, "ordre": -12},
}
const IMPOT_PAR_DEFAUT := "norm"

const MARCHE_PAR_NIVEAU := 0.15      # revenu de la ville + 15 % par niveau
const PORT_AMENAGE_PAR_NIVEAU := 2   # or par mois et par niveau, rien si bloquée
const BLOCUS_RETENUE := 2            # le blocus ôte 2 or puis la moitié du reste
const RAZZIA := 0.6
const PART_OUTRE_MER := 0.25         # part du revenu d'une ville d'Amérique versée à la couronne
const ENNEMI_PROCHE_REVENU := 0.7    # armée ennemie à moins de 30 km

const ORDRE_INCONNU := 60
const ORDRE_BASE := 50
const ORDRE_EGLISE := 8              # par niveau
const ORDRE_GRENIERS := 5
const ORDRE_TROUPES := 10            # troupes à soi à moins de 8 km
const ORDRE_CONQUETE := 25           # puis 2 de moins par mois écoulé
const ORDRE_CONQUETE_PAR_MOIS := 2
const ORDRE_TRESOR_VIDE := -10
const ORDRE_ENNEMI := -8             # armée ennemie hors garnison à moins de 40 km
const ORDRE_PAS_MENSUEL := 3
const SEUIL_TROUBLES := 30
const SEUIL_REVOLTE := 12
const CHANCE_REVOLTE := 0.5

# Distances qui comptent pour l'économie, en km.
const KM_TROUPES_EN_VILLE := 8.0
const KM_ENNEMI_REVENU := 30.0
const KM_ENNEMI_ORDRE := 40.0

const MOIS_PAR_AN := 12
const JOURS_PAR_MOIS := 30
const GAGES_GENERAL := 3
const GAGES_PAR_ETOILE := 2
const GAGES_AVIDE := 6

# Textes visibles du domaine, regroupés pour la traduction.
const TEXTES := {
	"impot_bas": "Allégé",
	"impot_norm": "Ordinaire",
	"impot_haut": "Lourd",
	"troubles": "Troubles à %s : l'ordre public s'effondre.",
	"revolte": "Révolte à %s ! La ville chasse ses officiers.",
	"solde_impayee": "La solde n'est pas payée : le moral des armées baisse.",
}

# Arrondi de l'ancien jeu (Math.round) : la moitié va vers le haut, même sous zéro.
static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

# ---- 1. Revenu de base d'une ville ----

static func revenu_de_base(taille: int, port: bool, col := false) -> int:
	if col:
		return 0
	return REVENU_PAR_TAILLE[clampi(taille, 0, 3)] + (BONUS_PORT if port else 0)

# ---- 2. Revenu mensuel d'une ville ----
# v : base (int), bloquee, razziee (bool), pertes_villages (or des villages pillés
# qui en dépendent), marche, port_amenage (niveaux), impot ("" : ville non imposée,
# ni impôt ni ordre), ordre (absent : inconnu, compté 60), ennemi_proche (bool).
static func revenu_de_ville(v: Dictionary) -> int:
	var r: float = v.get("base", 0)
	var bloquee: bool = v.get("bloquee", false)
	if bloquee:
		r = arrondi((r - BLOCUS_RETENUE) * 0.5)
	if v.get("razziee", false):
		r = arrondi(r * RAZZIA)
	r -= arrondi(v.get("pertes_villages", 0.0))
	r = maxf(0.0, r)
	r *= 1.0 + MARCHE_PAR_NIVEAU * v.get("marche", 0)
	if not bloquee:
		r += PORT_AMENAGE_PAR_NIVEAU * v.get("port_amenage", 0)
	var impot: String = v.get("impot", "")
	if impot != "":
		r *= IMPOTS[impot]["revenu"] * effet_de_l_ordre(v.get("ordre", ORDRE_INCONNU))
		if v.get("ennemi_proche", false):
			r *= ENNEMI_PROCHE_REVENU
	return maxi(0, arrondi(r))

# Ordre 0 → × 0,7 ; 50 → × 1 ; 100 → × 1,3.
static func effet_de_l_ordre(ordre: float) -> float:
	return 0.7 + 0.006 * ordre

# ---- 3. Ordre public ----
# c : eglise (niveau), greniers (bool), impot ("" : non imposée, sans effet), troupes_proches (bool),
# jours_depuis_conquete (absent : jamais conquise), tresor_vide, ennemi_proche (bool).
static func ordre_cible(c: Dictionary) -> int:
	var o := ORDRE_BASE
	o += ORDRE_EGLISE * int(c.get("eglise", 0))
	if c.get("greniers", false):
		o += ORDRE_GRENIERS
	o += int(IMPOTS.get(c.get("impot", IMPOT_PAR_DEFAUT), IMPOTS[IMPOT_PAR_DEFAUT])["ordre"])
	if c.get("troupes_proches", false):
		o += ORDRE_TROUPES
	if c.has("jours_depuis_conquete"):
		var mois := int(c["jours_depuis_conquete"]) / JOURS_PAR_MOIS
		o -= maxi(0, ORDRE_CONQUETE - mois * ORDRE_CONQUETE_PAR_MOIS)
	if c.get("tresor_vide", false):
		o += ORDRE_TRESOR_VIDE
	o -= int(c.get("penurie", 0))
	if c.get("ennemi_proche", false):
		o += ORDRE_ENNEMI
	return clampi(o, 0, 100)

# Chaque mois, l'ordre va vers sa cible de 3 points au plus. Ordre inconnu (null) : la cible.
static func ordre_du_mois(ordre, cible: int) -> int:
	if ordre == null:
		return cible
	return int(ordre) + clampi(cible - int(ordre), -ORDRE_PAS_MENSUEL, ORDRE_PAS_MENSUEL)

# Troubles annoncés (sans effet) : ordre sous 30, sans troupes à 8 km, bourg ou plus.
static func troubles(ordre: int, taille: int, troupes_proches: bool, tirage: float) -> bool:
	return ordre < SEUIL_TROUBLES and not troupes_proches and taille >= 1 \
		and tirage < float(SEUIL_TROUBLES - ordre) / 40.0

# Révolte : ordre sous 12, sans troupes à 8 km, une fois sur deux.
# Au branchement, tirer comme l'ancien jeu : d'abord les troubles, puis la révolte.
static func revolte(ordre: int, troupes_proches: bool, tirage: float) -> bool:
	return ordre < SEUIL_REVOLTE and not troupes_proches and tirage < CHANCE_REVOLTE

# ---- 4. Dépenses ----

# Prix payé une fois à la levée ; solde mensuelle = prix / 12, moitié en garnison.
static func solde_par_mois(prix: float, en_garnison := false) -> float:
	return prix / MOIS_PAR_AN * (0.5 if en_garnison else 1.0)

static func gages_du_general(etoiles: int, avide := false) -> int:
	return GAGES_GENERAL + GAGES_PAR_ETOILE * etoiles + (GAGES_AVIDE if avide else 0)

# Solde du mois d'une armée, arrondie. gages : 0 sans général.
static func solde_d_une_armee(prix_des_unites: Array, en_garnison: bool, gages := 0) -> int:
	var s := 0.0
	for p in prix_des_unites:
		s += solde_par_mois(p, en_garnison)
	return arrondi(s + gages)

# navires : {type: nombre} ; entretien : {type: or par mois et par navire}.
# Un type inconnu ne coûte rien, comme dans l'ancien jeu.
static func entretien_d_une_flotte(navires: Dictionary, entretien: Dictionary, au_port := false) -> float:
	var s := 0.0
	for t in navires:
		if entretien.has(t):
			s += navires[t] * float(entretien[t]) * (0.5 if au_port else 1.0)
	return s

# ---- 5. Budget et clôture du mois ----
# revenus : revenus du mois des villes à soi ; multiplicateur : revenu_des_villes
# de la puissance (puissances.json) ; armees : [{prix: [..], garnison: bool}] ;
# gages : gages des généraux ; navires : entretien des flottes (float).
# Un seul arrondi des dépenses : l'ancien jeu arrondissait deux fois (blocs 016
# puis 031) et pouvait compter un or de plus avec des garnisons. Écart voulu.
static func budget_du_mois(revenus: Array, multiplicateur: float, armees: Array, gages: Array, navires := 0.0) -> Dictionary:
	var r := 0.0
	for v in revenus:
		r += float(v)
	var d := navires
	for a in armees:
		for p in a.get("prix", []):
			d += solde_par_mois(p, a.get("garnison", false))
	for g in gages:
		d += g
	var recettes := arrondi(r * multiplicateur)
	var depenses := arrondi(d)
	return {"recettes": recettes, "depenses": depenses, "solde": recettes - depenses}

# Le trésor ne descend pas sous zéro ; la solde est impayée s'il y tombe
# alors que les dépenses dépassent les recettes.
static func cloture_du_tresor(tresor: float, recettes: int, depenses: int) -> Dictionary:
	var apres := maxf(0.0, tresor + recettes - depenses)
	return {"tresor": apres, "solde_impayee": apres == 0 and depenses > recettes}
