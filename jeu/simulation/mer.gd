extends RefCounted

# Domaine « mer » : flottes, navigation libre, embarquement, routes maritimes,
# vivres et coups de mer. Règles pures : mer_regles.gd (docs/regles/mer.md) ;
# grille de mer et trajets : mer_grille.gd (donnees/1607/mer.json).
#
# monde.etat["mer"] :
#   flottes : id -> {camp, nom, navires {type: nombre}, x, y, port, chemin [[x, y]…],
#             vers, mode, eau, cale, vivres, bord [ids d'armées], pret (jour)}
#     port : lieu où la flotte mouille ("" en mer) ; vers : port visé ("" pour un point en mer) ;
#     pret : jour où les chaloupes ont fini (embarquement, débarquement).
#   routes : routes maritimes établies, paires [a, b] de ports triées.
#   tempetes : [{x, y, rayon, vx, vy, jours}], visibles et en mouvement.
#   blocus, course : ports bloqués et côtes pillées du jour (mer_ordres.gd, qui tient
#   aussi les champs suit, abri, mission et cible des flottes).
# Les flottes vont où l'on clique sur la mer (décision de Baptiste du 17 décembre),
# à l'allure que leur donnent le vent du mois, les courants et la saison.
# Les autres domaines sont lus par monde.DOMAINES (troupes et marche lisent la mer).

const Regles = preload("res://simulation/mer_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const Ordres = preload("res://simulation/mer_ordres.gd")
const Pirates = preload("res://simulation/pirates.gd")
const CombatRegles = preload("res://simulation/mer_combat_regles.gd")

# Types de navires (table SHIP du bloc 019) : vitesse ancienne, places, entretien, guerre.
const NAVIRES := {
	"vaisseau": {"sp": 85.0, "cap": 0.0, "up": 0.45, "war": 1, "role": "lourd"},
	"galion": {"sp": 75.0, "cap": 0.25, "up": 0.3, "war": 1, "role": "lourd"},
	"fregate": {"sp": 110.0, "cap": 0.0, "up": 0.2, "war": 1, "role": "leger"},
	"sloop": {"sp": 120.0, "cap": 0.0, "up": 0.08, "war": 1, "role": "leger"},
	"flute": {"sp": 80.0, "cap": 1.0, "up": 0.05, "war": 0, "role": "charge"},
}
const PLACES := {"infanterie": 1, "tirailleurs": 1, "cavalerie": 2, "cavalerie légère": 2, "artillerie": 3}
const TEMPETES_MAX := 4
const ACHAT_MAX := 50      # navires d'un type armés d'un coup
const CHASSE_KM := 300.0   # une escadre à cette distance d'un port guette les convois
const DEBARQUEMENT_KM := 60.0   # lieu le plus proche où une flotte peut mettre ses troupes à terre
# Zones de mer où naissent les tempêtes (bloc 019, ZONES) : [lon, lat, « en Manche »].
const ZONES := [[-2.5, 50.1, "dans la Manche"], [3, 55, "en mer du Nord"], [18, 56, "en Baltique"],
	[-4.5, 45.5, "dans le golfe de Gascogne"], [-5, 53.5, "en mer d'Irlande"], [-30, 48, "dans l'Atlantique Nord"],
	[-60, 29, "en mer des Sargasses"], [-62, 48, "dans le golfe du Saint-Laurent"],
	[-51, 45, "sur le Grand Banc de Terre-Neuve"], [-65.8, 45, "dans la baie de Fundy"],
	[-68.5, 43, "dans le golfe du Maine"], [-75.5, 36.8, "au large de la Chesapeake"],
	[-79.5, 28, "au large de la Floride"], [-90, 25, "dans le golfe du Mexique"], [-77, 15, "en mer des Caraïbes"],
	[-63, 16, "en mer des Antilles"], [-5.8, 35.95, "au détroit de Gibraltar"], [-36, -9, "au large du Brésil"],
	[-56, -35.5, "dans le Río de la Plata"], [-79, -12, "dans le Pacifique, au large du Pérou"],
	[-67, -56.5, "au large du cap Horn"], [2, 2, "dans le golfe de Guinée"], [-28, 38.5, "au large des Açores"],
	[-15.5, 28.3, "au large des Canaries"], [-24, 15, "au large du Cap-Vert"],
	[5, 39, "en Méditerranée occidentale"], [-76.5, 24.5, "aux Bahamas"]]

const TEXTES := {
	"mal_formee": "Ordre de flotte mal formé.",
	"inconnue": "Flotte inconnue.",
	"pas_a_vous": "Cette flotte n'est pas à vous.",
	"chaloupes": "Les chaloupes font encore la navette.",
	"sans_mouillage": "%s n'a pas de mouillage.",
	"pas_en_mer": "Ce point n'est pas en mer.",
	"sans_route": "Aucune route par mer vers ce point.",
	"armee_inconnue": "Armée inconnue.",
	"pas_au_port": "L'armée doit attendre au port où mouille la flotte.",
	"en_route": "L'armée est en route.",
	"deja_a_bord": "Cette armée est déjà à bord.",
	"garnison": "Une garnison ne quitte pas ses murs.",
	"trop_lourde": "Pas assez de places : %d libres, il en faut %d.",
	"vide": "Aucune troupe à bord.",
	"sans_rivage": "Aucun lieu où débarquer à moins de %d km.",
	"meme_port": "Les deux ports sont les mêmes.",
	"deja_route": "Cette route maritime existe déjà.",
	"pas_de_port": "%s n'est pas un port.",
	"sans_chantier": "%s n'a pas de chantier naval.",
	"petit_chantier": "%s n'arme que des flûtes (chantier de navires de charge).",
	"port_ennemi": "%s est aux mains d'un ennemi.",
	"sans_navire": "Aucun navire demandé.",
	"pauvre": "Il faut %d or.",
	"impayes": "Les équipages de %s ne sont pas payés ce mois-ci.",
	"achat": "%s : %d navires sortent du chantier de %s.",
	"commande": "Chantier de %s : commande payée %d or, livraison dans %d jours.",
	"chantier_occupe": "Le chantier de %s est occupé (encore %d jours).",
	"chantier_perdu": "%s est tombé : les navires en chantier sont perdus.",
	"arrivee": "%s mouille à %s.",
	"arrivee_mer": "%s est arrivée.",
	"embarque": "%s embarque sur %s : départ possible dans %d heures.",
	"debarque": "%s débarque à %s : à terre dans %d heures.",
	"tempete": "Tempête %s : %s perd %d navires.",
	"ouragan": "Un ouragan frappe %s : %d navires perdus.",
	"tempete_hiver": "Tempête d'hiver au large : %s perd %d navires.",
	"soif": "%s manque d'eau au large : %d navires abandonnés.",
	"faim": "%s n'a plus de vivres : %d navires désarmés.",
	"perdue": "%s a sombré.",
	"neuve": "%s n'a pas besoin de réparation.",
	"reparer_au_port": "On répare au mouillage d'un port à soi, à l'arrêt.",
	"repare": "%s sort du radoub : %d or.",
	"noyes": "%d hommes de %s périssent avec les navires.",
}

static func preparer(monde) -> void:
	monde.etat["mer"] = {"flottes": {}, "routes": [], "tempetes": []}
	for f in Donnees.lire("puissances").get("flottes", []):
		creer_flotte(monde, String(f.puissance), String(f.nom), String(f.port), f.navires)
	for r in Donnees.lire("lieux").get("liaisons_maritimes", []):
		if not Grille.mouillage(r[0]).is_empty() and not Grille.mouillage(r[1]).is_empty():
			_ajouter_route(monde, String(r[0]), String(r[1]))
	Combat.verifier(monde)

static func verifier_donnees(monde) -> String:
	var e = monde.etat.get("mer")
	if not (e is Dictionary and e.get("flottes") is Dictionary):
		preparer(monde)
	Combat.verifier(monde)
	return ""

# Nouvelle flotte au mouillage d'un port ; rend son identifiant ("" sans mouillage).
static func creer_flotte(monde, camp: String, nom: String, port: String, navires: Dictionary) -> String:
	var m := Grille.mouillage(port)
	if m.is_empty():
		return ""
	var n := {}
	for k in NAVIRES:
		if int(navires.get(k, 0)) > 0:
			n[k] = int(navires[k])
	var id: String = monde.nouvel_id("f")
	monde.etat["mer"].flottes[id] = {"camp": camp, "nom": nom, "navires": n, "x": m[0], "y": m[1],
		"port": port, "chemin": [], "vers": "", "mode": "large", "eau": Regles.EAU, "cale": Regles.CALE,
		"vivres": Regles.VIVRES, "bord": [], "pret": 0.0}
	return id

# ---- Un pas : les flottes avancent, les tempêtes dérivent ; chaque jour, vivres et coups de mer ----

static func pas(monde) -> void:
	var e: Dictionary = monde.etat["mer"]
	var dt := 1.0 / Temps.PAS_PAR_JOUR
	var jour := Temps.jour(monde)
	var mois := Temps.mois_de(jour)
	# Le plus souvent, aucune flotte ne suit ni ne navigue : rien à trier.
	var actives := false
	for f in e.flottes.values():
		if not f.chemin.is_empty() or (f.has("suit") and f.suit != ""):
			actives = true
			break
	for id in (_ids(e.flottes) if actives else []):
		var f: Dictionary = e.flottes[id]
		if f.get("suit", "") != "" and jour >= f.pret:
			Ordres.suivre_pas(monde, f)
		if not f.chemin.is_empty() and jour >= f.pret:
			_naviguer(monde, f, dt, mois)
	for s in e.tempetes:
		s.x += s.vx * dt
		s.y += s.vy * dt
	if Temps.nouveau_mois(monde):
		for id in _ids(e.flottes):
			_entretien(monde, id)
			_user(monde, id)
	if Temps.nouveau_jour(monde):
		var armees: Dictionary = monde.DOMAINES["troupes"].armees(monde)
		for id in _ids(e.flottes):
			e.flottes[id].bord = e.flottes[id].bord.filter(func(a): return armees.has(a))
		for id in _ids(e.flottes):
			_journee(monde, id)
		_tempetes(monde, mois)
		_livrer(monde)
		Ordres.journee(monde)
		for id in _ids(e.flottes):
			if flotte(monde, id).navires.is_empty():
				_sombrer(monde, id)
	Pirates.pas(monde)
	Combat.pas(monde)

static func _ids(d: Dictionary) -> Array:
	var ids := d.keys()
	ids.sort()
	return ids

static func _naviguer(monde, f: Dictionary, dt: float, mois: int) -> void:
	var budget := dt
	f.port = ""
	while budget > 0.0 and not f.chemin.is_empty():
		var p: Array = f.chemin[0]
		var dx: float = p[0] - f.x
		var dy: float = p[1] - f.y
		var d := sqrt(dx * dx + dy * dy)
		if d < 1e-9:
			f.chemin.pop_front()
			continue
		var besoin := d / vitesse(f, f.x, f.y, dx / d, dy / d, mois)
		if besoin <= budget:
			f.x = float(p[0])
			f.y = float(p[1])
			budget -= besoin
			f.chemin.pop_front()
		else:
			f.x += dx * budget / besoin
			f.y += dy * budget / besoin
			budget = 0.0
	if f.chemin.is_empty() and f.get("suit", "") == "":
		if f.vers != "":
			f.port = f.vers
			_avis(monde, f.camp, TEXTES.arrivee % [f.nom, _nom(f.port)])
		else:
			_avis(monde, f.camp, TEXTES.arrivee_mer % f.nom)
		f.vers = ""

# Allure en km par jour au point (x, y), cap (hx, hy), mois 0-11.
static func vitesse(f: Dictionary, x: float, y: float, hx: float, hy: float, mois: int) -> float:
	var cote := Grille.cote(x, y)
	return Regles.ALLURE_LARGE * Regles.ratio(f.navires, NAVIRES) \
		* Regles.multiplicateur(x, y, hx, hy, mois, cote) * Regles.multiplicateur_saison(mois) \
		* (0.85 if f.mode == "cote" and cote else 1.0) * Regles.effet_usure(float(f.get("usure", 0.0)))

static func _journee(monde, id: String) -> void:
	var f := flotte(monde, id)
	var lieu := "large"
	if f.port != "" and _maitre(monde, f.port) == f.camp:
		lieu = "port ami"
	elif f.port != "" or Grille.cote(f.x, f.y):
		lieu = "côte"
	var r := Regles.journee({"lieu": lieu, "eau": f.eau, "cale": f.cale, "vivres": f.vivres,
		"jour": int(floor(Temps.jour(monde)))})
	f.eau = r.eau
	f.cale = r.cale
	f.vivres = r.vivres
	if r.perte > 0.0:
		var n := couler(monde, id, r.perte)
		if n > 0:
			_avis(monde, f.camp, (TEXTES.soif if f.eau < 0 else TEXTES.faim) % [f.nom, n])

# Solde des équipages des compagnies, chaque mois, arrondie (or par navire et par mois,
# moitié pour une flotte mise à l'abri, comme dans la V250). Les couronnes la paient dans
# leur budget (Economie.budget, solde_des_flottes ci-dessous). Caisse trop maigre : rien n'est payé,
# un avis le dit (pas encore de désertion des équipages).
static func _entretien(monde, id: String) -> void:
	var f := flotte(monde, id)
	if monde.DOMAINES["economie"].puissance(f.camp):
		return
	var montant := floorf(Regles.entretien(f.navires, NAVIRES, f.get("abri", false)) + 0.5)
	if montant > 0 and not monde.DOMAINES["economie"].payer(monde, f.camp, montant):
		_avis(monde, f.camp, TEXTES.impayes % f.nom)

# Usure du mois ; l'ordinateur répare au port ami s'il en a les moyens (120 or de marge).
static func _user(monde, id: String) -> void:
	var f := flotte(monde, id)
	var tempete := false
	for s in tempetes(monde):
		if pow(f.x - s.x, 2) + pow(f.y - s.y, 2) < s.rayon * s.rayon:
			tempete = true
	f["usure"] = Regles.usure_du_mois(float(f.get("usure", 0.0)), f.port == "", tempete)
	if Combat.humain(monde, f.camp) or float(f.usure) < 6.0 or refus_reparer_ici(monde, id) != "":
		return
	var prix := prix_reparation(monde, id)
	if monde.DOMAINES["economie"].caisse(monde, f.camp) >= prix + 120 and monde.DOMAINES["economie"].payer(monde, f.camp, prix):
		f.usure = 0.0

static func prix_reparation(monde, id: String) -> int:
	var f := flotte(monde, id)
	var n := 0
	for k in f.get("navires", {}):
		n += int(f.navires[k])
	return Regles.prix_reparation(n, float(f.get("usure", 0.0)))

# Réparer : la flotte au mouillage d'un port tenu par son camp, à l'arrêt, usée.
static func refus_reparer_ici(monde, id: String) -> String:
	var f := flotte(monde, id)
	if float(f.get("usure", 0.0)) <= 0.0:
		return TEXTES.neuve % f.nom
	if f.port == "" or _maitre(monde, f.port) != f.camp or not f.chemin.is_empty():
		return TEXTES.reparer_au_port
	return ""

static func refus_reparer(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("flotte") is String:
		return TEXTES.mal_formee
	var r := refus_flotte(monde, joueur, d.flotte)
	if r == "":
		r = refus_reparer_ici(monde, d.flotte)
	if r == "" and monde.DOMAINES["economie"].caisse(monde, flotte(monde, d.flotte).camp) < prix_reparation(monde, d.flotte):
		r = TEXTES.pauvre % prix_reparation(monde, d.flotte)
	return r

static func reparer(monde, d: Dictionary) -> void:
	var f := flotte(monde, d.flotte)
	var prix := prix_reparation(monde, d.flotte)
	if monde.DOMAINES["economie"].payer(monde, f.camp, prix):
		f.usure = 0.0
		_avis(monde, f.camp, TEXTES.repare % [f.nom, prix])

static func _tempetes(monde, mois: int) -> void:
	var e: Dictionary = monde.etat["mer"]
	var h = monde.hasard
	if e.tempetes.size() < TEMPETES_MAX and h.reel() < Regles.naissance_tempete(Temps.saison(monde)):
		var z: Array = ZONES[h.entier(0, ZONES.size() - 1)]
		var p := Carte.km(z[0], z[1])
		var x: float = p[0] + (h.reel() - 0.5) * 220.0
		var y: float = p[1] + (h.reel() - 0.5) * 140.0
		var t := Regles.nouvelle_tempete([h.reel(), h.reel(), h.reel(), h.reel(), h.reel()])
		if Grille.en_mer(x, y):
			t.x = x
			t.y = y
			t.erase("angle")
			e.tempetes.append(t)
	for s in e.tempetes:
		s.jours -= 1
		for id in _ids(e.flottes):
			var f := flotte(monde, id)
			if f.port != "" or pow(f.x - s.x, 2) + pow(f.y - s.y, 2) > s.rayon * s.rayon:
				continue
			if h.reel() < Regles.frappe_tempete(Grille.cote(f.x, f.y)):
				var n := couler(monde, id, Regles.fraction_tempete(h.reel()))
				if n > 0:
					_avis(monde, f.camp, TEXTES.tempete % [_zone(f.x, f.y), f.nom, n])
	e.tempetes = e.tempetes.filter(func(s): return s.jours > 0)
	# Ouragans des Caraïbes, tempêtes d'hiver de l'Atlantique nord : au large seulement.
	for id in _ids(e.flottes):
		var f := flotte(monde, id)
		if f.port != "" or Grille.cote(f.x, f.y):
			continue
		var ll := Carte.lon_lat(f.x, f.y)
		var zone := "ouragan" if Regles.ouragan(ll[0], ll[1], mois) else \
			"tempête" if Regles.tempete_hiver(ll[0], ll[1], mois) else ""
		if zone != "" and h.reel() < Regles.risque_zone(zone):
			var n := couler(monde, id, Regles.fraction_zone(zone, h.reel()))
			if n > 0:
				_avis(monde, f.camp, TEXTES.ouragan % [f.nom, n] if zone == "ouragan" else TEXTES.tempete_hiver % [f.nom, n])

# Perd une fraction des navires (tirages du monde) ; les troupes à bord perdent la
# même part que les places disparues. Rend le nombre de navires perdus.
static func couler(monde, id: String, fraction: float) -> int:
	var f := flotte(monde, id)
	return retirer(monde, id, Regles.pertes(f.navires, NAVIRES, fraction, func(): return monde.hasard.reel()))

# Retire des navires {type: nombre} (tempête, bataille) ; les troupes à bord perdent la même
# part que les places disparues. Rend le nombre de navires retirés.
static func retirer(monde, id: String, perdus: Dictionary) -> int:
	var f := flotte(monde, id)
	var avant := Regles.capacite(f.navires, NAVIRES)
	var total := 0
	for k in perdus:
		total += int(perdus[k])
		if f.navires.has(k):
			f.navires[k] -= int(perdus[k])
			if f.navires[k] <= 0:
				f.navires.erase(k)
	var apres := Regles.capacite(f.navires, NAVIRES)
	if avant > 0 and apres < avant:
		var part := 1.0 - float(apres) / avant
		var Troupes = monde.DOMAINES["troupes"]
		for a in f.bord:
			var hommes: float = Troupes.effectif(monde, a) * part
			if hommes >= 1.0:
				_avis(monde, f.camp, TEXTES.noyes % [int(hommes), Troupes.armee(monde, a).get("nom", a)])
			Troupes.pertes(monde, a, hommes)
	return total

static func _sombrer(monde, id: String) -> void:
	var f := flotte(monde, id)
	var Troupes = monde.DOMAINES["troupes"]
	for a in f.bord:
		Troupes.pertes(monde, a, Troupes.effectif(monde, a))
	_avis(monde, f.camp, TEXTES.perdue % f.nom)
	monde.etat["mer"].flottes.erase(id)

# ---- Lu par les autres domaines et l'affichage ----

# Solde mensuelle des flottes d'un camp (or, non arrondie).
static func solde_des_flottes(monde, camp: String) -> float:
	var s := 0.0
	for id in _ids(flottes(monde)):
		var f := flotte(monde, id)
		if f.camp == camp:
			s += Regles.entretien(f.navires, NAVIRES, f.get("abri", false))
	return s

static func flottes(monde) -> Dictionary:
	return monde.etat["mer"].flottes

static func flotte(monde, id: String) -> Dictionary:
	return flottes(monde).get(id, {})

static func tempetes(monde) -> Array:
	return monde.etat["mer"].tempetes

static func routes(monde) -> Array:
	return monde.etat["mer"].routes

static func route_maritime(monde, a: String, b: String) -> bool:
	return routes(monde).has([a, b] if a < b else [b, a])

# Flotte qui porte l'armée, "" si elle est à terre.
static func a_bord(monde, armee: String) -> String:
	var fl: Dictionary = monde.etat["mer"].flottes
	for id in fl:
		if fl[id].bord.has(armee):
			return id
	return ""

static func position(monde, id: String) -> Array:
	var f := flotte(monde, id)
	return [] if f.is_empty() else [f.x, f.y]

static func places(monde, armee: String) -> int:
	var Troupes = monde.DOMAINES["troupes"]
	var n := 0
	for u in Troupes.armee(monde, armee).get("regiments", []):
		n += int(PLACES.get(_genre(u.type), 1))
	return n

static func places_prises(monde, id: String) -> int:
	var n := 0
	for a in flotte(monde, id).get("bord", []):
		n += places(monde, a)
	return n

static func capacite(monde, id: String) -> int:
	return Regles.capacite(flotte(monde, id).get("navires", {}), NAVIRES)

static func guerre(monde, id: String) -> int:
	var n := 0
	var f := flotte(monde, id)
	for k in f.get("navires", {}):
		n += int(f.navires[k]) * int(NAVIRES[k].war)
	return n

# Durée d'un trajet de port à port (jours), avec les vents du mois et une flotte donnée.
static func duree_route(monde, port_a: String, port_b: String, navires: Dictionary, jour: float) -> float:
	var a := Grille.mouillage(port_a)
	var b := Grille.mouillage(port_b)
	if a.is_empty() or b.is_empty():
		return INF
	var pts: Array = [a] + Grille.trajet(a[0], a[1], b[0], b[1])
	if pts.size() < 2:
		return INF
	return float(Regles.traversee(navires, NAVIRES, "large", pts, jour,
		func(x, y): return Grille.cote(x, y)).jours)

# Part de la cargaison d'un convoi perdue à l'arrivée (contrat avec le commerce) : un convoi
# mal escorté (guerre × 4 < charge) est pris si une escadre d'au moins 8 navires de guerre
# croise à moins de CHASSE_KM de l'un des deux ports (si camp est donné : une escadre
# d'un ennemi de ce camp ; sinon toute escadre). Un seul tirage, donné par l'appelant :
# sous le risque, il fixe aussi la part perdue.
static func interception(monde, port_a: String, port_b: String, escorte: int, charge: int, _jour: float,
		tirage: float, camp := "", flotte_argent := false) -> float:
	# Pirates qui guettent la route : le même tirage décide, puis sert, recalé, aux escadres.
	var ma := Grille.mouillage(port_a)
	var mb := Grille.mouillage(port_b)
	if not ma.is_empty() and not mb.is_empty() and not Pirates.bandes(monde).is_empty():
		var bd := Pirates.guetteur(monde, ma, mb)
		if bd != "":
			var p := CombatRegles.risque_convoi_pirates(escorte, int(Pirates.bande(monde, bd).n), flotte_argent)
			if tirage < p:
				Pirates.convoi_pris(monde, bd, camp)
				return 0.5
			tirage = (tirage - p) / (1.0 - p)
	if not Regles.convoi_expose(escorte, charge):
		return 0.0
	# Les patrouilles du camp du convoi près des ports s'ajoutent à son escorte.
	if camp != "":
		var points := [Grille.mouillage(port_a), Grille.mouillage(port_b)].filter(func(m): return not m.is_empty())
		escorte += Ordres.patrouille_pres(monde, camp, points, CHASSE_KM)
		if not Regles.convoi_expose(escorte, charge):
			return 0.0
	var chasse := false
	var patrouille := false
	for id in _ids(flottes(monde)):
		var f := flotte(monde, id)
		if guerre(monde, id) < 8 or f.camp == camp or f.get("abri", false) \
				or (camp != "" and not monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, f.camp)):
			continue
		for p in [port_a, port_b]:
			var m := Grille.mouillage(p)
			if not m.is_empty() and pow(f.x - m[0], 2) + pow(f.y - m[1], 2) < CHASSE_KM * CHASSE_KM:
				chasse = true
				patrouille = patrouille or f.get("mission", "") in ["patrouille", "course"]
	var risque := Regles.risque_convoi(escorte, charge, patrouille) if chasse else 0.0
	if tirage >= risque:
		return 0.0
	return Regles.fraction_convoi(tirage / risque)

# ---- Ordres (appelés par commandes/mer/) ----

static func refus_flotte(monde, joueur: String, id: String) -> String:
	var f := flotte(monde, id)
	if f.is_empty():
		return TEXTES.inconnue
	if not monde.DOMAINES["troupes"].commande_par(monde, joueur, f.camp):
		return TEXTES.pas_a_vous
	if Temps.jour(monde) < f.pret:
		return TEXTES.chaloupes
	if Combat.engagee(monde, id):
		return Combat.TEXTES.engagee % f.nom
	return ""

# But d'une navigation : {port} ou {x, y}. Rend {chemin, vers} ou {refus}.
static func _but(monde, id: String, d: Dictionary) -> Dictionary:
	var f := flotte(monde, id)
	var cible := []
	var vers := ""
	if d.get("port") is String:
		vers = d.port
		cible = Grille.mouillage(vers)
		if cible.is_empty():
			return {"refus": TEXTES.sans_mouillage % _nom(vers)}
	elif (d.get("x") is float or d.get("x") is int) and (d.get("y") is float or d.get("y") is int):
		cible = [float(d.x), float(d.y)]
		if not Grille.en_mer(cible[0], cible[1]):
			return {"refus": TEXTES.pas_en_mer}
	else:
		return {"refus": TEXTES.mal_formee}
	var mode: String = d.mode if d.get("mode") in ["large", "cote"] else f.mode
	var ch := Grille.trajet(f.x, f.y, cible[0], cible[1], mode == "cote")
	if ch.is_empty():
		return {"refus": TEXTES.sans_route}
	return {"chemin": ch, "vers": vers}

static func refus_naviguer(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("flotte") is String:
		return TEXTES.mal_formee
	var r := refus_flotte(monde, joueur, d.flotte)
	return r if r != "" else String(_but(monde, d.flotte, d).get("refus", ""))

static func naviguer(monde, d: Dictionary) -> void:
	var f := flotte(monde, d.flotte)
	var b := _but(monde, d.flotte, d)
	f.chemin = b.chemin
	f.vers = b.vers
	f["poursuite"] = ""
	f.suit = ""
	f.abri = false
	if f.get("mission", "") == "blocus":
		f.mission = ""
	if d.get("mode") in ["large", "cote"]:
		f.mode = d.mode

# Aperçu d'une navigation : {km, jours} à l'allure du moment, ou {refus}.
static func apercu(monde, d: Dictionary) -> Dictionary:
	var b := _but(monde, d.get("flotte", ""), d) if not flotte(monde, d.get("flotte", "")).is_empty() \
		else {"refus": TEXTES.inconnue}
	if b.has("refus"):
		return b
	var f := flotte(monde, d.flotte)
	var pts: Array = [[f.x, f.y]] + b.chemin
	var mode: String = d.mode if d.get("mode") in ["large", "cote"] else f.mode
	var r := Regles.traversee(f.navires, NAVIRES, mode, pts, Temps.jour(monde),
		func(x, y): return Grille.cote(x, y))
	# Marges à l'arrivée si tout le trajet se fait au large (V250, haute_mer.gd) :
	# la cale nourrit l'équipage au large ; sans cale, l'eau et les vivres.
	r.marge_cale = int(f.cale) - int(r.jours) if int(f.cale) > 0 else 0
	r.marge_eau = int(f.eau) - int(r.jours)
	# Tant que la cale dure, les vivres sont remis au plein chaque jour (Regles.journee).
	r.marge_vivres = Regles.VIVRES - maxi(0, int(r.jours) - int(f.cale)) if int(f.cale) > 0 \
		else int(f.vivres) - int(r.jours)
	r.cale = int(f.cale) > 0
	return r

static func refus_embarquer(monde, joueur: String, d: Dictionary) -> String:
	if not (d.get("flotte") is String and d.get("armee") is String):
		return TEXTES.mal_formee
	var r := refus_flotte(monde, joueur, d.flotte)
	if r != "":
		return r
	var f := flotte(monde, d.flotte)
	var Troupes = monde.DOMAINES["troupes"]
	var Marche = monde.DOMAINES["marche"]
	var a: Dictionary = Troupes.armee(monde, d.armee)
	if a.is_empty():
		return TEXTES.armee_inconnue
	if not Troupes.commande_par(monde, joueur, a.camp):
		return TEXTES.pas_a_vous
	if a.get("place", false):
		return TEXTES.garnison
	if a_bord(monde, d.armee) != "":
		return TEXTES.deja_a_bord
	if Marche.en_marche(monde, d.armee):
		return TEXTES.en_route
	if f.port == "" or Marche.lieu(monde, d.armee) != f.port:
		return TEXTES.pas_au_port
	var libres := capacite(monde, d.flotte) - places_prises(monde, d.flotte)
	if places(monde, d.armee) > libres:
		return TEXTES.trop_lourde % [libres, places(monde, d.armee)]
	return ""

static func embarquer(monde, d: Dictionary) -> void:
	var f := flotte(monde, d.flotte)
	var Troupes = monde.DOMAINES["troupes"]
	f.bord.append(d.armee)
	Troupes.armee(monde, d.armee).erase("garnison")   # embarquer, c'est quitter la garnison
	f.abri = false
	var n: int = Troupes.armee(monde, d.armee).regiments.size()
	var duree := Regles.duree_embarquement(n)
	f.pret = maxf(f.pret, Temps.jour(monde)) + duree
	_avis(monde, f.camp, TEXTES.embarque % [Troupes.armee(monde, d.armee).nom, f.nom, maxi(1, roundi(duree * 24))])

# Lieu où la flotte peut mettre ses troupes à terre : son port, sinon le lieu le plus
# proche du rivage (plage), "" si aucun à moins de DEBARQUEMENT_KM.
static func rivage(monde, id: String) -> String:
	var f := flotte(monde, id)
	if f.port != "":
		return f.port
	var meilleur := ""
	var court := DEBARQUEMENT_KM * DEBARQUEMENT_KM
	for l in Carte.ids():
		var c := Carte.lieu(l)
		var dd := pow(float(c.x) - f.x, 2) + pow(float(c.y) - f.y, 2)
		if dd < court:
			court = dd
			meilleur = l
	return meilleur

static func refus_debarquer(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("flotte") is String:
		return TEXTES.mal_formee
	var r := refus_flotte(monde, joueur, d.flotte)
	if r != "":
		return r
	var armees: Dictionary = monde.DOMAINES["troupes"].armees(monde)
	if flotte(monde, d.flotte).bord.filter(func(a): return armees.has(a)).is_empty():
		return TEXTES.vide
	if rivage(monde, d.flotte) == "":
		return TEXTES.sans_rivage % int(DEBARQUEMENT_KM)
	return ""

static func debarquer(monde, d: Dictionary) -> void:
	var f := flotte(monde, d.flotte)
	var l := rivage(monde, d.flotte)
	var Marche = monde.DOMAINES["marche"]
	var n := 0
	for a in f.bord:
		if not monde.DOMAINES["troupes"].armees(monde).has(a):
			continue
		Marche.placer(monde, a, l)
		n += monde.DOMAINES["troupes"].armee(monde, a).get("regiments", []).size()
	f.bord = []
	f.chemin = []
	f.vers = ""
	var duree := Regles.duree_debarquement(n)
	f.pret = maxf(f.pret, Temps.jour(monde)) + duree
	_avis(monde, f.camp, TEXTES.debarque % [f.nom, _nom(l), maxi(1, roundi(duree * 24))])

# Armer des navires dans un port qui n'est pas ennemi (taille 2 ou plus : tous les types ;
# taille 1 : flûtes seulement) :
# {port, navires {type: nombre}}. Ils rejoignent la flotte du camp qui y mouille, ou en forment une.
static func prix(navires: Dictionary) -> int:
	var t: Dictionary = Donnees.lire("navires").get("navires", {})
	var p := 0
	for k in navires:
		p += int(t.get(k, {}).get("prix", 0)) * int(navires[k])
	return p

static func camp_du_joueur(monde, joueur: String) -> String:
	var Troupes = monde.DOMAINES["troupes"]
	var c: Dictionary = monde.DOMAINES["compagnie"].compagnies(monde)
	for id in c:
		if Troupes.commande_par(monde, joueur, id):
			return id
	for p in Donnees.lire("puissances").get("puissances", {}):
		if Troupes.commande_par(monde, joueur, p):
			return p
	return ""

static func refus_acheter(monde, joueur: String, d: Dictionary) -> String:
	if not (d.get("port") is String and d.get("navires") is Dictionary):
		return TEXTES.mal_formee
	var camp := camp_du_joueur(monde, joueur)
	if camp == "":
		return TEXTES.pas_a_vous
	var l := Carte.lieu(d.port)
	if not bool(l.get("port", false)):
		return TEXTES.pas_de_port % _nom(d.port)
	if Grille.mouillage(d.port).is_empty():
		return TEXTES.sans_chantier % _nom(d.port)
	# Petit port (taille 1) : un chantier de navires de charge seulement (isYard du bloc 019).
	if int(l.get("taille", 0)) < 2:
		for k in d.navires:
			if k != "flute" and int(d.navires[k]) > 0:
				return TEXTES.petit_chantier % _nom(d.port)
	var m := _maitre(monde, d.port)
	if m != "" and m != camp and monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, m):
		return TEXTES.port_ennemi % _nom(d.port)
	var n := 0
	for k in d.navires:
		var v = d.navires[k]
		if not NAVIRES.has(k) or not (v is int or v is float) or v != floorf(v) or v < 0 or v > ACHAT_MAX:
			return TEXTES.mal_formee
		n += int(d.navires[k])
	if n <= 0:
		return TEXTES.sans_navire
	if monde.DOMAINES["economie"].caisse(monde, camp) < prix(d.navires):
		return TEXTES.pauvre % prix(d.navires)
	if chantiers(monde).has(d.port):
		return TEXTES.chantier_occupe % [_nom(d.port), int(ceil(float(chantiers(monde)[d.port].fin) - Temps.jour(monde)))]
	return ""

# Commande au chantier : payée comptant, les navires sortent de cale au bout du délai du
# type le plus long (navires.json, chantier : jours), comme la V250 (S.fq, bloc 019).
# Un chantier ne prend qu'une commande à la fois.
static func delai_chantier(navires: Dictionary) -> int:
	var t: Dictionary = Donnees.lire("navires").get("navires", {})
	var j := 0
	for k in navires:
		if int(navires[k]) > 0:
			j = maxi(j, int(t.get(k, {}).get("chantier", 0)))
	return j

static func chantiers(monde) -> Dictionary:
	return monde.etat["mer"].get("chantiers", {})

static func acheter(monde, joueur: String, d: Dictionary) -> void:
	var camp := camp_du_joueur(monde, joueur)
	var cout := prix(d.navires)
	if not monde.DOMAINES["economie"].payer(monde, camp, cout):
		return
	var n := {}
	for k in d.navires:
		if int(d.navires[k]) > 0:
			n[k] = int(d.navires[k])
	var jours := delai_chantier(n)
	chantiers(monde)[d.port] = {"camp": camp, "navires": n, "fin": floorf(Temps.jour(monde)) + jours}
	_avis(monde, camp, TEXTES.commande % [_nom(d.port), cout, jours])

# Chaque jour : les navires finis rejoignent la flotte du camp qui mouille au port, ou en forment une.
# Un port passé à l'ennemi garde les navires.
static func _livrer(monde) -> void:
	var c := chantiers(monde)
	var jour := Temps.jour(monde)
	for port in c.keys():
		var q: Dictionary = c[port]
		if jour < float(q.fin):
			continue
		c.erase(port)
		var m := _maitre(monde, port)
		if m != "" and m != q.camp and monde.DOMAINES["diplomatie"].en_guerre_de(monde, q.camp, m):
			_avis(monde, q.camp, TEXTES.chantier_perdu % _nom(port))
			continue
		var id := ""
		for f in _ids(flottes(monde)):
			if flotte(monde, f).camp == q.camp and flotte(monde, f).port == port and flotte(monde, f).chemin.is_empty():
				id = f
		if id == "":
			id = creer_flotte(monde, q.camp, "Flotte de %s" % _nom(port), port, q.navires)
		else:
			for k in q.navires:
				flotte(monde, id).navires[k] = int(flotte(monde, id).navires.get(k, 0)) + int(q.navires[k])
		var total := 0
		for k in q.navires:
			total += int(q.navires[k])
		_avis(monde, q.camp, TEXTES.achat % [flotte(monde, id).nom, total, _nom(port)])

static func refus_route(monde, joueur: String, d: Dictionary) -> String:
	if not (d.get("a") is String and d.get("b") is String):
		return TEXTES.mal_formee
	if d.a == d.b:
		return TEXTES.meme_port
	for p in [d.a, d.b]:
		if not bool(Carte.lieu(p).get("port", false)):
			return TEXTES.pas_de_port % _nom(p)
		if Grille.mouillage(p).is_empty():
			return TEXTES.sans_mouillage % _nom(p)
	if route_maritime(monde, d.a, d.b):
		return TEXTES.deja_route
	if joueur == "":
		return TEXTES.pas_a_vous
	return ""

static func etablir_route(monde, d: Dictionary) -> void:
	_ajouter_route(monde, d.a, d.b)

static func _ajouter_route(monde, a: String, b: String) -> void:
	var r := [a, b] if a < b else [b, a]
	var routes_: Array = monde.etat["mer"].routes
	if not routes_.has(r):
		routes_.append(r)
		routes_.sort()

# ---- Aides ----

static func _maitre(monde, lieu: String) -> String:
	return monde.DOMAINES["sieges"].maitre(monde, lieu)

static func _genre(type: String) -> String:
	return String(preload("res://simulation/troupes_regles.gd").type_de(type).get("genre", "infanterie"))

static func _nom(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))

static func _zone(x: float, y: float) -> String:
	var meilleur := ""
	var court := INF
	for z in ZONES:
		var p := Carte.km(z[0], z[1])
		var d := pow(p[0] - x, 2) + pow(p[1] - y, 2)
		if d < court:
			court = d
			meilleur = z[2]
	return meilleur

static func _avis(monde, camp: String, texte: String) -> void:
	monde.DOMAINES["troupes"]._avis(monde, camp, texte)
