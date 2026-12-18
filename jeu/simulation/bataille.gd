extends RefCounted

# Domaine « bataille » de la partie : une rencontre entre armées se joue avec le
# moteur en carrés (bataille_regles.gd, bataille_pas.gd), sans affichage, et ses
# suites sont rendues aux troupes (pertes, moral du vainqueur et du vaincu).
#
# monde.etat["bataille"] (nombres, textes, listes seulement) :
#   journal  [{jour, camps: [a, b], armees: [[ids], [ids]], vainqueur (0, 1 ou -1),
#              duree (s), engages: [h0, h1], pertes: [p0, p1]}]   dernières batailles
#
#   en_cours [{jour, ids, plans, regs, engages, n, b}]   batailles ouvertes, état complet
#   repos    id d'armée -> jour où elle peut de nouveau être attaquée (vaincus)
#
# Quand la marche signale deux armées ennemies proches (Marche.rencontres), une
# bataille s'ouvre en instance séparée : elle a son état et son pas, avance un
# peu à chaque pas de campagne pendant que la campagne continue, puis rend ses
# suites aux troupes. Les renforts en route viendront ensuite.

const R = preload("res://simulation/bataille_regles.gd")
const Auto = preload("res://simulation/bataille_auto.gd")
const Types = preload("res://simulation/bataille_types.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")

const JOURNAL_MAX := 30
const FRONT := 100.0        # écart entre deux régiments d'une même ligne (m)
const PAR_LIGNE := 10       # régiments par ligne avant d'en ouvrir une seconde
const LIGNE_Y := [1250.0, 750.0]

static func preparer(monde) -> void:
	monde.etat["bataille"] = {"journal": [], "en_cours": [], "repos": {}}

static func journal(monde) -> Array:
	return monde.etat["bataille"]["journal"]

# Place les régiments d'un camp : artillerie en avant, infanterie au centre,
# cavalerie sur les ailes ; au-delà de dix régiments, une seconde ligne 140 m derrière.
static func deploiement(regiments: Array, camp: int) -> Array:
	var art := []
	var inf := []
	var cav := []
	for u in regiments:
		if not Types.TYPES.has(u.type):
			continue
		var g: String = Types.TYPES[u.type].genre
		if g == "art":
			art.append(u)
		elif g == "cav" or g == "lcav":
			cav.append(u)
		else:
			inf.append(u)
	var ligne := []
	var gauche := []
	for i in cav.size():
		if i % 2 == 0:
			gauche.push_front(cav[i])
		else:
			ligne.append(cav[i])
	ligne = gauche + inf + ligne
	var sens := 1.0 if camp == 0 else -1.0
	var places := []
	for i in ligne.size():
		var rang := i / PAR_LIGNE
		var dans := mini(PAR_LIGNE, ligne.size() - rang * PAR_LIGNE)
		var k := i % PAR_LIGNE
		places.append({"type": ligne[i].type, "hommes": ligne[i].hommes,
			"x": 1700.0 + (k - (dans - 1) / 2.0) * FRONT, "y": LIGNE_Y[camp] + sens * 140.0 * rang})
	for i in art.size():
		places.append({"type": art[i].type, "hommes": art[i].hommes,
			"x": 1700.0 + (i - (art.size() - 1) / 2.0) * FRONT, "y": LIGNE_Y[camp] - sens * 50.0})
	return places

# ---- Batailles en cours, à la rencontre de deux armées ennemies ----
# À chaque pas de campagne (1/64 de jour), une bataille ouverte avance de
# PAS_PAR_TOUR pas de 0,1 s : quelques heures de campagne pour une bataille de
# quelques minutes, sans bloquer la partie. Ses armées sont tenues à l'arrêt.

const PAS_PAR_TOUR := 100
const REPOS := 3            # jours où le vaincu ne peut être rattrapé

static func pas(monde) -> void:
	var e: Dictionary = monde.etat["bataille"]
	if not e.has("en_cours"):
		e["en_cours"] = []
	for inst in e.en_cours.duplicate():
		for aid in inst.ids[0] + inst.ids[1]:
			if Marche.en_marche(monde, aid):
				Marche.halte(monde, aid)
		Ordres.relacher(inst, int(monde.tick))
		if commandee(inst):
			continue
		if avancer(inst, PAS_PAR_TOUR):
			e.en_cours.erase(inst)
			conclure(monde, inst)
	if not e.has("repos"):
		e["repos"] = {}
	var jour := _jour(monde)
	for aid in e.repos.keys():
		if int(e.repos[aid]) <= jour:
			e.repos.erase(aid)
	for paire in Marche.rencontres(monde):
		if engagee(monde, paire[0]) or engagee(monde, paire[1]) or e.repos.has(paire[0]) or e.repos.has(paire[1]):
			continue
		var c0 := String(Troupes.armee(monde, paire[0]).get("camp", ""))
		var c1 := String(Troupes.armee(monde, paire[1]).get("camp", ""))
		if c0 == "" or c1 == "" or c0 == c1:
			continue
		for aid in paire:
			if Marche.en_marche(monde, aid):
				Marche.halte(monde, aid)
		e.en_cours.append(ouvrir(monde, [[paire[0]], [paire[1]]]))

static func commandee(inst: Dictionary) -> bool:
	return Ordres.commande(inst, 0) or Ordres.commande(inst, 1)

# Pendant qu'un joueur commande une bataille, la campagne est arrêtée et seule
# cette bataille avance, d'une seconde par appel (le pilote l'appelle au temps
# réel). Rend vrai si une bataille commandée a avancé.
static func pas_commandees(monde) -> bool:
	var e: Dictionary = monde.etat["bataille"]
	var vu := false
	for inst in e.get("en_cours", []).duplicate():
		if not commandee(inst):
			continue
		vu = true
		inst["vu_tick"] = -1    # menée hors de la campagne : un pas de campagne la rend à l'IA
		if Ordres.en_placement(inst):
			continue                # le joueur place ses régiments : rien ne bouge encore
		if avancer(inst, Ordres.PAS_COMMANDE):
			e.en_cours.erase(inst)
			conclure(monde, inst)
	return vu

static func une_commandee(monde) -> bool:
	return en_cours(monde).any(func(i): return commandee(i))

static func en_cours(monde) -> Array:
	return monde.etat["bataille"].get("en_cours", [])

# La bataille où se bat l'armée aid ({} sinon).
static func de_l_armee(monde, aid: String) -> Dictionary:
	for inst in en_cours(monde):
		if aid in inst.ids[0] or aid in inst.ids[1]:
			return inst
	return {}

static func engagee(monde, aid: String) -> bool:
	for inst in en_cours(monde):
		if aid in inst.ids[0] or aid in inst.ids[1]:
			return true
	return false

# Ouvre la bataille des armées ids[0] (camp 0) contre ids[1] (camp 1).
# plans : « attaquer » ou « tenir » pour chaque camp. Rend l'instance (sauvegardable).
static func ouvrir(monde, ids: Array, plans: Array = ["attaquer", "attaquer"], terrain: Dictionary = {}) -> Dictionary:
	var graine: int = monde.hasard.entier(1, 0x7FFFFFFF)
	var lieu := Marche.dernier_lieu(monde, str(ids[0][0])) if not ids[0].is_empty() else ""
	if terrain.is_empty():
		terrain = terrain_du_champ(graine, pays_du_lieu(lieu))
	var b := R.nouvelle(terrain, graine)
	b.terrain["pays"] = str(terrain.get("pays", ""))
	var regs := []             # [armée, [rangs des carrés]] pour chaque régiment
	var engages := [0.0, 0.0]
	for camp in 2:
		var liste := []
		for aid in ids[camp]:
			for u in Troupes.armee(monde, aid).get("regiments", []):
				liste.append({"type": u["type"], "hommes": float(u["hommes"]), "armee": aid})
		for p in deploiement(liste, camp):
			var carres := R.regiment(b, camp, p.type, p.x, p.y)
			# un régiment incomplet : chaque carré garde sa part des hommes présents
			var plein := float(Types.hommes_regiment(p.type))
			var k := clampf(p.hommes / plein, 0.0, 1.0) if plein > 0.0 else 0.0
			for i in carres:
				b.carres[i].hommes *= k
				b.carres[i].engages = b.carres[i].hommes
				b.carres[i].recharge = R.hasard(b) * 1.5
			regs.append([_armee_de(liste, p), carres])
			engages[camp] += p.hommes
	_sans_cache(b)
	return {"jour": _jour(monde), "lieu": lieu, "ids": ids.duplicate(true), "plans": plans.duplicate(), "regs": regs, "engages": engages, "n": 0, "b": b}

# Terrain d'un champ de bataille, tiré de sa graine sans toucher au hasard de la
# partie et réglé par le lieu (« pays », voir pays_du_lieu) : une à trois collines
# au milieu du champ, entre les deux lignes (y 750 et 1250) sans en toucher
# aucune ; des bois au-delà des ailes déployées (dix régiments font 900 m de
# front) et, en pays couvert, des paires de bois en miroir derrière les lignes.
# Tout est placé pour qu'aucun camp n'y gagne au départ.
static func terrain_du_champ(graine: int, pays := "") -> Dictionary:
	var h := [graine & 0x7FFFFFFF]
	var tirer := func() -> float:
		h[0] = (h[0] * 1103515245 + 12345) & 0x7FFFFFFF
		return h[0] / 2147483648.0
	var f: Dictionary = PAYS.get(pays, PAYS.campagne)
	var t := {"collines": [], "forets": []}
	var nc: int = int(f.collines) + int(tirer.call() < 0.5)
	for i in nc:
		var x: float = 1100.0 + tirer.call() * 1200.0 if nc == 1 else 900.0 + (i + tirer.call() * 0.6) * 1600.0 / nc
		t.collines.append({"x": roundf(x), "y": 1000.0,
			"r": roundf(float(f.rayon) + tirer.call() * 60.0)})
	# Bois des ailes : en miroir de part et d'autre du milieu (y 1000), comme les
	# paires de l'arrière, pour que les deux moitiés du champ se valent.
	for i in int(f.ailes) + int(tirer.call() < 0.5):
		var aile := -1.0 if i % 2 == 0 else 1.0
		var x: float = roundf(1700.0 + aile * (900.0 + tirer.call() * 300.0))
		var dy: float = roundf(tirer.call() * 350.0)
		var r: float = roundf(float(f.bois) + tirer.call() * 80.0)
		t.forets.append({"x": x, "y": 1000.0 - dy, "r": r})
		if dy > 0.0:
			t.forets.append({"x": x, "y": 1000.0 + dy, "r": r})
	for i in int(f.paires):
		var x: float = roundf(1100.0 + tirer.call() * 1200.0)
		var dy: float = roundf(480.0 + tirer.call() * 300.0)   # au moins 230 m derrière chaque ligne
		var r: float = roundf(float(f.bois) * 0.8 + tirer.call() * 40.0)
		t.forets.append({"x": x, "y": 1000.0 - dy - 250.0, "r": r})
		t.forets.append({"x": x, "y": 1000.0 + dy + 250.0, "r": r})
	t["pays"] = pays if PAYS.has(pays) else "campagne"
	return t

# Pays d'un champ de bataille : collines (nombre au moins), rayon des collines,
# bois sur les ailes, paires de bois derrière les lignes, rayon des bois.
const PAYS := {
	"campagne": {"collines": 1, "rayon": 140.0, "ailes": 2, "paires": 0, "bois": 110.0},
	"bocage": {"collines": 1, "rayon": 130.0, "ailes": 3, "paires": 1, "bois": 120.0},
	"montagne": {"collines": 2, "rayon": 150.0, "ailes": 2, "paires": 0, "bois": 100.0},
	"foret": {"collines": 0, "rayon": 130.0, "ailes": 4, "paires": 2, "bois": 160.0},
}

# Le pays d'un lieu, lu sur la carte : le relief par l'altitude des passages
# qui y mènent (tronçons de la carte), le couvert par la latitude, le continent
# et la taille de la ville (une grande ville est entourée de champs).
static func pays_du_lieu(id: String) -> String:
	var l := Carte.lieu(id)
	if l.is_empty():
		return "campagne"
	var sommets := []
	for v in Carte.voisins(id):
		var s := float(Carte.troncon(id, v).get("sommet", 0.0))
		if s > 0.0:
			sommets.append(s)
	sommets.sort()
	var relief: float = sommets[sommets.size() / 2] if not sommets.is_empty() else 0.0
	if relief >= 900.0:
		return "montagne"
	var lon := float(l.get("lon", 0.0))
	var lat := float(l.get("lat", 45.0))
	var grande := int(l.get("taille", 1)) >= 3
	if lon < -30.0:
		# Les Amériques sont couvertes, sauf autour des grandes villes et dans la pampa.
		return "campagne" if grande or lat < -30.0 else "foret"
	if not grande and (lat > 52.0 or lon > 14.0 or relief >= 450.0):
		return "bocage"
	return "campagne"

# Avance la bataille de n pas au plus ; vrai quand elle est finie.
static func avancer(inst: Dictionary, n: int) -> bool:
	var b: Dictionary = inst.b
	for k in n:
		if b.fin != null or b.temps >= Auto.DUREE_MAX:
			break
		if int(inst.n) % 10 == 0:
			for camp in 2:
				if not Ordres.commande(inst, camp):
					Auto.ordres(b, camp, inst.plans[camp], inst.n == 0)
		Auto.P.pas(b, Auto.PAS)
		inst.n = int(inst.n) + 1
	_sans_cache(b)
	return b.fin != null or b.temps >= Auto.DUREE_MAX

# Le cache de fumée (clés Vector2i) ne doit pas rester dans l'état sauvegardé.
static func _sans_cache(b: Dictionary) -> void:
	b["_fg"] = null
	b["_mel"] = -1
	b["_proj"] = null

# Rend pertes et moral aux troupes, note la bataille au journal ; rend l'entrée.
static func conclure(monde, inst: Dictionary) -> Dictionary:
	var b: Dictionary = inst.b
	var ids: Array = inst.ids
	# pertes par armée : hommes engagés moins hommes restants (un carré sorti du champ revient)
	var pertes := [0.0, 0.0]
	var par_armee := {}
	for r in inst.regs:
		var perdu := 0.0
		var camp := -1
		for i in r[1]:
			var u: Dictionary = b.carres[int(i)]
			perdu += u.engages - u.hommes
			camp = int(u.camp)
		par_armee[r[0]] = par_armee.get(r[0], 0.0) + perdu
		if camp >= 0:
			pertes[camp] += perdu
	for aid in par_armee:
		Troupes.pertes(monde, aid, par_armee[aid])
	var vainqueur: int = -1 if b.fin == null else int(b.fin.vainqueur)
	if vainqueur >= 0:
		Troupes.apres_bataille(monde, _restantes(monde, ids[vainqueur]), _restantes(monde, ids[1 - vainqueur]))
	# le vaincu (ou les deux, sans vainqueur) ne peut être rattrapé avant REPOS jours
	var repos: Dictionary = monde.etat["bataille"].get("repos", {})
	for camp in 2:
		if camp != vainqueur:
			for aid in ids[camp]:
				repos[aid] = _jour(monde) + REPOS
	monde.etat["bataille"]["repos"] = repos
	# le vaincu se replie vers un lieu voisin, de préférence à lui
	if vainqueur >= 0:
		for aid in _restantes(monde, ids[1 - vainqueur]):
			_repli(monde, aid, _camp(monde, ids[vainqueur]))
	var e := {"jour": inst.jour, "camps": [_camp(monde, ids[0]), _camp(monde, ids[1])], "armees": ids.duplicate(true),
		"vainqueur": vainqueur, "duree": b.temps, "engages": inst.engages, "pertes": pertes}
	var j: Array = journal(monde)
	j.append(e)
	if j.size() > JOURNAL_MAX:
		j.pop_front()
	return e

# Joue d'un bloc la rencontre des armées ids[0] contre ids[1] et rend ses suites.
static func resoudre_rencontre(monde, ids: Array, plans: Array = ["attaquer", "attaquer"], terrain: Dictionary = {}) -> Dictionary:
	var inst := ouvrir(monde, ids, plans, terrain)
	while not avancer(inst, 1000):
		pass
	return conclure(monde, inst)

# Repli vers le premier lieu voisin praticable, de préférence tenu par son camp
# et pas par le vainqueur (voisins dans l'ordre de la carte : déterministe).
static func _repli(monde, aid: String, vainqueur: String) -> void:
	var camp := String(Troupes.armee(monde, aid).get("camp", ""))
	var depuis := Marche.dernier_lieu(monde, aid)
	if depuis == "":
		return
	var choix := ""
	for rang in 2:
		for v in Carte.voisins(depuis):
			var m := Troupes.maitre(monde, v)
			if rang == 0 and m != camp or m == vainqueur:
				continue
			if Marche.apercu(monde, aid, v).has("refus"):
				continue
			choix = v
			break
		if choix != "":
			break
	if choix != "":
		Marche.marcher(monde, aid, choix)

static func _armee_de(liste: Array, p: Dictionary) -> String:
	for u in liste:
		if u.type == p.type and u.hommes == p.hommes and not u.get("pris", false):
			u["pris"] = true
			return u.armee
	return ""

static func _restantes(monde, ids: Array) -> Array:
	var r := []
	for aid in ids:
		if not Troupes.armee(monde, aid).is_empty():
			r.append(aid)
	return r

static func _camp(monde, ids: Array) -> String:
	for aid in ids:
		var a := Troupes.armee(monde, aid)
		if not a.is_empty():
			return String(a["camp"])
	return ""

static func _jour(monde) -> int:
	return int(Temps.jour(monde))
