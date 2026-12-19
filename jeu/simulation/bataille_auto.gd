extends RefCounted

# Résolution automatique d'une bataille (IA et combats non regardés) : le même
# moteur, sans affichage, avec un plan simple pour chaque camp, redonné chaque
# seconde. C'est aussi le plan des mini-batailles de référence (bataille-mini.json).
#   « attaquer » : chaque carré libre marche sur l'ennemi en état de combattre le
#                  plus proche ; la cavalerie (sauf dragons) court ; les piquiers
#                  courent sous 120 m ; les tireurs s'arrêtent à 60 % de leur portée.
#   « tenir »    : personne ne bouge ; piquiers et tercio forment le hérisson.
# L'artillerie ne reçoit pas d'ordre : elle tire sur ce qui passe à portée.

const R = preload("res://simulation/bataille_regles.gd")
const P = preload("res://simulation/bataille_pas.gd")
const Champ = preload("res://simulation/bataille_champ.gd")
const Chefs = preload("res://simulation/bataille_chefs.gd")

const PAS := 0.1
const DUREE_MAX := 900.0

static func ordres(b: Dictionary, camp: int, plan: String, debut: bool) -> void:
	var ennemis := []
	for e in b.carres:
		if e.camp != camp and not e.mort and not e.deroute:
			ennemis.append(e)
	for u in b.carres:
		if u.camp != camp or u.mort or u.deroute or R.T(u).genre == "art":
			continue
		if plan == "tenir":
			if debut and R.peut_herisson(u):
				R.fixer_herisson(u, true)
			continue
		if not u.contacts.is_empty() or ennemis.is_empty():
			continue
		var n = null
		var d := 1.0e9
		for e in ennemis:
			var q := R.dist(e, u)
			if q < d:
				d = q
				n = e
		var t := R.T(u)
		u.ordre = R.ordre_attaque(n.id, t.cavalerie and not t.dragons or t.piques and d < 120.0)

# ---------------------------------------------------------------- plan de bataille
# Plan de l'IA des batailles de campagne (bloc 027, version resserrée) :
#   - plan : elle compare les forces qu'elle voit, le terrain (colline, cours d'eau
#     entre les armées) et les renforts attendus, et choisit d'attaquer ou de tenir ;
#     si l'ennemi ne vient pas (90 s sans contact), elle finit par marcher sur lui ;
#   - ligne : l'infanterie avance en ligne au pas du plus lent (un carré en avance de
#     plus de 40 m attend), puis charge à 100 m ; un régiment d'infanterie sur quatre
#     reste en réserve 150 m en arrière et entre quand un régiment de tête s'use, que
#     l'ennemi approche ou après deux minutes de mêlée ;
#   - ailes : la cavalerie attaque la cavalerie ennemie si elle est au moins aussi
#     forte, sinon garde le flanc et contre-charge à 250 m ; sans cavalerie en face,
#     elle tombe sur les régiments ennemis engagés (flanc, dos) ;
#   - hérisson : piquiers et tercios le forment quand une cavalerie charge à 120 m ;
#   - brume : seuls comptent les ennemis vus ; sans rien en vue, on avance prudemment
#     vers le milieu du champ.
# indice : « tenir » pour un défenseur qui attendait, « attaquer » sinon.
const IA_ATT := 1.3
const IA_DEF := 0.75
const IA_PATIENCE := 90.0
const IA_CHARGE := 100.0
const IA_AVANCE := 40.0
# Doctrines (table DOC du bloc 027, transposée aux doctrines de 1607 du service des
# régiments) : rapport de forces pour attaquer / tenir, patience (s), distance de charge (m).
# « pays » prend la façon de se battre de la couronne.
const DOCTRINES := {
	"libre": {"att": IA_ATT, "def": IA_DEF, "patience": IA_PATIENCE, "charge": IA_CHARGE},
	"elan": {"att": 1.1, "def": 0.6, "patience": 60.0, "charge": 150.0},
	"ligne": {"att": 1.4, "def": 0.8, "patience": 120.0, "charge": 80.0},
	"esp": {"att": 1.1, "def": 0.6, "patience": 60.0, "charge": 100.0},
	"fra": {"att": 1.2, "def": 0.7, "patience": 75.0, "charge": 120.0},
	"hol": {"att": 1.5, "def": 0.9, "patience": 150.0, "charge": 80.0},
}
const ECRAN := 95.0          # m devant la ligne, pour les tirailleurs
const ECRAN_REPLI := 120.0   # l'ennemi (170 m s'il est à cheval) : ils se replient derrière les ailes

static func doctrine(b: Dictionary, camp: int) -> Dictionary:
	var d: Array = b.get("doctrines", [])
	var k := String(d[camp]) if camp < d.size() else "libre"
	return DOCTRINES.get(k, DOCTRINES.libre)

static func force(u: Dictionary) -> float:
	var t := R.T(u)
	var tir: float = float(t.tir.degats) * 0.5 if t.tir != null else 0.0
	return float(u.hommes) * (float(t.attaque) + tir) * (1.0 + (float(t.charge) - 1.0) * 0.25) * sqrt(float(t.defense)) \
		* (0.4 + 0.6 * maxf(0.0, float(u.moral)) / float(t.moral))

static func _centre(liste: Array) -> Vector2:
	var c := Vector2.ZERO
	for u in liste:
		c += Vector2(u.x, u.y)
	return c / maxf(1.0, liste.size())

static func ordres_ia(b: Dictionary, camp: int, indice: String) -> void:
	var miens := []
	var ennemis := []
	for u in b.carres:
		if u.mort or u.deroute:
			continue
		if u.camp == camp:
			miens.append(u)
		elif Champ.vu(b, u):
			ennemis.append(u)
	if miens.is_empty():
		return
	if not b.has("ia"):
		b["ia"] = [{}, {}]
	var s: Dictionary = b.ia[camp]
	if s.is_empty():
		s.merge({"plan": "", "t": -99.0, "contact": -1.0, "reserve": false})
		_reserve(b, camp, miens)
		s.reserve = true
	var contact := miens.any(func(u): return not u.contacts.is_empty())
	if contact and float(s.contact) < 0.0:
		s.contact = b.temps
	if ennemis.is_empty():
		if b.terrain.has("murs") and camp == int(b.terrain.murs.def):
			return     # la garnison ne quitte pas ses murs pour chercher l'ennemi dans la brume
		# rien en vue (brume) : on avance prudemment vers le milieu
		for u in miens:
			if R.T(u).genre == "art" or not u.contacts.is_empty() or u.get("reserve", false) \
					or u.ordre != null and u.ordre.type == "attaque" and not b.carres[u.ordre.cible].mort:
				continue
			var cible_y: float = u.y + (60.0 if camp == 1 else -60.0)
			if camp == 1 and u.y < Champ.CY - 100.0 or camp == 0 and u.y > Champ.CY + 100.0:
				u.ordre = R.ordre_marche(u.x, cible_y, PI / 2.0 if camp == 1 else -PI / 2.0)
		return
	var cm := _centre(miens)
	var ce := _centre(ennemis)
	if s.plan == "" or b.temps - float(s.t) >= 10.0:
		s.plan = _choisir(b, camp, miens, ennemis, cm, ce, indice, s)
		s.t = b.temps
	var cav_e := ennemis.filter(func(e): return R.T(e).cavalerie)
	var dmin := 1.0e9
	for e in ennemis:
		dmin = minf(dmin, Vector2(e.x, e.y).distance_to(cm))
	# la ligne : position de la tête dans le sens de l'attaque
	var sens := (ce - cm).normalized()
	var tete := -1.0e9
	var queue := 1.0e9
	for u in miens:
		if R.T(u).genre == "inf" and not u.get("reserve", false) and u.contacts.is_empty():
			var a := Vector2(u.x, u.y).dot(sens)
			tete = maxf(tete, a)
			queue = minf(queue, a)
	var doc := doctrine(b, camp)
	var ecran := {} if b.terrain.has("murs") else _ecran(b, miens, ennemis, cm, sens, contact)
	var engager_reserve: bool = contact and b.temps - float(s.contact) > 120.0
	for u in miens:
		if u.get("reserve", false) and (_usee_devant(b, camp) or _proche(u, ennemis, 200.0) != null):
			engager_reserve = true
	for u in miens:
		var t := R.T(u)
		if R.peut_herisson(u):
			var c = _proche(u, cav_e, 120.0)
			if c != null and c.bouge:
				R.fixer_herisson(u, true)
				continue
			elif u.veut_h and _proche(u, cav_e, 220.0) == null and s.plan == "attaquer":
				R.fixer_herisson(u, false)
		if t.genre == "art" or not u.contacts.is_empty():
			continue
		if u.get("reserve", false):
			if not engager_reserve:
				continue
			u.erase("reserve")
		var n = _proche(u, ennemis, 1.0e9)
		var d := Vector2(n.x - u.x, n.y - u.y).length()
		if t.cavalerie:
			_aile(b, u, t, miens, ennemis, cav_e, s.plan)
			continue
		if t.genre == "skirm" and ecran.has(u.reg):
			var q: Vector2 = ecran[u.reg]
			if Vector2(q.x - u.x, q.y - u.y).length() > 12.0:
				u.ordre = R.ordre_marche(q.x, q.y, atan2(sens.y, sens.x))
			continue
		if s.plan == "tenir":
			if d < float(doc.charge) * 0.8 and not R.peut_herisson(u):
				u.ordre = R.ordre_attaque(n.id, false)
			elif u.ordre != null and u.ordre.type == "attaque":
				u.ordre = null
			continue
		if t.genre == "skirm" or d < float(doc.charge):
			u.ordre = R.ordre_attaque(n.id, t.piques and d < 120.0)
			continue
		# au pas du plus lent : un carré trop en avance attend les autres
		if Vector2(u.x, u.y).dot(sens) > queue + IA_AVANCE and tete - queue > IA_AVANCE:
			u.ordre = null
			continue
		var but := Vector2(u.x, u.y) + sens * minf(d, 200.0)
		u.ordre = R.ordre_marche(but.x, but.y, atan2(sens.y, sens.x))

# Tirailleurs en écran (bloc 027) : à 95 m devant le centre de la ligne ; quand
# l'ennemi approche (120 m, 170 m à cheval), derrière les ailes ; une fois la
# ligne engagée, sur les flancs, d'où ils tirent. Rend {reg: point}.
static func _ecran(b: Dictionary, miens: Array, ennemis: Array, cm: Vector2, f: Vector2, contact: bool) -> Dictionary:
	var ligne := miens.filter(func(u): return R.T(u).genre == "inf")
	var regs := []
	var par_reg := {}
	for u in miens:
		if R.T(u).genre == "skirm":
			if not par_reg.has(u.reg):
				par_reg[u.reg] = []
				regs.append(u.reg)
			par_reg[u.reg].append(u)
	if regs.is_empty() or ligne.is_empty():
		return {}
	var a := _centre(ligne)
	var rx := Vector2(-f.y, f.x)
	var lw := 0.0
	for u in ligne:
		lw = maxf(lw, absf(Vector2(u.x, u.y).dot(rx) - a.dot(rx)) * 2.0)
	regs.sort_custom(func(x, y): return _centre(par_reg[x]).dot(rx) < _centre(par_reg[y]).dot(rx))
	var st: Dictionary = b.ia[miens[0].camp].get_or_add("ecran", {})
	var r := {}
	var n := regs.size()
	for j in n:
		var reg = regs[j]
		var c := _centre(par_reg[reg])
		var o: float = (float(j) / (n - 1) - 0.5) * maxf(lw, n * 90.0) if n > 1 else 0.0
		var sd := -1.0 if o < 0.0 else 1.0
		var proche := 1.0e9
		var cav := false
		for e in ennemis:
			if R.T(e).genre == "skirm":
				continue
			var d := c.distance_to(Vector2(e.x, e.y))
			if d < proche:
				proche = d
				cav = R.T(e).cavalerie
		var etat := String(st.get(str(reg), "ecran"))
		var lat := lw / 2.0 + 20.0 + absf(o) * 0.15
		if proche < (170.0 if cav else ECRAN_REPLI) or etat == "repli" and not contact and proche < 260.0:
			etat = "repli"
			r[reg] = a - f * 75.0 + rx * sd * lat
		elif contact or etat == "repli":
			etat = "flanc"
			r[reg] = a + f * 25.0 + rx * sd * (lw / 2.0 + 90.0)
		else:
			r[reg] = a + f * ECRAN + rx * o
		st[str(reg)] = etat
	return r

static func _choisir(b: Dictionary, camp: int, miens: Array, ennemis: Array, cm: Vector2, ce: Vector2, indice: String, s: Dictionary) -> String:
	var fm := 0.0
	var fe := 0.0
	for u in miens:
		fm += force(u)
	for e in ennemis:
		fe += force(e)
	var r := fm / maxf(1.0, fe)
	var terrain := false
	var riv: Dictionary = b.terrain.get("riviere", {})
	if not riv.is_empty() and Champ._coupe(riv.pts, cm.x, cm.y, ce.x, ce.y):
		terrain = true
	var haut := miens.filter(func(u): return R.sur_colline(b, u)).size()
	if haut * 2 > miens.size():
		terrain = true
	var plan := "attaquer"
	var doc := doctrine(b, camp)
	if r < float(doc.def) or (terrain or indice == "tenir") and r < float(doc.att) or Chefs.en_route(b, camp) and r < float(doc.att) * 1.2:
		plan = "tenir"
	# l'ennemi ne vient pas : au bout de la patience, on marche sur lui
	if plan == "tenir" and float(s.contact) < 0.0 and b.temps > float(doc.patience) and r >= float(doc.def) and not Chefs.en_route(b, camp):
		plan = "attaquer"
	# l'assaut d'une place : la garnison tient ses murs, l'assaillant monte
	if b.terrain.has("murs"):
		plan = "tenir" if camp == int(b.terrain.murs.def) else "attaquer"
	return plan

# Un régiment d'infanterie sur quatre (le dernier de chaque groupe) recule de 150 m.
static func _reserve(b: Dictionary, camp: int, miens: Array) -> void:
	var regs := []
	for u in miens:
		if R.T(u).genre == "inf" and not regs.has(u.reg):
			regs.append(u.reg)
	if regs.size() < 4:
		return
	var recul := 150.0 if camp == 0 else -150.0
	for k in range(3, regs.size(), 4):
		for u in miens:
			if u.reg == regs[k]:
				u["reserve"] = true
				u.ordre = R.ordre_marche(u.x, u.y + recul, u.ang)

static func _usee_devant(b: Dictionary, camp: int) -> bool:
	for u in b.carres:
		if u.camp == camp and not u.get("reserve", false) and R.T(u).genre == "inf" and (u.deroute or not u.mort and R.frac(u) < 0.35):
			return true
	return false

static func _proche(u: Dictionary, liste: Array, rayon: float):
	var m = null
	var md := rayon
	for e in liste:
		var d := Vector2(e.x - u.x, e.y - u.y).length()
		if d < md:
			md = d
			m = e
	return m

static func _aile(b: Dictionary, u: Dictionary, t: Dictionary, miens: Array, ennemis: Array, cav_e: Array, plan: String) -> void:
	var mes_cav := 0.0
	for m in miens:
		if R.T(m).cavalerie:
			mes_cav += force(m)
	var leur_cav := 0.0
	for e in cav_e:
		leur_cav += force(e)
	var proche = _proche(u, ennemis, 250.0)
	if not cav_e.is_empty() and mes_cav < leur_cav and not t.dragons:
		# plus faible : garder le flanc, contre-charger ce qui approche
		if proche != null:
			u.ordre = R.ordre_attaque(proche.id, true)
		elif u.ordre != null and u.ordre.type == "attaque":
			u.ordre = null
		return
	if plan == "tenir" and proche == null:
		return
	var cible = null
	if not cav_e.is_empty():
		cible = _proche(u, cav_e, 1.0e9)
	else:
		var engages := ennemis.filter(func(e): return not e.contacts.is_empty())
		cible = _proche(u, engages if not engages.is_empty() else ennemis, 1.0e9)
	if cible != null:
		u.ordre = R.ordre_attaque(cible.id, not t.dragons)

# Déploie les armées et joue jusqu'à la fin. armees : pour chaque camp, une liste
# de régiments {type, x, y}. plans : un plan par camp. Rend la bataille finie.
# deroute_generale : false pour rejouer les références (règle de base).
static func resoudre(armees: Array, plans: Array, terrain: Dictionary = {}, graine: int = 1, deroute_generale := true) -> Dictionary:
	var b := R.nouvelle(terrain, graine, -1.0, deroute_generale)
	for camp in 2:
		for a in armees[camp]:
			for i in R.regiment(b, camp, a.type, a.x, a.y, -PI / 2.0 if camp == 0 else PI / 2.0):
				b.carres[i].recharge = R.hasard(b) * 1.5
	var n := 0
	while b.fin == null and b.temps < DUREE_MAX:
		if n % 10 == 0:
			for camp in 2:
				ordres(b, camp, plans[camp], n == 0)
		P.pas(b, PAS)
		n += 1
	return b

# Hommes restants de chaque régiment (somme de ses carrés ; un carré sorti du
# champ compte pour zéro, comme dans l'ancien jeu : bizarrerie 3 du cahier).
static func restants(b: Dictionary) -> Dictionary:
	var r := {}
	for u in b.carres:
		r[u.reg] = r.get(u.reg, 0.0) + (0.0 if u.sorti else u.hommes)
	return r
