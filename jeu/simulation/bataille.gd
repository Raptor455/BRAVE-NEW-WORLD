extends RefCounted

# Domaine « bataille » de la partie : une rencontre entre armées se joue avec le
# moteur en carrés (bataille_regles.gd, bataille_pas.gd), sans affichage, et ses
# suites sont rendues aux troupes (pertes, moral du vainqueur et du vaincu).
#
# monde.etat["bataille"] (nombres, textes, listes seulement) :
#   journal  [{jour, camps: [a, b], armees: [[ids], [ids]], noms: [[noms], [noms]], vainqueur (0, 1 ou -1),
#              duree (s), engages: [h0, h1], pertes: [p0, p1], retour: [h0, h1], lieu, nature,
#              issue ("" livrée, « auto » résolue d'un coup, « retraite »), replis {id: lieu, « aneantie », « rendue »}}]
#
#   en_cours [{jour, ids, plans, regs, engages, n, b, lieu, nature}]   batailles ouvertes, état complet
#            ids[0] est l'attaquant (l'armée qui marchait), ids[1] le défenseur et ses voisines ;
#            regs : [armée, [carrés], rang du régiment dans l'armée, type]
#   repos    id d'armée -> jour où elle peut de nouveau être attaquée (vaincus)
#
# Quand la marche signale deux armées ennemies proches (Marche.rencontres), une
# bataille s'ouvre en instance séparée : elle a son état et son pas, avance un
# peu à chaque pas de campagne pendant que la campagne continue, puis rend ses
# suites aux troupes. Les armées qui arrivent à portée la rejoignent en renfort
# (bataille_chefs.gd) ; le champ vient de la carte (bataille_champ.gd).

const R = preload("res://simulation/bataille_regles.gd")
const Auto = preload("res://simulation/bataille_auto.gd")
const Types = preload("res://simulation/bataille_types.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const TroupesRegles = preload("res://simulation/troupes_regles.gd")
const Depart = preload("res://simulation/depart.gd")
const Generaux = preload("res://simulation/generaux.gd")
const MarcheOrdres = preload("res://simulation/marche_ordres.gd")
const Service = preload("res://simulation/service.gd")
const TextesRepli = preload("res://simulation/bataille_textes.gd")
const Champ = preload("res://simulation/bataille_champ.gd")
const NationsRegles = preload("res://simulation/nations_regles.gd")
const Chefs = preload("res://simulation/bataille_chefs.gd")
const Murs = preload("res://simulation/bataille_murs.gd")
const Legendes = preload("res://simulation/legendes.gd")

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
		places.append({"type": ligne[i].type, "hommes": ligne[i].hommes, "src": ligne[i],
			"x": 1700.0 + (k - (dans - 1) / 2.0) * FRONT, "y": LIGNE_Y[camp] + sens * 140.0 * rang})
	for i in art.size():
		places.append({"type": art[i].type, "hommes": art[i].hommes, "src": art[i],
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
		_rejoindre(monde, inst)
		if commandee(inst):
			continue
		if avancer(inst, PAS_PAR_TOUR):
			e.en_cours.erase(inst)
			conclure(monde, inst)
	if not e.has("repos"):
		e["repos"] = {}
	if not e.repos.is_empty():
		var jour := _jour(monde)
		for aid in e.repos.keys():
			if int(e.repos[aid]) <= jour:
				e.repos.erase(aid)
	for paire in Marche.rencontres(monde):
		if not libre(monde, paire[0]) or not libre(monde, paire[1]):
			continue
		var c0 := String(Troupes.armee(monde, paire[0]).get("camp", ""))
		var c1 := String(Troupes.armee(monde, paire[1]).get("camp", ""))
		if c0 == "" or c1 == "" or c0 == c1:
			continue
		if monde.DOMAINES.has("colonisation") and monde.DOMAINES["colonisation"].rencontre_sans_combat(monde, paire[0], paire[1]):
			continue   # colons ou explorateurs : dispersés, sans bataille
		# l'attaquant est l'armée qui marchait (la première si les deux marchent, ou aucune) ;
		# le défenseur se bat avec les armées de son camp à moins de RAYON km
		var m0 := Marche.en_marche(monde, paire[0])
		var m1 := Marche.en_marche(monde, paire[1])
		var att: String = paire[0] if m0 or not m1 else paire[1]
		var def: String = paire[1] if att == paire[0] else paire[0]
		var plans := ["attaquer", "attaquer" if Marche.en_marche(monde, def) else "tenir"]
		var defs := [def] + voisines(monde, def, [att])
		if _derobade(monde, att, defs):
			continue
		# surprise lue avant la halte : elle dépend de qui marchait (embuscade, avant-garde, nuit)
		var surprise := MarcheOrdres.surprise(monde, [att], defs)
		for aid in [att] + defs:
			if Marche.en_marche(monde, aid):
				Marche.halte(monde, aid)
		e.en_cours.append(ouvrir(monde, [[att], defs], plans, {}, surprise))

# Armées qui refusent la bataille (marche_ordres.gd, refuseTry du bloc 050) : elles
# tentent de se dérober. Réussie, elles reculent et personne ne peut engager la
# paire pendant quelques jours (repos) ; manquée, la bataille s'engage. Vrai si dérobée.
const REPIT_DEROBADE := 3
static func _derobade(monde, att: String, defs: Array) -> bool:
	var p := MarcheOrdres.chance_de_derobade(monde, [att], defs, _part_cavalerie.bind(monde))
	if p <= 0.0:
		return false
	var g := Generaux.chef_de(monde, defs[0])
	if not g.is_empty() and Generaux.a_trait(g, "prud"):
		p = minf(0.9, p + 0.1)
	var reussi: bool = monde.hasard.reel() < p
	var de := Marche.position(monde, att)
	for aid in defs:
		MarcheOrdres.se_derober(monde, aid, de, reussi)
	if reussi:
		var repos: Dictionary = monde.etat["bataille"].repos
		for aid in defs:
			repos[aid] = _jour(monde) + REPIT_DEROBADE
		repos[att] = _jour(monde) + REPIT_DEROBADE - 1
	return reussi

# Part de la cavalerie dans les hommes des armées (0 à 1).
static func _part_cavalerie(ids: Array, monde) -> float:
	var tout := 0.0
	var cav := 0.0
	for aid in ids:
		for u in Troupes.armee(monde, aid).get("regiments", []):
			var h := float(u.get("hommes", 0))
			tout += h
			if String(TroupesRegles.type_de(String(u.type)).get("genre", "")).begins_with("cavalerie"):
				cav += h
	return cav / tout if tout > 0.0 else 0.0

const RAYON := 6.0          # km : les armées d'un camp si proches se battent ensemble

static func libre(monde, aid: String) -> bool:
	return not engagee(monde, aid) and not monde.etat["bataille"].get("repos", {}).has(aid)

# Armées du camp de `aid` à moins de RAYON km, libres, dans l'ordre des identifiants.
static func voisines(monde, aid: String, sauf: Array) -> Array:
	var camp := String(Troupes.armee(monde, aid).get("camp", ""))
	var p := Marche.position(monde, aid)
	var r := []
	if p.is_empty():
		return r
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for o in ids:
		if o == aid or o in sauf or String(Troupes.armee(monde, o).get("camp", "")) != camp or not libre(monde, o) \
				or monde.DOMAINES["mer"].a_bord(monde, o) != "" \
				or (monde.DOMAINES.has("colonisation") and monde.DOMAINES["colonisation"].sans_combat(monde, o)):
			continue
		var q := Marche.position(monde, o)
		if not q.is_empty() and Vector2(q[0] - p[0], q[1] - p[1]).length() < RAYON:
			r.append(o)
	return r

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
# surprise : rapport de force dû à l'embuscade ou à la marche de nuit (> 1 pour
# l'attaquant), porté sur le moral de départ et l'attaque : ×√s pour l'un, ÷√s
# pour l'autre (battleMods du bloc 044).
# assaut : {lieu, k (défense ×murs), rempart (pertes ÷ sur le rempart), breche, echelles} pour l'assaut d'une place joué
# sur le champ (bataille_murs.gd) ; la place est le lieu du défenseur.
static func ouvrir(monde, ids: Array, plans: Array = ["attaquer", "attaquer"], terrain: Dictionary = {}, surprise := 1.0, assaut: Dictionary = {}) -> Dictionary:
	var graine: int = monde.hasard.entier(1, 0x7FFFFFFF)
	var lieu := Marche.dernier_lieu(monde, ids[1][0]) if not ids[1].is_empty() else ""
	if assaut.has("lieu"):
		lieu = String(assaut.lieu)
	var pos := Marche.position(monde, ids[1][0]) if not ids[1].is_empty() else []
	var l := Carte.lieu(lieu)
	var pres := not pos.is_empty() and not l.is_empty() and Vector2(pos[0] - float(l.x), pos[1] - float(l.y)).length() < 4.0
	var nature := nature_du_lieu(lieu)
	# repère du champ : centré sur le défenseur, l'attaquant vient du sud
	var centre := pos if not pos.is_empty() else ([float(l.x), float(l.y)] if not l.is_empty() else [])
	var avant := _sens_de_l_attaque(monde, ids, centre)
	var ter := terrain
	var du_monde := terrain.is_empty() and not centre.is_empty()
	if terrain.is_empty():
		ter = terrain_du_champ(graine, nature)
		if du_monde:
			Champ.garnir(ter, centre, avant, graine, nature, not l.is_empty() and int(l.get("taille", 0)) >= 2 \
				and Vector2(float(centre[0]) - float(l.x), float(centre[1]) - float(l.y)).length() < 2.0)
	if not assaut.is_empty():
		# la carte de la place prend le champ : ni cours d'eau ni marais
		ter.erase("riviere")
		ter.erase("marais")
		ter["relief"] = true
		Murs.batir(ter, int(l.get("taille", 0)), graine, float(assaut.get("rempart", assaut.k)), bool(assaut.get("breche", false)), bool(assaut.get("echelles", false)))
	var b := R.nouvelle(ter, graine)
	if du_monde:
		# doctrine de chaque camp pour le plan de l'IA (Auto.DOCTRINES)
		var docs := []
		for c in 2:
			var cs := _camp(monde, ids[c]) if not ids[c].is_empty() else ""
			var dk := Service.doctrine(monde, cs) if cs != "" else "libre"
			docs.append(cs if dk == "pays" and Auto.DOCTRINES.has(cs) else dk)
		b["doctrines"] = docs
		b["vue"] = true
		b["brume"] = _brume(monde, ter, l, graine)
	var inst := {"jour": _jour(monde), "ids": [[], []], "plans": plans.duplicate(), "regs": [], "engages": [0.0, 0.0],
		"n": 0, "b": b, "lieu": lieu, "nature": nature, "centre": centre, "avant": avant, "surprise": surprise,
		"en_ville": pres and (int(l.get("taille", 0)) >= 2 or String(l.get("genre", "")) in ["v", "ville"])}
	if not assaut.is_empty():
		inst["assaut"] = {"lieu": lieu, "k": float(assaut.k)}
	var chefs := []
	for camp in 2:
		var liste := []
		var riv := rivalite_du_camp(monde, ids[camp])
		inst.riv = inst.get("riv", [1.0, 1.0])
		inst.riv[camp] = riv
		for aid in ids[camp]:
			inst.ids[camp].append(aid)
			var d := _distance(monde, aid, centre)
			if du_monde and d > RENFORT_PRES and aid != ids[camp][0]:
				_mettre_en_attente(monde, inst, aid, camp, d)
				continue
			liste.append_array(_regiments_de(monde, inst, aid, camp))
		for p in deploiement(liste, camp):
			var u: Dictionary = p.src
			var carres := _poser(b, camp, p.type, p.x, p.y, null, p.hommes, u.mod, surprise)
			if u.has("leg"):
				for i in carres:
					b.carres[i]["leg"] = u.leg
			inst.regs.append([u.armee, carres, u.k, p.type, u.modele])   # modèle de l'atelier : son drapeau en bataille
			inst.engages[camp] += p.hommes
	inst["p"] = chances(monde, inst)    # chances au départ (victoire contre toute attente)
	if b.terrain.has("murs"):
		Murs.poster(b)
	if du_monde:
		Chefs.installer(b, _generaux(monde, inst, inst.regs))
	_sans_cache(b)
	return inst

# Un régiment posé sur le champ : chaque carré garde sa part des hommes présents,
# le multiplicateur de son armée (u.mod) et la surprise (×√s pour le camp 0).
static func _poser(b: Dictionary, camp: int, type: String, x: float, y: float, ang, hommes: float, mod: Dictionary, surprise: float) -> Array:
	var carres := R.regiment(b, camp, type, x, y, ang)
	var plein := float(Types.hommes_regiment(type))
	var k := clampf(hommes / plein, 0.0, 1.0) if plein > 0.0 else 0.0
	var q := sqrt(surprise) if camp == 0 else 1.0 / sqrt(surprise)
	for i in carres:
		var c: Dictionary = b.carres[i]
		c.hommes *= k
		c.engages = c.hommes
		c.recharge = R.hasard(b) * 1.5
		c.moral *= float(mod.m) * q
		var md: Dictionary = mod.duplicate()
		md.a = roundf(float(md.a) * q * 1000.0) / 1000.0
		if float(md.get("cav", 1.0)) != 1.0 and Types.TYPES[type].genre in ["cav", "lcav"]:
			md.a = roundf(float(md.a) * float(md.cav) * 1000.0) / 1000.0
		md.erase("cav")
		c["mod"] = md
	return carres

# Régiments d'une armée prêts à poser : {type, hommes, armee, k, mod}.
static func _regiments_de(monde, inst: Dictionary, aid: String, camp: int) -> Array:
	var r := []
	var rg: Array = Troupes.armee(monde, aid).get("regiments", [])
	var mod := modificateurs(monde, aid, camp)
	mod.a = float(mod.a) * float(inst.get("riv", [1.0, 1.0])[camp])
	if camp == 1:
		mod.d = roundf(float(mod.d) * lignes_du_siege(monde, inst, aid) * 1000.0) / 1000.0
		if inst.has("assaut"):
			# derrière les remparts : défense ×murs, moral +25 % (battleMods, bloc 044)
			mod.d = roundf(float(mod.d) * float(inst.assaut.k) * 1000.0) / 1000.0
			mod.m = roundf(float(mod.m) * Murs.MORAL * 1000.0) / 1000.0
	var cs := _camp(monde, [aid])
	var lieu := String(inst.get("lieu", ""))
	var etranger := lieu != "" and Troupes.maitre(monde, lieu) != cs
	for k in rg.size():
		r.append({"type": rg[k]["type"], "hommes": float(rg[k]["hommes"]), "armee": aid, "k": k, "modele": str(rg[k].get("modele", "")),
			"mod": _mod_regiment(monde, mod, rg[k], cs, camp == 1, etranger)})
		if Legendes.legendaire(rg[k]):
			r.back()["leg"] = {"n": Legendes.surnom(rg[k]), "c": int(rg[k].lg.leg.c)}
	return r

# Généraux des armées présentes (chaîne de commandement) : le chef du camp est le
# mieux étoilé (le premier à égalité).
static func _generaux(monde, inst: Dictionary, regs: Array) -> Array:
	var par := {}
	var ordre := []
	for reg in regs:
		var aid := String(reg[0])
		if not par.has(aid):
			par[aid] = []
			ordre.append(aid)
		par[aid].append_array(reg[1])
	var r := []
	var meilleur := [-1, -1]
	for aid in ordre:
		var camp := 0 if aid in inst.ids[0] else 1
		if bool(Troupes.armee(monde, aid).get("place", false)):
			continue
		var g := Generaux.chef_de(monde, aid)
		if g.is_empty():
			continue
		var st := Generaux.etoiles(g)
		r.append({"camp": camp, "carres": par[aid], "st": st, "chef": false, "nom": String(g.get("nom", "")), "gid": String(Troupes.armee(monde, aid).get("chef", ""))})
		if meilleur[camp] < 0 or st > int(r[meilleur[camp]].st):
			meilleur[camp] = r.size() - 1
	for camp in 2:
		if meilleur[camp] >= 0:
			r[meilleur[camp]].chef = true
	return r

# Lignes de siège (battleMods du bloc 044) : des assiégeants attaqués par la
# garnison sortie se défendent ×1,15 derrière leur contrevallation ; attaqués par
# une armée de secours, ×1,2 derrière leur circonvallation.
static func lignes_du_siege(monde, inst: Dictionary, aid: String) -> float:
	var lieu := String(inst.get("lieu", ""))
	if lieu == "" or not monde.DOMAINES.has("sieges"):
		return 1.0
	var s: Dictionary = monde.DOMAINES["sieges"].siege(monde, lieu)
	if s.is_empty() or String(s.get("camp", "")) != _camp(monde, [aid]) or inst.ids[0].is_empty():
		return 1.0
	var tr: Dictionary = s.get("travaux", {})
	var jour := _jour(monde)
	var pret := func(k: String) -> bool: return tr.has(k) and int(tr[k]) <= jour
	if String(Troupes.armee(monde, inst.ids[0][0]).get("sortie", "")) == lieu:
		return 1.15 if pret.call("contrevallation") else 1.0
	return 1.2 if pret.call("circonvallation") else 1.0

# Part des guerriers amérindiens dans les hommes d'un camp (bonus des bois, bloc 145).
static func part_guerriers(monde, ids_camp: Array) -> float:
	var t := 0.0
	var g := 0.0
	for aid in ids_camp:
		for u in Troupes.armee(monde, aid).get("regiments", []):
			t += float(u.hommes)
			if String(u.type) in ["guerriers", "tireurs"]:
				g += float(u.hommes)
	return g / t if t > 0.0 else 0.0

# ---- Renforts (bloc 069 « Échelle des batailles », bloc 074) ----
# Une armée de l'un des camps à moins de RENFORT_KM du champ le rejoint ; au-delà de
# RENFORT_PRES km, elle entre par le bord qui fait face à sa position réelle,
# 30 s + 45 s par km au-delà de 2,5 km plus tard (secondes de bataille).
const RENFORT_KM := 10.0
const RENFORT_PRES := 2.5

static func _distance(monde, aid: String, centre: Array) -> float:
	var p := Marche.position(monde, aid)
	if p.is_empty() or centre.is_empty():
		return 0.0
	return Vector2(p[0] - centre[0], p[1] - centre[1]).length()

static func _mettre_en_attente(monde, inst: Dictionary, aid: String, camp: int, d: float) -> void:
	var b: Dictionary = inst.b
	var regs := _regiments_de(monde, inst, aid, camp)
	for rg in regs:
		var md: Dictionary = rg.mod.duplicate()
		if float(md.get("cav", 1.0)) != 1.0 and Types.TYPES.has(rg.type) and Types.TYPES[rg.type].genre in ["cav", "lcav"]:
			md.a = roundf(float(md.a) * float(md.cav) * 1000.0) / 1000.0
		md.erase("cav")
		rg.mod = md
		rg.erase("armee")
	var p := Marche.position(monde, aid)
	var f := Champ.vers_champ(p, inst.centre, inst.avant) if not p.is_empty() else [Champ.CX, R.HAUTEUR]
	var a := Troupes.armee(monde, aid)
	var g := {}
	var gen := Generaux.chef_de(monde, aid)
	if not gen.is_empty() and not bool(a.get("place", false)):
		g = {"st": Generaux.etoiles(gen), "nom": String(gen.get("nom", "")), "gid": String(a.get("chef", ""))}
	Chefs.attendre(b, camp, b.temps + roundf(30.0 + maxf(0.0, d - RENFORT_PRES) * 45.0), f[0], f[1], aid, String(a.get("nom", "")), regs, g)

# Armées libres des deux camps qui arrivent à portée d'une bataille en cours.
static func _rejoindre(monde, inst: Dictionary) -> void:
	if inst.get("centre", []).is_empty() or not inst.b.get("vue", false):
		return
	var camps := [_camp(monde, inst.ids[0]), _camp(monde, inst.ids[1])]
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for aid in ids:
		var c := String(Troupes.armee(monde, aid).get("camp", ""))
		var camp := camps.find(c)
		if camp < 0 or not libre(monde, aid) or monde.DOMAINES["mer"].a_bord(monde, aid) != "" \
				or bool(Troupes.armee(monde, aid).get("place", false)) \
				or Troupes.armee(monde, aid).get("regiments", []).is_empty() \
				or (monde.DOMAINES.has("colonisation") and monde.DOMAINES["colonisation"].sans_combat(monde, aid)):
			continue
		var d := _distance(monde, aid, inst.centre)
		if d > RENFORT_KM:
			continue
		inst.ids[camp].append(aid)
		if Marche.en_marche(monde, aid):
			Marche.halte(monde, aid)
		_mettre_en_attente(monde, inst, aid, camp, d)

# Régiments entrés sur le champ depuis le dernier appel : reportés dans inst.regs.
static func _relever_entres(inst: Dictionary) -> void:
	var b: Dictionary = inst.b
	var e: Array = b.get("entres", [])
	if e.is_empty():
		return
	for reg in e:
		inst.regs.append(reg)
		var h := 0.0
		for i in reg[1]:
			h += float(b.carres[int(i)].engages)
		inst.engages[int(b.carres[int(reg[1][0])].camp)] += h
	b.entres = []

# Armées restées en route à la fin : elles ne se sont pas battues.
static func _retirer_absents(inst: Dictionary) -> void:
	for r in inst.b.get("attente", []):
		for camp in 2:
			inst.ids[camp].erase(String(r.armee))
	inst.b["attente"] = []

# Sens de l'attaque sur la carte (km, unitaire) : de l'attaquant vers le défenseur ;
# à défaut, l'attaquant vient du sud.
static func _sens_de_l_attaque(monde, ids: Array, centre: Array) -> Array:
	if not ids[0].is_empty() and not centre.is_empty():
		var p := Marche.position(monde, ids[0][0])
		if not p.is_empty():
			var v := Vector2(centre[0] - p[0], centre[1] - p[1])
			if v.length() > 0.05:
				v = v.normalized()
				return [v.x, v.y]
	return [0.0, -1.0]

# Brume du matin (bloc 071) : selon la saison vécue sur place (printemps 20 %,
# été 6 %, automne 30 %, hiver 22 %), ×1,9 près d'un cours d'eau, ×1,4 sur la côte,
# au plus 60 %. Tirée dans le hasard de la bataille (graine).
static func _brume(monde, ter: Dictionary, l: Dictionary, graine: int) -> bool:
	var s := Temps.saison_locale(Temps.saison(monde), float(l.get("lat", 45.0)))
	var p: float = {"Printemps": 0.2, "Été": 0.06, "Automne": 0.3, "Hiver": 0.22}.get(s, 0.15)
	if ter.has("riviere"):
		p *= 1.9
	elif bool(l.get("port", false)):
		p *= 1.4
	p = minf(0.6, p)
	return Champ._hache(graine, 71) < p

# Par régiment (bloc 044) : chevrons (+5 % d'attaque, +4 % de moral chacun, bloc 047)
# et doctrine du camp (Service.modificateurs). Arrondi au millième.
static func _mod_regiment(monde, mod: Dictionary, u: Dictionary, camp: String, defense: bool, etranger: bool) -> Dictionary:
	var m := mod.duplicate()
	var c := Service.chevrons(u)
	var doc := Service.modificateurs(monde, camp, String(TroupesRegles.type_de(String(u.get("type", ""))).get("genre", "")), defense, etranger)
	m.a = float(m.a) * (1.0 + 0.05 * c) * float(doc.a)
	m.d = float(m.d) * float(doc.d)
	m.m = float(m.m) * (1.0 + 0.04 * c) * float(doc.m)
	if Legendes.legendaire(u):
		m.m = float(m.m) * Legendes.MORAL
	for k in ["a", "d", "m"]:
		m[k] = roundf(float(m[k]) * 1000.0) / 1000.0
	return m

# Rivalité dans un camp (rivalOf/rivalMul de la V250, blocs 048 et 044) : les deux
# chefs les mieux étoilés des armées engagées (hors places) ; s'ils sont rivaux,
# l'attaque de tout le camp est multipliée par 0,9 (0,85 entre un fougueux ou
# téméraire et un prudent).
static func rivalite_du_camp(monde, ids_camp: Array) -> float:
	var gs := []
	for aid in ids_camp:
		if bool(Troupes.armee(monde, aid).get("place", false)):
			continue
		var g := Generaux.chef_de(monde, aid)
		if not g.is_empty():
			gs.append(g)
	if gs.size() < 2:
		return 1.0
	# tri stable par étoiles décroissantes, comme Array.sort de JavaScript
	var o := range(gs.size())
	o.sort_custom(func(i, j): return Generaux.etoiles(gs[i]) > Generaux.etoiles(gs[j]) \
		or (Generaux.etoiles(gs[i]) == Generaux.etoiles(gs[j]) and i < j))
	return Generaux.rivalite(gs[o[0]], gs[o[1]])

# Ce que l'armée emporte de la campagne dans la bataille (bloc 044, battleMods) :
# moral de l'armée (×1 à 65), fatigue au-delà de 20 (vitesse et attaque), général
# (étoiles et traits ; ×0,92 de moral sans général). La rivalité, les chevrons et la
# doctrine s'ajoutent dans ouvrir(). Le camp retranché reste à porter.
# Rend {a, d, m, s, cav} (cav : attaque de la cavalerie).
static func modificateurs(monde, aid: String, camp: int) -> Dictionary:
	var a := Troupes.armee(monde, aid)
	var mo := (0.75 + 0.5 * float(a.get("moral", TroupesRegles.MORAL_DE_BASE)) / 100.0) \
		/ (0.75 + 0.5 * TroupesRegles.MORAL_DE_BASE / 100.0)
	var at := 1.0
	var de := 1.0
	var sp := 1.0
	var fat := Marche.fatigue(monde, aid)
	if fat > 20.0:
		sp *= 1.0 - 0.4 * (fat - 20.0) / 80.0
		at *= 1.0 - 0.2 * (fat - 20.0) / 80.0
	# le général : étoiles et traits (une garnison n'en a pas besoin)
	var cav := 1.0
	if not bool(a.get("place", false)):
		var g := Generaux.chef_de(monde, aid)
		if g.is_empty():
			mo *= 0.92
		else:
			var st := Generaux.etoiles(g)
			at *= 1.0 + 0.04 * st
			mo *= 1.0 + 0.03 * st
			if Generaux.a_trait(g, "tact"):
				at *= 1.08
			if Generaux.a_trait(g, "fouge"):
				if camp == 0: at *= 1.12
				else: de *= 0.95
			if Generaux.a_trait(g, "prud") and camp == 1:
				de *= 1.12
			if Generaux.a_trait(g, "tem"):
				if camp == 0: at *= 1.06
				else: de *= 0.9
			if Generaux.a_trait(g, "cav"):
				cav = 1.25
			if Generaux.a_trait(g, "aime"):
				mo *= 1.08
			if Generaux.a_trait(g, "impop"):
				mo *= 0.92
	# camp fortifié prêt : +15 % en défense (marche_ordres.gd)
	if camp == 1:
		de *= MarcheOrdres.defense(monde, aid)
		# fort des colonies à 3 km : × 1,25 à × 2 (V250, bloc 123, terrainDef)
		var co = monde.DOMAINES.get("colonisation")
		var p: Array = Marche.position(monde, aid)
		if co != null and not p.is_empty() and not co.forts(monde).is_empty():
			de *= co.defense_fort(monde, p[0], p[1], str(a.get("camp", "")))
	var r := func(v: float) -> float: return roundf(v * 1000.0) / 1000.0
	return {"a": r.call(at), "d": r.call(de), "m": r.call(mo), "s": r.call(sp), "cav": cav}

# Nature du pays autour d'un lieu, lue sur ses routes (routes.json : tf = facteur de
# terrain moyen du tronçon, sommet = altitude la plus haute) : « montagne » (routes
# lentes qui passent 1 000 m), « marais » (routes très lentes en plaine basse),
# « foret » (routes lentes, ou Amérique du Nord), sinon « plaine ».
static func nature_du_lieu(lieu: String) -> String:
	if lieu == "":
		return "plaine"
	var tf := 0.0
	var n := 0
	var haut := 0.0
	for v in Carte.voisins(lieu):
		var t := Carte.troncon(lieu, v)
		tf += float(t.get("tf", 1.0))
		haut = maxf(haut, float(t.get("sommet", 0.0)))
		n += 1
	tf = tf / n if n > 0 else 1.0
	if tf < 0.85 and haut >= 1000.0:
		return "montagne"
	if tf < 0.7 and haut < 200.0:
		return "marais"
	var l := Carte.lieu(lieu)
	if tf < 0.85 or float(l.get("lon", 0.0)) < -30.0 and float(l.get("lat", 0.0)) > 25.0:
		return "foret"
	return "plaine"

# Selon la nature du lieu : en forêt, deux bois de plus, dont un de chaque côté
# au milieu du champ ; en montagne, une colline de plus et plus larges ; au marais,
# pas de colline (le marais lui-même n'est pas encore dessiné sur le champ).
static func terrain_du_champ(graine: int, nature := "plaine") -> Dictionary:
	var h := [graine & 0x7FFFFFFF]
	var tirer := func() -> float:
		h[0] = (h[0] * 1103515245 + 12345) & 0x7FFFFFFF
		return h[0] / 2147483648.0
	var t := {"collines": [], "forets": []}
	for i in 1 + int(tirer.call() < 0.5):
		t.collines.append({"x": roundf(1100.0 + tirer.call() * 1200.0), "y": roundf(970.0 + tirer.call() * 60.0),
			"r": roundf(140.0 + tirer.call() * 60.0)})
	for i in 2 + int(tirer.call() < 0.5):
		var aile := -1.0 if i % 2 == 0 else 1.0
		t.forets.append({"x": roundf(1700.0 + aile * (900.0 + tirer.call() * 300.0)), "y": roundf(650.0 + tirer.call() * 700.0),
			"r": roundf(110.0 + tirer.call() * 80.0)})
	match nature:
		"foret":
			for aile in [-1.0, 1.0]:
				t.forets.append({"x": roundf(1700.0 + aile * (450.0 + tirer.call() * 250.0)), "y": roundf(940.0 + tirer.call() * 120.0),
					"r": roundf(120.0 + tirer.call() * 60.0)})
		"montagne":
			for q in t.collines:
				q.r = roundf(q.r * 1.4)
			t.collines.append({"x": roundf(1100.0 + tirer.call() * 1200.0), "y": roundf(970.0 + tirer.call() * 60.0),
				"r": roundf(180.0 + tirer.call() * 80.0)})
		"marais":
			t.collines = []
	return t

# Avance la bataille de n pas au plus ; vrai quand elle est finie.
static func avancer(inst: Dictionary, n: int) -> bool:
	var b: Dictionary = inst.b
	for k in n:
		if b.fin != null or b.temps >= Auto.DUREE_MAX:
			break
		if int(inst.n) % 10 == 0:
			for camp in 2:
				if Ordres.commande(inst, camp):
					continue
				if b.get("vue", false):
					Auto.ordres_ia(b, camp, inst.plans[camp])     # plan de bataille (bloc 027)
				else:
					Auto.ordres(b, camp, inst.plans[camp], inst.n == 0)
		Auto.P.pas(b, Auto.PAS)
		inst.n = int(inst.n) + 1
		if b.has("entres"):
			_relever_entres(inst)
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
	var vainqueur: int = -1 if b.fin == null else int(b.fin.vainqueur)
	return suites(monde, inst, restes(inst), vainqueur, "")

# Hommes encore présents dans chaque régiment de inst.regs (un carré sorti du champ revient).
static func restes(inst: Dictionary) -> Array:
	var r := []
	for reg in inst.regs:
		var h := 0.0
		for i in reg[1]:
			h += float(inst.b.carres[int(i)].hommes)
		r.append(h)
	return r

# Résolution immédiate depuis le conseil (bloc 023, autoResolve) : le sort est tiré
# d'après les chances ; le vainqueur perd 8 à 33 % selon son avance, le vaincu 35 à 65 %,
# chaque régiment au hasard autour de ces parts (jamais plus de 95 %).
static func resoudre_vite(monde, inst: Dictionary) -> Dictionary:
	en_cours(monde).erase(inst)
	var p := chances(monde, inst)
	var gagne_att: bool = monde.hasard.reel() < p
	var ratio := p if gagne_att else 1.0 - p
	var wl := 0.08 + 0.25 * (1.0 - ratio)
	var ll: float = 0.35 + 0.3 * monde.hasard.reel()
	var avant := restes(inst)
	var r := []
	for k in inst.regs.size():
		var camp := int(inst.b.carres[int(inst.regs[k][1][0])].camp)
		var l: float = wl if (camp == 0) == gagne_att else ll
		r.append(roundf(avant[k] * (1.0 - minf(0.95, l * (0.7 + monde.hasard.reel() * 0.6)))))
	return suites(monde, inst, r, 0 if gagne_att else 1, "auto")

# Retraite d'un camp depuis le conseil (bloc 027, bFlee) : l'attaquant qui renonce
# perd 3 % de ses hommes, le défenseur qui rompt 15 % ; il se replie, sans autre bataille.
const RETRAITE_ATT := 0.97
const RETRAITE_DEF := 0.85

static func retraite(monde, inst: Dictionary, camp: int) -> Dictionary:
	en_cours(monde).erase(inst)
	var r := restes(inst)
	for k in inst.regs.size():
		if int(inst.b.carres[int(inst.regs[k][1][0])].camp) == camp:
			r[k] = r[k] * (RETRAITE_ATT if camp == 0 else RETRAITE_DEF)
	return suites(monde, inst, r, 1 - camp, "retraite")

# Chances de l'attaquant (camp 0), comme l'ancien jeu (odds, bloc 023) : force =
# somme des régiments au prix de leur type, à proportion de leurs hommes ; le défenseur
# compte ×1,2 en montagne, ×1,1 en forêt, ×1,05 au marais, ×1,15 dans une ville
# (à moins de 4 km d'un lieu de taille 2 ou plus).
static func chances(monde, inst: Dictionary) -> float:
	var f := [0.0, 0.0]
	var h := restes(inst)
	for k in inst.regs.size():
		var t: Dictionary = TroupesRegles.type_de(String(inst.regs[k][3]) if inst.regs[k].size() > 3 else "")
		if t.is_empty() or int(t.hommes) <= 0:
			continue
		f[int(inst.b.carres[int(inst.regs[k][1][0])].camp)] += h[k] / float(t.hommes) * float(t.prix)
	var nat := String(inst.get("nature", "plaine"))
	f[1] *= {"montagne": 1.2, "foret": 1.1, "marais": 1.05}.get(nat, 1.0)
	if bool(inst.get("en_ville", false)):
		f[1] *= 1.15
	# rivalité et vétérans de chaque camp (odds du bloc 050 : r *= vetMul(att) / vetMul(def), idem rivalMul)
	var ids: Array = inst.get("ids", [[], []])
	f[0] *= rivalite_du_camp(monde, ids[0]) * veterans(monde, ids[0])
	f[1] *= rivalite_du_camp(monde, ids[1]) * veterans(monde, ids[1])
	if inst.has("assaut"):
		f[1] *= float(inst.assaut.k)     # derrière ses murs (la résolution d'un coup les compte aussi)
	var s: float = f[0] * f[0] + f[1] * f[1]
	var p: float = 0.5 if s <= 0.0 else f[0] * f[0] / s
	# guerriers amérindiens sous les arbres et au marais (bonus_foret, bloc 145)
	p = NationsRegles.bonus_foret(p, nat, part_guerriers(monde, ids[0]), part_guerriers(monde, ids[1]))
	var k := facteur_difficulte(monde, inst)
	if k != 1.0 and p > 0.0 and p < 1.0:
		var r: float = p / (1.0 - p) * k
		p = r / (1.0 + r)
	return p

# Difficulté en bataille (DIFF.bat de la V250, bloc 058) : la cote du camp du
# joueur est multipliée par 1,18 en facile et 0,88 en difficile, seulement en
# partie à un joueur. Rend le facteur sur la cote de l'attaquant (camp 0).
const DIFFICULTE_BATAILLE := {"facile": 1.18, "normal": 1.0, "difficile": 0.88}

static func facteur_difficulte(monde, inst: Dictionary) -> float:
	var k := float(DIFFICULTE_BATAILLE.get(Depart.difficulte(monde), 1.0))
	if k == 1.0 or not _un_seul_joueur(monde):
		return 1.0
	var ids: Array = inst.get("ids", [[], []])
	if not Troupes.ordinateur(monde, _camp(monde, ids[0])):
		return k
	if not Troupes.ordinateur(monde, _camp(monde, ids[1])):
		return 1.0 / k
	return 1.0

# Moyenne des chevrons pondérée par les hommes (vetMul, bloc 047) : 1 + 5 % par chevron.
static func veterans(monde, ids_camp: Array) -> float:
	var w := 0.0
	var t := 0.0
	for aid in ids_camp:
		for u in Troupes.armee(monde, aid).get("regiments", []):
			w += float(u.hommes)
			t += float(u.hommes) * (1.0 + 0.05 * Service.chevrons(u))
	return (t / w if w > 0.0 else 1.0) * Legendes.bonus(monde, ids_camp)

static func _un_seul_joueur(monde) -> bool:
	var j := {}
	for f in monde.etat.get("compagnie", {}).get("compagnies", {}).values():
		j[str(f.get("joueur", ""))] = true
	var m: Dictionary = monde.etat.get("diplomatie", {}).get("maitres", {})
	for c in m:
		if str(m[c]) != "ia":
			j[str(m[c])] = true
	return j.size() <= 1

# Suites d'une bataille finie : hommes rendus régiment par régiment, moral, repos,
# repli ou perte du vaincu, entrée au journal (rendue).
static func suites(monde, inst: Dictionary, reste: Array, vainqueur: int, issue: String) -> Dictionary:
	_retirer_absents(inst)
	var ids: Array = inst.ids
	# la bataille découvre les embuscades (applyResult, bloc 050)
	for aid in ids[0] + ids[1]:
		var c := Marche.armee(monde, aid)
		if not c.is_empty():
			c["embuscade"] = false
	var pertes := [0.0, 0.0]
	var par_armee := {}
	var noms := [[], []]
	for camp in 2:
		for aid in ids[camp]:
			noms[camp].append(String(Troupes.armee(monde, aid).get("nom", "")))
	var camps := [_camp(monde, ids[0]), _camp(monde, ids[1])]
	var engs := []
	var camps_regs := []
	for k in inst.regs.size():
		var reg: Array = inst.regs[k]
		var eng := 0.0
		var camp := -1
		for i in reg[1]:
			eng += float(inst.b.carres[int(i)].engages)
			camp = int(inst.b.carres[int(i)].camp)
		pertes[camp] += maxf(0.0, eng - reste[k])
		engs.append(eng)
		camps_regs.append(maxi(0, camp))
		if not par_armee.has(reg[0]):
			par_armee[reg[0]] = []
		par_armee[reg[0]].append([int(reg[2]) if reg.size() > 2 else -1, String(reg[3]) if reg.size() > 3 else "", reste[k], eng])
	# régiments légendaires : batailles, victoires, ennemis tués, étendards (bloc 072)
	var legendes_vaincues := []
	if issue != "retraite":
		Legendes.apres_bataille(monde, inst, engs, reste, camps_regs, vainqueur)
		if vainqueur >= 0:
			legendes_vaincues = Legendes.a_perdre(monde, inst, 1 - vainqueur)
	for aid in par_armee:
		if aid != "":
			Troupes.rendre_hommes(monde, aid, par_armee[aid])
	if vainqueur >= 0 and issue != "retraite":
		Troupes.apres_bataille(monde, _restantes(monde, ids[vainqueur]), _restantes(monde, ids[1 - vainqueur]))
		monde.DOMAINES["compagnie"].noter_bataille(monde, ids[vainqueur], ids[1 - vainqueur])  # faits d'armes
	# chaîne de commandement : un général dont le carré est tombé est tué, celui
	# dont le carré a fui est blessé (gf / gw du bloc 012)
	var chefs := Chefs.bilan(inst.b)
	for gid in chefs.tues:
		if not Generaux.general(monde, gid).is_empty() and not Generaux.general(monde, gid).get("mort", false):
			Generaux.tuer(monde, gid)
	for gid in chefs.fuis:
		Generaux.blesser(monde, gid)
	# le vaincu (ou les deux, sans vainqueur) ne peut être rattrapé avant REPOS jours
	var repos: Dictionary = monde.etat["bataille"].get("repos", {})
	for camp in 2:
		if camp != vainqueur:
			for aid in ids[camp]:
				repos[aid] = _jour(monde) + REPOS
	monde.etat["bataille"]["repos"] = repos
	var replis := {}
	if vainqueur >= 0:
		for aid in _restantes(monde, ids[1 - vainqueur]):
			replis[aid] = _repli(monde, aid, issue == "retraite")
	# une armée vaincue anéantie ou rendue perd les étendards de ses légendaires
	for x in legendes_vaincues:
		if String(replis.get(x[0], "")) in ["aneantie", "rendue"]:
			Legendes.etendard_perdu(monde, inst, x[1], x[2], 1 - vainqueur)
	# l'opinion des peuples voisins (shiftOpinion, bloc 023), pas pour une retraite
	if issue != "retraite" and vainqueur >= 0 and monde.DOMAINES.has("nations") and inst.get("centre", []).size() == 2:
		monde.DOMAINES["nations"].opinion_apres(monde, float(inst.centre[0]), float(inst.centre[1]), camps[vainqueur], camps[1 - vainqueur])
	if inst.has("assaut") and monde.DOMAINES.has("sieges"):
		# la garnison qui se retire rend la place
		monde.DOMAINES["sieges"].apres_assaut(monde, String(inst.assaut.lieu), vainqueur == 0)
	var retour := [0.0, 0.0]
	for camp in 2:
		for aid in ids[camp]:
			retour[camp] += Troupes.effectif(monde, aid)
	var e := {"jour": inst.jour, "camps": camps, "armees": ids.duplicate(true), "noms": noms,
		"vainqueur": vainqueur, "duree": inst.b.temps, "engages": inst.engages, "pertes": pertes, "retour": retour,
		"lieu": String(inst.get("lieu", "")), "nature": String(inst.get("nature", "plaine")), "issue": issue, "replis": replis}
	if inst.has("assaut"):
		# prisonniers (registre de la V250) : la garnison survivante d'une place prise est capturée
		e["assaut"] = {"prise": vainqueur == 0, "prisonniers": roundf(_survivants(inst, String(ids[1][0]) if not ids[1].is_empty() else "")) if vainqueur == 0 else 0.0}
	var j: Array = journal(monde)
	j.append(e)
	if j.size() > JOURNAL_MAX:
		j.pop_front()
	return e

# Hommes encore sur le champ (en déroute compris) d'une armée : la garnison d'un assaut.
static func _survivants(inst: Dictionary, aid: String) -> float:
	var n := 0.0
	for reg in inst.regs:
		if String(reg[0]) != aid:
			continue
		for i in reg[1]:
			var u: Dictionary = inst.b.carres[int(i)]
			if not u.mort:
				n += float(u.hommes)
	return n

# Joue d'un bloc la rencontre des armées ids[0] contre ids[1] et rend ses suites.
static func resoudre_rencontre(monde, ids: Array, plans: Array = ["attaquer", "attaquer"], terrain: Dictionary = {}) -> Dictionary:
	var inst := ouvrir(monde, ids, plans, terrain)
	while not avancer(inst, 1000):
		pass
	return conclure(monde, inst)

# Repli du vaincu (bloc 023, retreat) : une garnison battue se rend ; une armée marche
# vers son lieu le plus proche par la route (le sien, ou à défaut un lieu d'un maître qui
# ne lui fait pas la guerre) sans armée ennemie à moins de 8 km ; sans refuge, elle est
# anéantie. Les hommes perdus en route (−8 %) sont comptés par Troupes.apres_bataille
# après une bataille livrée, ici après une retraite.
# Rend le lieu choisi, « rendue » ou « aneantie ».
const SANS_ENNEMI := 8.0

static func _repli(monde, aid: String, retraite := false) -> String:
	var a := Troupes.armee(monde, aid)
	if bool(a.get("place", false)):
		Troupes.aneantir(monde, aid, TextesRepli.RENDUE)
		return "rendue"
	var depuis := Marche.dernier_lieu(monde, aid)
	if depuis == "":
		return ""
	var choix := refuge(monde, aid, depuis)
	if choix == "":
		Troupes.aneantir(monde, aid, TextesRepli.ANEANTIE)
		return "aneantie"
	if retraite:
		# hors bataille livrée, Troupes.apres_bataille n'a pas compté la route
		Troupes.pertes(monde, aid, Troupes.effectif(monde, aid) * 0.08)
		if Troupes.armee(monde, aid).is_empty():
			return "aneantie"
	if choix != depuis:
		Marche.marcher(monde, aid, choix)
	return choix

# Le lieu de repli le plus proche par la route terrestre ("" s'il n'y en a pas).
static func refuge(monde, aid: String, depuis: String) -> String:
	var camp := String(Troupes.armee(monde, aid).get("camp", ""))
	var siens := Carte.ids().any(func(x): return Troupes.maitre(monde, x) == camp)
	var ennemis := []
	for o in Troupes.armees(monde):
		var c := String(Troupes.armee(monde, o).get("camp", ""))
		if c != camp and Diplomatie.en_guerre_de(monde, camp, c):
			var q := Marche.position(monde, o)
			if not q.is_empty():
				ennemis.append(Vector2(q[0], q[1]))
	var dist := {depuis: 0.0}
	var fait := {}
	var tas := [[0.0, depuis]]
	while not tas.is_empty():
		var u: String = Carte._extraire(tas)[1]
		if fait.has(u):
			continue
		fait[u] = true
		var m := Troupes.maitre(monde, u)
		var accueille := m == camp if siens else (m != "" and not Diplomatie.en_guerre_de(monde, camp, m))
		if accueille:
			var l := Carte.lieu(u)
			var p := Vector2(float(l.get("x", 0.0)), float(l.get("y", 0.0)))
			if not ennemis.any(func(x): return x.distance_to(p) < SANS_ENNEMI) \
					and (u == depuis or not Marche.apercu(monde, aid, u).has("refus")):
				return u
		for v in Carte.voisins(u):
			var d: float = dist[u] + float(Carte.troncon(u, v).get("km", 1.0))
			if not dist.has(v) or d < dist[v]:
				dist[v] = d
				Carte._inserer(tas, [d, v])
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
