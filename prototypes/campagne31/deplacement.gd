extends RefCounted

# Les positions de la campagne sont des doubles en kilomètres LAEA.
# Vector2 sert au rendu et perdrait de la précision à cette échelle.
const PAS := 1.0/64
var segments := []
var jour := 0.
var adoptes := 0
var replis := 0
var actif := true

func relever(r: Dictionary):
	if r.has("unites"):
		segments=r.get("segments53",[])
		jour=r.jour
		r.erase("segments53")
	adoptes+=int(r.get("natifs53",0))
	replis+=int(r.get("replis53",0))
	r.erase("natifs53")
	r.erase("replis53")

static func avancer(colonne: Array, nombre: int) -> Array:
	var x: float=colonne[1]
	var y: float=colonne[2]
	var route: Array=colonne[3]
	var k := 0
	var poses := []
	for i in nombre:
		var budget := PAS
		while budget>0. and k<route.size():
			var leg: Array=route[k]
			var dx: float=leg[0]-x
			var dy: float=leg[1]-y
			var vitesse: float=leg[2]
			if not is_finite(vitesse) or vitesse<=0:
				return poses
			var necessaire := sqrt(dx*dx+dy*dy)/vitesse
			if necessaire<=budget:
				x=leg[0]
				y=leg[1]
				budget-=necessaire
				k+=1
			else:
				x+=dx*budget/necessaire
				y+=dy*budget/necessaire
				budget=0.
		if k==route.size():
			break
		poses.append([k,x,y])
	return poses

func preparer(cmd: Dictionary):
	if not actif or cmd.type!="pas" or segments.is_empty():
		return
	var propositions := {}
	for colonne in segments:
		var poses := avancer(colonne,clampi(int(cmd.n),1,64))
		if poses.is_empty():
			continue
		propositions[str(int(colonne[0]))]=poses
	if not propositions.is_empty():
		cmd.deplacements53={"jour":jour,"positions":propositions}
