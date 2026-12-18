extends Node2D

# Les tracés de la campagne sont projetés une seule fois à l'export, puis
# redessinés en coordonnées locales. Le déplacement transforme le nœud entier.
const PAS = 128.0
const SEUILS = [0.,.72,.89,1.15,2.1,3.4,1.15,1.94,0.,7.]
const DOSSIER = "res://donnees/"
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
var ecarts := PackedVector2Array()
var parcelles := []
var gravures := {}
var franchissements := []
var coupes := []
var derniere_position := Vector2.INF
var dernieres_routes := true
var derniere_revision := -1
var fenetre := Rect2i()
var cellules := []
var candidats := {}
var cites := []
var vignettes := preload("res://gravures.gd").new()
const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Marche = preload("res://simulation/marche.gd")
const Lecture = preload("res://affichage/lecture.gd")

func _ready():
	carte=get_parent()
	geo=carte.geo
	if not geo.disponibles:
		return
	# Les gravures sont décodées pendant la préparation géométrique.
	# Créer les textures sur le fil de la scène une fois les images prêtes.
	var lecture := Thread.new()
	var terroirs := FileAccess.file_exists(DOSSIER+"terroirs.json")
	var parallele := terroirs and lecture.start(decoder_gravures)==OK
	var entrees: Array = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER+"traces.json"))
	for v in entrees:
		# Le fichier contient des couples x,y avec la même précision que Vector2.
		var pts := PackedFloat32Array(v[3]).to_byte_array().to_vector2_array()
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
		ajouter_ligne(int(v[0]),pts,int(v[1]),int(v[2]))
	routes_ajoutees()
	for n in geo.references.cites:
		cites.append([Vector2(n.p[0],n.p[1]),n.rayon*166./50.,int(n.i)])
	for v in geo.references.villages:
		var p := Vector2(v[0][0],v[0][1])
		case_de(Vector2i((p/PAS).floor())).v.append([p,v[1],v[2],int(v[3])])
	if terroirs:
		preparer_terroirs()
		var images: Dictionary = lecture.wait_to_finish() if parallele else decoder_gravures()
		for cle in images:
			gravures[cle]=ImageTexture.create_from_image(images[cle])
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)

func ajouter_ligne(lot: int,pts: PackedVector2Array,a:=-1,b:=-1):
	var rectangle := Rect2(pts[0],Vector2.ZERO)
	for p in pts:
		rectangle=rectangle.expand(p)
	rectangle=rectangle.grow(.6)
	var id := lignes.size()
	lignes.append([lot,rectangle,pts,a,b])
	var debut := Vector2i((rectangle.position/PAS).floor())
	var fin := Vector2i((rectangle.end/PAS).floor())
	for i in range(debut.x,fin.x+1):
		for j in range(debut.y,fin.y+1):
			case_de(Vector2i(i,j)).l[lot].append(id)

# traces.json ne connaît que les routes de l'ancienne carte. Les liaisons du réseau
# d'Europe et les grands chemins ajoutés viennent du tracé de routes.json, celui
# que suivent les colonnes : dessinés comme des pistes (lot 7).
func routes_ajoutees():
	for t in Donnees.lire("routes").get("troncons",[]):
		var f := Carte.lieu(t.a)
		if t.reseau=="atlas" or t.type=="mer" or not geo.revele(Vector2(f.x,f.y)):
			continue
		var pts := PackedVector2Array()
		for q in Marche._points_troncon(t.a,t.b,t):
			pts.append(Lecture.depuis_km(q[0],q[1]))
		ajouter_ligne(6 if t.type=="route" else 7,pts)

static func decoder_gravures() -> Dictionary:
	var images := {}
	for cle in ["pieces","villages","passages"]:
		var im := Image.load_from_file(DOSSIER+cle+".png")
		im.generate_mipmaps()
		images[cle]=im
	return images

func preparer_terroirs():
	var donnees: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DOSSIER+"terroirs.json"))
	ecarts=FileAccess.get_file_as_bytes(DOSSIER+"fermes.dat").to_vector2_array()
	for lot in donnees.index:
		var cas: Dictionary=case_de(Vector2i(int(lot[0]),int(lot[1])))
		cas.f=[int(lot[2]),int(lot[3])]
		var lieu := Vector2((lot[0]+.5)*PAS,(lot[1]+.5)*PAS)
		var km: Vector2=geo.km(lieu)
		# Axe d’un kilomètre de la grille des champs dans le repère nord.
		cas.axes=Transform2D(geo.nord(km+Vector2.RIGHT)-lieu,geo.nord(km+Vector2.DOWN)-lieu,Vector2.ZERO)
	for b in donnees.ponts:
		var p: Vector2=carte.vec(b[1])
		case_de(Vector2i((p/PAS).floor())).b.append([p,carte.vec(b[2]),b[3],b[0]])

func recenser(cellule: Dictionary):
	for b in cellule.b:
		if zone.has_point(b[0]):
			franchissements.append(b)
	if not cellule.has("f"):
		return
	var f: Array=cellule.f
	for i in range(f[0],f[0]+f[1]):
		if zone.has_point(ecarts[i]):
			parcelles.append([ecarts[i],i%24,cellule.axes])

func labours():
	if gravures.is_empty():
		return
	var teinte := Color(1,1,1,.91*smoothstep(7.,18.,niveau))
	for f in parcelles:
		var axes: Transform2D=f[2]
		axes.origin=f[0]
		draw_set_transform_matrix(axes)
		var cadre := Rect2(Vector2(f[1]%8,floori(f[1]/8.))*384,Vector2(384,384))
		draw_texture_rect_region(gravures.pieces,Rect2(-3,-3,6,6),cadre,teinte)
	draw_set_transform(Vector2.ZERO)

func ouvrages():
	if gravures.is_empty():
		return
	var teinte := Color(1,1,1,smoothstep(8.,16.,niveau))
	for b in franchissements:
		var p: Vector2=b[0]
		var axe: Vector2=b[1]
		draw_set_transform(p,axe.angle(),Vector2(axe.length(),1))
		if b[3] in coupes:
			draw_circle(Vector2.ZERO,.20,Color("502e28"))
			draw_line(Vector2(-.1,-.1),Vector2(.1,.1),Color("ffdfad"),.06,true)
			draw_line(Vector2(-.1,.1),Vector2(.1,-.1),Color("ffdfad"),.06,true)
		else:
			var cadre := Rect2(192 if b[2] else 0,0,192,192)
			draw_texture_rect_region(gravures.passages,Rect2(-.76,-.76,1.52,1.52),cadre,teinte)
	draw_set_transform(Vector2.ZERO)

func case_de(c: Vector2i) -> Dictionary:
	if not cases.has(c):
		cases[c]={"l":[[],[],[],[],[],[],[],[],[],[]],"v":[],"b":[]}
	return cases[c]

func cadrer():
	# Deux niveaux de zoom successifs couvrent souvent les mêmes cellules.
	# Retenir une seule fenêtre et garder l'ordre de première rencontre des tracés.
	var a := Vector2i((zone.position/PAS).floor())
	var b := Vector2i((zone.end/PAS).floor())
	var cadre := Rect2i(a,b-a+Vector2i.ONE)
	if cadre==fenetre:
		return
	fenetre=cadre
	cellules.clear()
	candidats.clear()
	for i in range(a.x,b.x+1):
		for j in range(a.y,b.y+1):
			var c: Dictionary = cases.get(Vector2i(i,j),{})
			if c.is_empty():
				continue
			cellules.append(c)

func traces(k: int) -> Array:
	# Les petites routes sont nombreuses. Ne les parcourir qu'à l'échelle
	# où elles deviennent visibles, même sur la première vue d'une région.
	if not candidats.has(k):
		var vus := PackedByteArray()
		vus.resize(lignes.size())
		vus.fill(0)
		var choix := []
		for c in cellules:
			for id in c.l[k]:
				if not vus[id]:
					vus[id]=1
					choix.append(lignes[id])
		candidats[k]=choix
	return candidats[k]

func camera(force:=false):
	if not geo or not geo.disponibles:
		return
	var z: float = carte.zoom
	position=carte.MILIEU-carte.centre*z
	scale=Vector2.ONE*z
	var vue: Rect2 = Rect2(carte.centre-carte.MILIEU/z,carte.TAILLE/z)
	if not force and derniere_vue.encloses(vue) and absf(log(z/niveau))<.083 and absf(geo.poids-poids)<.05:
		return
	# Une notification du moteur peut renvoyer une liste de propriétaires
	# identique. Les ponts coupés ont leur propre invalidation de dessin.
	if force and z==niveau and geo.poids==poids and derniere_position==carte.centre \
			and dernieres_routes==routes and derniere_revision==geo.revision_frontieres:
		return
	derniere_position=carte.centre
	dernieres_routes=routes
	derniere_revision=geo.revision_frontieres
	niveau=z
	poids=geo.poids
	derniere_vue=vue.grow(155./z)
	zone=derniere_vue.grow(7)
	cadrer()
	visibles.clear()
	franchissements.clear()
	parcelles.clear()
	if niveau>6:
		for c in cellules:
			recenser(c)
			for v in c.v:
				if zone.has_point(v[0]) and geo.revele(geo.km(v[0])):
					visibles.append(v)
	var lots := [[],[],[],[],[],[],[],[],[],[]]
	var pays: Array = geo.proprietaires
	for k in SEUILS.size():
		if z<SEUILS[k] or (k<6 and poids>.9) or (k>=6 and k!=8 and not routes):
			continue
		for m in traces(k):
			if not zone.intersects(m[1]):
				continue
			if k==8 and (m[3]>=pays.size() or m[4]>=pays.size() or pays[m[3]]==pays[m[4]]):
				continue
			lots[k].append(m[2])
	groupes=lots
	queue_redraw()

var groupes := []

func _draw():
	if groupes.is_empty():
		return
	var z := niveau
	if niveau>=6:
		labours()
		for v in visibles:
			cultures(v)
	if niveau<18.0 or poids>.5:
		for p in groupes[8]:
			draw_polyline(p,Color("fbe5ab86"),3.45/z,true)
			draw_polyline(p,Color("402c23e3"),1.52/z,true)
	# Le filet d’anticrénelage d’une rive doit rester de l’ordre du pixel
	# même après agrandissement de la couche entière.
	var rapport := z if z>6 else 1.
	var vers_pixel := Transform2D.IDENTITY.scaled(Vector2.ONE*rapport)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE/rapport)
	for k in range(1,6):
		var l := maxf((3.66-k*.412)/z,VOIES[k])*rapport
		for points in groupes[k]:
			var p: PackedVector2Array=points if rapport==1. else vers_pixel*points
			if z>2.3:
				if z>=16:
					draw_polyline(p,Color("363e2e38"),l*2.5,true)
					draw_polyline(p,Color("5f604e54"),l*1.9,true)
				draw_polyline(p,Color("393725df"),l*1.46+.51*rapport/z,true)
				draw_polyline(p,Color("e8cc8d"),l*1.33,true)
			draw_polyline(p,Color("26596c"),l*1.16,true)
			if z>=1.76 and k<=4:
				draw_polyline(p,Color("448c98"),l*.84,true)
				draw_polyline(p,Color("bce8dd75"),l*.47,true)
	draw_set_transform(Vector2.ZERO)
	if routes:
		for k in [9,7,6]:
			var l := maxf((2.24 if k==6 else 1.38)/z,VOIES[k])
			for p in groupes[k]:
				draw_polyline(p,Color("5a3824dc"),l*1.5,true)
				draw_polyline(p,Color("ffe19c") if k==6 else Color("edbe7de1"),l,true)
				if z>=18:
					draw_polyline(p,Color("986839af"),l*.51,true)
					draw_polyline(p,Color("d5ae7a"),l*.28,true)
		ouvrages()
	if z>1.85 and z<8 and poids<.45:
		var largeur := clampf(7.*z,16.,26.)/z
		var teinte := Color(1.,1.,1.,.87*smoothstep(1.85,2.65,z)*(1.-smoothstep(5.,8.,z)))
		for c in cellules:
			for v in c.v:
				if v[1]=="bourg" and zone.has_point(v[0]) and geo.revele(geo.km(v[0])):
					var dessin := Rect2(v[0]-Vector2(.5,.57)*largeur,Vector2(1.,.725)*largeur)
					draw_texture_rect(vignettes.hameau(int(v[3])%3==0),dessin,false,teinte)
	for v in visibles:
		village(v)
	if niveau>=3.4:
		for n in cites:
			var p: Vector2 = n[0]
			var w: float = n[1]
			if not zone.has_point(p) or w*z<9 or not geo.revele(geo.km(p)):
				continue
			var id: int = n[2]
			var plan: ImageTexture = plans.get(id)
			if plan:
				# Conserver en priorité les plans encore visibles.
				plans.erase(id)
			else:
				var im := Image.load_from_file(DOSSIER+"villes/%d.png"%id)
				if not im:
					continue
				im.generate_mipmaps()
				plan=ImageTexture.create_from_image(im)
				villes_chargees+=1
				if plans.size()>=32:
					plans.erase(plans.keys().front())
			plans[id]=plan
			draw_texture_rect(plan,Rect2(p-Vector2.ONE*w*.5,Vector2.ONE*w),false,Color(1.09,1.03,.973,smoothstep(19,45,w*z)))

func cultures(v: Array):
	var p: Vector2 = v[0]
	if not gravures.is_empty():
		var m := Rect2(384*posmod(int(v[3]),8),3*384,384,384)
		draw_texture_rect_region(gravures.pieces,Rect2(p-Vector2(3,3),Vector2(6,6)),m,Color(1,1,1,smoothstep(6.,14.,niveau)))
		return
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
	if not gravures.is_empty():
		var ligne := 2 if v[1]=="bourg" else (0 if v[1]=="ferme" else 1)
		var motif := Rect2(192*posmod(int(v[3]),4),192*ligne,192,192)
		draw_texture_rect_region(gravures.villages,Rect2(p-Vector2.ONE,Vector2(2,2)),motif,Color(1,1,1,smoothstep(6.,12.,niveau)))
		return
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
