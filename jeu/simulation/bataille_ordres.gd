extends RefCounted

# Ordres du joueur dans une bataille en cours (chantier AF-8), repris des ordres
# de l'ancien écran (jeu/bataille.gd : marche, attaque, halte, formations,
# postures, modes de feu, hérisson, retranchement, caracole, « Confier à l'IA »).
# Règles pures : elles écrivent seulement dans l'instance (inst.b, inst.plans).
#
# Un régiment est désigné par le rang de son premier carré (« reg »). Quand un
# camp est commandé par le joueur (plan « joueur »), le plan automatique ne lui
# donne plus d'ordres et la campagne s'arrête, comme dans l'ancien jeu : seule
# cette bataille avance, d'une seconde à chaque appel de Bataille.pas_commandees.
# Si la campagne fait malgré tout un pas (écran fermé, partie rechargée), l'IA
# reprend la main : une bataille ne reste jamais sans ordres.

const R = preload("res://simulation/bataille_regles.gd")
const Types = preload("res://simulation/bataille_types.gd")

const JOUEUR := "joueur"
const PAS_COMMANDE := 10        # pas de 0,1 s par appel : une seconde de bataille
const FRONT := 100.0            # écart entre deux régiments côte à côte (m)
const FORMES := ["ligne", "deux_lignes", "colonne", "croissant", "coin"]
const TENUES := ["tenir", "pousser", "repli"]
const FEUX := ["roul", "salve", "hold"]
const ORDRES := ["marche", "attaque", "halte", "formation", "tenue", "feu", "herisson", "creuser", "caracole", "commandement",
	"placer", "lancer"]
const PLACEMENT_MAX := 12.0     # secondes de bataille jusqu'où l'on peut encore placer ses régiments

# Moitié du champ où un camp place ses régiments avant le combat (m).
static func zone_de_placement(camp: int) -> Rect2:
	return Rect2(300.0, 1050.0, 2800.0, 900.0) if camp == 0 else Rect2(300.0, 50.0, 2800.0, 900.0)

# Placement en cours pour ce camp (camp -1 : pour l'un ou l'autre). Un camp ne
# place ses régiments qu'une fois, avant le premier choc.
static func en_placement(inst: Dictionary, camp := -1) -> bool:
	var p = inst.get("placement", [false, false])
	if not p is Array:
		return false
	return bool(p[0]) or bool(p[1]) if camp < 0 else bool(p[camp])

static func _fixer_placement(inst: Dictionary, camp: int, oui: bool) -> void:
	var p = inst.get("placement", [false, false])
	if not p is Array:
		p = [false, false]
	var avant := bool(p[camp])
	p[camp] = oui
	inst["placement"] = p
	if avant and not oui:     # placement fini : il ne se rouvrira plus
		var faits: Array = inst.get("places", [false, false])
		faits[camp] = true
		inst["places"] = faits

# Le camp (0 ou 1) d'une armée dans la bataille, -1 si elle n'y est pas.
static func camp_de(inst: Dictionary, armee: String) -> int:
	for camp in 2:
		if armee in inst.ids[camp]:
			return camp
	return -1

static func commande(inst: Dictionary, camp: int) -> bool:
	return str(inst.plans[camp]) == JOUEUR

# Carrés vivants et commandables des régiments demandés, dans ce camp.
static func carres_de(inst: Dictionary, camp: int, regs: Array) -> Array:
	var liste := []
	regs = regs.map(func(r): return int(r))
	for r in inst.regs:
		var ids: Array = r[1]
		if ids.is_empty() or not int(ids[0]) in regs:
			continue
		for i in ids:
			var u: Dictionary = inst.b.carres[int(i)]
			if int(u.camp) == camp and not u.mort and not u.sorti and not u.deroute:
				liste.append(u)
	return liste

# Refus de l'ordre d. "" s'il est valable.
static func refus(inst: Dictionary, camp: int, d: Dictionary) -> String:
	var o := str(d.get("ordre", ""))
	if not o in ORDRES:
		return Types.Textes.ORDRE_INCONNU
	if o == "commandement":
		return "" if str(d.get("mode", "")) in [JOUEUR, "auto"] else Types.Textes.ORDRE_INCONNU
	if not commande(inst, camp):
		return Types.Textes.PAS_COMMANDE
	if o in ["placer", "lancer"] and not en_placement(inst, camp):
		return Types.Textes.PLACEMENT_FINI
	if o == "lancer":
		return ""
	if o in ["marche", "placer"] and not ((d.get("x") is float or d.get("x") is int) and (d.get("y") is float or d.get("y") is int)):
		return Types.Textes.ORDRE_INCONNU
	if o == "placer" and not zone_de_placement(camp).has_point(Vector2(float(d.x), float(d.y))):
		return Types.Textes.HORS_ZONE
	if carres_de(inst, camp, d.get("regs", [])).is_empty():
		return Types.Textes.AUCUN_REGIMENT
	match o:
		"attaque":
			var c := int(d.get("cible", -1))
			if c < 0 or c >= inst.b.carres.size() or int(inst.b.carres[c].camp) == camp or inst.b.carres[c].mort:
				return Types.Textes.CIBLE
		"formation":
			if not str(d.get("forme", "")) in FORMES:
				return Types.Textes.ORDRE_INCONNU
		"tenue":
			if not str(d.get("mode", "")) in TENUES:
				return Types.Textes.ORDRE_INCONNU
		"feu":
			if not str(d.get("mode", "")) in FEUX:
				return Types.Textes.ORDRE_INCONNU
	return ""

static func executer(inst: Dictionary, camp: int, d: Dictionary) -> void:
	var b: Dictionary = inst.b
	var o := str(d.ordre)
	# Le plan de l'IA est gardé pour lui être rendu tel quel.
	if not inst.has("plans_ia"):
		inst["plans_ia"] = inst.plans.duplicate()
	if o == "commandement":
		inst.plans[camp] = JOUEUR if d.mode == JOUEUR else str(inst.plans_ia[camp])
		# Pris avant le premier choc : on place d'abord ses régiments, bataille arrêtée.
		var deja: bool = inst.get("places", [false, false])[camp]
		_fixer_placement(inst, camp, d.mode == JOUEUR and float(b.temps) < PLACEMENT_MAX and not deja)
		return
	if o == "lancer":
		_fixer_placement(inst, camp, false)
		return
	var regs: Array = d.get("regs", []).map(func(r): return int(r))
	var carres := carres_de(inst, camp, regs)
	match o:
		"marche":
			deplacer(b, carres, Vector2(float(d.x), float(d.y)), str(d.get("forme", "")))
		"placer":
			placer(b, carres, Vector2(float(d.x), float(d.y)), str(d.get("forme", "")), zone_de_placement(camp))
		"formation":
			deplacer(b, carres, _centre(carres), str(d.forme))
		"attaque":
			for u in carres:
				var t := R.T(u)
				u.veut_h = false
				u.veut_creuser = false
				u.ordre = R.ordre_attaque(int(d.cible), t.cavalerie and not t.dragons)
		"halte":
			for u in carres:
				u.ordre = null
		"tenue":
			for u in carres:
				u.tenue = str(d.mode)
		"feu":
			for u in carres:
				R.fixer_feu(b, u, str(d.mode))
		"herisson":
			# Le même ordre forme le hérisson ou le défait, comme la touche H.
			var tous := carres.all(func(u): return u.veut_h or not R.peut_herisson(u))
			for u in carres:
				R.fixer_herisson(u, not tous)
		"creuser":
			for u in carres:
				R.creuser(u)
		"caracole":
			var tous := carres.all(func(u): return u.veut_carac or not R.T(u).get("caracole", false))
			for u in carres:
				if R.T(u).get("caracole", false):
					u.veut_carac = not tous

# La campagne joue son pas « tick » : un camp commandé qui n'a pas reçu d'ordre
# pendant ce pas revient à l'IA (vu_tick : pas du dernier ordre, -1 après une
# seconde jouée par pas_commandees).
static func relacher(inst: Dictionary, tick: int) -> void:
	for camp in 2:
		if commande(inst, camp) and int(inst.get("vu_tick", -1)) != tick:
			inst.plans[camp] = str(inst.get("plans_ia", ["attaquer", "attaquer"])[camp])
			_fixer_placement(inst, camp, false)

# Mène les carrés vers « but » en formation : régiments côte à côte, face au
# sens de la marche (ou à leur face actuelle s'ils reculent ou restent sur place).
static func deplacer(b: Dictionary, carres: Array, but: Vector2, forme: String) -> void:
	for c in cibles(carres, but, forme):
		c[0].veut_h = false
		c[0].veut_creuser = false
		c[0].ordre = R.ordre_marche(c[1].x, c[1].y, c[2])

# Avant le combat : pose les carrés à leur place, dans la zone du camp, face à l'ennemi.
static func placer(b: Dictionary, carres: Array, but: Vector2, forme: String, zone: Rect2) -> void:
	var face := -PI / 2.0 if carres.is_empty() or int(carres[0].camp) == 0 else PI / 2.0
	for c in cibles(carres, but, forme, face):
		var u: Dictionary = c[0]
		u.x = clampf(c[1].x, zone.position.x, zone.end.x)
		u.y = clampf(c[1].y, zone.position.y, zone.end.y)
		u.ang = face
		u.ordre = null
		u.veut_h = false
		u.herisson = 0.0
		u.veut_creuser = false
		u.creuse = 0.0
		u.bouge = false
		u.v = 0.0
	for i in 20:
		R.separer(b)

# [carré, place (Vector2), face (angle)] de chaque carré en formation autour de but.
# ang : face imposée (placement), sinon le sens de la marche.
static func cibles(carres: Array, but: Vector2, forme: String, ang = null) -> Array:
	var liste := []
	if carres.is_empty():
		return liste
	var par_reg := {}
	for u in carres:
		if not par_reg.has(int(u.reg)):
			par_reg[int(u.reg)] = []
		par_reg[int(u.reg)].append(u)
	var centre := _centre(carres)
	var face := Vector2.ZERO
	for u in carres:
		face += Vector2.from_angle(float(u.ang))
	face = face.normalized() if face.length() > 0.01 else Vector2.UP
	var vers := but - centre
	if vers.length() > 40.0 and vers.normalized().dot(face) > -0.3:
		face = vers.normalized()
	if ang != null:
		face = Vector2.from_angle(float(ang))
	var a := face.angle()
	var flanc := face.orthogonal()   # vers la droite du front
	# Garder l'ordre des régiments de gauche à droite pour qu'ils ne se croisent pas.
	var regs := par_reg.keys()
	regs.sort_custom(func(p, q): return _centre(par_reg[p]).dot(flanc) < _centre(par_reg[q]).dot(flanc))
	var places := emplacements(forme if forme != "" else "ligne", regs.size())
	for i in regs.size():
		var p: Vector2 = places[i]
		var o := but + flanc * p.x - face * p.y
		for u in par_reg[regs[i]]:
			var k := int(u.id) - int(u.reg)
			var pl: Array = Types.places(str(u.type))[k] if k < Types.nombre_carres(str(u.type)) else [0, 0]
			var cible := o + flanc * float(pl[0]) * R.SQ * 1.04 + face * float(pl[1]) * (R.SQ + 4.0)
			cible = Vector2(clampf(cible.x, 30.0, R.LARGEUR - 30.0), clampf(cible.y, 30.0, R.HAUTEUR - 30.0))
			liste.append([u, cible, a])
	return liste

# Place de chaque régiment dans la formation : x le long du front, y vers l'arrière (m).
static func emplacements(forme: String, n: int) -> Array:
	var p := []
	var m := ceili(n / 2.0)
	for i in n:
		var x := (i - (n - 1) / 2.0) * FRONT
		match forme:
			"deux_lignes":
				var rang := 0 if i < m else 1
				var dans := m if rang == 0 else n - m
				var j := i if rang == 0 else i - m
				p.append(Vector2((j - (dans - 1) / 2.0) * FRONT + rang * FRONT / 2.0, rang * 140.0))
			"colonne":
				p.append(Vector2(0.0, i * 60.0))
			"croissant":
				p.append(Vector2(x, -absf(i - (n - 1) / 2.0) * 35.0))
			"coin":
				p.append(Vector2(x, absf(i - (n - 1) / 2.0) * 45.0))
			_:
				p.append(Vector2(x, 0.0))
	return p

static func _centre(carres: Array) -> Vector2:
	var s := Vector2.ZERO
	for u in carres:
		s += Vector2(float(u.x), float(u.y))
	return s / maxi(1, carres.size())
