extends RefCounted

# Ordres de flotte de la V250 (marine.gd) et missions : faire halte, cabotage ou haute mer,
# séparer, réunir, suivre une escadre, mettre à l'abri ; patrouille, guerre de course,
# blocus. Règles pures dans mer_regles.gd ; état dans monde.etat["mer"] (mer.gd).
#
# Champs ajoutés à une flotte (lus avec .get, absents des anciennes parties) :
#   suit : flotte guide ("" sinon) ; abri : désarmée au port ; mission : "" | patrouille |
#   course | blocus | chasse (aux pirates, menée par pirates.gd) ; cible : port bloqué.
# monde.etat["mer"] reçoit chaque jour :
#   blocus : {port: {camp, guerre, force (jour où un forceur est passé)}} ;
#   course : {port: camp qui pille ses côtes}.
# Aucun tirage n'est fait tant qu'aucune flotte n'a de mission : une partie sans mission
# joue les mêmes tirages qu'avant.

const Regles = preload("res://simulation/mer_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")

const MISSIONS := ["patrouille", "course", "blocus", "chasse"]
const REUNION_KM := 12.0     # deux escadres plus proches que cela peuvent se réunir (V250)
const SUIVI_KM := 3.0        # la flotte qui suit reste dans le sillage de son guide
const BLOCUS_KM := 20.0      # bloqueurs à moins de 20 km du mouillage (bloc 066)
const BLOCUS_GUERRE := 5     # navires de guerre pour tenir un blocus
const COURSE_GUERRE := 5     # navires de guerre pour faire la course (bloc 064)
const COURSE_KM := 300.0     # côtes pillées : ports ennemis à cette distance
const ESCALES := 5           # ports proposés comme escales

const TEXTES := {
	"mode": "Mode inconnu.",
	"separer_tout": "Il faut laisser au moins un navire.",
	"separer_rien": "Aucun navire à détacher.",
	"separer_trop": "La flotte n'a pas assez de navires de ce type.",
	"separer_bord": "Les troupes à bord n'auraient plus de place.",
	"loin": "Les deux flottes doivent être au même mouillage.",
	"elle_meme": "Une flotte ne peut se suivre elle-même.",
	"cercle": "Cette flotte suit déjà la vôtre.",
	"autre_camp": "Cette flotte n'est pas du même pavillon.",
	"abri_port": "Il faut un port ami pour mettre la flotte à l'abri.",
	"abri_bord": "Débarquez les troupes avant la mise à l'abri.",
	"mission": "Mission inconnue.",
	"sans_guerre": "Il faut au moins %d navires de guerre.",
	"pas_ennemi": "%s n'est pas un port ennemi.",
	"halte": "%s met en panne.",
	"separe": "%s détache %d navires : %s suit la flotte de tête.",
	"reunie": "Escadres réunies : %d navires sous le même commandement.",
	"suit": "%s suit %s.",
	"rompt": "%s rompt le suivi.",
	"abri": "%s est mise à l'abri à %s : demi-solde.",
	"rearme": "%s est réarmée.",
	"patrouille": "%s patrouille et protège les convois des parages.",
	"course": "%s part en course contre les marchands ennemis.",
	"blocus": "%s fait voile pour bloquer %s.",
	"chasse": "%s part en chasse des pirates.",
	"fin": "%s rentre de mission.",
	"butin": "%s : prises sur les marchands ennemis, %d or.",
	"bloque": "Le port de %s est bloqué par %s.",
	"forceur_pris": "Blocus de %s : des navires de ravitaillement sont pris (%d or).",
	"forceur_passe": "Des navires forcent le blocus de %s : la ville est ravitaillée aujourd'hui.",
	"convoi": "Convoi de %s",
	"division": "Division de %s",
}

# ---- Un pas : les flottes qui suivent prennent le sillage de leur guide ----

static func suivre_pas(monde, f: Dictionary) -> void:
	var guide: Dictionary = _flottes(monde).get(f.get("suit", ""), {})
	if guide.is_empty():
		f.suit = ""
		return
	var d := _km(f, guide)
	if d <= SUIVI_KM:
		f.chemin = []
		f.vers = ""
		if guide.port != "":
			f.port = guide.port
			f.x = guide.x
			f.y = guide.y
		return
	if d < 60.0 or f.chemin.is_empty() or Temps.nouveau_jour(monde):
		var ch: Array = [[guide.x, guide.y]] if d < 60.0 and Grille._a_vue([f.x, f.y], [guide.x, guide.y]) \
			else Grille.trajet(f.x, f.y, guide.x, guide.y)
		if not ch.is_empty():
			f.chemin = ch
			f.vers = ""

# ---- Chaque jour : missions, blocus, course ----

static func journee(monde) -> void:
	var e: Dictionary = monde.etat["mer"]
	e["blocus"] = {}
	e["course"] = {}
	for id in _ids(e.flottes):
		var f: Dictionary = e.flottes[id]
		if f.get("abri", false) and (f.port == "" or not _port_ami(monde, f.camp, f.port)):
			f.abri = false
		match String(f.get("mission", "")):
			"blocus":
				_bloquer(monde, id, f)
			"course":
				_course(monde, id, f)
	# Une flotte du maître du port, plus forte que tous les bloqueurs réunis, rompt le blocus (bloc 019).
	for port in _ids(e.blocus):
		var maitre := _maitre(monde, port)
		var defense := 0
		for g in _ids(e.flottes):
			var o: Dictionary = e.flottes[g]
			if o.camp == maitre and o.port == port and not o.get("abri", false):
				defense += monde.DOMAINES["mer"].guerre(monde, g)
		if defense > int(e.blocus[port].guerre):
			e.blocus.erase(port)
	for port in _ids(e.blocus):
		_forceurs(monde, port, e.blocus[port])

static func _bloquer(monde, id: String, f: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	var port := String(f.get("cible", ""))
	var m := Grille.mouillage(port)
	var maitre := _maitre(monde, port)
	if m.is_empty() or maitre == "" or not monde.DOMAINES["diplomatie"].en_guerre_de(monde, f.camp, maitre):
		f.mission = ""
		Mer._avis(monde, f.camp, TEXTES.fin % f.nom)
		return
	if pow(f.x - m[0], 2) + pow(f.y - m[1], 2) > BLOCUS_KM * BLOCUS_KM or Mer.guerre(monde, id) < BLOCUS_GUERRE:
		return
	var b: Dictionary = monde.etat["mer"].blocus.get_or_add(port, {"camp": f.camp, "guerre": 0, "force": -1})
	if b.camp == f.camp:
		b.guerre = int(b.guerre) + Mer.guerre(monde, id)

static func _forceurs(monde, port: String, b: Dictionary) -> void:
	var h = monde.hasard
	var siege: Dictionary = monde.DOMAINES["sieges"].siege(monde, port)
	if h.reel() >= Regles.tentative_forceur(not siege.is_empty() and siege.get("camp", "") == b.camp):
		return
	var m := Grille.mouillage(port)
	var tempete := false
	for s in monde.etat["mer"].tempetes:
		if pow(s.x - m[0], 2) + pow(s.y - m[1], 2) < pow(s.rayon + 20.0, 2):
			tempete = true
	var Mer = monde.DOMAINES["mer"]
	if h.reel() < Regles.prise_forceur(int(b.guerre), tempete):
		var gain := 8 + roundi(h.reel() * 12.0)
		monde.DOMAINES["economie"].encaisser(monde, b.camp, gain)
		Mer._avis(monde, b.camp, TEXTES.forceur_pris % [_nom(port), gain])
	else:
		b.force = floorf(Temps.jour(monde))
		Mer._avis(monde, b.camp, TEXTES.forceur_passe % _nom(port))
		Mer._avis(monde, _maitre(monde, port), TEXTES.forceur_passe % _nom(port))

static func _course(monde, id: String, f: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	if f.port != "" or Mer.guerre(monde, id) < COURSE_GUERRE:
		return
	var touche := false
	for port in Grille.ports():
		var m := Grille.mouillage(port)
		if pow(f.x - m[0], 2) + pow(f.y - m[1], 2) > COURSE_KM * COURSE_KM:
			continue
		var maitre := _maitre(monde, port)
		if maitre != "" and maitre != f.camp and monde.DOMAINES["diplomatie"].en_guerre_de(monde, f.camp, maitre):
			monde.etat["mer"].course[port] = f.camp
			touche = true
	if touche:
		var butin := Regles.butin_course(Mer.guerre(monde, id))
		monde.DOMAINES["economie"].encaisser(monde, f.camp, butin)
		if int(floorf(Temps.jour(monde))) % 10 == 0:
			Mer._avis(monde, f.camp, TEXTES.butin % [f.nom, butin * 10])

# ---- Lu par les autres domaines (sièges, économie, commerce) et l'affichage ----

# Port bloqué ce jour (un forceur passé aujourd'hui lève le blocus pour la journée).
static func bloque(monde, port: String) -> bool:
	var b = monde.etat["mer"].get("blocus", {}).get(port)
	return b != null and float(b.force) < floorf(Temps.jour(monde))

static func bloqueur(monde, port: String) -> String:
	return String(monde.etat["mer"].get("blocus", {}).get(port, {}).get("camp", ""))

static func pille(monde, port: String) -> bool:
	return monde.etat["mer"].get("course", {}).has(port)

# Navires de guerre en patrouille du camp à moins de km de l'un des points [x, y]
# (escorte des convois) ; chaque flotte n'est comptée qu'une fois.
static func patrouille_pres(monde, camp: String, points: Array, km: float) -> int:
	var Mer = monde.DOMAINES["mer"]
	var n := 0
	for id in _ids(_flottes(monde)):
		var f: Dictionary = _flottes(monde)[id]
		if f.camp != camp or f.get("mission", "") != "patrouille":
			continue
		for p in points:
			if pow(f.x - p[0], 2) + pow(f.y - p[1], 2) < km * km:
				n += Mer.guerre(monde, id)
				break
	return n

# Escales : ports amis (tenus par le camp, ou par un pays en paix avec lui), les plus proches,
# avec les jours de cabotage et de haute mer à l'allure du moment. [{port, nom, cote, large}].
# loin_km : seulement les ports à cette distance ou plus (filtre « 2 000 km et plus » de la
# carte du Grand large, haute_mer.gd) ; n : combien en proposer.
static func escales(monde, id: String, loin_km := 0.0, n := ESCALES) -> Array:
	var Mer = monde.DOMAINES["mer"]
	var f: Dictionary = _flottes(monde).get(id, {})
	if f.is_empty():
		return []
	var proches := []
	for port in Grille.ports():
		var maitre := _maitre(monde, port)
		if port == f.port or (maitre != f.camp and (maitre == "" or monde.DOMAINES["diplomatie"].en_guerre_de(monde, f.camp, maitre))):
			continue
		var m := Grille.mouillage(port)
		var d2 := pow(f.x - m[0], 2) + pow(f.y - m[1], 2)
		if d2 >= loin_km * loin_km:
			proches.append([d2, port])
	proches.sort()
	var r := []
	for p in proches.slice(0, n):
		var a: Dictionary = Mer.apercu(monde, {"flotte": id, "port": p[1]})
		if a.has("refus"):
			continue
		var b: Dictionary = Mer.apercu(monde, {"flotte": id, "port": p[1], "mode": "cote" if f.mode == "large" else "large"})
		r.append({"port": p[1], "nom": _nom(p[1]), "km": a.km,
			"cote": a.jours if f.mode == "cote" else b.get("jours", a.jours),
			"large": a.jours if f.mode == "large" else b.get("jours", a.jours)})
	r.sort_custom(func(u, v): return u[f.mode] < v[f.mode])
	return r

# ---- Ordres (commandes/mer/) ----

static func refus_halte(monde, joueur: String, d: Dictionary) -> String:
	return _refus_base(monde, joueur, d)

static func halte(monde, d: Dictionary) -> void:
	var f := _f(monde, d.flotte)
	f.chemin = []
	f.vers = ""
	f.suit = ""
	if f.get("mission", "") == "blocus":
		f.mission = ""
	monde.DOMAINES["mer"]._avis(monde, f.camp, TEXTES.halte % f.nom)

static func refus_mode(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r == "" and not d.get("mode") in ["large", "cote"]:
		return TEXTES.mode
	return r

static func mode(monde, d: Dictionary) -> void:
	var f := _f(monde, d.flotte)
	f.mode = d.mode
	# Le cap en cours est recalculé selon le nouveau mode (V250 : le mode change dès le clic).
	if not f.chemin.is_empty() and f.get("suit", "") == "":
		var fin: Array = f.chemin.back()
		var ch := Grille.trajet(f.x, f.y, fin[0], fin[1], f.mode == "cote")
		if not ch.is_empty():
			f.chemin = ch

# Séparer : {flotte, navires {type: nombre}} ; le détachement suit la flotte de tête.
static func refus_separer(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r != "":
		return r
	if not d.get("navires") is Dictionary:
		return monde.DOMAINES["mer"].TEXTES.mal_formee
	var f := _f(monde, d.flotte)
	var Mer = monde.DOMAINES["mer"]
	var reste: Dictionary = f.navires.duplicate()
	var n := 0
	for k in d.navires:
		var v = d.navires[k]
		if not Mer.NAVIRES.has(k) or not (v is int or v is float) or v != floorf(v) or v < 0:
			return Mer.TEXTES.mal_formee
		if int(v) > int(reste.get(k, 0)):
			return TEXTES.separer_trop
		reste[k] = int(reste.get(k, 0)) - int(v)
		n += int(v)
	if n == 0:
		return TEXTES.separer_rien
	var total := 0
	for k in reste:
		total += int(reste[k])
	if total == 0:
		return TEXTES.separer_tout
	if Regles.capacite(reste, Mer.NAVIRES) < Mer.places_prises(monde, d.flotte):
		return TEXTES.separer_bord
	return ""

static func separer(monde, d: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f := _f(monde, d.flotte)
	var part := {}
	var n := 0
	for k in d.navires:
		if int(d.navires[k]) > 0:
			part[k] = int(d.navires[k])
			n += part[k]
			f.navires[k] = int(f.navires[k]) - part[k]
			if f.navires[k] <= 0:
				f.navires.erase(k)
	var nom: String = (TEXTES.convoi if part.keys() == ["flute"] else TEXTES.division) % f.nom
	var id: String = monde.nouvel_id("f")
	var g := f.duplicate(true)
	g.merge({"nom": nom, "navires": part, "bord": [], "suit": d.flotte, "mission": "", "cible": ""}, true)
	Mer.flottes(monde)[id] = g
	Mer._avis(monde, f.camp, TEXTES.separe % [f.nom, n, nom])

# Réunir : {flotte, avec} ; « avec » rejoint « flotte », troupes à bord comprises.
static func refus_reunir(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r == "":
		r = _refus_base(monde, joueur, {"flotte": d.get("avec")})
	if r != "":
		return r
	if d.avec == d.flotte:
		return TEXTES.elle_meme
	var f := _f(monde, d.flotte)
	var g := _f(monde, d.avec)
	if g.camp != f.camp:
		return TEXTES.autre_camp
	if _km(f, g) > REUNION_KM and not (f.port != "" and f.port == g.port):
		return TEXTES.loin
	return ""

static func reunir(monde, d: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f := _f(monde, d.flotte)
	var g := _f(monde, d.avec)
	for k in g.navires:
		f.navires[k] = int(f.navires.get(k, 0)) + int(g.navires[k])
	f.bord.append_array(g.bord)
	for k in ["eau", "cale", "vivres"]:
		f[k] = mini(int(f[k]), int(g[k]))
	f.pret = maxf(float(f.pret), float(g.pret))
	if not f.bord.is_empty():
		f.abri = false
	if f.get("suit", "") == d.avec:
		f.suit = ""
	for id in Mer.flottes(monde):
		if Mer.flottes(monde)[id].get("suit", "") == d.avec:
			Mer.flottes(monde)[id].suit = d.flotte
	Mer.flottes(monde).erase(d.avec)
	var n := 0
	for k in f.navires:
		n += int(f.navires[k])
	Mer._avis(monde, f.camp, TEXTES.reunie % n)

# Suivre : {flotte, guide} ; guide "" rompt le suivi.
static func refus_suivre(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r != "" or d.get("guide", "") == "":
		return r
	if not d.guide is String or _f(monde, d.guide).is_empty():
		return monde.DOMAINES["mer"].TEXTES.inconnue
	if d.guide == d.flotte:
		return TEXTES.elle_meme
	if _f(monde, d.guide).camp != _f(monde, d.flotte).camp:
		return TEXTES.autre_camp
	var g: String = d.guide
	for i in 32:
		g = String(_f(monde, g).get("suit", ""))
		if g == "":
			break
		if g == d.flotte:
			return TEXTES.cercle
	return ""

static func suivre(monde, d: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f := _f(monde, d.flotte)
	var g := String(d.get("guide", ""))
	f.suit = g
	f.chemin = []
	f.vers = ""
	if g == "":
		Mer._avis(monde, f.camp, TEXTES.rompt % f.nom)
		return
	f.abri = false
	if f.get("mission", "") == "blocus":
		f.mission = ""
	Mer._avis(monde, f.camp, TEXTES.suit % [f.nom, _f(monde, g).nom])

# Abri : {flotte, abri: bool}. À l'abri, demi-solde ; la flotte ne guette ni ne protège.
static func refus_abri(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r == "" and not d.get("abri", true) is bool:
		return monde.DOMAINES["mer"].TEXTES.mal_formee
	if r != "" or not d.get("abri", true):
		return r
	var f := _f(monde, d.flotte)
	if f.port == "" or not f.chemin.is_empty() or not _port_ami(monde, f.camp, f.port):
		return TEXTES.abri_port
	if not f.bord.is_empty():
		return TEXTES.abri_bord
	return ""

static func abri(monde, d: Dictionary) -> void:
	var f := _f(monde, d.flotte)
	f.abri = bool(d.get("abri", true))
	if f.abri:
		f.mission = ""
		f.suit = ""
	monde.DOMAINES["mer"]._avis(monde, f.camp, TEXTES.abri % [f.nom, _nom(f.port)] if f.abri else TEXTES.rearme % f.nom)

# Mission : {flotte, mission: "" | patrouille | course | blocus, port (blocus)}.
static func refus_mission(monde, joueur: String, d: Dictionary) -> String:
	var r := _refus_base(monde, joueur, d)
	if r != "":
		return r
	var m = d.get("mission", "")
	if m == "":
		return ""
	if not m in MISSIONS:
		return TEXTES.mission
	var Mer = monde.DOMAINES["mer"]
	var besoin := BLOCUS_GUERRE if m == "blocus" else COURSE_GUERRE if m == "course" else 1
	if Mer.guerre(monde, d.flotte) < besoin:
		return TEXTES.sans_guerre % besoin
	if m == "blocus":
		var port = d.get("port")
		if not port is String or Grille.mouillage(port).is_empty():
			return Mer.TEXTES.mal_formee
		var maitre := _maitre(monde, port)
		var camp := String(_f(monde, d.flotte).camp)
		if maitre == "" or maitre == camp or not monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, maitre):
			return TEXTES.pas_ennemi % _nom(port)
		var mm := Grille.mouillage(port)
		var f := _f(monde, d.flotte)
		if _km(f, {"x": mm[0], "y": mm[1]}) > BLOCUS_KM and Grille.trajet(f.x, f.y, mm[0], mm[1]).is_empty():
			return Mer.TEXTES.sans_route
	return ""

static func mission(monde, d: Dictionary) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f := _f(monde, d.flotte)
	var m := String(d.get("mission", ""))
	var avant := String(f.get("mission", ""))
	f.mission = m
	f.cible = String(d.get("port", "")) if m == "blocus" else ""
	f.abri = false
	if m == "":
		if avant != "":
			Mer._avis(monde, f.camp, TEXTES.fin % f.nom)
		return
	if m == "blocus":
		f.suit = ""
		var mm := Grille.mouillage(f.cible)
		var ch := Grille.trajet(f.x, f.y, mm[0], mm[1], f.mode == "cote")
		f.chemin = ch if not ch.is_empty() else []
		f.vers = ""
		Mer._avis(monde, f.camp, TEXTES.blocus % [f.nom, _nom(f.cible)])
	else:
		Mer._avis(monde, f.camp, TEXTES[m] % f.nom)

# ---- Aides ----

static func _refus_base(monde, joueur: String, d: Dictionary) -> String:
	var Mer = monde.DOMAINES["mer"]
	if not d.get("flotte") is String:
		return Mer.TEXTES.mal_formee
	return Mer.refus_flotte(monde, joueur, d.flotte)

static func _port_ami(monde, camp: String, port: String) -> bool:
	var m := _maitre(monde, port)
	return m == camp or (m != "" and not monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, m))

static func _flottes(monde) -> Dictionary:
	return monde.etat["mer"].flottes

static func _f(monde, id) -> Dictionary:
	return _flottes(monde).get(id, {}) if id is String else {}

static func _km(f: Dictionary, g: Dictionary) -> float:
	return sqrt(pow(float(f.x) - float(g.x), 2) + pow(float(f.y) - float(g.y), 2))

static func _ids(d: Dictionary) -> Array:
	var ids := d.keys()
	ids.sort()
	return ids

static func _maitre(monde, lieu: String) -> String:
	return monde.DOMAINES["sieges"].maitre(monde, lieu)

static func _nom(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))
