extends RefCounted
# Les formations sont rangées selon l’ordre des tableaux du jeu.
const TYPES = ["chevleg","mousquet","piquiers","tercio","cuirass","enfants","dragons","reitres","arquebuse","canleg","canlourd","guerriers","tireurs"]
var corps: Array = []
var source: Dictionary
var duree := 0.0
var fini := false
var victoire := false

func charger(d) -> bool:
	if not d is Dictionary or not d.get("st") is Dictionary or not d.get("b") is Dictionary or (d.get("v") != 1 and d.get("v") != 2):
		return false
	var liste := []
	for camp in [0,1]:
		var lignes = d.b.get(["p","e"][camp])
		if not lignes is Array or lignes.is_empty() or lignes.size() > 15:
			return false
		for i in lignes.size():
			var u = lignes[i]
			if not u is Dictionary or not u.get("t") in TYPES or typeof(u.get("men")) not in [TYPE_FLOAT, TYPE_INT]:
				return false
			if not is_finite(u.men) or u.men != floor(u.men) or u.men < 1 or u.men > 100000:
				return false
			var col: int = i % 5
			var rang := floori(i / 5.0)
			var n := mini(5, lignes.size()-5*rang)
			var pos := Vector2((col-(n-1)*0.5)*11,(1-2*camp)*(12+rang*9))
			liste.append({"nom":str(u.get("label",u.t)).left(36),"camp":camp,"pos":pos,"but":pos,"ordre":false,"effectif":int(u.men),"debut":int(u.men),"reste":0.0,"repli":false})
	source = d
	corps = liste
	fini = false
	duree = 0
	return true

func avancer(dt: float):
	if fini:
		return
	duree += dt
	var pertes := PackedFloat32Array()
	pertes.resize(corps.size())
	for u in corps:
		if u.repli:
			continue
		var voisin := -1
		var dist := INF
		for j in corps.size():
			var v = corps[j]
			if v.camp == u.camp or v.repli:
				continue
			var d: float = u.pos.distance_to(v.pos)
			if d < dist:
				dist = d
				voisin = j
		if voisin < 0:
			continue
		if dist <= 5.4:
			pertes[voisin] += dt * (0.027*u.effectif + 0.025*corps[voisin].debut)
		if u.ordre or dist > 5.4:
			u.pos = u.pos.move_toward(u.but if u.ordre else corps[voisin].pos, dt*2.5)
			if u.pos == u.but:
				u.ordre = false
	var compte := [0,0]
	for i in corps.size():
		var u = corps[i]
		u.reste += pertes[i]
		u.effectif = maxi(0,u.effectif-int(u.reste))
		u.reste -= floor(u.reste)
		if u.effectif * 100 <= 32 * u.debut:
			u.repli = true
		if not u.repli:
			compte[u.camp] += u.effectif
	if 0 in compte or duree >= 180:
		fini = true
		victoire = compte[0] > compte[1]

func retour() -> Dictionary:
	if not fini:
		return {}
	var res := {"win":victoire,"p":[],"e":[]}
	for u in corps:
		res[["p","e"][u.camp]].append(u.effectif)
	return {"st":source.st,"res":res}
