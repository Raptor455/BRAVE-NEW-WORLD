extends RefCounted

# Revue locale sans ordre réseau ni écriture dans l'état de campagne.
const MILIEU := Vector2(800,450)
const CHAMP := Rect2(0,76,1600,750)
const DOSSIER := "res://art_militaire/"
const COMPAGNIES := 4
const EFFECTIF := 250
const NOMS := ["Piquiers", "Cuirassiers", "Mousquetaires", "Chevau-légers"]
const PLANCHES := ["piquiers", "cuirassiers", "infanterie", "legers", "livrees"]
var modeles: Array[Vector2i] = []
const AXE := Vector2(.52,.78)
const NIVEAUX := [1.,2.,4.,7.]
const PAYS := ["France","Espagne","Angleterre","Saint-Empire"]
const PREFIXES := ["","esp-","ang-","emp-"]
const LIVREES := [Color("2c52aa"),Color("d6aa28"),Color("c43034"),Color("eee4c9")]
var nation := 0
var horloge := 0.
var dernier_rendu := 0.
var echelle := 1.
var vue := Vector2.ZERO
var fondu := 1.
var depart_vue := Vector2.ZERO
var depart_zoom := 1.
var sol: Texture2D
var planches: Array[Texture2D] = []
var positions: Array[Vector2] = []
var ordre: Array[int] = []
var tailles := PackedFloat32Array()
var tons := PackedColorArray()
const POSES := 16
const REPOS := POSES
var ombre: Texture2D
var decalages := PackedFloat32Array()
var types := PackedInt32Array()
var centres: Array[Vector2] = []
var drapeaux: Array[Vector2] = []
var rangs := 5
var zoom := 1.
var centre := Vector2.ZERO
var marche := false
var temps := 0.
var glisse := false
var dessines := 0
var compagnie := -1

func texture(nom: String) -> Texture2D:
	var im := Image.load_from_file(DOSSIER+nom+".png")
	if im==null or im.is_empty():
		return null
	if im.get_format()==Image.FORMAT_RGBA8:
		im.fix_alpha_edges()
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

# Une seule empreinte réutilisée pour les mille figurines, contact et pénombre.
func empreinte() -> Texture2D:
	var im := Image.create(96,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 96:
			var p := Vector2(x/6.-10.,y/6.-3.)
			var contact := (p/Vector2(3.4,1.35)).length_squared()
			var fuite := (p+Vector2(3.,-2.)).rotated(.56)
			var portee := (fuite/Vector2(5.6,2.1)).length_squared()
			var alpha := .54*exp(-contact*1.6)+.32*exp(-portee*1.45)
			im.set_pixel(x,y,Color(.105,.078,.055,alpha))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func pose(id: int) -> int:
	if temps<=0. or temps>=12.:
		return REPOS
	# Une foulée par seconde de simulation, léger décalage autour du pas commun.
	return posmod(roundi(temps*POSES+decalages[id]),POSES)

func habiller(index: int) -> bool:
	var nouvelles: Array[Texture2D] = []
	for nom in PLANCHES:
		var t := texture(PREFIXES[index]+nom)
		if not t or t.get_size()!=Vector2((POSES+1)*160,800 if nom in ["cuirassiers","legers"] else 640):
			return false
		nouvelles.append(t)
	planches = nouvelles
	nation = index
	return true

func charger() -> bool:
	ombre = empreinte()
	sol = texture("prairie")
	if not sol or not habiller(0):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 16070301
	for i in COMPAGNIES*EFFECTIF:
		ordre.append(i)
		types.append(rng.randi_range(0,3))
		tailles.append(rng.randf_range(.96,1.04))
		decalages.append(rng.randf_range(-1.35,1.35))
		var lumiere := rng.randf_range(.84,1.14)
		tons.append(Color(lumiere,lumiere,rng.randf_range(.97,1.2)))
	disposer(5)
	return true

func disposer(profondeur: int):
	rangs = profondeur
	var files := int(EFFECTIF/rangs)
	positions.clear()
	modeles.clear()
	centres.clear()
	drapeaux.clear()
	for c in COMPAGNIES:
		var monte := c%2==1
		var x := (c%2-.5)*(files*12.2+58.)
		var y := (floorf(c*.5)-.5)*(rangs*10.5+91.)
		if monte:
			y = (floorf(c*.5)-.5)*(rangs*22.+35.)
		var origine := Vector2(x+.56*y,y-.282*x)
		centres.append(origine)
		for i in EFFECTIF:
			var id := c*EFFECTIF+i
			var u := (i%files-(files-1)*.5)*12.2
			var v := (floorf(float(i)/files)-(rangs-1)*.5)*10.5
			var poste := i-int(files*.5)
			var modele := Vector2i(c,types[id])
			if monte:
				# Décaler les files pour dégager les profils des montures.
				v = (floorf(float(i)/files)-(rangs-1)*.5)*22.+(i%files%2-.5)*11.
				if poste==0:
					modele.y = 4
					v -= 19.
			elif poste>=-2 and poste<=1:
				modele = Vector2i(4,[1,0,3,2][poste+2])
				v -= 14.
				u *= 1.22
			modeles.append(modele)
			var pied := origine+Vector2(u+.56*v,v-(.18 if monte else .282)*u)
			pied += Vector2(sin(id*2.37),cos(id*4.31))*.6
			positions.append(pied)
			if i==int(files*.5):
				drapeaux.append(pied+Vector2(7.5 if monte else 2.7,0))
	ordre.sort_custom(func(a,b): return positions[a].y<positions[b].y)
	if compagnie>=0:
		centre = point_de_vue(compagnie)
		limiter()

func avance() -> Vector2:
	return AXE*(temps*14.-18.)

func limiter():
	var limite := MILIEU*(1.-1./zoom)
	centre = centre.clamp(-limite,limite)

func transition():
	depart_vue = vue
	depart_zoom = echelle
	fondu = 0.

func zoom_max() -> float:
	return 8.

func cadrer(niveau: float, ancre:=MILIEU):
	transition()
	var ancien := zoom
	zoom = clampf(niveau,1.,zoom_max())
	centre += (ancre-MILIEU)*(1./ancien-1./zoom)
	compagnie = -1
	limiter()

func point_de_vue(i: int) -> Vector2:
	var p := centres[i]
	if zoom>=4.:
		p = drapeaux[i]+Vector2(9,-10 if zoom>5 else 5)
	return p+avance()

func voir(i: int):
	transition()
	compagnie = i
	zoom = 2.
	centre = point_de_vue(i)
	limiter()

func actualiser(dt: float) -> bool:
	horloge += dt
	if not marche and fondu>=1. and vue==centre and horloge-dernier_rendu<1./30.:
		return false
	dernier_rendu = horloge
	if marche:
		temps = minf(12.,temps+dt)
		if compagnie>=0:
			centre = point_de_vue(compagnie)
			limiter()
		if temps>=12.:
			marche = false
	interpoler_vue(dt)
	return true

func interpoler_vue(dt: float):
	# Interpoler les dimensions de la fenêtre pour conserver le point sous la souris.
	fondu = minf(1.,fondu+dt/.38)
	var f := smoothstep(0.,1.,fondu)
	echelle = 1./lerpf(1./depart_zoom,1./zoom,f)
	vue = depart_vue.lerp(centre,f)

func souffle(id: int) -> float:
	var phase := horloge*(1.55+.12*decalages[id])+id*2.37
	return sin(phase)*(.009 if modeles[id].x%2==0 else .014)

func action(cle: String):
	match cle:
		"pas04":
			if temps>=12.:
				temps = 0.
			marche = not marche
		"ligne04": disposer(5)
		"bloc04": disposer(10)
		"retour04": return false
		_:
			if cle.begins_with("nation06/"):
				var index := cle.get_slice("/",1).to_int()
				if index!=nation and index>=0 and index<PAYS.size() and not habiller(index):
					push_warning("Livrée indisponible")
			elif cle.begins_with("vue04/"):
				var niveau: float = NIVEAUX[cle.get_slice("/",1).to_int()]
				if niveau==1.:
					cadrer(1.)
				else:
					if compagnie<0:
						compagnie = 2
					transition()
					zoom = niveau
					centre = point_de_vue(compagnie)
					limiter()
			elif cle.begins_with("cie04/"):
				voir(cle.get_slice("/",1).to_int())
	return true

func entree(v, e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_B: return false
			KEY_SPACE: action("pas04")
			KEY_1,KEY_2,KEY_3,KEY_4: voir(e.keycode-KEY_1)
			KEY_HOME: cadrer(1.)
	if e is InputEventMouseMotion:
		v.jeu.survol = v.cible(e.position)
		if glisse:
			fondu = 1.
			zoom = echelle
			centre = vue
			compagnie = -1
			centre -= e.relative/zoom
			limiter()
			vue = centre
	if e is InputEventMouseButton:
		if not e.pressed:
			if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
				glisse = false
			return true
		if e.button_index==MOUSE_BUTTON_LEFT and not v.cible(e.position).is_empty():
			return action(v.cible(e.position))
		if CHAMP.has_point(e.position):
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP: cadrer(zoom*1.24,e.position)
				MOUSE_BUTTON_WHEEL_DOWN: cadrer(zoom/1.24,e.position)
				MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE: glisse = true
	return true

func fanion(v: CanvasItem, p: Vector2, i: int, pays: int, animation: float):
	var a := p-Vector2(0,48)
	var encre := Color("302129")
	var or_mat := Color("d6a058")
	var tissu := Color("26478a") if pays==0 else Color("ecdbba")
	var croix := Color("f5e6bd") if pays==0 else Color("ab3431")
	v.draw_line(a,p,encre,1.9,true)
	v.draw_line(a,p-Vector2(.2,0),Color("b57c43"),.74,true)
	v.draw_circle(a,1.65,encre,true,-1,true)
	v.draw_circle(a,1.19,or_mat,true,-1,true)
	v.draw_circle(a-Vector2(.3,.45),.48,Color("ffeb9e"))
	var haut := PackedVector2Array()
	var bas := PackedVector2Array()
	var phase := animation*2.2+i*.83
	for j in 25:
		var t := j/24.
		var pli := t*8.-phase
		var x := .45+23.*t+t*.48*sin(pli)
		var y := 2.6+2.4*t+sin(pli)*1.35*t+sin(t*PI)*1.2
		haut.append(a+Vector2(x,y))
		bas.append(a+Vector2(x-.85*t,y+16.8-t*1.8+sin(pli+.8)*t*1.35))
		if not j:
			continue
		var ombre_pli := .06+.25*(.5+.5*cos(pli))+.13*(.5+.5*cos(pli*2.1))
		var A := haut[j-1]
		var B := haut[j]
		var C := bas[j]
		var D := bas[j-1]
		v.draw_colored_polygon([A,B,C,D],(croix if j>=10 and j<=13 else tissu).darkened(ombre_pli))
		v.draw_colored_polygon([A.lerp(D,.4),B.lerp(C,.4),B.lerp(C,.59),A.lerp(D,.59)],croix.darkened(ombre_pli))
		v.draw_line(A.lerp(D,.94),B.lerp(C,.94),or_mat.darkened(ombre_pli),.48,true)
	v.draw_polyline(haut,encre,.85,true)
	v.draw_polyline(bas,encre,.85,true)
	v.draw_line(haut[24],bas[24],encre,.85,true)
	for cote in [-1.,1.]:
		var bout := a+Vector2(-3.+cote,9.+cote+sin(phase)*.8)
		var fil := PackedVector2Array([a+Vector2(0,2),a+Vector2(-2.6,4),bout])
		v.draw_polyline(fil,encre,1.25,true)
		v.draw_polyline(fil,or_mat,.67,true)
		v.draw_circle(bout,.95,or_mat)

func enseigne(v: CanvasItem, p: Vector2, i: int):
	if nation in [0,2]:
		fanion(v,p,i,nation,horloge)
		return
	var a := p-Vector2(0,55)
	v.draw_line(a,p,Color("382113"),2.,true)
	v.draw_line(a,p,Color("d49b56"),.85,true)
	v.draw_circle(a,1.55,Color("ffe399"),true,-1,true)
	var fond: Color = [Color("153b84"),Color("fff2d7"),Color("fff4e2"),Color("edbd42")][nation]
	var motif: Color = [Color("fff3d5"),Color("a2252c"),Color("bb2435"),Color("24202a")][nation]
	var depart := a+Vector2(0,2)
	var h := Vector2(0,19.)
	for j in 24:
		var f := float(j+1)/24.
		var phase := f*6.5-horloge*(2.1)+i-temps*1.7
		var fin := a+Vector2(f*30,2+f*(2.+sin(phase)*2.6))
		var ombrage := .16*(1.+cos(phase))
		var encre := motif.darkened(ombrage)
		var croix := nation in [0,2] and j in [9,10,11]
		v.draw_colored_polygon([depart,fin,fin+h,depart+h],encre if croix else fond.darkened(ombrage))
		match nation:
			1:
				for sens in [-1.,1.]:
					var u: float = .5+sens*(f-.5)*.84
					var t: float = u-sens*.84/24.
					v.draw_colored_polygon([depart+h*(t-.07),fin+h*(u-.07),fin+h*(u+.07),depart+h*(t+.07)],encre)
			3:
				pass
			_:
				v.draw_colored_polygon([depart+h*.42,fin+h*.42,fin+h*.58,depart+h*.58],encre)
		depart = fin
	if nation==3:
		# Deux moitiés symétriques qui épousent la courbure de l'étoffe.
		for sens in [-1.,1.]:
			var silhouette := PackedVector2Array()
			for pt in [Vector2(0,6),Vector2(1,3),Vector2(3,3),Vector2(4,5),Vector2(2,5),Vector2(1,7),Vector2(3,8),Vector2(6,5),Vector2(10,3),Vector2(9,7),Vector2(7,7),Vector2(9,8),Vector2(8,10),Vector2(5,9),Vector2(8,12),Vector2(5,12),Vector2(2,10),Vector2(3,13),Vector2(5,14),Vector2(2,14),Vector2(3,16),Vector2(0,15)]:
				var x: float = 15.+sens*pt.x
				var f := x/30.
				var vague := f*(2.+sin(f*6.5-horloge*2.1+i-temps*1.7)*2.6)
				silhouette.append(a+Vector2(x,2.+vague+pt.y))
			v.draw_colored_polygon(silhouette,motif)

func dessiner(v):
	v.draw_set_transform(MILIEU-vue*echelle,0,Vector2.ONE*echelle)
	v.draw_texture_rect(sol,Rect2(-MILIEU,MILIEU*2),false)
	var deplacement := avance()
	var cadre := Rect2(vue-MILIEU/echelle,MILIEU*2/echelle).grow(40.)
	var figurines := smoothstep(1.12,1.82,echelle)
	var detail := smoothstep(2.,4.,echelle)
	var teinte: Color = LIVREES[nation]
	var visibles: Array[int] = []
	for id in ordre:
		var p := positions[id]+deplacement
		if cadre.has_point(p):
			visibles.append(id)
			if figurines<1.:
				var cote := 7. if modeles[id].x%2==0 else 9.
				var case_vue := Rect2(p-Vector2.ONE*cote*.5,Vector2.ONE*cote)
				v.draw_rect(case_vue,Color(Color("231f24"),1.-figurines))
				v.draw_rect(case_vue.grow(-1.),Color(teinte,1.-figurines))
			if figurines<=0.:
				continue
			var k := tailles[id]*(1.65 if modeles[id].x%2==1 else 1.)
			v.draw_texture_rect(ombre,Rect2(p-Vector2(10,3)*k,Vector2(16,64./6.)*k),false,Color(1,1,1,figurines))
	dessines = visibles.size()
	for id in visibles:
		if figurines<=0.:
			break
		var modele := modeles[id]
		var planche := planches[modele.x]
		var phase := pose(id)
		var taille := Vector2(160,160)
		var source := Rect2(taille*Vector2(phase,modele.y),taille)
		var format := (Vector2(32.,35.) if modele.x%2==1 else Vector2(40.,39.))*tailles[id]
		format *= lerpf(.78,1.,detail)
		if phase==REPOS:
			format.y *= 1.+souffle(id)*detail
		var p := positions[id]+deplacement
		v.draw_texture_rect_region(planche,Rect2(p-Vector2(.5,.90)*format,format),source,Color(tons[id],figurines))
	for i in COMPAGNIES:
		enseigne(v,drapeaux[i]+deplacement,i)
	v.draw_set_transform(Vector2.ZERO)
	interface_revue(v)

func interface_revue(v):
	v.draw_rect(Rect2(0,0,1600,76),v.NUIT)
	v.draw_line(Vector2(0,75),Vector2(1600,75),v.CUIVRE,2.)
	v.mot(Vector2(27,24),PAYS[nation].to_upper()+"   /   ÎLE-DE-FRANCE   /   1er MARS 1607",13,v.OR,v.gras)
	v.mot(Vector2(25,58),"Revue des troupes",29,v.IVOIRE,v.titre)
	v.mot(Vector2(405,46),v.entier(positions.size())+" hommes",22,v.IVOIRE,v.gras)
	for i in COMPAGNIES:
		v.bouton(Rect2(565+i*117,17,112,42),"cie04/"+str(i),NOMS[i],compagnie==i,13)
	v.bouton(Rect2(1040,17,158,42),"pas04","Rejouer" if temps>=12 else ("Pause" if marche else "Marcher"),true,17)
	v.bouton(Rect2(1210,17,365,42),"retour04","Retour aux exercices    ·    Échap",false,16)
	v.draw_rect(Rect2(0,826,1600,74),v.NUIT)
	v.draw_line(Vector2(0,826),Vector2(1600,826),v.CUIVRE,2.)
	v.mot(Vector2(24,868),"RANGS",14,v.OR,v.gras)
	v.bouton(Rect2(99,843,105,39),"ligne04","5 × 50",rangs==5)
	v.bouton(Rect2(213,843,105,39),"bloc04","10 × 25",rangs==10)
	for i in PAYS.size():
		v.bouton(Rect2(355+i*143,843,137,39),"nation06/"+str(i),PAYS[i],nation==i,15)
	var niveau := "Carrés" if echelle<1.5 else ("Rangs" if echelle<3.5 else "Figurines")
	v.mot(Vector2(964,869),niveau+"   ×"+String.num(echelle,1),15,v.OR,v.gras)
	for i in NIVEAUX.size():
		v.bouton(Rect2(1200+95*i,843,87,39),"vue04/"+str(i),["Ensemble","×2","×4","×7"][i],is_equal_approx(zoom,NIVEAUX[i]),14)
