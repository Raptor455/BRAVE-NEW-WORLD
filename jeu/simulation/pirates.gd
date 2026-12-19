extends RefCounted

# Pirates de l'Atlantique : repaires, bandes qui en sortent, chasse, pillage des côtes,
# prises de convois, repaire brûlé par une flotte ou une armée débarquée.
# Porté du bloc 064 de l'ancien jeu (pirates en chair et en os), avec les trois groupes de
# l'Atlantique du bloc 130. Règles pures dans mer_combat_regles.gd ; les batailles contre
# les bandes passent par simulation/mer_combat.gd. Appelé par simulation/mer.gd à chaque pas.
#
# Dans monde.etat["mer"]["pirates"] :
#   repaires : {groupe: {groupe, site, x, y (côte), ax, ay (mouillage), connu {camp: true},
#     butin, garnison, mort, chef, ne (jour), brule (jour, -1), retour (jour d'un nouveau repaire)}}
#   bandes : {id "pb…": {id, groupe, chef, nom, camp "pirates", port "", x, y, chemin [[x, y]…],
#     n (navires), mode home/rove/hunt/raid/flee, cible {flotte | port, jours}, butin, attente, cap (tick)}}
#   vus : {camp: {id de bande: {x, y, jour, n}}} : ce que les vigies de chaque camp ont vu
#   prochaine : {groupe: jour} : pas de nouvelle bande avant ce jour
#   proches : {id de bande: [ids de flottes]} : celles qui peuvent la toucher aujourd'hui
# Hasard : tirage propre au jour et au groupe (graine), jamais celui du monde.

const R = preload("res://simulation/mer_combat_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Hasard = preload("res://simulation/hasard.gd")

const CAMP := "pirates"
const AU_REPAIRE_KM := 4.0
const FUITE_KM := 40.0          # une flotte menaçante à cette distance fait fuir la bande
const SUIVIE_KM := 90.0         # une bande suivie qui rentre révèle son repaire
const VUE_KM := 80.0            # vigies d'une flotte
const PILLAGE_KM := 7.0
const DEBARQUEMENT_KM := 25.0   # une armée à terre si près d'un repaire le brûle
const ASSAUT_KM := 20.0         # une flotte si près du mouillage peut donner l'assaut
const ASSAUT_NAVIRES := 6
const REPAIRE_ABSENT := 720     # jours de mer sûre après un repaire brûlé
const VU_JOURS := 40
const RECALCUL := 10            # pas entre deux caps d'une bande en chasse
const IA_KM := 60.0             # l'ordinateur chasse les bandes plus faibles à cette distance
const TOUR := 2                 # pas entre deux mouvements des bandes
const LENT := 8                 # idem pour une bande loin de toute flotte en mer

const GROUPES := {
	"ant": {"nom": "flibustiers des Antilles", "court": "Flibustiers",
		"chefs": ["Pierre le Grand", "Rock le Brésilien", "Jean David Nau", "Bartolomeu le Portugais", "Daniel Montbars"],
		"sites": [[-72.78, 20.05, "la Tortue"], [-73.62, 18.07, "l'île à Vache"], [-76.84, 17.93, "Port Royal"],
			[-81.37, 13.35, "la Providence"], [-77.35, 25.06, "New Providence"]]},
	"ter": {"nom": "forbans de Terre-Neuve", "court": "Forbans",
		"chefs": ["Peter Easton", "Henry Mainwaring", "Gilbert Pike", "John Nutt", "Thomas Salkeld"],
		"sites": [[-53.22, 47.69, "Harbour Grace"], [-52.86, 47.02, "Ferryland"], [-53.97, 47.24, "Plaisance"],
			[-55.6, 51.4, "l'anse aux Meadows"], [-59.1, 47.6, "cap Ray"]]},
	"sal": {"nom": "corsaires de Salé", "court": "Corsaires",
		"chefs": ["Jan Janszoon", "Mohammed el-Ayachi", "Simon Danziker", "Abdallah ben Aïcha", "Mourad Raïs"],
		"sites": [[-6.82, 34.04, "Salé"], [-6.65, 34.27, "la Mamora"], [-6.16, 35.19, "Larache"],
			[-9.6, 30.42, "Agadir"], [-8.5, 33.25, "Azemmour"]]},
}

const TEXTES := {
	"repere": "Vos vigies repèrent un repaire de %s à %s : palissade, cales sèches, sloops tirés sur la grève.",
	"suivis": "Vos navires suivent de loin les %s jusqu'à leur repaire : %s.",
	"aveux": " Des prisonniers avouent où est leur repaire : %s.",
	"aneantie": " La bande %s est anéantie.",
	"butin": " Butin : %d or.",
	"pillage": "Les %s %s pillent les côtes autour de %s : %d or perdus.",
	"convoi": "Les %s %s ont pris un convoi : les survivants signalent %d sloops.",
	"brule": "%s : le repaire %s brûle. %s est pris, %d or de butin. La mer est sûre pour deux ans.",
	"brule_autre": "Le repaire des %s à %s a brûlé.",
	"assaut_echec": "%s échoue devant le repaire %s : %d navires perdus.",
	"nouveaux": "On parle de nouveaux %s : un certain %s a rassemblé des sloops.",
	"chasse": "%s a repéré des %s : elle leur donne la chasse.",
	"debarque": "%s débarque et donne l'assaut",
	"force_crique": "%s force l'entrée de la crique",
	"pas_de_repaire": "Aucun repaire connu à portée de cette flotte",
	"trop_peu": "Il faut au moins %d navires de guerre pour l'assaut",
}

# ---- État ----

static func etat(monde) -> Dictionary:
	var e: Dictionary = monde.etat["mer"]
	if not e.get("pirates") is Dictionary:
		e["pirates"] = {"repaires": {}, "bandes": {}, "vus": {}, "prochaine": {}, "proches": {}}
	return e.pirates

# Lecture sans effet (affichage, autres domaines) : l'état n'est créé que par le pas.
static func _lire(monde) -> Dictionary:
	return monde.etat["mer"].get("pirates", {})

static func repaires(monde) -> Dictionary:
	return _lire(monde).get("repaires", {})

static func bandes(monde) -> Dictionary:
	return _lire(monde).get("bandes", {})

static func bande(monde, id: String) -> Dictionary:
	return bandes(monde).get(id, {})

static func est_bande(id: String) -> bool:
	return id.begins_with("pb")

static func connu(monde, groupe: String, camp: String) -> bool:
	var r: Dictionary = repaires(monde).get(groupe, {})
	return not r.is_empty() and r.connu.has(camp)

static func vus(monde, camp: String) -> Dictionary:
	return _lire(monde).get("vus", {}).get(camp, {})

static func _h(monde, cle: String):
	var s := 0
	for c in ("%d|%s" % [int(Temps.jour(monde)), cle]).to_utf8_buffer():
		s = (s * 31 + c) % 2147483647
	return Hasard.new(s)

static func _de(nom: String) -> String:
	return ("d'" if nom.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u", "é", "h"] else "de ") + nom

static func _ids(d: Dictionary) -> Array:
	var ids := d.keys()
	ids.sort()
	return ids

static func _jours(monde) -> float:
	return Temps.jour(monde)

# Un repaire sur l'un des sites du groupe (sauf exclu), au premier site qui touche la mer.
static func _nouveau_repaire(monde, groupe: String, exclu: String) -> Dictionary:
	var g: Dictionary = GROUPES[groupe]
	var h = _h(monde, "repaire|" + groupe)
	var sites: Array = g.sites.filter(func(s): return s[2] != exclu)
	for i in range(sites.size() - 1, 0, -1):
		var j := h.entier(0, i)
		var t = sites[i]
		sites[i] = sites[j]
		sites[j] = t
	for s in sites:
		var p := Carte.km(s[0], s[1])
		var c := Grille.mer_proche(p[0], p[1], 40.0)
		if c < 0:
			continue
		var a := Grille.centre(c)
		var r := {"groupe": groupe, "site": s[2], "x": p[0], "y": p[1], "ax": a[0], "ay": a[1], "connu": {},
			"butin": 30, "garnison": 6, "mort": false, "chef": g.chefs[h.entier(0, g.chefs.size() - 1)],
			"ne": floor(_jours(monde)), "brule": -1, "retour": 0}
		repaires(monde)[groupe] = r
		etat(monde).prochaine[groupe] = _jours(monde) + (40.0 if _jours(monde) > 5.0 else 0.0)
		return r
	return {}

static func verifier(monde) -> void:
	var e := etat(monde)
	for k in ["repaires", "bandes", "vus", "prochaine", "proches"]:
		if not e.get(k) is Dictionary:
			e[k] = {}
	for g in GROUPES:
		if not e.repaires.has(g):
			_nouveau_repaire(monde, g, "")

static func au_repaire(monde, b: Dictionary) -> bool:
	var r: Dictionary = repaires(monde).get(b.groupe, {})
	return not r.is_empty() and pow(b.x - r.ax, 2) + pow(b.y - r.ay, 2) < AU_REPAIRE_KM * AU_REPAIRE_KM

static func force(b: Dictionary) -> float:
	return R.force_pirates(int(b.n))

static func _nouvelle_bande(monde, groupe: String) -> void:
	var r: Dictionary = repaires(monde)[groupe]
	var h = _h(monde, "bande|" + groupe)
	var id: String = monde.nouvel_id("pb")
	var court: String = GROUPES[groupe].court
	bandes(monde)[id] = {"id": id, "groupe": groupe, "chef": r.chef, "nom": "%s %s" % [court, _de(r.chef)],
		"camp": CAMP, "port": "", "x": r.ax, "y": r.ay, "chemin": [], "n": R.taille_bande(h.entier(0, 4), _jours(monde)),
		"mode": "home", "cible": {}, "butin": 0, "attente": 2, "cap": 0}

static func retirer_bande(monde, id: String) -> void:
	bandes(monde).erase(id)
	etat(monde).proches.erase(id)
	for c in etat(monde).vus:
		etat(monde).vus[c].erase(id)

# ---- Un pas ----

static func pas(monde) -> void:
	var jour_neuf := Temps.nouveau_jour(monde)
	if not jour_neuf and monde.tick % TOUR != 0:
		return
	var e := etat(monde)
	if e.repaires.is_empty():
		verifier(monde)
	var Combat = monde.DOMAINES["mer"].Combat
	if jour_neuf:
		_journee(monde)
	# Les bandes bougent et se heurtent aux flottes un pas sur deux (deux pas d'un coup) :
	# 3,4 km par tour, moins que la portée d'une rencontre (5 km). Une bande qu'aucune flotte
	# en mer ne peut toucher aujourd'hui (proches vide) ne bouge qu'un pas sur LENT.
	if e.bandes.is_empty() or monde.tick % TOUR != 0:
		return
	var proches: Dictionary = e.get("proches", {})
	if proches.size() != e.bandes.size():
		_noter_proches(monde)
		proches = e.proches
	var tous_lents := true
	for id in proches:
		if not proches[id].is_empty():
			tous_lents = false
			break
	if tous_lents and monde.tick % LENT != 0:
		return
	var dt := float(TOUR) / Temps.PAS_PAR_JOUR
	var v := R.allure_pirates(Temps.saison(monde)) * dt
	var fl: Dictionary = monde.DOMAINES["mer"].flottes(monde)
	var engages := {}
	for r in Combat.rencontres(monde):
		engages[r.a] = true
		engages[r.b] = true
	for id in e.bandes:
		var b: Dictionary = e.bandes[id]
		var lent: bool = proches.get(id, []).is_empty()
		if engages.has(id) or (lent and monde.tick % LENT != 0):
			continue
		if b.mode == "hunt" and b.cible.has("flotte") and monde.tick >= int(b.cap):
			var f: Dictionary = fl.get(b.cible.flotte, {})
			if f.is_empty() or f.port != "":
				b.cible = {}
				b.mode = "rove"
			else:
				b.cap = monde.tick + RECALCUL
				_aller(b, f.x, f.y)
		_avancer(b, v * (float(LENT) / TOUR if lent else 1.0))
	# Rencontres des bandes avec les flottes en mer : la distance d'abord.
	# Ordre d'insertion (le même partout et après rechargement), comme pour les flottes.
	# Seules les flottes à moins de PROCHES_KM au début du jour peuvent toucher la bande ce jour-là.
	var c2 := R.CONTACT_KM * R.CONTACT_KM
	for id in e.bandes.keys():
		if not e.bandes.has(id):
			continue
		var b: Dictionary = e.bandes[id]
		for f_id in proches.get(id, []):
			if not (fl.has(f_id) and e.bandes.has(id)):
				continue
			var f: Dictionary = fl[f_id]
			if f.port != "" or pow(f.x - b.x, 2) + pow(f.y - b.y, 2) >= c2:
				continue
			if au_repaire(monde, b) or Combat.engagee(monde, id) or Combat.engagee(monde, f_id):
				continue
			if not f.has("poursuite"):
				Combat.equiper(f, f_id)
			Combat._contact(monde, f_id, id)

const PROCHES_KM := 400.0   # plus qu'une bande et une flotte ne couvrent ensemble en un jour

# Chaque jour : pour chaque bande, les flottes en mer assez proches pour la toucher ce jour-là
# (une flotte qui sort du port ou qui prend la bande en chasse est ajoutée à part).
static func _noter_proches(monde) -> void:
	var fl: Dictionary = monde.DOMAINES["mer"].flottes(monde)
	var liste := {}
	for id in bandes(monde):
		var b: Dictionary = bandes(monde)[id]
		var l := []
		for f_id in fl:
			var f: Dictionary = fl[f_id]
			if (f.port == "" or String(f.get("mission", "")) != "") \
					and pow(f.x - b.x, 2) + pow(f.y - b.y, 2) < PROCHES_KM * PROCHES_KM:
				l.append(f_id)
		liste[id] = l
	etat(monde)["proches"] = liste

static func signaler(monde, f_id: String, bande_id: String) -> void:
	var l: Array = etat(monde).get_or_add("proches", {}).get_or_add(bande_id, [])
	if not f_id in l:
		l.append(f_id)

static func _avancer(b: Dictionary, budget: float) -> void:
	while budget > 1e-6 and not b.chemin.is_empty():
		var p: Array = b.chemin[0]
		var d := sqrt(pow(p[0] - b.x, 2) + pow(p[1] - b.y, 2))
		if d <= budget:
			b.x = p[0]
			b.y = p[1]
			budget -= d
			b.chemin.pop_front()
		else:
			b.x += (p[0] - b.x) * budget / d
			b.y += (p[1] - b.y) * budget / d
			budget = 0.0

static func _aller(b: Dictionary, x: float, y: float) -> bool:
	# Tout droit si la mer est libre (la recherche coûte, surtout quand il n'y a pas de route).
	if Grille.en_mer(x, y) and Grille._a_vue([b.x, b.y], [x, y]):
		b.chemin = [[x, y]]
		return true
	var ch := Grille.trajet(b.x, b.y, x, y)
	if ch.is_empty():
		return false
	b.chemin = ch
	return true

static func rentrer(monde, b: Dictionary, mode := "home") -> void:
	var r: Dictionary = repaires(monde).get(b.groupe, {})
	b.mode = mode
	b.cible = {}
	if not r.is_empty():
		_aller(b, r.ax, r.ay)

# ---- Chaque jour ----

static func _journee(monde) -> void:
	var e := etat(monde)
	var jour := _jours(monde)
	var hiver := Temps.saison(monde) == "Hiver"
	for g in GROUPES:
		var r: Dictionary = e.repaires.get(g, {})
		if not r.is_empty() and r.mort and jour >= float(r.retour):
			var n := _nouveau_repaire(monde, g, r.site)
			if not n.is_empty():
				for c in r.connu:
					_avis(monde, c, TEXTES.nouveaux % [GROUPES[g].nom, n.chef])
		r = e.repaires.get(g, {})
		if r.is_empty() or r.mort:
			continue
		var h = _h(monde, "jour|" + g)
		if h.reel() < 0.03:
			r.garnison = mini(20, int(r.garnison) + 1)
		var n_bandes := 0
		for id in e.bandes:
			if e.bandes[id].groupe == g:
				n_bandes += 1
		if n_bandes < R.bandes_max(jour) and float(e.prochaine.get(g, 0.0)) <= jour and not hiver:
			_nouvelle_bande(monde, g)
			e.prochaine[g] = jour + 90.0
	if int(jour) % 5 == 0:
		_debarquements(monde)
	for id in _ids(e.bandes):
		if e.bandes.has(id) and not monde.DOMAINES["mer"].Combat.engagee(monde, id):
			_jour_de_bande(monde, id, hiver)
	_vigies(monde)
	_missions(monde)
	_noter_proches(monde)

# Une armée à terre tout près d'un repaire (au moins 2 régiments) le brûle (vu tous les 5 jours).
static func _debarquements(monde) -> void:
	var vivants := []
	for g in GROUPES:
		var r: Dictionary = repaires(monde).get(g, {})
		if not r.is_empty() and not r.mort:
			vivants.append(g)
	if vivants.is_empty():
		return
	var Troupes = monde.DOMAINES["troupes"]
	var Marche = monde.DOMAINES["marche"]
	var a_bord := {}
	var fl: Dictionary = monde.DOMAINES["mer"].flottes(monde)
	for f_id in fl:
		for a in fl[f_id].bord:
			a_bord[a] = true
	for id in _ids(Troupes.armees(monde)):
		var a: Dictionary = Troupes.armee(monde, id)
		var camp := String(a.get("camp", ""))
		if camp == "" or a_bord.has(id) or a.get("regiments", []).size() < 2:
			continue
		var p: Dictionary = Marche.armee(monde, id)
		if not p.has("x"):
			continue
		for g in vivants:
			var r: Dictionary = repaires(monde)[g]
			if not r.mort and pow(p.x - r.x, 2) + pow(p.y - r.y, 2) < DEBARQUEMENT_KM * DEBARQUEMENT_KM:
				bruler(monde, g, camp, TEXTES.debarque % String(a.get("nom", id)))

static func _jour_de_bande(monde, id: String, hiver: bool) -> void:
	var e := etat(monde)
	var b: Dictionary = e.bandes[id]
	var r: Dictionary = e.repaires.get(b.groupe, {})
	if r.is_empty():
		retirer_bande(monde, id)
		return
	var h = null  # tiré à la première demande : même suite, moins de calcul
	var Mer = monde.DOMAINES["mer"]
	var fl: Dictionary = Mer.flottes(monde)
	var chez_soi := au_repaire(monde, b)
	if chez_soi:
		if int(b.butin) > 0:
			r.butin = int(r.butin) + int(b.butin)
			b.butin = 0
		h = _h(monde, id)
		if int(b.n) < 18 and h.reel() < 0.06:
			b.n = int(b.n) + 1
		b.mode = "home"
		if hiver:
			return
		if int(b.attente) > 0:
			b.attente = int(b.attente) - 1
			return
	var fb := force(b)
	var menace := false
	for f_id in fl:
		var f: Dictionary = fl[f_id]
		if f.port == "" and pow(f.x - b.x, 2) + pow(f.y - b.y, 2) < FUITE_KM * FUITE_KM \
				and R.menace(R.guerre(f.navires), Mer.Combat._force(monde, f_id), fb):
			menace = true
			break
	if menace:
		if chez_soi:
			b.attente = 2
			return
		if b.mode != "flee":
			rentrer(monde, b, "flee")
			return
	if b.mode == "flee":
		if b.chemin.is_empty():
			b.mode = "rove"
		else:
			return
	if hiver:
		rentrer(monde, b)
		return
	if int(b.butin) >= 45 or int(b.n) < 5:
		if b.mode != "home":
			rentrer(monde, b)
		return
	if b.mode == "home" and not b.chemin.is_empty():
		return
	if b.mode == "raid" and b.cible.has("port"):
		var m := Grille.mouillage(b.cible.port)
		if not m.is_empty() and pow(m[0] - b.x, 2) + pow(m[1] - b.y, 2) < PILLAGE_KM * PILLAGE_KM:
			_piller(monde, b)
			return
		if b.chemin.is_empty():
			b.mode = "rove"
		else:
			return
	if h == null:
		h = _h(monde, id)
	if b.mode == "hunt" and b.cible.has("flotte") and h.reel() < 0.8:
		var f: Dictionary = fl.get(b.cible.flotte, {})
		if not f.is_empty() and f.port == "":
			return
	# Une proie : flotte chargée et faible ; sinon piller une côte ; sinon rôder.
	var meilleur := ""
	var court := INF
	for f_id in fl:
		var f: Dictionary = fl[f_id]
		if f.port != "" or (f.bord.is_empty() and int(f.navires.get("flute", 0)) == 0):
			continue
		var d := sqrt(pow(f.x - b.x, 2) + pow(f.y - b.y, 2))
		if d > 120.0 or pow(f.x - r.ax, 2) + pow(f.y - r.ay, 2) > R.PIRATES_PORTEE * R.PIRATES_PORTEE \
				or not R.proie(Mer.Combat._force(monde, f_id), fb):
			continue
		if d * 0.8 < court:
			court = d * 0.8
			meilleur = f_id
	if meilleur != "":
		b.mode = "hunt"
		b.cible = {"flotte": meilleur}
		b.cap = 0
		return
	if h.reel() < 0.35:
		var ports := _ports_a_portee(r).filter(func(l): return Mer._maitre(monde, l) != "")
		if not ports.is_empty():
			var l: String = ports[h.entier(0, ports.size() - 1)]
			var m := Grille.mouillage(l)
			if _aller(b, m[0], m[1]):
				b.mode = "raid"
				b.cible = {"port": l, "jours": 0}
				return
	if b.chemin.is_empty():
		# Un but en vue d'abord (ligne droite) ; la recherche de route, coûteuse, en dernier.
		var loin := []
		for _essai in 8:
			var a: float = h.reel() * TAU
			var d: float = 40.0 + h.reel() * 160.0
			var x: float = r.ax + cos(a) * d
			var y: float = r.ay + sin(a) * d
			if not Grille.en_mer(x, y):
				continue
			if Grille._a_vue([b.x, b.y], [x, y]):
				b.chemin = [[x, y]]
				b.mode = "rove"
				return
			if loin.is_empty():
				loin = [x, y]
		if not loin.is_empty() and _aller(b, loin[0], loin[1]):
			b.mode = "rove"

static var _ports := {}

# Ports à portée d'un repaire (relevés une fois par mouillage).
static func _ports_a_portee(r: Dictionary) -> Array:
	var cle := "%d:%d" % [roundi(r.ax), roundi(r.ay)]
	if not _ports.has(cle):
		var l2 := []
		for l in Carte.ids():
			if not bool(Carte.lieu(l).get("port", false)):
				continue
			var m := Grille.mouillage(l)
			if m.is_empty():
				continue
			var d2 := pow(m[0] - r.ax, 2) + pow(m[1] - r.ay, 2)
			if d2 < R.PIRATES_PORTEE * R.PIRATES_PORTEE and d2 > 25.0 * 25.0:
				l2.append(l)
		_ports[cle] = l2
	return _ports[cle]

static func _piller(monde, b: Dictionary) -> void:
	var l: String = b.cible.port
	b.cible.jours = int(b.cible.jours) + 1
	var g := R.butin_pillage(int(Carte.lieu(l).get("taille", 0)))
	b.butin = int(b.butin) + g
	var Mer = monde.DOMAINES["mer"]
	var maitre: String = Mer._maitre(monde, l)
	if maitre != "" and int(b.cible.jours) == 1:
		# Choix : le revenu perdu de la ville est pris dans la caisse de son maître.
		var Eco = monde.DOMAINES["economie"]
		var perte := mini(g, int(Eco.caisse(monde, maitre)))
		if perte > 0:
			Eco.payer(monde, maitre, perte)
		_avis(monde, maitre, TEXTES.pillage % [GROUPES[b.groupe].nom, _de(b.chef), Carte.lieu(l).get("nom", l), perte])
		_voir(monde, maitre, b)
	if int(b.cible.jours) >= 3:
		b.mode = "rove"
		b.cible = {}

static func _voir(monde, camp: String, b: Dictionary) -> void:
	etat(monde).vus.get_or_add(camp, {})[b.id] = {"x": b.x, "y": b.y, "jour": floor(_jours(monde)), "n": int(b.n)}

# Ce que voient les vigies : bandes à portée, repaires, bandes suivies jusque chez elles.
static func _vigies(monde) -> void:
	var e := etat(monde)
	var fl: Dictionary = monde.DOMAINES["mer"].flottes(monde)
	var v2 := VUE_KM * VUE_KM
	for f_id in fl:
		var f: Dictionary = fl[f_id]
		var camp: String = f.camp
		for g in e.repaires:
			var r: Dictionary = e.repaires[g]
			if not r.mort and not r.connu.has(camp) and pow(r.x - f.x, 2) + pow(r.y - f.y, 2) < v2:
				r.connu[camp] = true
				_avis(monde, camp, TEXTES.repere % [GROUPES[g].nom, r.site])
		for id in e.bandes:
			var b: Dictionary = e.bandes[id]
			if pow(b.x - f.x, 2) + pow(b.y - f.y, 2) >= v2:
				continue
			_voir(monde, camp, b)
			var r: Dictionary = e.repaires.get(b.groupe, {})
			if not r.is_empty() and not r.connu.has(camp) and (b.mode == "home" or b.mode == "flee") \
					and pow(b.x - r.ax, 2) + pow(b.y - r.ay, 2) < SUIVIE_KM * SUIVIE_KM:
				r.connu[camp] = true
				_avis(monde, camp, TEXTES.suivis % [GROUPES[b.groupe].nom, r.site])
	var jour := floorf(_jours(monde))
	for c in e.vus:
		for id in e.vus[c].keys():
			if jour - float(e.vus[c][id].jour) > VU_JOURS or not e.bandes.has(id):
				e.vus[c].erase(id)

# Flottes en chasse aux pirates (mission « chasse ») et escadres de l'ordinateur.
static func _missions(monde) -> void:
	var e := etat(monde)
	var Mer = monde.DOMAINES["mer"]
	var Combat = Mer.Combat
	var fl: Dictionary = Mer.flottes(monde)
	for f_id in _ids(fl):
		var f: Dictionary = fl[f_id]
		var chasse := String(f.get("mission", "")) == "chasse"
		if (f.port != "" and not chasse) or f.get("abri", false) or not f.bord.is_empty() or String(f.get("poursuite", "")) != "" or Combat.engagee(monde, f_id):
			continue
		if Combat.humain(monde, f.camp):
			if not chasse:
				continue
			var proche := ""
			var court := 220.0 * 220.0
			for id in _ids(e.bandes):
				var b: Dictionary = e.bandes[id]
				var d := pow(b.x - f.x, 2) + pow(b.y - f.y, 2)
				if d < court and d < VUE_KM * VUE_KM * 4.0:
					court = d
					proche = id
			if proche != "":
				Combat.poursuivre(monde, f_id, proche)
				_avis(monde, f.camp, TEXTES.chasse % [f.nom, GROUPES[e.bandes[proche].groupe].nom])
				continue
			if not f.chemin.is_empty():
				continue
			var but := _ou_chercher(monde, f)
			if not but.is_empty():
				var ch := Grille.trajet(f.x, f.y, but[0], but[1])
				if not ch.is_empty():
					f.chemin = ch
					f.vers = ""
			continue
		if R.guerre(f.navires) < 8.0:
			continue
		var fp: float = Combat._force(monde, f_id)
		for id in _ids(e.bandes):
			var b: Dictionary = e.bandes[id]
			if not au_repaire(monde, b) and force(b) < fp \
					and pow(b.x - f.x, 2) + pow(b.y - f.y, 2) < IA_KM * IA_KM:
				Combat.poursuivre(monde, f_id, id)
				break

# Où chercher des pirates : là où on les a vus récemment, sinon près d'un repaire connu.
static func _ou_chercher(monde, f: Dictionary) -> Array:
	var e := etat(monde)
	var jour := floorf(_jours(monde))
	var vu := {}
	for id in vus(monde, f.camp):
		var s: Dictionary = vus(monde, f.camp)[id]
		if jour - float(s.jour) < 25.0 and pow(s.x - f.x, 2) + pow(s.y - f.y, 2) > 15.0 * 15.0 \
				and (vu.is_empty() or float(s.jour) > float(vu.jour)):
			vu = s
	if not vu.is_empty():
		return [vu.x, vu.y]
	var proche := {}
	var court := INF
	for g in _ids(e.repaires):
		var r: Dictionary = e.repaires[g]
		var d := pow(r.ax - f.x, 2) + pow(r.ay - f.y, 2)
		if not r.mort and r.connu.has(f.camp) and d < court:
			court = d
			proche = r
	return [] if proche.is_empty() else [proche.ax, proche.ay]

# ---- Repaires : assaut et incendie ----

static func repaire_proche(monde, f: Dictionary) -> String:
	for g in _ids(repaires(monde)):
		var r: Dictionary = repaires(monde)[g]
		if not r.mort and r.connu.has(f.camp) and pow(r.ax - f.x, 2) + pow(r.ay - f.y, 2) < ASSAUT_KM * ASSAUT_KM:
			return g
	return ""

static func defense(monde, g: String) -> int:
	var r: Dictionary = repaires(monde)[g]
	var n := 0
	for id in bandes(monde):
		var b: Dictionary = bandes(monde)[id]
		if b.groupe == g and au_repaire(monde, b):
			n += int(b.n)
	return R.defense_repaire(int(r.garnison), n)

static func bruler(monde, g: String, camp: String, comment: String) -> void:
	var r: Dictionary = repaires(monde).get(g, {})
	if r.is_empty() or r.mort:
		return
	r.mort = true
	r.connu[camp] = true
	r.brule = floor(_jours(monde))
	r.retour = _jours(monde) + REPAIRE_ABSENT
	var o := R.butin_repaire(int(r.butin))
	monde.DOMAINES["economie"].encaisser(monde, camp, o)
	for id in _ids(bandes(monde)):
		if bandes(monde)[id].groupe == g:
			retirer_bande(monde, id)
	_avis(monde, camp, TEXTES.brule % [comment, _de(r.site), r.chef, o])
	for c in r.connu:
		if c != camp:
			_avis(monde, c, TEXTES.brule_autre % [GROUPES[g].nom, r.site])

static func refus_assaut(monde, f: Dictionary) -> String:
	if f.port != "" or repaire_proche(monde, f) == "":
		return TEXTES.pas_de_repaire
	if R.guerre(f.navires) < ASSAUT_NAVIRES:
		return TEXTES.trop_peu % ASSAUT_NAVIRES
	return ""

# Assaut d'une flotte sur le repaire tout proche. tactique "" : celle de l'ordinateur.
static func assaut(monde, f_id: String, tactique := "") -> Dictionary:
	var Mer = monde.DOMAINES["mer"]
	var Combat = Mer.Combat
	var f: Dictionary = Mer.flotte(monde, f_id)
	var g := repaire_proche(monde, f)
	if g == "":
		return {}
	var r: Dictionary = repaires(monde)[g]
	var h = _h(monde, "assaut|" + f_id)
	var n := defense(monde, g)
	var t := tactique if tactique in R.TACTIQUES else R.tactique_ia(f.navires)
	var q := String(f.get("amiral", {}).get("qualite", ""))
	var res := R.combat(Combat._force(monde, f_id), R.force_pirates(n),
		R.multiplicateur(f.navires, t, not f.bord.is_empty(), q), R.multiplicateur_pirates("abord"),
		t, "abord", h.reel(), h.reel(), q, "")
	var tirer := func(): return h.reel()
	var pf := R.pertes(f.navires, Mer.NAVIRES, res.perte_vainqueur if res.a_gagne else res.perte_vaincu,
		0.1 if res.a_gagne else res.prises, tirer)
	var pp := R.pertes_pirates(n, res.perte_vaincu if res.a_gagne else res.perte_vainqueur, 0.0, h.reel())
	Mer.retirer(monde, f_id, Combat._somme(pf))
	f.xp = R.experience_apres(float(f.get("xp", Combat.XP_DEPART)), res.a_gagne)
	if res.a_gagne:
		bruler(monde, g, f.camp, TEXTES.force_crique % f.nom)
	else:
		# Les défenseurs perdus sont pris sur la garnison (la V250 y versait toute la défense,
		# palissade et bandes comprises : le repaire grossissait à chaque assaut manqué).
		r.garnison = maxi(4, int(r.garnison) - int(pp.total_coules))
		_avis(monde, f.camp, TEXTES.assaut_echec % [f.nom, _de(r.site), pf.total_coules + pf.total_pris])
	var sortie := {"a_gagne": res.a_gagne, "repaire": g, "pertes": pf.total_coules + pf.total_pris}
	if Mer.flotte(monde, f_id).navires.is_empty():
		Mer._sombrer(monde, f_id)
	return sortie

# ---- Convois (contrat avec le commerce, par Mer.interception) ----

# Bande qui guette la route entre deux mouillages (à moins de 60 km de la ligne droite), la plus forte.
static func guetteur(monde, a: Array, b: Array) -> String:
	var meilleur := ""
	var n := 0
	for id in _ids(bandes(monde)):
		var bd: Dictionary = bandes(monde)[id]
		if bd.mode == "flee" or au_repaire(monde, bd) or int(bd.n) < 3:
			continue
		if _distance_segment(bd.x, bd.y, a, b) < 60.0 and int(bd.n) > n:
			n = int(bd.n)
			meilleur = id
	return meilleur

static func _distance_segment(x: float, y: float, a: Array, b: Array) -> float:
	var dx: float = b[0] - a[0]
	var dy: float = b[1] - a[1]
	var l := dx * dx + dy * dy
	var t := 0.0 if l == 0.0 else clampf(((x - a[0]) * dx + (y - a[1]) * dy) / l, 0.0, 1.0)
	return sqrt(pow(a[0] + t * dx - x, 2) + pow(a[1] + t * dy - y, 2))

static func convoi_pris(monde, id: String, camp: String) -> void:
	var b := bande(monde, id)
	b.butin = int(b.butin) + R.BUTIN_CONVOI
	b.cible = {}
	if camp != "":
		_voir(monde, camp, b)
		_avis(monde, camp, TEXTES.convoi % [GROUPES[b.groupe].nom, _de(b.chef), int(b.n)])

static func _avis(monde, camp: String, texte: String) -> void:
	if camp != "" and camp != CAMP:
		monde.DOMAINES["mer"]._avis(monde, camp, texte)
