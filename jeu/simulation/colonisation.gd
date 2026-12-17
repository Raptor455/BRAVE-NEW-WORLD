extends RefCounted

# Domaine « colonisation » de la simulation (chantier COL, voir STUDIO/CHANTIERS.md) : établissements fondés outre-mer
# (ferme, village, bourg, ville), grenier et refuges, forts du génie, et zones de contrôle.
# Son état vit dans monde.etat["colonisation"] (dictionnaire sauvegardé avec la partie).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Temps 1 : les règles pures, portées de l'ancien jeu (blocs 121, 123, 160) et prouvées par
# jeu/tests/references/colonisation.json, plus le modèle de zones de contrôle (nouveau,
# décision du 16 décembre). Cahier : docs/regles/colonisation.md. Chaque règle prend ce
# qu'elle voit et rend un résultat, sans rien écrire ailleurs. Le branchement (temps 2)
# lira ces règles. Distances en km, populations en habitants, vivres en unités
# (une unité nourrit 25 habitants un mois).

# ---- Établissements (bloc 121) ----
const PALIERS := [["ferme", 0], ["village", 400], ["bourg", 1000]]
const PROMOTION := 2000           # un bourg de 2 000 habitants devient une ville
const DISTANCE_MIN := 15.0        # d'un lieu ou d'un village
const DISTANCE_SITE := 5.0        # d'un lieu bâti sur le site favorable lui-même
const ALTITUDE_MAX := 1500.0
const PLANCHER := 50.0
const COLONS := {"hommes": 200, "or": 60}   # un régiment de colons, levé dans un port
const POSTE := {"or": 120, "pop": 60}       # poste fondé par une armée
const BONUS_SITE := 150                     # habitants de plus sur un site favorable
const REVENU := {"ferme": 0.4, "village": 0.8, "bourg": 2.0}  # or par mois à la ville de rattachement (bloc 012)
const TERRAIN_TAUX := {"plaine": 0.04, "foret": 0.015, "montagne": -0.02, "desert": -0.03, "marais": -0.02}

# ---- Grenier et refuges (bloc 160) ----
const ABRI := 3.0                 # un fort ami à moins de 3 km garde le village
const REFUGE := 45.0
const VOISIN := 90.0
const MOIS_RESERVE := 5
const ACCUEIL := {"or": 80, "pop": 40}
const PALISSADE := {"or": 180, "pop": 100}
const SOL := {"plaine": 1.28, "foret": 1.04, "marais": 0.70, "montagne": 0.80, "desert": 0.60}

# ---- Forts du génie (bloc 123) ----
const NIVEAUX := ["blockhaus", "palissade", "bastion"]
const FORTS := {
	"blockhaus": {"jours": 6, "materiel": 8, "or": 0, "garnison": 60, "defense": 1.25, "vivres": 60, "vue": 12},
	"palissade": {"jours": 15, "materiel": 20, "or": 60, "garnison": 150, "defense": 1.5, "vivres": 150, "vue": 14},
	"bastion": {"jours": 45, "materiel": 40, "or": 300, "garnison": 400, "defense": 2.0, "vivres": 400, "vue": 18},
}
const FORT_ECARTS := {"chantier": 6.0, "sur_place": 2.0, "siege": 2.0, "secours": 3.0, "vivres": 40.0, "controle": 8.0}

# ---- Zones de contrôle (nouveau modèle, voir le cahier) ----
const ZONE_BASE := 10.0           # rayon = 10 km + 0,5 × racine des habitants
const ZONE_PENTE := 0.5
const ZONE_FORT := {"blockhaus": 12.0, "palissade": 16.0, "bastion": 24.0}
const ZONE_DISPUTE := 5.0         # deux puissances à moins de 5 km d'influence : zone contestée

const TEXTES := {
	"dans": "dans %s : éloignez-vous de 15 km au moins",
	"pres": "à %d km %s (15 km au moins)",
	"eau": "sur l'eau",
	"marais": "dans un marais",
	"montagne": "en haute montagne",
	"zone": "dans la zone %s",
	"contestee": "dans une zone contestée",
	"pas_a_vous": "Ce village ne dépend pas de vous.",
	"guerre": "La guerre empêche le chantier.",
	"fort_voisin": "Un fort se dresse déjà à moins de 6 km.",
	"habitants": "%d habitants requis.",
	"or": "Il faut %d or.",
}

static func preparer(monde) -> void:
	# Les identifiants viennent de monde.nouvel_id() (compteur unique de la partie).
	monde.etat["colonisation"] = {"etablissements": {}, "forts": {}}

static func pas(_monde) -> void:
	pass

# ---------------------------------------------------------------- établissements

# « de Québec », « d'Albany » (bloc 016, deN).
static func de_nom(nom: String) -> String:
	var premiere := nom.left(1).to_upper()
	return ("d'" if premiere in ["A", "E", "I", "O", "U", "É", "È", "Â", "Î", "H"] else "de ") + nom

static func palier(pop: float) -> String:
	var k := "ferme"
	for p in PALIERS:
		if pop >= p[1]:
			k = p[0]
	return k

# Taux annuel de croissance (bloc 121, coRate). c : terrain, latitude, site, cote, voisins
# (villages fondés à moins de 40 km), famine, atelier, nation (null hors des terres d'une
# nation : sinon guerre, fort, cession, commerce, pression).
static func taux_croissance(c: Dictionary) -> float:
	var k := 0.06 + float(TERRAIN_TAUX.get(c.terrain, 0.0))
	var lat := absf(c.latitude)
	if lat >= 25 and lat <= 48:
		k += 0.02
	elif lat > 52:
		k -= 0.03
	elif lat < 15:
		k -= 0.01
	if c.site:
		k += 0.05
	if c.cote:
		k += 0.02
	k += minf(0.04, c.voisins * 0.01)
	var n = c.get("nation")
	if n is Dictionary:
		if n.guerre:
			return minf(k, 0.0) if n.fort else minf(k, -0.06)
		if n.cession:
			k += 0.015
		if n.commerce:
			k += 0.025
		if not n.cession:
			k -= minf(0.06, 0.012 * n.pression)
	if c.atelier:
		k += 0.12
	if c.famine:
		k = minf(k, 0.0)
	return k

# Un jour de croissance (bloc 121, coGrowth). Rend la population, le palier, et si le bourg
# atteint la promotion en ville. menace : armée ennemie à moins de 15 km ; ruine : pillé.
static func croissance_jour(pop: float, palier_actuel: String, taux: float, menace: bool, ruine: bool) -> Dictionary:
	if palier_actuel == "ville":
		return {"pop": pop, "palier": "ville", "promotion": false, "menace": false}
	if ruine:
		pop = maxf(PLANCHER, pop * (1 - 0.002))
	elif menace:
		pop *= 1 - 0.0008
	else:
		pop = maxf(PLANCHER, pop + (pop * taux + (12.0 if taux > 0 else 0.0)) / 360.0)
	var k := palier(pop)
	return {"pop": pop, "palier": k, "promotion": k == "bourg" and pop >= PROMOTION, "menace": menace and not ruine}

# ---------------------------------------------------------------- grenier

# Budget du mois (bloc 160, etBudget). v : pop, grain (absent ou négatif = inconnu : deux mois),
# terrain ; c : hiver, commerce (traité avec la nation dont il occupe les terres), voisin
# (village ami de 100 habitants et plus à moins de 90 km).
static func grenier(v: Dictionary, c: Dictionary) -> Dictionary:
	var besoin := ceili(v.pop / 25.0)
	var stock: float = v.grain if v.get("grain", -1) != null and v.get("grain", -1) >= 0 else 2.0 * besoin
	var plafond := MOIS_RESERVE * besoin
	var recolte := roundi(besoin * float(SOL.get(v.terrain, 1.0)) * (0.45 if c.hiver else 1.13)) + (2 if v.pop >= 300 else 0)
	var apports := (maxi(3, roundi(besoin * 0.15)) if c.commerce else 0) + (maxi(1, roundi(besoin * 0.05)) if c.voisin else 0)
	var solde := recolte + apports - besoin
	var manque := maxf(0.0, -stock - solde)
	return {"stock": stock, "besoin": besoin, "plafond": plafond, "recolte": recolte, "apports": apports,
		"hiver": c.hiver, "commerce": c.commerce, "voisin": c.voisin, "manque": manque,
		"reserve": minf(plafond, maxf(0.0, stock + solde)), "solde": solde,
		"departs": minf(maxf(0.0, v.pop - 50), 2 * manque) if manque > 0 else 0.0}

# Places de refuge d'un village gardé ce mois-ci : la garnison prévue du fort, moins les accueillis.
static func places_refuge(niveau_fort: String, deja: float) -> float:
	return maxf(0.0, FORTS[niveau_fort].garnison - deja)

# Refuge d'un village en guerre (bloc 160, etRefuge) : le village le plus proche, à 45 km au
# plus, gardé par un fort, avec des places ce mois-ci. candidats : [{id, km, fort (niveau ou
# ""), deja}] de la même puissance. Rend {id, places}, ou id vide et places -1.
static func choisir_refuge(candidats: Array) -> Dictionary:
	var r := {"id": "", "places": -1.0}
	var meilleur := REFUGE
	for u in candidats:
		if u.fort == "" or u.km > meilleur:
			continue
		var p := places_refuge(u.fort, u.get("deja", 0.0))
		if p > 0:
			r = {"id": u.id, "places": p}
			meilleur = u.km
	return r

# Clôture du mois d'un village (bloc 160, etMonth). guerre : avec la nation dont il occupe
# les terres ; fort : un fort ami le garde ; places : places du refuge choisi (-1 = aucun).
# Rend pop, grain, famine, exode et les habitants reçus par le refuge.
static func bilan_mois(v: Dictionary, budget: Dictionary, guerre: bool, fort: bool, places: float) -> Dictionary:
	var r := {"pop": v.pop, "grain": v.get("grain"), "famine": v.get("famine", false), "exode": false, "accueillis": 0.0}
	if guerre:
		r.famine = false
		if fort:
			return r
		var partis := minf(maxf(0.0, roundf(v.pop) - 50), maxf(12.0, roundf(v.pop * 0.04)))
		if partis <= 0:
			return r
		r.pop = v.pop - partis
		if places >= 0:
			r.accueillis = minf(partis, places)
		r.exode = true
		return r
	r.grain = budget.reserve
	if budget.manque > 0:
		r.pop = v.pop - budget.departs
	r.famine = budget.manque > 0
	return r

# ---------------------------------------------------------------- gestes du maître

static func cout_vivres(pop: float) -> int:
	return maxi(35, roundi(ceili(pop / 25.0) * 2.2))

# Livrer deux mois de vivres, dans la limite du grenier.
static func livrer_vivres(v: Dictionary, budget: Dictionary, guerre: bool, tresor: float) -> Dictionary:
	var cout := cout_vivres(v.pop)
	if guerre or budget.stock >= budget.plafond or tresor < cout:
		return {"ok": false}
	var grain := minf(budget.plafond, budget.stock + 2 * budget.besoin)
	# la disette est levée si le grenier suffit au mois qui vient (recalculé avec le nouveau grenier)
	var manque := maxf(0.0, -grain - budget.solde)
	return {"ok": true, "or": tresor - cout, "grain": grain, "famine": v.get("famine", false) and manque > 0}

static func peut_accueillir(v: Dictionary, guerre: bool, tresor: float) -> bool:
	return not guerre and not v.get("famine", false) and v.pop <= PROMOTION - ACCUEIL.pop and tresor >= ACCUEIL.or

# Raison du refus d'une palissade payée par le trésor ; texte vide si elle est possible.
static func raison_palissade(v: Dictionary, guerre: bool, fort_a_6_km: bool, tresor: float) -> String:
	if guerre:
		return TEXTES.guerre
	if fort_a_6_km:
		return TEXTES.fort_voisin
	if v.pop < PALISSADE.pop:
		return TEXTES.habitants % PALISSADE.pop
	if tresor < PALISSADE.or:
		return TEXTES.or % PALISSADE.or
	return ""

# ---------------------------------------------------------------- forts

# Coût d'un chantier (bloc 123, ftCost ; bloc 075, genDays). depuis : niveau déjà bâti sur place.
static func cout_chantier(niveau: String, depuis: String, unites: int, ingenieur: bool) -> Dictionary:
	var k: Dictionary = FORTS[niveau]
	var p: Dictionary = FORTS[depuis] if depuis != "" else {"materiel": 0, "or": 0, "jours": 0}
	var jours: float = k.jours - roundi(p.jours * 0.5)
	jours = maxi(1, roundi(jours * (1.5 if unites < 4 else 1.0) * (0.7 if ingenieur else 1.0)))
	return {"materiel": maxi(0, k.materiel - roundi(p.materiel * 0.6)), "or": maxi(0, k.or - roundi(p.or * 0.6)), "jours": int(jours)}

# Apport quotidien de vivres au fort par les lieux amis à moins de 40 km.
static func apport_fort(villages: Array, villes: Array) -> float:
	var s := 0.0
	for k in villages:
		s += 3.0 if k == "bourg" else 1.5 if k == "village" else 0.6
	for taille in villes:
		s += 2 + taille
	return s

# Un jour d'un fort (bloc 123, ftDaily). assiegeants : hommes ennemis arrêtés à moins de
# 2 km (ennemis : il y en a au moins un, même sans homme) ; secours : armée amie à moins de 3 km ; majeur : l'assiégeant est une grande puissance.
# sort : « tient », « pris » (bastion qui change de camp) ou « brûlé ».
static func jour_fort(f: Dictionary, apport: float, ennemis: bool, assiegeants: float, secours: bool, majeur := true) -> Dictionary:
	var k: Dictionary = FORTS[f.niveau]
	var r := {"sort": "tient", "niveau": f.niveau}
	r.vivres = minf(k.vivres, f.vivres + minf(6.0, apport) + 0.5)
	r.garnison = minf(k.garnison, f.garnison + k.garnison / 60.0)
	if not ennemis or secours:
		return r
	r.garnison -= maxf(4.0, assiegeants / (k.defense * k.defense * 60)) + (k.garnison / 20.0 if r.vivres <= 0 else 0.0)
	r.vivres = maxf(0.0, r.vivres - k.garnison / 100.0)
	if r.garnison <= 0:
		if f.niveau == "bastion" and majeur:
			return {"sort": "pris", "niveau": f.niveau, "garnison": k.garnison * 0.3, "vivres": k.vivres * 0.2}
		return {"sort": "brûlé", "niveau": null, "garnison": null, "vivres": null}
	return r

# ---------------------------------------------------------------- fondation

# Conditions de terrain et de distance (bloc 121, coCheck). lieux et villages : [{nom, km}],
# [{id, nom, km}] dans l'ordre de la carte ; site : identifiant du lieu bâti sur le site
# favorable (5 km suffisent).
# Rend la raison du refus, ou un texte vide.
static func raison_terrain(lieux: Array, villages: Array, site: String, eau: bool, terrain: String, altitude: float) -> String:
	for n in lieux:
		if site != "" and n.get("id", "") == site and n.km >= DISTANCE_SITE:
			continue
		if n.km < DISTANCE_MIN:
			return TEXTES.dans % n.nom if n.km < 2 else TEXTES.pres % [roundi(n.km), de_nom(n.nom)]
	if eau:
		return TEXTES.eau
	if terrain == "marais":
		return TEXTES.marais
	if altitude > ALTITUDE_MAX:
		return TEXTES.montagne
	for u in villages:
		if u.km < DISTANCE_MIN:
			return TEXTES.pres % [roundi(u.km), de_nom(u.nom)]
	return ""

# ---------------------------------------------------------------- zones de contrôle

# Rayon de la zone d'un établissement (habitants) ou d'un fort (niveau).
static func rayon(source: Dictionary) -> float:
	if source.has("fort"):
		return ZONE_FORT[source.fort]
	return ZONE_BASE + ZONE_PENTE * sqrt(maxf(0.0, source.pop))

# Qui tient le point (x, y) ? sources : [{id, x, y, puissance, ville, pop | fort}] ; ville =
# chef-lieu dont dépend la source (lui-même pour une ville). L'influence d'une source vaut
# rayon − distance ; la plus forte l'emporte. Rend {puissance, ville, influence, contestee}
# (puissance vide hors de toute zone).
static func maitre(x: float, y: float, sources: Array) -> Dictionary:
	var par_puissance := {}
	for s in sources:
		var i := rayon(s) - Vector2(x - s.x, y - s.y).length()
		if i <= 0:
			continue
		var p: String = s.puissance
		if not par_puissance.has(p) or i > par_puissance[p].influence or (i == par_puissance[p].influence and s.ville < par_puissance[p].ville):
			par_puissance[p] = {"influence": i, "ville": s.ville}
	var r := {"puissance": "", "ville": "", "influence": 0.0, "contestee": false}
	var second := 0.0
	for p in par_puissance:
		var e: Dictionary = par_puissance[p]
		if e.influence > r.influence or (e.influence == r.influence and p < r.puissance):
			second = maxf(second, r.influence)
			r = {"puissance": p, "ville": e.ville, "influence": e.influence, "contestee": false}
		else:
			second = maxf(second, e.influence)
	r.contestee = second > 0 and r.influence - second < ZONE_DISPUTE
	return r

# Peut-on fonder ici, côté zones ? Hors de toute zone : oui, l'établissement ouvre sa propre
# zone (ville = lui-même). Dans sa propre zone : oui, rattaché au chef-lieu. Dans la zone d'une
# autre puissance ou une zone contestée : non. noms : « de la France », « des Provinces-Unies »…
# Rend {raison, ville}.
static func fondation_en_zone(x: float, y: float, puissance: String, sources: Array, noms := {}) -> Dictionary:
	var m := maitre(x, y, sources)
	if m.puissance == "":
		return {"raison": "", "ville": ""}
	if m.contestee:
		return {"raison": TEXTES.contestee, "ville": ""}
	if m.puissance != puissance:
		return {"raison": TEXTES.zone % noms.get(m.puissance, de_nom(m.puissance)), "ville": ""}
	return {"raison": "", "ville": m.ville}
