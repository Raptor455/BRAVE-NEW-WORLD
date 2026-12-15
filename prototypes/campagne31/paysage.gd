extends Node2D

# Les tracés de la campagne sont projetés une seule fois à l'export, puis
# redessinés en coordonnées locales. Le déplacement transforme le nœud entier.
const PAS = 128.0
const VOIES = [0.,.42,.29,.195,.135,.087,.094,.063,.0,.041]
var carte
var geo
var cases := {}
var plans := {}
var lignes := []
var visibles := []
var derniere_vue := Rect2()
var niveau := 0.0
var zone := Rect2()
var poids := -1.0
var routes := true
var villes_chargees := 0

func _ready():
	carte=get_parent()
	geo=carte.geo
	if not geo.disponibles:
		return
	var entrees: Array = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/traces.json"))
	for v in entrees:
		var pts := PackedVector2Array()
		pts.resize(v[3].size()/2)
		for k in pts.size():
			pts[k]=Vector2(v[3][2*k],v[3][2*k+1])
		if v[0]<=5:
			# Adoucir la courbe des fleuves dans les limites du tracé relevé.
			var r := PackedVector2Array([pts[0]])
			for k in range(1,pts.size()-1):
				var amont := (pts[k-1]-pts[k]).limit_length(.46)
				var aval := (pts[k+1]-pts[k]).limit_length(.46)
				r.append(pts[k]+amont*.44)
				r.append(pts[k]+(amont+aval)*.11)
				r.append(pts[k]+aval*.44)
			r.append(pts[-1])
			pts=r
		var rectangle := Rect2(pts[0],Vector2.ZERO)
		for p in pts:
			rectangle=rectangle.expand(p)
		rectangle=rectangle.grow(.6)
		var id := lignes.size()
		lignes.append([int(v[0]),rectangle,pts,int(v[1]),int(v[2])])
		var a := Vector2i((rectangle.position/PAS).floor())
		var b := Vector2i((rectangle.end/PAS).floor())
		for i in range(a.x,b.x+1):
			for j in range(a.y,b.y+1):
				case_de(Vector2i(i,j)).l.append(id)
	for v in geo.references.villages:
		var p := Vector2(v[0][0],v[0][1])
		case_de(Vector2i((p/PAS).floor())).v.append([p,v[1],v[2],int(v[3])])
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)

func case_de(c: Vector2i) -> Dictionary:
	if not cases.has(c):
		cases[c]={"l":[],"v":[]}
	return cases[c]

func camera(force:=false):
	if not geo or not geo.disponibles:
		return
	var z: float = carte.zoom
	position=carte.MILIEU-carte.centre*z
	scale=Vector2.ONE*z
	var vue: Rect2 = Rect2(carte.centre-carte.MILIEU/z,carte.TAILLE/z)
	if not force and derniere_vue.encloses(vue) and absf(log(z/niveau))<.083 and absf(geo.poids-poids)<.05:
		return
	niveau=z
	poids=geo.poids
	derniere_vue=vue.grow(155./z)
	zone=derniere_vue.grow(7)
	var a := Vector2i((zone.position/PAS).floor())
	var b := Vector2i((zone.end/PAS).floor())
	var indices := {}
	visibles.clear()
	for i in range(a.x,b.x+1):
		for j in range(a.y,b.y+1):
			var c: Dictionary = cases.get(Vector2i(i,j),{})
			if c.is_empty():
				continue
			for id in c.l:
				indices[id]=true
			if niveau>6:
				for v in c.v:
					if zone.has_point(v[0]):
						visibles.append(v)
	var lots := [[],[],[],[],[],[],[],[],[],[]]
	for id in indices:
		var m: Array = lignes[id]
		var k: int = m[0]
		if k==8:
			if m[3]>=geo.proprietaires.size() or m[4]>=geo.proprietaires.size() or geo.proprietaires[m[3]]==geo.proprietaires[m[4]]:
				continue
		elif k<6:
			if poids>.9 or z<[0.,.72,.89,1.15,2.1,3.4][k]:
				continue
		elif not routes or z<[0,0,0,0,0,0,1.15,1.94,0,7][k]:
			continue
		if zone.intersects(m[1]):
			lots[k].append(m[2])
	groupes=lots
	queue_redraw()

var groupes := []

func _draw():
	if groupes.is_empty():
		return
	var z := niveau
	if niveau>=6:
		for v in visibles:
			cultures(v)
	if niveau<18.0 or poids>.5:
		for p in groupes[8]:
			draw_polyline(p,Color("fbe5ab86"),3.45/z,true)
			draw_polyline(p,Color("402c23e3"),1.52/z,true)
	for k in range(1,6):
		var l := maxf((2.2-k*.245)/z,VOIES[k])
		for p in groupes[k]:
			if z>2.3:
				draw_polyline(p,Color("453f2cab"),l*1.56+.51/z,z<8)
				draw_polyline(p,Color("94bab3"),l*1.24,z<8)
			draw_polyline(p,Color("447789"),l,z<8)
			if z>=14 and k<=4:
				draw_polyline(p,Color("76a7b0"),l*.50,false)
	if routes:
		for k in [9,7,6]:
			var l := maxf((1.48 if k==6 else 1.03)/z,VOIES[k])
			for p in groupes[k]:
				draw_polyline(p,Color("604a33af"),l*1.5,true)
				draw_polyline(p,Color("e5be83") if k==6 else Color("d7b782c8"),l,true)
				if z>=18:
					draw_polyline(p,Color("986839af"),l*.51,true)
					draw_polyline(p,Color("d5ae7a"),l*.28,true)
	for v in visibles:
		village(v)
	if niveau>=3.4:
		for n in geo.references.cites:
			var p := Vector2(n.p[0],n.p[1])
			if not zone.has_point(p):
				continue
			var w: float = n.rayon*166./50.
			if w*z<9:
				continue
			var id := int(n.i)
			if not plans.has(id):
				var im := Image.load_from_file("res://donnees/villes/%d.png"%id)
				if not im:
					continue
				im.generate_mipmaps()
				plans[id]=ImageTexture.create_from_image(im)
				villes_chargees+=1
				if plans.size()>32:
					plans.erase(plans.keys()[0])
			draw_texture_rect(plans[id],Rect2(p-Vector2.ONE*w*.5,Vector2.ONE*w),false,Color(1,1,1,smoothstep(8,19,w*z)))

func cultures(v: Array):
	var p: Vector2 = v[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = v[3]
	var a := rng.randf_range(-1.05,1.05)
	var k := rng.randf_range(.62,1.13)
	var densite := smoothstep(6.,15.,niveau)
	draw_set_transform(p,a,Vector2.ONE*k)
	for i in range(2):
		var x := .52 if i==0 else -2.32
		var y := rng.randf_range(-1.6,-.7)
		for j in rng.randi_range(4,7):
			var w := rng.randf_range(.85,2.43)
			var h := rng.randf_range(.27,.59)
			var teinte := Color(["b19762","9eae63","927243","bca75f","a5a46d","718453"][rng.randi_range(0,5)])
			var cadre := Rect2(x+rng.randf_range(-.25,.25),y,w,h)
			draw_rect(cadre.grow(.035),Color(.23,.29,.14,densite*.66))
			draw_rect(cadre,Color(teinte,densite*.79))
			if niveau>22:
				for q in range(1,7):
					var u := cadre.position+Vector2(0,h*q/7.)
					draw_line(u,u+Vector2(w,0),Color("f3d59645"),.016,true)
			y+=h+.067
	draw_set_transform(Vector2.ZERO)

func village(v: Array):
	var p: Vector2 = v[0]
	var rng := RandomNumberGenerator.new()
	rng.seed=v[3]
	for i in (9 if v[1]=="bourg" else 4):
		var a := p+Vector2(rng.randf_range(-.28,.28),rng.randf_range(-.21,.21))
		var b := Vector2(.184,.118)
		draw_rect(Rect2(a+Vector2(-.06,.06),b),Color("342b2180"))
		draw_rect(Rect2(a,b),Color("dbc49b"))
		draw_rect(Rect2(a-Vector2(0,.042),b*Vector2(1,.84)),Color("845036" if i%3 else "544738"))
		if niveau>30:
			draw_line(a,a+Vector2(.184,0),Color("daa36a"),.022,true)
