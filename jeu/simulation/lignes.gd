extends RefCounted

# Domaine « lignes » : lignes d'approvisionnement, dépôts, convois terrestres, relais.
# Cahier : docs/regles/lignes.md. Références : tests/references/lignes.json.
# État dans monde.etat["lignes"] (nombres et textes seulement) :
#   armees  : id d'armée -> {etat, depuis, km}  (ligne relevée un jour sur deux)
#   depots  : lieu -> {camp, vivres, auto}       (auto : armée ravitaillée d'office, "" sinon)
#   convois : id -> {camp, depot, armee, charge, arrivee}  (arrivee : jour de campagne)
#   avis    : derniers messages, pour l'affichage
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES (après le ravitaillement)

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Economie = preload("res://simulation/economie.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Sieges = preload("res://simulation/sieges.gd")

const LIGNE_KM := 260.0         # portée d'une ligne, par la route et à vol d'oiseau
const MENACE_KM := 8.0          # un ennemi à moins de 8 km d'une étape coupe la ligne
const CANDIDATES := 6           # villes amies regardées, des plus proches en jours
const APPORT_SANS_DEPOT := 0.5  # ration par régiment et par jour sans dépôt à la source
const PART_RENDUE := 0.4        # part des pertes du jour rendue par une ligne ouverte
const CONVOI_KM_JOUR := 18.0
const CONVOI_CHARGE := 250.0
const CONVOI_MINIMUM := 10.0    # un dépôt sous 10 rations n'envoie rien ; un reste sous 10 se perd
const AUTO_STOCK := 30.0        # stock minimal pour un envoi d'office
const AUTO_MANQUE := 40.0       # manque qui déclenche l'envoi d'office (ou 35 % de la capacité)
const AUTO_PART := 0.35
const AUTO_DISTANCE_KM := 3.5   # une armée plus proche est déjà au dépôt
const DEPOT_PRIX := 30.0        # or, pour créer un dépôt
const DEPOT_DEPART := 50.0      # rations au départ
const DEPOT_ENTRETIEN := 2.0    # or par mois et par dépôt
const ACHAT_PRIX := 10.0        # or les 100 rations
const ACHAT_RATIONS := 100.0
const AVIS_MAX := 30

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"pas_a_vous": "Ce lieu n'est pas à vous",
	"trop_petit": "Il faut un bourg ou une ville",
	"deja_depot": "Il y a déjà un dépôt ici",
	"pas_de_depot": "Pas de dépôt ici",
	"assiege": "La place est assiégée",
	"tresor": "Trésor insuffisant",
	"plein": "Le dépôt est plein",
	"armee": "Armée inconnue ou étrangère",
	"vide": "Moins de 10 rations en stock",
	"deja_en_route": "Un convoi de ce dépôt est déjà en route vers cette armée",
	"sans_route": "Aucune route vers cette armée",
	"rien_a_porter": "L'armée a tous ses vivres",
	"depot_cree": "Dépôt de vivres établi à %s.",
	"convoi_parti": "Un convoi de %d rations part de %s.",
	"convoi_livre": "Un convoi livre %d rations à %s.",
	"convoi_perdu": "Un convoi de %d rations est pris : %s n'a plus de ligne.",
	"convoi_rendu": "Un convoi de %d rations rentre à %s.",
	"ligne_coupee": "La ligne de ravitaillement de %s est coupée.",
	"depot_perdu": "Le dépôt de %s est perdu.",
}

# Ce que devient un convoi à la date de son arrivée (seule l'arrivée compte).
const LIVRE := "livre"
const PERDU := "perdu"          # armée coupée de toute ville amie à l'arrivée : chariots pris
const RENDU := "rendu"          # armée disparue : la charge rentre au dépôt
const ATTEND := "attend"        # armée embarquée ou en garnison : le convoi attend

static var _generation_carte := 0
static var _graphes := {}       # saison -> graphe des routes de terre (coûts en jours), calculé une fois

static func preparer(monde) -> void:
	monde.etat["lignes"] = {"armees": {}, "depots": {}, "convois": {}, "avis": []}

static func _e(monde) -> Dictionary:
	var e: Dictionary = monde.etat.get_or_add("lignes", {})
	for k in ["armees", "depots", "convois"]:
		e.get_or_add(k, {})
	e.get_or_add("avis", [])
	return e

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var e := _e(monde)
	var jour := Temps.jour(monde)
	var saison := Temps.saison(monde)
	_depots_du_jour(monde, e, saison)
	var armees := Troupes.armees(monde)
	for id in e.armees.keys():
		if not armees.has(id):
			e.armees.erase(id)
	var tables := {}
	var rang := 0
	for id in armees.keys():
		# Un jour sur deux, la moitié des armées : le calcul ne tombe pas tout sur le même pas.
		rang += 1
		if (int(jour) + rang) % 2 == 0 or not e.armees.has(id):
			var avant := String(e.armees.get(id, {}).get("etat", ""))
			e.armees[id] = ligne_de(monde, id, saison, tables)
			if avant == "ouverte" and e.armees[id].etat == "coupee":
				_avis(monde, armees[id].camp, TEXTES["ligne_coupee"] % armees[id].nom)
		_apport(monde, e, id)
	_arrivees(monde, e, jour)
	_envois_d_office(monde, e, jour, saison)
	if Temps.nouveau_mois(monde):
		var frais := {}
		for lieu in e.depots:
			frais[e.depots[lieu].camp] = frais.get(e.depots[lieu].camp, 0.0) + DEPOT_ENTRETIEN
		# Entretien impayé : les dépôts du camp ne produisent plus jusqu'au mois suivant.
		for camp in frais:
			var paye := Economie.payer(monde, camp, frais[camp])
			for lieu in e.depots:
				if e.depots[lieu].camp == camp:
					e.depots[lieu].impaye = not paye

# ---- Lu par les autres domaines et l'affichage ----

# Ligne ouverte au dernier relevé (lu par le ravitaillement : 40 % des pertes rendues).
static func ligne_ouverte(monde, id: String) -> bool:
	return String(monde.etat.get("lignes", {}).get("armees", {}).get(id, {}).get("etat", "")) == "ouverte"

static func ligne(monde, id: String) -> Dictionary:
	return monde.etat.get("lignes", {}).get("armees", {}).get(id, {})

static func depot(monde, lieu: String) -> Dictionary:
	return monde.etat.get("lignes", {}).get("depots", {}).get(lieu, {})

static func convois_vers(monde, armee: String) -> Array:
	var r := []
	var c: Dictionary = monde.etat.get("lignes", {}).get("convois", {})
	for k in c:
		if c[k].armee == armee:
			r.append(c[k])
	return r

# Messages d'un camp seulement : chacun ne voit que ses dépôts et ses convois.
static func avis(monde, camp: String) -> Array:
	return _e(monde).avis.filter(func(x): return x.camp == camp)

# Ligne d'une armée aujourd'hui : {etat, depuis, km}.
# Maîtres et sièges de tous les lieux, relevés une fois par jour pour toutes les armées.
static func _tables(monde, saison: String) -> Dictionary:
	var maitres := {}
	var assieges := {}
	for l in _graphe(saison).lieux:
		maitres[l] = Troupes.maitre(monde, l)
		var s := Sieges.siege(monde, l)
		if not s.is_empty():
			assieges[l] = String(s.camp)
	return {"maitres": maitres, "assieges": assieges}

static func ligne_de(monde, id: String, saison: String, tables := {}) -> Dictionary:
	var a := Troupes.armee(monde, id)
	if a.is_empty():
		return {"etat": "aucune"}
	if a.get("place", false):
		return {"etat": "chez_soi"}  # armée de place : en garnison, nourrie par sa ville
	var ou := Marche.ou(monde, id)   # lieu, dernier lieu et position en une lecture
	var lieu: String = ou.lieu
	var pos: Array = ou.pos
	var departs := []
	if lieu != "":
		departs.append([lieu, 0.0])
	else:
		lieu = ou.dernier
		if lieu == "":
			lieu = String(a.get("lieu", ""))
		for l in [lieu, Marche.prochain_lieu(monde, id)]:
			if l != "":
				departs.append([l, _distance(pos, _xy(l)) if pos.size() == 2 else 0.0])
	if pos.size() != 2:
		pos = _xy(lieu)
	if Troupes.maitre(monde, lieu) == a.camp:
		return {"etat": "chez_soi"}
	if String(a.camp).begins_with("bande"):   # compagnie libre (libres.gd) : aucune ville à elle
		return {"etat": "coupee"}
	var graphe := _graphe(saison)
	if tables.is_empty():
		tables.merge(_tables(monde, saison))  # relevé une fois, partagé par les armées du jour
	var sources := {}
	var hostiles := {}
	var guerre := {}
	for l in graphe.lieux:
		var m: String = tables.maitres[l]
		if m == a.camp:
			if tables.assieges.get(l, a.camp) == a.camp and _distance(graphe.lieux[l], pos) < LIGNE_KM:
				sources[l] = true
		elif m != "":
			if not guerre.has(m):
				guerre[m] = Diplomatie.en_guerre_de(monde, a.camp, m)
			if guerre[m]:
				hostiles[l] = true
	# Sans ville source du camp à portée (compagnies, bandes), chercher_ligne rendrait
	# « coupée » après un parcours du graphe entier : on le rend tout de suite.
	if sources.is_empty():
		return {"etat": "coupee"}
	var ennemis := []
	for o in Troupes.armees(monde):
		var b := Troupes.armee(monde, o)
		var p := Marche.position(monde, o)
		if b.camp != a.camp and p.size() == 2 and Diplomatie.en_guerre_de(monde, a.camp, b.camp):
			ennemis.append(p)
	var r := chercher_ligne("", graphe, pos, departs, sources, hostiles, lieux_menaces(graphe.lieux, ennemis))
	r.erase("chemin")
	return r

# ---- Commandes (appelées par commandes/lignes_*.gd) ----

static func refus_depot(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("lieu") is String or Carte.lieu(d.lieu).is_empty():
		return TEXTES["mal_formee"]
	if not Troupes.commande_par(monde, joueur, Troupes.maitre(monde, d.lieu)):
		return TEXTES["pas_a_vous"]
	if int(Carte.lieu(d.lieu).get("taille", 0)) < 1:
		return TEXTES["trop_petit"]
	if not depot(monde, d.lieu).is_empty():
		return TEXTES["deja_depot"]
	if not Sieges.siege(monde, d.lieu).is_empty():
		return TEXTES["assiege"]
	if Economie.caisse(monde, Troupes.maitre(monde, d.lieu)) < DEPOT_PRIX:
		return TEXTES["tresor"]
	return ""

static func creer_depot(monde, lieu: String) -> void:
	var camp := Troupes.maitre(monde, lieu)
	Economie.payer(monde, camp, DEPOT_PRIX)
	_e(monde).depots[lieu] = {"camp": camp, "vivres": DEPOT_DEPART, "auto": ""}
	_avis(monde, camp, TEXTES["depot_cree"] % _nom(lieu))

# Ordre sur un dépôt existant : {lieu} et, selon l'ordre, {armee}.
static func refus_ordre_depot(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("lieu") is String:
		return TEXTES["mal_formee"]
	var dp := depot(monde, d.lieu)
	if dp.is_empty():
		return TEXTES["pas_de_depot"]
	if not Troupes.commande_par(monde, joueur, dp.camp):
		return TEXTES["pas_a_vous"]
	if not Sieges.siege(monde, d.lieu).is_empty():
		return TEXTES["assiege"]
	if d.has("armee"):
		if not d.armee is String:
			return TEXTES["mal_formee"]
		if d.armee != "" and Troupes.armee(monde, d.armee).get("camp", "") != dp.camp:
			return TEXTES["armee"]
	return ""

static func refus_acheter(monde, joueur: String, d: Dictionary) -> String:
	var r := refus_ordre_depot(monde, joueur, d)
	if r != "":
		return r
	var dp := depot(monde, d.lieu)
	if dp.vivres >= Ravitaillement.depot_capacite(_taille(d.lieu)):
		return TEXTES["plein"]
	if Economie.caisse(monde, dp.camp) < ACHAT_PRIX:
		return TEXTES["tresor"]
	return ""

static func acheter(monde, lieu: String) -> void:
	var dp := depot(monde, lieu)
	Economie.payer(monde, dp.camp, ACHAT_PRIX)
	dp.vivres = minf(Ravitaillement.depot_capacite(_taille(lieu)), dp.vivres + ACHAT_RATIONS)

static func refus_convoi(monde, joueur: String, d: Dictionary) -> String:
	var r := refus_ordre_depot(monde, joueur, d)
	if r == "" and (not d.get("armee") is String or d.armee == ""):
		r = TEXTES["mal_formee"]
	if r != "":
		return r
	var dp := depot(monde, d.lieu)
	if dp.vivres < CONVOI_MINIMUM:
		return TEXTES["vide"]
	if _en_route(monde, d.lieu, d.armee):
		return TEXTES["deja_en_route"]
	if _manque(monde, d.armee) <= 0.0:
		return TEXTES["rien_a_porter"]
	if _trajet(d.lieu, _ou(monde, d.armee), Temps.saison(monde)) < 0.0:
		return TEXTES["sans_route"]
	return ""

static func envoyer(monde, lieu: String, armee: String) -> void:
	_partir(monde, lieu, armee, _manque(monde, armee), Temps.jour(monde), Temps.saison(monde))

static func ravitailler_d_office(monde, lieu: String, armee: String) -> void:
	depot(monde, lieu).auto = armee

# ---- Intérieur ----

static func _depots_du_jour(monde, e: Dictionary, saison: String) -> void:
	for lieu in e.depots.keys():
		var dp: Dictionary = e.depots[lieu]
		if Troupes.maitre(monde, lieu) != dp.camp:
			e.depots.erase(lieu)
			_avis(monde, dp.camp, TEXTES["depot_perdu"] % _nom(lieu))
			continue
		if Sieges.siege(monde, lieu).is_empty() and not dp.get("impaye", false):
			dp.vivres = minf(Ravitaillement.depot_capacite(_taille(lieu)),
				dp.vivres + Ravitaillement.depot_production(_taille(lieu), saison))

# Un jour de ligne ouverte : vivres pris au dépôt de la source, demi-ration sans dépôt.
static func _apport(monde, e: Dictionary, id: String) -> void:
	var l: Dictionary = e.armees[id]
	if l.etat != "ouverte":
		return
	var n: int = Troupes.armee(monde, id).regiments.size()
	var dp := depot(monde, l.depuis)
	var stock = dp.vivres if not dp.is_empty() and dp.camp == Troupes.armee(monde, id).camp else null
	var r := apport_de_la_ligne(n, Ravitaillement.vivres(monde, id), INF, stock)
	var pris := Ravitaillement.recevoir(monde, id, r.vivres - Ravitaillement.vivres(monde, id))
	if stock != null and r.stock != stock:
		dp.vivres -= pris  # le dépôt ne fournit que ce que l'armée peut porter

static func _arrivees(monde, e: Dictionary, jour: float) -> void:
	for k in e.convois.keys():
		var c: Dictionary = e.convois[k]
		if c.arrivee > jour:
			continue
		var a := Troupes.armee(monde, c.armee)
		var sort := sort_a_l_arrivee(null if a.is_empty() else e.armees.get(c.armee, {"etat": "coupee"}))
		var dp := depot(monde, c.depot)
		var cap := Ravitaillement.depot_capacite(_taille(c.depot))
		match sort:
			ATTEND:
				continue
			LIVRE:
				var pris := Ravitaillement.recevoir(monde, c.armee, c.charge)
				if c.charge - pris >= CONVOI_MINIMUM and not dp.is_empty():
					dp.vivres = minf(cap, dp.vivres + c.charge - pris)
				_avis(monde, c.camp, TEXTES["convoi_livre"] % [roundi(pris), a.nom])
			PERDU:
				_avis(monde, c.camp, TEXTES["convoi_perdu"] % [roundi(c.charge), a.nom])
			RENDU:
				if not dp.is_empty():
					dp.vivres = minf(cap, dp.vivres + c.charge)
				_avis(monde, c.camp, TEXTES["convoi_rendu"] % [roundi(c.charge), _nom(c.depot)])
		e.convois.erase(k)

static func _envois_d_office(monde, e: Dictionary, jour: float, saison: String) -> void:
	for lieu in e.depots:
		var dp: Dictionary = e.depots[lieu]
		if dp.auto == "":
			continue
		var a := Troupes.armee(monde, dp.auto)
		if a.is_empty():
			dp.auto = ""
			continue
		if not Sieges.siege(monde, lieu).is_empty() or e.armees.get(dp.auto, {}).get("etat", "") == "coupee":
			continue
		var pos := Marche.position(monde, dp.auto)
		var distance := _distance(pos, _xy(lieu)) if pos.size() == 2 else 0.0
		var cap := Ravitaillement.capacite(a.regiments.size(), Ravitaillement.bagages(monde, dp.auto))
		var trajet := _trajet(lieu, _ou(monde, dp.auto), saison)
		var charge := envoi_automatique(cap, Ravitaillement.vivres(monde, dp.auto), dp.vivres, distance,
			_en_route(monde, lieu, dp.auto), trajet >= 0.0)
		if charge > 0.0:
			_partir(monde, lieu, dp.auto, charge, jour, saison)

static func _partir(monde, lieu: String, armee: String, demande: float, jour: float, saison: String) -> void:
	var dp := depot(monde, lieu)
	var charge := charge_de_convoi(dp.vivres, demande, true)
	if charge <= 0.0:
		return
	dp.vivres -= charge
	_e(monde).convois[monde.nouvel_id("cv")] = {"camp": dp.camp, "depot": lieu, "armee": armee, "charge": charge,
		"arrivee": jour + _trajet(lieu, _ou(monde, armee), saison)}
	_avis(monde, dp.camp, TEXTES["convoi_parti"] % [roundi(charge), _nom(lieu)])

# Jours de route d'un convoi entre deux lieux par la terre, -1 sans route.
static func _trajet(a: String, b: String, saison: String) -> float:
	if a == "" or b == "":
		return -1.0
	if a == b:
		return 0.0
	var ch := Carte.chemin(a, b)
	if ch.is_empty():
		return -1.0
	var t := []
	for tr in ch.troncons:
		t.append([float(tr.km), _facteur(tr, saison)])
	return duree_de_convoi(t)

# Vitesse d'un tronçon rapportée à la vitesse de base : route, état (tf) et boue de la saison.
static func _facteur(t: Dictionary, saison: String) -> float:
	var r: Dictionary = Marche.ROUTES.get(String(t.type), Marche.ROUTES["piste"])
	var tf := 1.0 if t.type in ["col", "chemin"] else float(t.get("tf", 1.0))
	return float(r.m) * tf * float(r.boue.get(saison, 1.0))

# Routes de terre pour les lignes, coûts en jours de marche à vitesse 1.
static func _graphe(saison: String) -> Dictionary:
	if _generation_carte != Carte.generation():   # une ville est née en cours de partie
		_generation_carte = Carte.generation()
		_graphes = {}
	if _graphes.has(saison):
		return _graphes[saison]
	var lieux := {}
	var troncons := []
	for id in Carte.ids():
		lieux[id] = _xy(id)
		for v in Carte.voisins(id):
			if id < v:
				var t := Carte.troncon(id, v)
				troncons.append([id, v, float(t.km), float(t.km) / _facteur(t, saison)])
	_graphes[saison] = {"lieux": lieux, "voisins": voisins_depuis_troncons(troncons)}
	return _graphes[saison]

static func _manque(monde, armee: String) -> float:
	var a := Troupes.armee(monde, armee)
	if a.is_empty():
		return 0.0
	return Ravitaillement.capacite(a.regiments.size(), Ravitaillement.bagages(monde, armee)) - Ravitaillement.vivres(monde, armee)

static func _en_route(monde, lieu: String, armee: String) -> bool:
	for c in convois_vers(monde, armee):
		if c.depot == lieu:
			return true
	return false

static func _ou(monde, armee: String) -> String:
	var l := Marche.lieu(monde, armee)
	if l == "":
		l = Marche.dernier_lieu(monde, armee)
	return l if l != "" else String(Troupes.armee(monde, armee).get("lieu", ""))

static func _xy(lieu: String) -> Array:
	var f := Carte.lieu(lieu)
	return [float(f.get("x", 0.0)), float(f.get("y", 0.0))]

static func _taille(lieu: String) -> int:
	return int(Carte.lieu(lieu).get("taille", 0))

static func _nom(lieu: String) -> String:
	return String(Carte.lieu(lieu).get("nom", lieu))

static func _avis(monde, camp: String, texte: String) -> void:
	var a: Array = _e(monde).avis
	a.append({"jour": Temps.jour(monde), "camp": camp, "texte": texte})
	while a.size() > AVIS_MAX:
		a.pop_front()

# ---- Règles pures (temps 1) : ligne d'une armée ----

# Voisins de chaque lieu, dans l'ordre des tronçons : [voisin, km, coût en jours].
# Ne filtre rien : l'appelant ne passe que les tronçons de terre ouverts (ni mer ni col fermé).
static func voisins_depuis_troncons(troncons: Array) -> Dictionary:
	var v := {}
	for t in troncons:
		for sens in [[t[0], t[1]], [t[1], t[0]]]:
			if not v.has(sens[0]):
				v[sens[0]] = []
			v[sens[0]].append([sens[1], float(t[2]), float(t[3])])
	return v

# Lieux à moins de 8 km d'une armée ennemie (positions [x, y] en km).
static func lieux_menaces(lieux: Dictionary, ennemis: Array) -> Dictionary:
	var menaces := {}
	for id in lieux:
		var p: Array = lieux[id]
		for e in ennemis:
			if _distance(p, e) < MENACE_KM:
				menaces[id] = true
				break
	return menaces

# Chemin le plus court en jours depuis les points d'entrée de l'armée.
# lieux : {id: [x, y]} dans un ordre fixe, qui départage les égalités.
static func _dijkstra(lieux: Dictionary, voisins: Dictionary, departs: Array) -> Dictionary:
	var rang := {}
	for id in lieux:
		rang[id] = rang.size()
	var dist := {}
	var prec := {}
	var km := {}
	var tas := []
	for d in departs:
		# Un lieu inconnu de la carte (identifiant périmé d'une sauvegarde ou d'un test) n'est pas un départ.
		if not rang.has(d[0]):
			continue
		if not dist.has(d[0]) or d[1] < dist[d[0]]:
			dist[d[0]] = float(d[1])
			_empiler(tas, [dist[d[0]], rang[d[0]], d[0]])
	var faits := {}
	while not tas.is_empty():
		var u: String = _depiler(tas)[2]
		if faits.has(u):
			continue
		faits[u] = true
		for e in voisins.get(u, []):
			var c: float = dist[u] + e[2]
			if c < dist.get(e[0], INF):
				dist[e[0]] = c
				prec[e[0]] = u
				km[e[0]] = e[1]
				_empiler(tas, [c, rang[e[0]], e[0]])
	return {"dist": dist, "prec": prec, "km": km}

# situation : "chez_soi", "par_mer", "aucune" (armée embarquée, en garnison, en renfort) ou "" (ailleurs).
# sources : villes amies qui peuvent nourrir (à soi, pas coloniales, pas assiégées par un autre).
# hostiles : villes hostiles. menaces : lieux_menaces().
# Rend {etat: chez_soi | par_mer | ouverte | coupee} et, ouverte, depuis, km, chemin (de la source à l'armée).
static func chercher_ligne(situation: String, graphe: Dictionary, position: Array, departs: Array,
		sources: Dictionary, hostiles: Dictionary, menaces: Dictionary) -> Dictionary:
	if situation != "":
		return {"etat": situation}
	var lieux: Dictionary = graphe["lieux"]
	var d := _dijkstra(lieux, graphe["voisins"], departs)
	var candidates := []
	for id in lieux:
		var p: Array = lieux[id]
		if sources.has(id) and d.dist.has(id) and _distance(p, position) < LIGNE_KM:
			candidates.append(id)
	var rang := {}
	for id in lieux:
		rang[id] = rang.size()
	# Tri stable comme en JS : à coût égal, l'ordre des lieux départage.
	candidates.sort_custom(func(a, b): return d.dist[a] < d.dist[b] or (d.dist[a] == d.dist[b] and rang[a] < rang[b]))
	for n in candidates.slice(0, CANDIDATES):
		var chemin := []
		var total := 0.0
		var ok := true
		var u: String = n
		while true:
			chemin.append(u)
			if (u != n and hostiles.has(u)) or menaces.has(u):
				ok = false
				break
			if not d.prec.has(u):
				break
			total += d.km[u]
			u = d.prec[u]
		if ok and total <= LIGNE_KM:
			return {"etat": "ouverte", "depuis": n, "km": roundi(total), "chemin": chemin}
	return {"etat": "coupee"}

# Un jour de ligne ouverte. stock : rations du dépôt de la ville source, null sans dépôt.
static func apport_de_la_ligne(regiments: int, vivres: float, capacite: float, stock) -> Dictionary:
	if stock != null and stock >= regiments:
		return {"vivres": minf(capacite, vivres + regiments), "stock": stock - regiments}
	return {"vivres": minf(capacite, vivres + regiments * APPORT_SANS_DEPOT), "stock": stock}

# Effectif d'un régiment après les pertes du jour, une ligne ouverte en rendant 40 %.
static func pertes_rendues(hommes_avant: float, hommes_apres: float) -> float:
	if hommes_avant > hommes_apres:
		return hommes_apres + (hommes_avant - hommes_apres) * PART_RENDUE
	return hommes_apres

# ---- Convois ----

# Charge d'un convoi au départ du dépôt (0 : pas de départ).
static func charge_de_convoi(stock: float, demande: float, route: bool) -> float:
	if stock < CONVOI_MINIMUM or not route:
		return 0.0
	return minf(minf(stock, demande), CONVOI_CHARGE)

# Envoi d'office d'un dépôt vers l'armée désignée (à terre), après la production du jour.
static func envoi_automatique(capacite: float, vivres: float, stock: float, distance: float, en_route: bool,
		route := true) -> float:
	var manque := capacite - vivres
	if not route or en_route or distance <= AUTO_DISTANCE_KM or stock < AUTO_STOCK \
			or manque < minf(AUTO_MANQUE, capacite * AUTO_PART):
		return 0.0
	return charge_de_convoi(stock, manque, true)

# Jours de route. troncons : [[km, facteur]], facteur = vitesse du tronçon (route, boue
# de la saison) rapportée à la vitesse de base, celle du domaine « marche ».
static func duree_de_convoi(troncons: Array) -> float:
	var jours := 0.0
	for t in troncons:
		jours += t[0] / (CONVOI_KM_JOUR * t[1])
	return jours

# Livraison : l'armée prend ce qu'elle peut porter, un reste de 10 rations et plus rentre au dépôt.
# Si le dépôt n'existe plus, l'appelant ignore le stock rendu.
static func livraison(charge: float, vivres: float, capacite: float, stock: float, capacite_depot: float) -> Dictionary:
	var pris := minf(charge, capacite - vivres)
	var reste := charge - pris
	if reste >= CONVOI_MINIMUM:
		stock = minf(capacite_depot, stock + reste)
	return {"vivres": vivres + pris, "stock": stock}

# Seule l'arrivée compte : le convoi ne se déplace pas sur la carte, il est jugé à sa date.
# ligne : résultat de chercher_ligne() pour l'armée ce jour-là ; null si l'armée a disparu.
# Livré si l'armée est chez elle, ravitaillée par mer ou reliée à une ville amie ;
# ATTEND si elle est embarquée ou en garnison ; perdu si sa ligne est coupée.
static func sort_a_l_arrivee(ligne) -> String:
	if ligne == null:
		return RENDU
	match ligne["etat"]:
		"chez_soi", "par_mer", "ouverte":
			return LIVRE
		"aucune":
			return ATTEND
	return PERDU

# ---- Réseau des relais : lieux reliés, isolés, verrous ----

# voisins : {id: [ids]} dans un ordre fixe. ordre : tous les lieux. sources : chefs-lieux
# ouverts. fermes : lieux occupés ou assiégés. chefs, forts : ensembles {id: true}.
# Rend {id: {relie, source, ligne, front, impact, priorite, rempart}}.
static func reseau(voisins: Dictionary, ordre: Array, sources: Array, fermes: Dictionary,
		chefs: Dictionary, forts: Dictionary) -> Dictionary:
	var lignes := {}
	var file := sources.duplicate()
	for id in file:
		lignes[id] = [id]
	var i := 0
	while i < file.size():
		var id: String = file[i]
		i += 1
		for v in voisins[id]:
			if not fermes.has(v) and not lignes.has(v):
				lignes[v] = lignes[id] + [v]
				file.append(v)
	var impact := _verrous(voisins, sources, fermes)
	var priorite := {}
	var vus := {}
	for id in ordre:
		if chefs.has(id) or fermes.has(id) or lignes.has(id) or vus.has(id):
			continue
		var poche := [id]
		var bord := {}
		vus[id] = true
		var k := 0
		while k < poche.size():
			for v in voisins[poche[k]]:
				if fermes.has(v):
					bord[v] = true
				elif not vus.has(v):
					vus[v] = true
					poche.append(v)
			k += 1
		for v in bord:
			if chefs.has(v) or voisins[v].any(func(u): return lignes.has(u)):
				priorite[v] = priorite.get(v, 0) + poche.size()
	var infos := {}
	for id in ordre:
		var ligne: Array = lignes.get(id, [])
		infos[id] = {"relie": not ligne.is_empty(), "source": ligne[0] if ligne else "", "ligne": ligne,
			"front": fermes.has(id) or voisins[id].any(func(v): return fermes.has(v)),
			"impact": impact.get(id, 0), "priorite": priorite.get(id, 0),
			"rempart": _rempart(id, voisins, lignes, forts)}
	return infos

# Nombre de lieux qui perdraient toute voie vers une source si ce lieu tombait
# (points d'articulation, parcours en profondeur sans récursion).
static func _verrous(voisins: Dictionary, sources: Array, fermes: Dictionary) -> Dictionary:
	var num := {}
	var bas := {}
	var impact := {}
	var depots := {}
	for s in sources:
		depots[s] = true
	# Cadre : [lieu, parent, voisins, prochain indice, retour, taille, perdus].
	var pile := [["", "#", sources, 0, 0, 1, 0]]
	num[""] = 0
	while not pile.is_empty():
		var f: Array = pile.back()
		if f[3] < f[2].size():
			var v: String = f[2][f[3]]
			f[3] += 1
			if v == f[1] or fermes.has(v):
				continue
			if num.has(v):
				f[4] = mini(f[4], num[v])
			else:
				num[v] = num.size()
				pile.append([v, f[0], voisins[v], 0, 0 if depots.has(v) else num[v], 1, 0])
			continue
		pile.pop_back()
		bas[f[0]] = f[4]
		impact[f[0]] = f[6]
		if not pile.is_empty():
			var p: Array = pile.back()
			p[5] += f[5]
			p[4] = mini(p[4], f[4])
			if f[4] >= num[p[0]]:
				p[6] += f[5]
	return impact

# Fort voisin le plus proche par les relais (trois étapes au plus), pour l'appui des forts.
static func _rempart(id: String, voisins: Dictionary, lignes: Dictionary, forts: Dictionary) -> Array:
	if not forts.has(id) or not lignes.has(id):
		return []
	var file := [[id]]
	var vus := {id: true}
	var i := 0
	while i < file.size():
		var chemin: Array = file[i]
		i += 1
		if chemin.size() > 3:
			continue
		for v in voisins[chemin.back()]:
			if vus.has(v) or not lignes.has(v):
				continue
			var suite: Array = chemin + [v]
			if forts.has(v):
				return suite
			file.append(suite)
			vus[v] = true
	return []

# Distance en km entre deux points [x, y], en réels doubles (pas de Vector2).
static func _distance(p: Array, q: Array) -> float:
	return sqrt((p[0] - q[0]) * (p[0] - q[0]) + (p[1] - q[1]) * (p[1] - q[1]))

# ---- Tas binaire pour Dijkstra, ordonné par [coût, rang] ----

static func _avant(a: Array, b: Array) -> bool:
	return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])

static func _empiler(tas: Array, e: Array) -> void:
	tas.append(e)
	var i := tas.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if not _avant(tas[i], tas[p]):
			break
		var t = tas[i]
		tas[i] = tas[p]
		tas[p] = t
		i = p

static func _depiler(tas: Array) -> Array:
	var haut: Array = tas[0]
	var dernier: Array = tas.pop_back()
	if tas.is_empty():
		return haut
	tas[0] = dernier
	var i := 0
	while true:
		var m := i
		for f in [2 * i + 1, 2 * i + 2]:
			if f < tas.size() and _avant(tas[f], tas[m]):
				m = f
		if m == i:
			break
		var t = tas[i]
		tas[i] = tas[m]
		tas[m] = t
		i = m
	return haut
