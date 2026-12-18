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
