extends "res://tests/cas.gd"

# Bataille Pike & Shot : le moteur Godot rejoue les 81 cas de référence de
# l'ancien jeu (tests/references/bataille.json, outil outils/regles/bataille.cjs),
# à 0,000 001 près, avec le même pas de 0,1 s et le hasard fixé à 0,5.

const R = preload("res://simulation/bataille_regles.gd")
const P = preload("res://simulation/bataille_pas.gd")
const Types = preload("res://simulation/bataille_types.gd")

const NORD := -PI / 2.0
const SUD := PI / 2.0
const EST := 0.0
const EPS := 1.0e-6
const TENUES := {"hold": "tenir", "push": "pousser", "back": "repli"}

var _ref := {}

func _references() -> Dictionary:
	if _ref.is_empty():
		var f := FileAccess.open("res://tests/references/bataille.json", FileAccess.READ)
		_ref = JSON.parse_string(f.get_as_text())
	return _ref

func _cas(regle: String) -> Array:
	var l := []
	for c in _references().cas:
		if c.regle == regle:
			l.append(c)
	return l

# Champ de test : terrain de l'outil (hills, forests) et tirage fixé à 0,5.
func _champ(terrain = null) -> Dictionary:
	var t := {}
	if terrain != null:
		t = {"collines": terrain.get("hills", []), "forets": terrain.get("forests", [])}
	return R.nouvelle(t, 1, 0.5, false)

func _etat(u: Dictionary) -> Dictionary:
	return {"hommes": u.hommes, "moral": u.moral, "deroute": u.deroute, "mort": u.mort}

# Compare récursivement obtenu et attendu (réels à EPS près).
func _comparer(obtenu, attendu, chemin: String) -> void:
	if attendu is Dictionary:
		if not obtenu is Dictionary:
			echecs.append("%s : attendu un dictionnaire, obtenu %s" % [chemin, str(obtenu)])
			return
		for k in attendu:
			if not obtenu.has(k):
				echecs.append("%s.%s manquant" % [chemin, k])
			else:
				_comparer(obtenu[k], attendu[k], chemin + "." + str(k))
	elif attendu is Array:
		if not obtenu is Array or obtenu.size() != attendu.size():
			echecs.append("%s : attendu %s, obtenu %s" % [chemin, str(attendu), str(obtenu)])
			return
		for i in attendu.size():
			_comparer(obtenu[i], attendu[i], "%s[%d]" % [chemin, i])
	elif attendu is float or attendu is int:
		if not (obtenu is float or obtenu is int) or absf(float(obtenu) - float(attendu)) > EPS:
			echecs.append("%s : attendu %s, obtenu %s" % [chemin, str(attendu), str(obtenu)])
	elif obtenu != attendu:
		echecs.append("%s : attendu %s, obtenu %s" % [chemin, str(attendu), str(obtenu)])

func _avancer(b: Dictionary, secondes: float, dt := 0.1) -> void:
	for i in roundi(secondes / dt):
		P.pas(b, dt)

func _contact(a: Dictionary, e: Dictionary) -> void:
	if not a.contacts.has(e.id):
		a.contacts.append(e.id)
	if not e.contacts.has(a.id):
		e.contacts.append(a.id)

func _fort(b: Dictionary, e: Dictionary, avancement: float) -> void:
	b.forts.append({"x": e.x, "y": e.y + 13.0, "ang": e.ang, "w": 20.0, "camp": e.camp, "b": avancement})
	e.fort = b.forts.size() - 1

func _role(r) -> String:
	return "" if r == null else String(r)

# ---------- table des types ----------

func test_types() -> void:
	var ref: Dictionary = _references().types
	for k in ref:
		var a: Dictionary = ref[k]
		var t0: Dictionary = Types.TYPES[k]
		var t := Types.carre(k)
		var tir = null
		if t0.has("tir"):
			var r: Dictionary = t0.tir
			tir = {"portee": r.portee, "degats": r.degats, "recharge": r.recharge, "arme": r.arme, "rangs": r.rangs, "boulet": r.get("boulet", false),
				"mitraille": r.get("mitraille", null)}
		var o := {"nom": t.nom, "genre": t0.genre, "carres": Types.nombre_carres(k), "hommes_regiment": Types.hommes_regiment(k),
			"hommes_carre": t.hommes_carre, "facteur_effectif": t0.k, "vitesse": t0.vitesse, "rotation": t0.rotation, "attaque": t0.attaque,
			"defense": t0.defense, "moral": t0.moral, "charge": t0.charge, "robustesse": t0.robustesse, "piques": t0.get("piques", false),
			"foret": t.foret, "dragons": t.dragons, "caracole": t.caracole, "doctrine": null if t.doctrine == "" else t.doctrine,
			"cohesion": t.cohesion, "tir": tir, "places": Types.places(k)}
		if t0.has("mixte"):
			o["mixte"] = {"piques": 6, "tireurs": 4}
		_comparer(o, a, "types." + k)

func test_regiment_tercio() -> void:
	var b := _champ()
	var ids := R.regiment(b, 0, "tercio", 1000.0, 1000.0)
	var tireurs := 0
	for i in ids:
		if b.carres[i].role == "shot":
			tireurs += 1
	egal(ids.size(), 10, "Carrés du tercio :")
	egal(tireurs, 4, "Carrés de mousquetaires :")

# ---------- pertes et moral ----------

func test_pertes() -> void:
	for c in _cas("pertes"):
		var en: Dictionary = c.entrees
		var b := _champ()
		var e := R.carre_seul(b, 1, en.type, 1000.0, 1000.0, SUD, _role(en.role))
		var voisins := []
		if en.has("amis_proches"):
			R.carre_seul(b, 1, "piquiers", 1018.0, 1000.0, SUD)
			R.carre_seul(b, 1, "piquiers", 982.0, 1000.0, SUD)
		if en.has("ami_a"):
			voisins.append(R.carre_seul(b, 1, "mousquet", 1050.0, 1000.0, SUD))
		if en.get("en_deroute", false):
			e.deroute = true
			e.moral = 0.0
		if en.has("fatigue"):
			e.fatigue = float(en.fatigue)
		_comparer(_etat(e), en.avant, c.id + ".avant")
		var va := voisins.map(_etat)
		R.pertes(b, e, float(en.pertes_X))
		var o := {"apres": _etat(e)}
		if not voisins.is_empty():
			o["voisins_avant"] = va
			o["voisins_apres"] = voisins.map(_etat)
		_comparer(o, c.attendu, c.id)

# ---------- corps à corps ----------

func test_melee() -> void:
	for c in _cas("melee"):
		var en: Dictionary = c.entrees
		if not en.has("attaquant"):
			continue
		var b := _champ(en.get("terrain"))
		var face: float = {"face": SUD, "dos": NORD, "flanc": EST}[en.cote]
		var a := R.carre_seul(b, 0, en.attaquant, 1000.0, 1000.0, NORD, _role(en.get("roleA")))
		var e := R.carre_seul(b, 1, en.defenseur, 1000.0, 984.0, face, _role(en.get("roleD")))
		if en.has("charge"):
			a.elan = 4.0
			a.elan_k = R.T(a).charge
		if en.has("herisson"):
			e.veut_h = true
			e.herisson = float(en.herisson)
		if en.has("herissonA"):
			a.veut_h = true
			a.herisson = float(en.herissonA)
		if en.has("fort"):
			_fort(b, e, float(en.fort))
		if en.has("deroute"):
			e.deroute = true
			e.moral = 0.0
		if en.has("ordreA"):
			a.tenue = TENUES[en.ordreA]
		if en.has("ordreD"):
			e.tenue = TENUES[en.ordreD]
		if en.has("fatigueA"):
			a.fatigue = float(en.fatigueA)
		if en.has("piedATerre"):
			e.a_cheval = false
		_contact(a, e)
		R.melee(b, a, 1.0)
		_comparer({"attaquant": _etat(a), "defenseur": _etat(e), "elan_restant": a.elan}, c.attendu, c.id)

# ---------- tir ----------

func test_tir() -> void:
	for c in _cas("tir"):
		var en: Dictionary = c.entrees
		var b := _champ(en.get("terrain"))
		var d: float = en.distance
		var face := SUD
		if en.has("cible_de"):
			face = NORD if en.cible_de == "dos" else EST
		var u := R.carre_seul(b, 0, en.tireur, 1000.0, 1000.0, NORD, _role(en.get("roleT")))
		var e := R.carre_seul(b, 1, en.cible, 1000.0, 1000.0 - d, face, _role(en.get("roleC")))
		if en.has("feu"):
			R.fixer_feu(b, u, en.feu)
		if en.has("piedATerre"):
			u.a_cheval = false
		if en.has("enMarche"):
			u.bouge = true
		if en.has("hommes"):
			u.hommes = float(en.hommes)
		if en.has("herisson"):
			e.veut_h = true
			e.herisson = float(en.herisson)
		if en.has("fort"):
			_fort(b, e, float(en.fort))
		if en.has("fumee"):
			R.ajouter_fumee(b, 1000.0, 1000.0 - d / 2.0, en.fumee.r, en.fumee.a, 60.0)
		if en.has("ami"):
			R.carre_seul(b, 0, "piquiers", 1000.0, 1000.0 - float(en.ami), NORD)
		if en.has("melee"):
			_contact(R.carre_seul(b, 0, "piquiers", 1000.0, 1000.0 - d + 16.0, NORD), e)
		var fumee_avant := 1 if en.has("fumee") else 0
		u.recharge = 0.0
		R.tirer(b, u, 0.1)
		var o := {}
		if b.projectiles.is_empty():
			o = {"tire": false, "prochain_essai": u.recharge, "charge": u.pret}
		else:
			var p: Dictionary = b.projectiles[-1]
			o = {"tire": true, "recharge": u.recharge, "degats": p.degats, "vol": p.duree, "fumee_laissee": b.fumee.size() - fumee_avant}
			if p.genre != "trait":
				o["choc_moral"] = p.choc
				o["salve"] = p.salve
			R.impact(b, p)
			o["cible"] = _etat(e)
		_comparer(o, c.attendu, c.id)

# ---------- artillerie ----------

func _tir_canon(b: Dictionary, u: Dictionary) -> Dictionary:
	u.recharge = 0.0
	R.tirer(b, u, 0.1)
	var p: Dictionary = b.projectiles[0]
	R.impact(b, p)
	return p

func test_canon_boulet_enfilade() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "canleg", 1000.0, 1000.0, NORD)
	var c := [R.carre_seul(b, 1, "mousquet", 1000.0, 700.0, SUD), R.carre_seul(b, 1, "piquiers", 1000.0, 682.0, SUD), R.carre_seul(b, 1, "piquiers", 1000.0, 630.0, SUD)]
	c[2].veut_h = true
	c[2].herisson = 1.0
	var p := _tir_canon(b, u)
	_comparer({"genre": p.genre, "recharge": u.recharge, "point_de_chute": p.chute, "course": p.course, "rebonds": p.rebonds, "vol": p.duree,
		"touches": p.touches, "apres": c.map(_etat)}, _ref_cas("canon-boulet-enfilade"), "canon-boulet-enfilade")

func test_canon_entre_deux_rebonds() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "canleg", 1000.0, 1000.0, NORD)
	var c := [R.carre_seul(b, 1, "mousquet", 1000.0, 700.0, SUD), R.carre_seul(b, 1, "mousquet", 1000.0, 665.0, SUD)]
	var p := _tir_canon(b, u)
	_comparer({"touches": p.touches, "apres": c.map(_etat)}, _ref_cas("canon-boulet-entre-deux-rebonds"), "canon-boulet-entre-deux-rebonds")

func test_canon_lourd() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "canlourd", 1000.0, 1000.0, NORD)
	var e := R.carre_seul(b, 1, "piquiers", 1000.0, 400.0, SUD)
	var p := _tir_canon(b, u)
	_comparer({"genre": p.genre, "recharge": u.recharge, "course": p.course, "apres": _etat(e)}, _ref_cas("canon-lourd-boulet"), "canon-lourd-boulet")

func test_canon_mitraille() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "canleg", 1000.0, 1000.0, NORD)
	var c := [R.carre_seul(b, 1, "mousquet", 1000.0, 900.0, SUD), R.carre_seul(b, 1, "cuirass", 1012.0, 850.0, SUD), R.carre_seul(b, 1, "mousquet", 1060.0, 900.0, SUD)]
	var p := _tir_canon(b, u)
	_comparer({"genre": p.genre, "recharge": u.recharge, "portee": p.portee, "touches": p.touches, "apres": c.map(_etat)}, _ref_cas("canon-mitraille"), "canon-mitraille")

func test_canon_en_batterie() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "canleg", 1000.0, 1000.0, NORD)
	R.carre_seul(b, 1, "mousquet", 1000.0, 700.0, SUD)
	b.temps = 10.0
	u.mouv_t = 8.0
	u.recharge = 0.0
	R.tirer(b, u, 0.1)
	var a: int = b.projectiles.size()
	b.temps = 11.1
	R.tirer(b, u, 0.1)
	_comparer({"tirs": [a, b.projectiles.size()]}, _ref_cas("canon-en-batterie"), "canon-en-batterie")

func _ref_cas(id: String) -> Dictionary:
	for c in _references().cas:
		if c.id == id:
			return c.attendu
	echecs.append("cas inconnu : " + id)
	return {}

# ---------- règles dans le temps (pas de 0,1 s) ----------

func test_herisson_formation() -> void:
	var b := _champ()
	var p := R.carre_seul(b, 0, "piquiers", 1000.0, 1000.0, NORD)
	var t := R.carre_seul(b, 0, "tercio", 1100.0, 1000.0, NORD, "pike")
	R.fixer_herisson(p, true)
	R.fixer_herisson(t, true)
	var etapes := []
	for s in [2.0, 4.0, 5.0]:
		_avancer(b, s - b.temps)
		etapes.append({"t": s, "piquiers": p.herisson, "tercio": t.herisson})
	R.fixer_herisson(p, false)
	R.fixer_herisson(t, false)
	_avancer(b, 1.0)
	etapes.append({"t": 6, "piquiers": p.herisson, "tercio": t.herisson, "ordre": "rompre"})
	_comparer({"etapes": etapes}, _ref_cas("herisson-formation"), "herisson-formation")

func test_retranchement() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "mousquet", 1000.0, 1000.0, NORD)
	R.creuser(u)
	var etapes := []
	for s in [9.0, 19.0, 38.1]:
		_avancer(b, s - b.temps)
		etapes.append({"t": s, "avancement": snappedf(u.creuse, 0.0001), "occupe": u.fort >= 0})
	_comparer({"etapes": etapes, "ouvrage": {"devant": 1000.0 - b.forts[0].y, "largeur": b.forts[0].w}}, _ref_cas("retranchement-creuser"), "retranchement-creuser")

func test_dragons() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "dragons", 1000.0, 1000.0, NORD)
	var etapes := []
	for s in [2.9, 3.2]:
		_avancer(b, s - b.temps)
		etapes.append({"t": s, "a_cheval": u.a_cheval})
	_comparer({"etapes": etapes}, _ref_cas("dragons-pied-a-terre"), "dragons-pied-a-terre")

func test_moral_recuperation() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "mousquet", 1000.0, 1000.0, NORD)
	u.moral = 50.0
	_avancer(b, 10.0)
	var a: float = u.moral
	u.moral = 89.0
	_avancer(b, 5.0)
	_comparer({"moral": a, "plafond": u.moral}, _ref_cas("moral-recuperation"), "moral-recuperation")

func _choc(id: String, herisson: bool) -> void:
	var b := _champ()
	var c := R.carre_seul(b, 0, "cuirass", 1000.0, 1060.0, NORD)
	var p := R.carre_seul(b, 1, "piquiers", 1000.0, 1000.0, SUD)
	if herisson:
		p.veut_h = true
		p.herisson = 1.0
	c.ordre = {"type": "attaque", "cible": p.id, "course": true}
	var n := 0
	while c.contacts.is_empty() and n < 200:
		P.pas(b, 0.1)
		n += 1
	var au_choc := {"t": snappedf(b.temps, 0.001), "cavalier": _etat(c), "piquiers": _etat(p), "elan": c.elan}
	_avancer(b, 5.0)
	_comparer({"au_choc": au_choc, "cinq_secondes_apres": {"cavalier": _etat(c), "piquiers": _etat(p), "fatigue_cavalier": c.fatigue}}, _ref_cas(id), id)

func test_choc_piques() -> void:
	_choc("choc-cavalerie-piques", false)

func test_choc_herisson() -> void:
	_choc("choc-cavalerie-herisson", true)

func test_charge_elan() -> void:
	var arrivees := []
	for course in [true, false]:
		var b := _champ()
		var c := R.carre_seul(b, 0, "chevleg", 1000.0, 1060.0, NORD)
		var e := R.carre_seul(b, 1, "mousquet", 1000.0, 1000.0, SUD)
		c.ordre = {"type": "attaque", "cible": e.id, "course": course}
		var k = null
		var d = null
		for n in 300:
			P.pas(b, 0.1)
			if not c.contacts.is_empty():
				k = c.elan_k
				d = c.elan
				break
		arrivees.append({"course": course, "t": snappedf(b.temps, 0.001), "bonus": k, "duree": d})
	_comparer({"arrivees": arrivees}, _ref_cas("charge-elan"), "charge-elan")

func test_melee_dix_secondes() -> void:
	var b := _champ()
	var a := R.carre_seul(b, 0, "piquiers", 1000.0, 1000.0, NORD)
	var e := R.carre_seul(b, 1, "mousquet", 1000.0, 985.0, SUD)
	_avancer(b, 10.0)
	var pa := _etat(a)
	pa["fatigue"] = a.fatigue
	var pe := _etat(e)
	pe["fatigue"] = e.fatigue
	_comparer({"piquiers": pa, "mousquetaires": pe}, _ref_cas("melee-dix-secondes"), "melee-dix-secondes")

func test_fuite_et_ralliement() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "mousquet", 1000.0, 1000.0, NORD)
	R.carre_seul(b, 1, "piquiers", 1000.0, 500.0, SUD)
	R.deroute(b, u)
	var n := 0
	while u.deroute and not u.mort and n < 600:
		P.pas(b, 0.1)
		n += 1
	_comparer({"rallie": u.rallie, "t": snappedf(b.temps, 0.001), "moral": u.moral, "recul": snappedf(u.y - 1000.0, 0.001)}, _ref_cas("fuite-et-ralliement"), "fuite-et-ralliement")

func test_caracole() -> void:
	var b := _champ()
	var u := R.carre_seul(b, 0, "reitres", 1000.0, 1200.0, NORD)
	var e := R.carre_seul(b, 1, "piquiers", 1000.0, 1000.0, SUD)
	u.ordre = {"type": "attaque", "cible": e.id}
	var tirs := 0
	var dernier: float = u.tir_t
	var contact := false
	var dmin := 1.0e9
	for i in 600:
		P.pas(b, 0.1)
		if u.tir_t != dernier:
			dernier = u.tir_t
			tirs += 1
		if not u.contacts.is_empty():
			contact = true
		dmin = minf(dmin, R.dist(u, e))
	_comparer({"tirs": tirs, "contact": contact, "distance_minimale": snappedf(dmin, 0.001), "cible": _etat(e)}, _ref_cas("caracole"), "caracole")

# Chaque cas de bataille.json est joué par une des fonctions ci-dessus.
func test_couverture() -> void:
	var n := {}
	for c in _references().cas:
		n[c.regle] = n.get(c.regle, 0) + 1
	egal(_references().cas.size(), 81, "Cas de référence :")
	egal(n.get("pertes", 0) + n.get("tir", 0) + n.get("melee", 0), 67, "Cas pertes, tir et mêlée :")

# ---------- mini-batailles ----------

const Mini = preload("res://tests/bataille_mini.gd")
const Auto = preload("res://simulation/bataille_auto.gd")

# La plus courte des trois mini-batailles, sur quatre graines (quelques secondes).
# Les trois sur 20 graines : tests/lancer_bataille_mini.gd.
func test_mini_cavalerie_contre_tercio() -> void:
	var ref = JSON.parse_string(FileAccess.open("res://tests/references/bataille-mini.json", FileAccess.READ).get_as_text())
	var r := Mini.comparer(ref.batailles[1], 4)
	verifier(r.ok, r.texte)

# ---------- sauvegarde ----------

# Une bataille sauvegardée puis rechargée reprend exactement au même point,
# fumée, ordres et hasard compris : rien de l'état n'est caché hors de b.
# Copie binaire (var_to_bytes) : en texte, Godot ne relit pas les réels au
# bit près (JSON, var_to_str, String.num), et la suite de la bataille s'écarte
# alors un peu. Signalé à l'intégration pour sauvegarde.gd.
func test_reprise_apres_sauvegarde() -> void:
	var b := R.nouvelle({}, 7)
	for a in [[0, "tercio", 1700.0, 1250.0], [0, "mousquet", 1820.0, 1250.0], [1, "cuirass", 1640.0, 950.0], [1, "reitres", 1800.0, 950.0], [1, "canleg", 1700.0, 900.0]]:
		R.regiment(b, a[0], a[1], a[2], a[3])
	for i in 200:
		if i % 10 == 0:
			Auto.ordres(b, 0, "tenir", i == 0)
			Auto.ordres(b, 1, "attaquer", i == 0)
		P.pas(b, 0.1)
	var c := R.charger(bytes_to_var(var_to_bytes(R.vers_dict(b))))
	for x in [b, c]:
		for i in 200:
			if i % 10 == 0:
				Auto.ordres(x, 1, "attaquer", false)
			P.pas(x, 0.1)
	verifier(not b.fumee.is_empty(), "La bataille de reprise devrait avoir de la fumée")
	var n0 := echecs.size()
	_comparer_exact(R.vers_dict(c), R.vers_dict(b), "reprise")
	if echecs.size() > n0 + 5:
		echecs.resize(n0 + 5)

# Égalité exacte, champ par champ (le premier écart dit ce qui n'a pas été repris).
func _comparer_exact(obtenu, attendu, chemin: String) -> void:
	if attendu is Dictionary and obtenu is Dictionary:
		for k in attendu:
			_comparer_exact(obtenu.get(k), attendu[k], chemin + "." + str(k))
		for k in obtenu:
			if not attendu.has(k):
				echecs.append("%s.%s en trop" % [chemin, k])
	elif attendu is Array and obtenu is Array and attendu.size() == obtenu.size():
		for i in attendu.size():
			_comparer_exact(obtenu[i], attendu[i], "%s[%d]" % [chemin, i])
	elif typeof(obtenu) != typeof(attendu) or obtenu != attendu:
		echecs.append("%s : attendu %s, obtenu %s" % [chemin, var_to_str(attendu), var_to_str(obtenu)])

# ---------- déroute générale et poursuite ----------

# Feu de ligne avec la déroute générale : l'armée battue lâche pied d'un coup,
# bien avant le dernier carré ; le vainqueur poursuit 22 s au plus.
func test_deroute_generale() -> void:
	var ref = JSON.parse_string(FileAccess.open("res://tests/references/bataille-mini.json", FileAccess.READ).get_as_text())
	var def: Dictionary = ref.batailles[0]
	var b := Auto.resoudre(def.armees, def.plans, {}, 1)
	var g: Dictionary = b.generale
	verifier(g.camp >= 0, "Une armée devrait lâcher pied")
	if g.camp < 0:
		return
	verifier(b.fin != null and b.fin.vainqueur == 1 - g.camp, "Le vainqueur est l'autre camp")
	verifier(b.temps <= g.t + 22.0 + 0.15, "La poursuite dure 22 s au plus (fin %.1f, déroute %.1f)" % [b.temps, g.t])
	var perdus := 0.0
	var depart := 0.0
	for u in b.carres:
		if u.camp == g.camp:
			verifier(u.deroute or u.mort, "Tous les carrés du vaincu sont en fuite")
			verifier(u.rallie or u.mort, "Les fuyards ne se rallient plus")
			depart += R.T(u).hommes_carre
			perdus += R.T(u).hommes_carre - u.hommes
	verifier(perdus < depart * 0.7, "Pertes du vaincu sous 70 %% (%.0f sur %.0f)" % [perdus, depart])

# ---------- rencontre de campagne ----------

const Monde = preload("res://simulation/monde.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Troupes = preload("res://simulation/troupes.gd")

# Une rencontre se résout sans écran et rend ses suites aux troupes : pertes
# retirées des deux armées, vainqueur noté au journal, sauvegarde intacte.
func test_rencontre_de_campagne() -> void:
	var m := Monde.new(3)
	var a := Troupes._creer(m, "fra", "Armée de Picardie", "", "amiens", false, 70.0, {"mousquet": 2, "piquiers": 1, "cuirass": 1})
	var e := Troupes._creer(m, "esp", "Armée des Flandres", "", "arras240", false, 70.0, {"tercio": 1, "chevleg": 1})
	var h0 := [Troupes.effectif(m, a), Troupes.effectif(m, e)]
	var r := Bataille.resoudre_rencontre(m, [[a], [e]])
	verifier(r.vainqueur in [0, 1], "La rencontre a un vainqueur")
	egal(r.camps, ["fra", "esp"], "Camps :")
	_comparer(r.engages, h0, "engagés")
	for c in 2:
		var aid: String = [a, e][c]
		var reste := Troupes.effectif(m, aid)
		verifier(r.pertes[c] > 0.0, "Le camp %d a des pertes" % c)
		verifier(reste < h0[c] - r.pertes[c] + 1.0, "Les pertes du camp %d sont rendues aux troupes (%.0f restent)" % [c, reste])
	egal(Bataille.journal(m).size(), 1, "Batailles au journal :")
	var v := Troupes.moral(m, [a, e][r.vainqueur])
	var p := Troupes.moral(m, [a, e][1 - r.vainqueur])
	verifier(Troupes.armee(m, [a, e][1 - r.vainqueur]).is_empty() or v > p, "Le vainqueur garde un meilleur moral (%.1f contre %.1f)" % [v, p])
	verifier(JSON.from_native(m.vers_dict()) is Dictionary, "La partie se sauvegarde encore")

func test_deploiement() -> void:
	var regs := []
	for t in ["cuirass", "mousquet", "piquiers", "mousquet", "chevleg", "canleg"]:
		regs.append({"type": t, "hommes": 1000.0})
	var p := Bataille.deploiement(regs, 0)
	egal(p.size(), 6, "Régiments placés :")
	egal(p[0].type, "cuirass", "Aile gauche :")
	egal(p[4].type, "chevleg", "Aile droite :")
	egal(p[5].type, "canleg", "Artillerie :")
	verifier(p[5].y < p[1].y, "L'artillerie du camp 0 est devant la ligne (au nord)")

# ---------- bataille ouverte par la marche ----------

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Marche = preload("res://simulation/marche.gd")
const TextesBataille = preload("res://simulation/bataille_textes.gd")
const Commande = preload("res://commandes/commande.gd")

# Deux armées ennemies dans la même ville : la bataille s'ouvre d'elle-même,
# avance pendant que la campagne continue, se sauvegarde en cours de route,
# puis rend ses suites aux troupes et va au journal.
func test_bataille_ouverte_par_la_marche() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 1, "piquiers": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "amiens", {"tercio": 1})
	var n := 0
	while Bataille.en_cours(p.monde).is_empty() and n < 64 * 2:
		p.pas()
		n += 1
	egal(Bataille.en_cours(p.monde).size(), 1, "Bataille ouverte :")
	verifier(Bataille.engagee(p.monde, a) and Bataille.engagee(p.monde, e), "Les deux armées sont engagées")
	p.jouer(3)
	# reprise exacte au milieu de la bataille
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "La partie se recharge en pleine bataille : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	var q: Partie = r.partie
	n = 0
	while not Bataille.en_cours(p.monde).is_empty() and n < 64:
		p.pas()
		q.pas()
		n += 1
	verifier(Bataille.en_cours(p.monde).is_empty(), "La bataille finit en moins d'un jour de campagne")
	egal(Bataille.journal(p.monde).size(), 1, "Batailles au journal :")
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même partie après rechargement :")
	verifier(Troupes.effectif(p.monde, a) < 2400.0 or Troupes.armee(p.monde, a).is_empty(), "L'armée française a des pertes")

# Le vaincu se replie vers un lieu voisin : la même rencontre ne recommence pas sur place.
func test_repli_du_vaincu() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 1, "piquiers": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "amiens", {"tercio": 1})
	var n := 0
	while Bataille.journal(p.monde).is_empty() and n < 64 * 3:
		p.pas()
		n += 1
	var j: Array = Bataille.journal(p.monde)
	egal(j.size(), 1, "Bataille jouée :")
	if j.is_empty() or j[0].vainqueur < 0:
		return
	var vaincu: String = [a, e][1 - int(j[0].vainqueur)]
	if Troupes.armee(p.monde, vaincu).is_empty():
		return
	p.jouer(64 * 6)
	verifier(Marche.dernier_lieu(p.monde, vaincu) != "amiens", "Le vaincu a quitté Amiens")
	egal(Bataille.journal(p.monde).size(), 1, "Pas de nouvelle bataille en six jours :")

# Une armée engagée dans une bataille ne reçoit pas d'ordre de marche.
func test_pas_de_marche_pendant_la_bataille() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 1, "piquiers": 1})
	Troupes.creer_armee(p.monde, "esp", "Essai", "amiens", {"tercio": 1})
	var n := 0
	while Bataille.en_cours(p.monde).is_empty() and n < 64:
		p.pas()
		n += 1
	verifier(Bataille.engagee(p.monde, a), "Bataille ouverte")
	var r := p.soumettre(Commande.creer("marcher", "ia:fra", p.monde.tick, {"armee": a, "vers": "paris"}))
	if r == "":
		p.pas()
		r = p.journal.back()["refus"]
	egal(r, TextesBataille.ENGAGEE, "Ordre refusé :")
