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
# Les neuf formations de l'ancien écran (bataille.gd : FORMES ; applyForm de src/bataille/013).
const FORMES := ["ligne", "deux_lignes", "trois_lignes", "croissant", "tenaille", "coin", "damier", "orbe", "colonne"]
const TENUES := ["tenir", "pousser", "repli"]
const FEUX := ["roul", "salve", "hold"]
# Placement avant le combat (temps 0, camp commandé) : les ordres de marche posent
# les régiments tout de suite, dans la bande de leur camp, comme l'ancien écran.
# Lignes de départ : les mêmes que Bataille.LIGNE_Y (camp 0 au sud, camp 1 au nord).
const LIGNE_Y := [1250.0, 750.0]
const BANDE_AVANT := 150.0      # la bande va jusqu'à 150 m devant la ligne de départ
const BANDE_ARRIERE := 450.0    # et 450 m derrière
const ORDRES := ["marche", "attaque", "halte", "formation", "tenue", "feu", "herisson", "creuser", "caracole", "commandement"]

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
	if o == "marche" and not (_nombre(d.get("x")) and _nombre(d.get("y"))):
		return Types.Textes.ORDRE_INCONNU
	# Front tracé au clic droit glissé : largeur (m) et face (radians), facultatifs.
	if o == "marche" and (d.has("largeur") and not _nombre(d.largeur) or d.has("face") and not _nombre(d.face)):
		return Types.Textes.ORDRE_INCONNU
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
			# "" rend le comportement habituel (recliquer la posture allumée).
			if not str(d.get("mode", "")) in TENUES + [""]:
				return Types.Textes.ORDRE_INCONNU
		"feu":
			if not str(d.get("mode", "")) in FEUX:
				return Types.Textes.ORDRE_INCONNU
	return ""

# Vrai tant que le camp commandé n'a pas lancé la bataille (temps 0).
static func placement(inst: Dictionary, camp: int) -> bool:
	return commande(inst, camp) and float(inst.b.temps) <= 0.0

# Bande de déploiement du camp, en mètres.
static func bande(camp: int) -> Rect2:
	var y0: float = LIGNE_Y[camp] - BANDE_AVANT if camp == 0 else LIGNE_Y[camp] - BANDE_ARRIERE
	return Rect2(150.0, y0, R.LARGEUR - 300.0, BANDE_AVANT + BANDE_ARRIERE)

# Pose les carrés à la place que deplacer vient de leur donner, dans la bande.
# La formation entière est décalée pour tenir dans la bande (sans entasser au bord).
static func _poser(carres: Array, camp: int) -> void:
	var r := bande(camp)
	var cadre := Rect2()
	var premier := true
	for u in carres:
		if u.ordre != null and u.ordre.type == "marche":
			var p := Vector2(float(u.ordre.x), float(u.ordre.y))
			cadre = Rect2(p, Vector2.ZERO) if premier else cadre.expand(p)
			premier = false
	var dec := Vector2(_dans(cadre.position.x, cadre.end.x, r.position.x, r.end.x), _dans(cadre.position.y, cadre.end.y, r.position.y, r.end.y))
	for u in carres:
		var o = u.ordre
		if o == null or o.type != "marche":
			continue
		u.x = clampf(float(o.x) + dec.x, r.position.x, r.end.x)
		u.y = clampf(float(o.y) + dec.y, r.position.y, r.end.y)
		if o.get("face") != null:
			u.ang = float(o.face)
		u.ordre = null

# Décalage qui ramène [a, b] dans [lo, hi] (centré s'il est plus large).
static func _dans(a: float, b: float, lo: float, hi: float) -> float:
	if b - a > hi - lo:
		return (lo + hi - a - b) / 2.0
	return lo - a if a < lo else (hi - b if b > hi else 0.0)

static func _nombre(v) -> bool:
	return v is float or v is int

static func executer(inst: Dictionary, camp: int, d: Dictionary) -> void:
	var b: Dictionary = inst.b
	var o := str(d.ordre)
	# Le plan de l'IA est gardé pour lui être rendu tel quel.
	if not inst.has("plans_ia"):
		inst["plans_ia"] = inst.plans.duplicate()
	if o == "commandement":
		inst.plans[camp] = JOUEUR if d.mode == JOUEUR else str(inst.plans_ia[camp])
		if d.mode != JOUEUR:
			_rendre(inst, camp)
		return
	var regs: Array = d.get("regs", []).map(func(r): return int(r))
	var carres := carres_de(inst, camp, regs)
	match o:
		"marche" when placement(inst, camp):
			var forme := str(d.get("forme", ""))
			if forme == "":
				forme = forme_de(inst, regs)
			deplacer(b, carres, Vector2(float(d.x), float(d.y)), forme, float(d.get("largeur", 0.0)), d.get("face"))
			_noter_forme(inst, regs, forme)
			_poser(carres, camp)
		"formation" when placement(inst, camp):
			# Au placement, la formation fait face à l'ennemi (nord pour le camp 0).
			deplacer(b, carres, _centre(carres), str(d.forme), 0.0, -PI / 2.0 if camp == 0 else PI / 2.0)
			_noter_forme(inst, regs, str(d.forme))
			_poser(carres, camp)
		"marche":
			# Sans forme demandée, la sélection garde la formation qu'elle avait reçue.
			var forme := str(d.get("forme", ""))
			if forme == "":
				forme = forme_de(inst, regs)
			deplacer(b, carres, Vector2(float(d.x), float(d.y)), forme, float(d.get("largeur", 0.0)), d.get("face"))
			_noter_forme(inst, regs, forme)
		"formation":
			deplacer(b, carres, _centre(carres), str(d.forme))
			_noter_forme(inst, regs, str(d.forme))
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

# Formation commune des régiments (dernière reçue, inst.formes), "" s'ils diffèrent.
static func forme_de(inst: Dictionary, regs: Array) -> String:
	var formes: Dictionary = inst.get("formes", {})
	var f := ""
	for r in regs:
		var g := str(formes.get(str(r), "ligne"))
		if f != "" and g != f:
			return ""
		f = g
	return f

static func _noter_forme(inst: Dictionary, regs: Array, forme: String) -> void:
	if not inst.has("formes"):
		inst["formes"] = {}
	for r in regs:
		inst.formes[str(r)] = forme if forme != "" else "ligne"

# La campagne joue son pas « tick » : un camp commandé qui n'a pas reçu d'ordre
# pendant ce pas revient à l'IA (vu_tick : pas du dernier ordre, -1 après une
# seconde jouée par pas_commandees).
static func relacher(inst: Dictionary, tick: int) -> void:
	for camp in 2:
		if commande(inst, camp) and int(inst.get("vu_tick", -1)) != tick:
			inst.plans[camp] = str(inst.get("plans_ia", ["attaquer", "attaquer"])[camp])
			_rendre(inst, camp)

# Le camp rendu à l'IA perd les postures du joueur : l'IA ne les connaît pas.
static func _rendre(inst: Dictionary, camp: int) -> void:
	for u in inst.b.carres:
		if int(u.camp) == camp:
			u.tenue = ""

# Mène les carrés vers « but » en formation : régiments côte à côte, face au
# sens de la marche (ou à leur face actuelle s'ils reculent ou restent sur place).
# Un front tracé donne sa largeur (m) et sa face (radians) : les régiments s'y
# répartissent, tournés vers cette face.
static func deplacer(b: Dictionary, carres: Array, but: Vector2, forme: String, largeur := 0.0, face_donnee = null) -> void:
	if carres.is_empty():
		return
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
	if face_donnee != null:
		face = Vector2.from_angle(float(face_donnee))
	elif vers.length() > 40.0 and vers.normalized().dot(face) > -0.3:
		face = vers.normalized()
	var a := face.angle()
	var flanc := face.orthogonal()   # vers la droite du front
	# Garder l'ordre des régiments de gauche à droite pour qu'ils ne se croisent pas.
	var regs := par_reg.keys()
	regs.sort_custom(func(p, q): return _centre(par_reg[p]).dot(flanc) < _centre(par_reg[q]).dot(flanc))
	forme = forme if forme != "" else "ligne"
	var places := emplacements(forme, regs.size())
	# Largeur tracée : on resserre ou on étire le front (entre 60 % et 3 fois l'écart normal).
	var etire := 1.0
	if largeur > 0.0:
		etire = clampf(largeur / (FRONT * maxi(1, regs.size())), 0.6, 3.0)
	for i in regs.size():
		var p: Vector2 = places[i]
		var o := but + flanc * p.x * etire - face * p.y
		var face_r := face.rotated(ecart(forme, i, regs.size()))
		var flanc_r := face_r.orthogonal()
		for u in par_reg[regs[i]]:
			var k := int(u.id) - int(u.reg)
			var pl: Array = Types.places(str(u.type))[k] if k < Types.nombre_carres(str(u.type)) else [0, 0]
			var cible := o + flanc_r * float(pl[0]) * R.SQ * 1.04 + face_r * float(pl[1]) * (R.SQ + 4.0)
			cible = Vector2(clampf(cible.x, 30.0, R.LARGEUR - 30.0), clampf(cible.y, 30.0, R.HAUTEUR - 30.0))
			u.veut_h = false
			u.veut_creuser = false
			u.ordre = R.ordre_marche(cible.x, cible.y, face_r.angle())

# Place de chaque régiment dans la formation : x le long du front, y vers l'arrière (m).
static func emplacements(forme: String, n: int) -> Array:
	var p := []
	var m := ceili(n / 2.0)
	var demi := maxf(1.0, (n - 1) / 2.0)
	for i in n:
		var x := (i - (n - 1) / 2.0) * FRONT
		var d := absf(i - (n - 1) / 2.0)
		match forme:
			"deux_lignes", "damier":
				# Damier : deux rangs aux intervalles doublés, le second dans les passages du premier.
				var large := 1.0 if forme == "deux_lignes" else 1.7
				var rang := 0 if i < m else 1
				var dans := m if rang == 0 else n - m
				var j := i if rang == 0 else i - m
				p.append(Vector2((j - (dans - 1) / 2.0) * FRONT * large + rang * FRONT * large / 2.0, rang * (140.0 if forme == "deux_lignes" else 110.0)))
			"trois_lignes":
				var cols := ceili(n / 3.0)
				var rang := i / cols
				var dans := mini(cols, n - rang * cols)
				p.append(Vector2((i % cols - (dans - 1) / 2.0) * FRONT, rang * 120.0))
			"colonne":
				p.append(Vector2(0.0, i * 60.0))
			"croissant":
				# Centre bombé vers l'ennemi, ailes en retrait (arc).
				p.append(Vector2(x, d * d / demi * 30.0))
			"tenaille":
				# Arc rentrant : les ailes avancées pour envelopper.
				p.append(Vector2(x, -d * d / demi * 30.0))
			"coin":
				p.append(Vector2(x, d * 45.0))
			"orbe":
				# Cercle fermé, chaque régiment face au dehors.
				var r := maxf(FRONT * 0.8, n * FRONT / TAU)
				var f := i * TAU / n
				p.append(Vector2(sin(f) * r, -cos(f) * r))
			_:
				p.append(Vector2(x, 0.0))
	return p

# Écart d'orientation du régiment i par rapport à la face (orbe : vers le dehors).
static func ecart(forme: String, i: int, n: int) -> float:
	# Le régiment i est placé à flanc * sin f + face * cos f du centre, soit la face tournée de -f.
	return -i * TAU / n if forme == "orbe" else 0.0

static func _centre(carres: Array) -> Vector2:
	var s := Vector2.ZERO
	for u in carres:
		s += Vector2(float(u.x), float(u.y))
	return s / maxi(1, carres.size())
