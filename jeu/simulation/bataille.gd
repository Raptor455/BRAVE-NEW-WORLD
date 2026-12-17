extends RefCounted

# Domaine « bataille » de la partie : une rencontre entre armées se joue avec le
# moteur en carrés (bataille_regles.gd, bataille_pas.gd), sans affichage, et ses
# suites sont rendues aux troupes (pertes, moral du vainqueur et du vaincu).
#
# monde.etat["bataille"] (nombres, textes, listes seulement) :
#   journal  [{jour, camps: [a, b], armees: [[ids], [ids]], vainqueur (0, 1 ou -1),
#              duree (s), engages: [h0, h1], pertes: [p0, p1]}]   dernières batailles
#
# Pour l'instant une rencontre se résout d'un bloc (resoudre_rencontre), appelée
# par qui constate la rencontre (la marche, au temps 2 de son fil). L'instance
# séparée, qui avance pendant que la campagne continue et reçoit des renforts,
# viendra ensuite sur cette même base.

const R = preload("res://simulation/bataille_regles.gd")
const Auto = preload("res://simulation/bataille_auto.gd")
const Types = preload("res://simulation/bataille_types.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")

const JOURNAL_MAX := 30
const FRONT := 100.0        # écart entre deux régiments d'une même ligne (m)
const PAR_LIGNE := 10       # régiments par ligne avant d'en ouvrir une seconde
const LIGNE_Y := [1250.0, 750.0]

static func preparer(monde) -> void:
	monde.etat["bataille"] = {"journal": []}

static func pas(_monde) -> void:
	pass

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

# Joue la rencontre des armées ids[0] (camp 0) contre ids[1] (camp 1) jusqu'à la
# déroute ou la fin, puis rend pertes et moral aux troupes. plans : « attaquer »
# ou « tenir » pour chaque camp. Rend l'entrée ajoutée au journal.
static func resoudre_rencontre(monde, ids: Array, plans: Array = ["attaquer", "attaquer"], terrain: Dictionary = {}) -> Dictionary:
	var graine: int = monde.hasard.entier(1, 0x7FFFFFFF)
	var b := R.nouvelle(terrain, graine)
	var regs := [[], []]       # pour chaque camp : [armee, rang du régiment, id dans la bataille]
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
			regs[camp].append({"armee": _armee_de(liste, p), "carres": carres})
			engages[camp] += p.hommes
	var n := 0
	while b.fin == null and b.temps < Auto.DUREE_MAX:
		if n % 10 == 0:
			for camp in 2:
				Auto.ordres(b, camp, plans[camp], n == 0)
		Auto.P.pas(b, Auto.PAS)
		n += 1
	# pertes par armée : hommes engagés moins hommes restants (un carré sorti du champ revient)
	var pertes := [0.0, 0.0]
	var par_armee := {}
	for camp in 2:
		for r in regs[camp]:
			var perdu := 0.0
			for i in r.carres:
				var u: Dictionary = b.carres[i]
				perdu += u.engages - u.hommes
			par_armee[r.armee] = par_armee.get(r.armee, 0.0) + perdu
			pertes[camp] += perdu
	for aid in par_armee:
		Troupes.pertes(monde, aid, par_armee[aid])
	var vainqueur: int = -1 if b.fin == null else int(b.fin.vainqueur)
	if vainqueur >= 0:
		Troupes.apres_bataille(monde, _restantes(monde, ids[vainqueur]), _restantes(monde, ids[1 - vainqueur]))
	var e := {"jour": _jour(monde), "camps": [_camp(monde, ids[0]), _camp(monde, ids[1])], "armees": ids.duplicate(true),
		"vainqueur": vainqueur, "duree": b.temps, "engages": engages, "pertes": pertes}
	var j: Array = journal(monde)
	j.append(e)
	if j.size() > JOURNAL_MAX:
		j.pop_front()
	return e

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
