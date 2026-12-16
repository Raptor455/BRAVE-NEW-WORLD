extends "res://regiment04.gd"

# Tableau animé indépendant de l'état tactique et de la campagne.
const PAR_CAMP := 3000
const GROUPES := 12
const VUE11 := 1./3.
const DUREE11 := 96.
const FONDS11 := ["cite11","halles11","ormes11"]
var campagne11: Texture2D
var fond11: Texture2D
const PLAN11 := Rect2(1352,94,224,126)
var plan_visible := true
var rythme := 1
var priorite := 0
const NIVEAUX07 := [VUE11,2.5,5.,12.]
const TYPES07 := [3,2,0, 1,0,2, 2,0,2, 3,1,0]
var anglaises: Array[Texture2D] = []
var selection := 5
var serie := 0
var repere := 0
var multiplicateur := 1
const SITES12 := [Vector2(610,-65),Vector2(1230,200),Vector2(915,-835),Vector2(-514,86),Vector2(1240,-115)]
const NOMS12 := ["Cathédrale","Palais","Hôtel de ville","Faubourg","Ruelles"]

func lots12() -> int:
	return 1 if siege else multiplicateur

func extension(lot: int, j: int) -> Vector2:
	match lot:
		1: return Vector2(-668 if j<GROUPES else 668,0)
		2: return Vector2(0,-660)
		3: return Vector2(0,660)
	return Vector2.ZERO

var cible := -1
var pause := false
var siege := false
const CARTES10 := ["ville09","renaissance10","fort10"]
const TITRES10 := ["La porte Saint-Martin","La cité des Halles","Le fort des Ormes"]
var variante10 := 0
var ville: Texture2D
var plaine: Array[Vector2] = []
var pieds_plaine: Array[Vector2] = []
var enseignes_plaine: Array[Vector2] = []
var moulin: Texture2D
var vent := 0.
var carres: Array[ArrayMesh] = []
var brume: Texture2D
var visibles07 := PackedInt32Array()

const CIEL := ["Aurore","Clair","Pluie"]
var meteo := 0
var lumiere: Texture2D

# Silhouettes de rangs de même effectif. Les bords se resserrent dans les rangs incomplets.
const PROFILS := [
	[25,25,25,25,25,25,25,25,25,25],
	[19,19,19,19,19,20,20,20,19,19,19,19,19],
	[29,32,32,32,32,32,32,29],
	[21,23,25,27,29,29,27,25,23,21]
]

func placer(profil: int, i: int, monte: bool, variante: int) -> Vector2:
	var files: Array = PROFILS[profil]
	var rang := 0
	var n := i
	while n>=files[rang]:
		n -= int(files[rang])
		rang += 1
	var col := n-(float(files[rang])-1.)*.5
	var profondeur := rang-(files.size()-1.)*.5
	var largeur := 4.85 if profil==2 else 5.5
	var x := col*largeur
	var y := profondeur*(8.7 if monte else 5.65)
	if profil==0:
		x += signf(col)*4. if absf(col)>3. else 0.
	elif profil==3:
		y += .062*col*col
	elif profil==1:
		y += signf(profondeur)*3.
	if monte:
		y += (n%2-.5)*4.
	var a := .09*sin(variante*1.82)-.16
	return Vector2(x+profondeur*(1.1 if profil!=1 else -.7),y+a*x)

func ambiance(v, fenetre: Rect2):
	# Les 24 poses du moulin du jeu web partagent le temps du paysage.
	var cadre := Rect2(150.5,-306.5,33,43.2)
	if not siege and fenetre.intersects(cadre):
		var pose := floori(vent*6.)%24
		v.draw_texture_rect_region(moulin,cadre,Rect2(330*(pose%6),432*floori(pose/6.),330,432))
	# Ombres de nuages et reflets ancrés dans le monde, avant les figurines.
	for i in 13:
		var x := fposmod(vent*6.2+i*491.,2320.)-1160.
		var p := Vector2(x,340.*sin(i*3.72)+38.*cos(vent*.2+i))
		var r := Rect2(p-Vector2(306,125),Vector2(612,250))
		if fenetre.intersects(r):
			v.draw_texture_rect(lumiere,r,false,Color(.10,.16,.25,.24 if meteo!=1 else .12))
	if meteo==0:
		for i in 7:
			var p := Vector2(390.*cos(i*4.6+vent*.024),sin(i*2.7)*350.)
			v.draw_texture_rect(lumiere,Rect2(p-Vector2(295,74),Vector2(590,148)),false,Color(1.,.88,.64,.24))
	if not siege and fenetre.position.x<50. and fenetre.end.x> -50.:
		# Deux filets de courant de part et d’autre du chenal.
		for i in 120:
			var t := fposmod(i*37.7+vent*5.,900.)-450.
			if absf(t)<16. or absf(t+281.)<16.:
				continue
			var x0 := 20.*sin(t*.016)+10.*sin(t*.033)
			var debut := Vector2(x0+(-4.2 if i%2 else 4.2)+sin(i*2.3),t)
			if fenetre.has_point(debut):
				var fin := debut+Vector2(.32*cos(t*.016)+.33*cos(t*.033),1.)*(2.4+sin(i))
				v.draw_line(debut,fin,Color(.78,.92,.81,.19+.08*cos(i+vent)),.31,true)
		for i in 155:
			var y := fposmod(i*51.37+vent*4.,900.)-450.
			if absf(y)<13. or absf(y+281.)<13.:
				continue
			var p := Vector2(20.*sin(y*.016)+10.*sin(y*.033)+sin(i*2.31)*9.,y)
			if fenetre.has_point(p):
				v.draw_line(p,p+Vector2(2.+sin(i),.16),Color(1.,.97,.78,.26+.20*sin(i+vent*3.)),.38,true)

func ciel(v):
	var cadre := Rect2(Vector2.ZERO,2* MILIEU)
	if meteo==0:
		v.draw_rect(cadre,Color("ffa75512"))
		v.draw_texture_rect(lumiere,Rect2(640,-600,1730,1540),false,Color(1.,.78,.45,.25))
		for i in 5:
			var x := fposmod(vent*13.+i*649.-vue.x*.19,2620.)-510.
			var y := 155.+fposmod(i*293.-vue.y*.15,570.)
			v.draw_texture_rect(lumiere,Rect2(x-510.,y-50.,1020.,100.),false,Color(.94,.94,.88,.115))
	elif meteo==2:
		v.draw_rect(cadre,Color("24385347"))
		for i in 580:
			var p := Vector2(fposmod(i*375.67-vent*136.,1610.),fposmod(i*215.73+vent*(490.+i%7*18),914.)-10.)
			v.draw_line(p,p+Vector2(-2.,7.+i%5),Color(.82,.91,1.,.32),1.,true)

func charger() -> bool:
	ombre = empreinte()
	sol = texture("val07")
	moulin = texture("moulin08")
	campagne11 = texture("plaine11")
	if not campagne11:
		return false
	zoom = VUE11
	echelle = VUE11
	depart_zoom = VUE11
	if not sol or not moulin or not habiller(2):
		return false
	anglaises = planches
	if not habiller(0):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 160707
	for camp in 2:
		var sens := 1. if camp==0 else -1.
		for groupe in GROUPES:
			var type: int = TYPES07[groupe if not camp else (groupe+4)%GROUPES]
			if groupe==5:
				type = 2
			var monte := type%2==1
			var org := Vector2(sens*(-1518.+groupe%3*184.+(floorf(groupe/3.)-1.5)*9.),(floorf(groupe/3.)-1.5)*148.+(groupe%3-1)*15.+camp*6.)
			org += Vector2(12.*sin(2.2*groupe+camp),13.*cos(1.7*groupe+camp))
			var profil := (groupe*3+camp+1)%PROFILS.size()
			if monte and profil==1:
				profil = 3
			var porteur := int(PROFILS[profil][0]/2)
			centres.append(org)
			for i in EFFECTIF:
				var id := positions.size()
				var local := placer(profil,i,monte,groupe+camp*GROUPES)
				var modele := Vector2i(type,rng.randi_range(0,3))
				if monte:
					if i==porteur:
						modele.y = 4
						local.y -= 10.
				elif i>=porteur-2 and i<=porteur+1:
					modele = Vector2i(4,[1,0,3,2][i-porteur+2])
					local.y -= 8.
					local.x *= 1.32
				var pied := org+Vector2(local.x*sens,local.y)+Vector2(rng.randf_range(-.28,.28),rng.randf_range(-.28,.28))
				positions.append(pied)
				if i==porteur:
					drapeaux.append(pied+Vector2(sens*(3.6 if monte else 1.3),0))
				modeles.append(modele)
				tailles.append(rng.randf_range(.96,1.04))
				decalages.append(rng.randf_range(-1.25,1.25))
				var lum := rng.randf_range(.88,1.12)
				tons.append(Color(lum,lum,lum))
				ordre.append(id)
		for aile in 4:
			carres.append(former_carres(camp*4+aile))
	plaine = centres.duplicate()
	pieds_plaine = positions.duplicate()
	enseignes_plaine = drapeaux.duplicate()
	var nuage := GradientTexture2D.new()
	nuage.fill = GradientTexture2D.FILL_RADIAL
	nuage.fill_from = Vector2(.5,.5)
	nuage.fill_to = Vector2(1.,.5)
	nuage.gradient = Gradient.new()
	nuage.gradient.colors = PackedColorArray([Color("efcb8a45"),Color("efcb8a00")])
	brume = nuage
	var voile := nuage.duplicate(true) as GradientTexture2D
	voile.width = 256
	voile.height = 128
	voile.gradient = Gradient.new()
	voile.gradient.offsets = PackedFloat32Array([0.,.48,1.])
	voile.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.58),Color(1,1,1,0)])
	lumiere = voile
	ordre.sort_custom(func(a,b): return positions[a].y<positions[b].y)
	return true

# Un maillage par ligne de trois compagnies pour échelonner les départs.
func former_carres(bloc: int) -> ArrayMesh:
	var points := PackedVector2Array()
	var couleurs := PackedColorArray()
	var indices := PackedInt32Array()
	var camp := floori(bloc/4.)
	for id in range(bloc*750,(bloc+1)*750):
		var rayon := 2.25 if modeles[id].x%2==1 else 1.9
		for contour in [true,false]:
			var n := points.size()
			var a: float = rayon if contour else rayon-.56
			var teinte := Color("201815") if contour else (Color("5089e0") if camp==0 else Color("ea5544"))
			for coin in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				points.append(positions[id]+coin*a)
				couleurs.append(teinte)
			indices.append_array(PackedInt32Array([n,n+1,n+2,n,n+2,n+3]))
	var donnees := []
	donnees.resize(Mesh.ARRAY_MAX)
	donnees[Mesh.ARRAY_VERTEX] = points
	donnees[Mesh.ARRAY_COLOR] = couleurs
	donnees[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,donnees)
	return mesh

# Deux tableaux indépendants. Toujours repartir des positions initiales.
func charger_site(choix: int) -> bool:
	if choix==variante10 and ville and fond11:
		return true
	var fond := texture(CARTES10[choix])
	var large := texture(FONDS11[choix])
	if not fond or not large:
		return false
	fond11 = large
	ville = fond
	variante10 = choix
	return true

func changer_carte():
	if not siege and not charger_site(variante10):
		return
	serie = 0
	siege = not siege
	marche = false
	pause = false
	temps = 0.
	selection = 5
	for j in centres.size():
		var groupe := j%GROUPES
		var ligne := floori(groupe/3.)
		var colonne := groupe%3
		centres[j] = plaine[j]
		if siege:
			var x := -911.+colonne*157. if j<GROUPES else 1030.+colonne*180.
			var y := -180.+ligne*420.+(20. if ligne>=2 else 0.)
			centres[j] = Vector2(x,y)-MILIEU
		var offset := centres[j]-plaine[j]
		drapeaux[j] = enseignes_plaine[j]+offset
		for i in range(j*EFFECTIF,(j+1)*EFFECTIF):
			positions[i] = pieds_plaine[i]+offset
	ordre.sort_custom(func(a,b): return positions[a].y<positions[b].y)
	for camp in 8:
		carres[camp] = former_carres(camp)
	aller(VUE11,-1)

func duree() -> float:
	return DUREE11+(24. if priorite!=0 else 0.)

func progression(g: int) -> float:
	var ligne := floori((g%GROUPES)/3.)
	var retard := 0.
	if g<GROUPES and priorite!=0:
		retard = 8.*(ligne if priorite==1 else 3-ligne)
	return clampf(temps-retard,0.,DUREE11)

func deplacement(g: int) -> Vector2:
	var distance := (990. if g<GROUPES else -237.) if siege else (960. if g<GROUPES else -960.)
	return Vector2(distance*progression(g)/DUREE11,0)

func pose(id: int) -> int:
	var t := progression(floori(id/float(EFFECTIF)))
	if t<=0. or t>=DUREE11:
		return REPOS
	return posmod(roundi(t*POSES+decalages[id]),POSES)

func foyer() -> Vector2:
	if cible==-3:
		return Vector2(-249,0)
	if cible==-2:
		return (Vector2(785,12) if variante10==2 else Vector2(588,-85)) if siege else Vector2(85,-303)
	if cible<0:
		return Vector2.ZERO
	var extra := extension(serie,cible)
	if zoom>=4.:
		return extra+drapeaux[cible]+deplacement(cible)+Vector2(0,-5)
	return extra+centres[cible]+deplacement(cible)

func aller(niveau: float, g: int):
	transition()
	cible = g
	zoom = niveau
	centre = foyer()
	limiter()

func cadrer(niveau: float, ancre:=MILIEU):
	cible = -1
	transition()
	var ancien := zoom
	zoom = clampf(niveau,VUE11,zoom_max())
	centre += (ancre-MILIEU)*(1./ancien-1./zoom)
	limiter()

func limiter():
	var limite := MILIEU*(3.-1./zoom)
	centre = centre.clamp(-limite,limite)

func zoom_max() -> float:
	return 14.

func actualiser(dt: float) -> bool:
	horloge += dt
	if glisse:
		cible = -1
	if not pause:
		vent += dt
	if marche:
		temps = minf(duree(),temps+dt*rythme)
		if temps>=duree():
			marche = false
	if cible>=0:
		centre = foyer()
		limiter()
	if not marche and fondu>=1. and vue==centre and horloge-dernier_rendu<1./30.:
		return false
	dernier_rendu = horloge
	interpoler_vue(dt)
	return true

func voir(i: int):
	action(["gauche07","centre07","droite07","bourg07","carte09"][i])

func action(cle: String):
	match cle:
		"retour04": return false
		"rythme11": rythme = 1 if rythme==4 else rythme*2
		"ordre11":
			if temps<=0. or temps>=duree():
				temps = 0.
				priorite = (priorite+1)%3
			else:
				marche = false
				pause = false
				temps = 0.
		"pas04":
			if temps>=duree():
				temps = 0.
			marche = not marche
			pause = not marche
		"gauche07","droite07":
			serie = 0
			selection = 5 if cle=="gauche07" else 17
			aller(maxf(2.5,zoom),selection)
		"centre07": aller(3. if siege else 2.5,-3 if siege else -1)
		"effectif12":
			if not siege:
				multiplicateur = 1 if multiplicateur==4 else multiplicateur*2
				serie = 0
				aller(VUE11,-1)
		"visite12":
			if siege and variante10!=2:
				aller(2.65,-1)
				centre = SITES12[repere]
				limiter()
				repere = (repere+1)%SITES12.size()
		"carte09": changer_carte()
		"bourg07": aller(4.,-2)
		_:
			if siege and cle.begins_with("site10/"):
				var choix := cle.get_slice("/",1).to_int()
				if choix>=0 and choix<CARTES10.size():
					charger_site(choix)
			elif cle.begins_with("ciel08/"):
				meteo = clampi(cle.get_slice("/",1).to_int(),0,CIEL.size()-1)
			elif cle.begins_with("zoom07/"):
				var n: float = NIVEAUX07[cle.get_slice("/",1).to_int()]
				aller(n,-1 if n==VUE11 else selection)
	return true

func lire_plan(point: Vector2):
	transition()
	cible = -1
	centre = ((point-PLAN11.position)/PLAN11.size-Vector2(.5,.5))*MILIEU*6.
	limiter()

func entree(v,e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_M:
		plan_visible = not plan_visible
		return true
	if plan_visible and echelle>.55 and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and PLAN11.has_point(e.position):
		lire_plan(e.position)
		return true
	if e is InputEventKey and e.pressed and e.keycode==KEY_HOME:
		aller(VUE11,-1)
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and CHAMP.has_point(e.position):
		var p: Vector2 = vue+(e.position-MILIEU)/echelle
		var distance := 82.
		for lot in lots12():
			for j in centres.size():
				var d := p.distance_to(centres[j]+deplacement(j)+extension(lot,j))
				if d<distance:
					selection = j
					serie = lot
					distance = d
		if e.double_click and distance<82.:
			aller(5.,selection)
			return true
	return super.entree(v,e)

func enseigne_lointaine(v: CanvasItem, j: int):
	var blanc := Color("ffedc7")
	var rouge := Color("ad2732")
	var marine := Color("254388")
	var ombre_pole := Color("3a2520")
	var h := sin(vent*2.+j)*2.
	v.draw_line(Vector2.ZERO,Vector2(0,-49),ombre_pole,2.)
	v.draw_line(Vector2(.5,0),Vector2(.5,-49),Color("e7ae65"),1.)
	v.draw_colored_polygon([Vector2(0,-47),Vector2(25,h-46),Vector2(25,h-27),Vector2(0,-29)],ombre_pole)
	v.draw_colored_polygon([Vector2(1,-46),Vector2(24,h-45),Vector2(24,h-28),Vector2(1,-30)],marine if j<GROUPES else blanc)
	var motif := blanc if j<GROUPES else rouge
	v.draw_line(Vector2(1,-38),Vector2(24,h-36),motif,3.5)
	v.draw_line(Vector2(11,-45+h*.45),Vector2(11,-30+h*.45),motif,3.5)

func dessiner(v):
	var origine := MILIEU-vue*echelle
	v.draw_set_transform(origine,0,Vector2.ONE*echelle)
	v.draw_texture_rect(fond11 if siege else campagne11,Rect2(-MILIEU*3,MILIEU*6),false)
	v.draw_texture_rect(ville if siege else sol,Rect2(-MILIEU,2* MILIEU),false)
	var fenetre := Rect2(vue-MILIEU/echelle,MILIEU*2/echelle).grow(23.)
	ambiance(v,fenetre)
	dessines = 0
	for lot in lots12():
		v.draw_set_transform(origine,0,Vector2.ONE*echelle)
		dessiner_lot(v,lot,fenetre,origine)
	v.draw_set_transform(Vector2.ZERO)
	ciel(v)
	interface_revue(v)

func dessiner_lot(v,lot: int,fenetre: Rect2,origine: Vector2):
	var alpha := smoothstep(1.15,2.28,echelle)
	if alpha>=1.:
		var proche := false
		var marge := fenetre.grow(108.)
		for j in centres.size():
			if marge.has_point(centres[j]+deplacement(j)+extension(lot,j)):
				proche = true
				break
		if not proche:
			return
	var detail := smoothstep(2.5,5.,echelle)
	var decalage: Array[Vector2] = []
	for bloc in 8:
		decalage.append(deplacement(bloc*3)+extension(lot,bloc*3))
	if alpha<1.:
		for camp in 8:
			v.draw_mesh(carres[camp],null,Transform2D(0.,decalage[camp]),Color(1,1,1,1.-alpha))
	visibles07.clear()
	for id in ordre:
		if alpha<=0.:
			break
		var p := positions[id]+decalage[floori(id/750.)]
		if not fenetre.has_point(p):
			continue
		visibles07.append(id)
		var monte := modeles[id].x%2==1
		var k := tailles[id]*(.78 if monte else .48)
		v.draw_texture_rect(ombre,Rect2(p-Vector2(10,3)*k,Vector2(16,10)*k),false,Color(1,1,1,alpha))
	dessines += visibles07.size() if alpha>0. else positions.size()
	if alpha>0.:
		for id in visibles07:
			var m := modeles[id]
			var fr := id<PAR_CAMP
			var t := planches[m.x] if fr else anglaises[m.x]
			var p := positions[id]+decalage[floori(id/750.)]
			var phase := pose(id)
			var taille := (Vector2(15.5,17.) if m.x%2==1 else Vector2(19.,18.6))*tailles[id]*lerpf(.8,1.,detail)
			if phase==REPOS:
				taille.y *= 1.+sin(vent*(1.55+.12*decalages[id])+id*2.37)*.012*detail
			var dest := Rect2(p-taille*Vector2(.5,.9),taille)
			if not fr:
				dest.size.x *= -1.
			v.draw_texture_rect_region(t,dest,Rect2(160*Vector2(phase,m.y),Vector2(160,160)),Color(tons[id],alpha))
	if meteo!=2 and temps>0. and temps<duree():
		for j in centres.size():
			if progression(j)<=0. or progression(j)>=DUREE11:
				continue
			var signe := -1. if j<GROUPES else 1.
			for l in 5:
				var f := fmod(vent*.36+j*.37+l*.2,1.)
				var p := centres[j]+deplacement(j)+extension(lot,j)+Vector2(signe*(53.+f*34.),sin(l*2.8+j)*23.-f*8.)
				var taille := Vector2(47,18)*(1.+f)
				v.draw_texture_rect(brume,Rect2(p-taille*.5,taille),false,Color(1,1,1,sin(f*PI)*minf(1.,minf(temps,duree()-temps))))
	for j in drapeaux.size():
		var p := drapeaux[j]+deplacement(j)+extension(lot,j)
		if not fenetre.grow(30.).has_point(p):
			continue
		var k := lerpf(.64,.48,alpha)*maxf(.62,echelle)
		v.draw_set_transform(origine+p*echelle,0,Vector2(k if j<GROUPES else -k,k))
		if echelle<2.:
			enseigne_lointaine(v,j)
		else:
			fanion(v,Vector2.ZERO,j,0 if j<GROUPES else 2,vent)

func interface_revue(v):
	if plan_visible and echelle>.55:
		v.draw_rect(PLAN11.grow(4.),v.NUIT)
		v.draw_texture_rect(fond11 if siege else campagne11,PLAN11,false)
		var rapport := PLAN11.size/(MILIEU*6.)
		for lot in lots12():
			for i in centres.size():
				var pt := PLAN11.get_center()+(centres[i]+deplacement(i)+extension(lot,i))*rapport
				v.draw_circle(pt,3.2,v.NUIT)
				v.draw_circle(pt,2.35,Color("75abff") if i<GROUPES else Color("ff7056"))
		var taille := PLAN11.size/(3.*echelle)
		v.draw_rect(Rect2(PLAN11.get_center()+vue*rapport-taille*.5,taille),v.IVOIRE,false,1.6)
		v.draw_rect(PLAN11,v.CUIVRE,false,1.)
	v.draw_rect(Rect2(0,0,1600,76),v.NUIT)
	v.draw_line(Vector2(0,75),Vector2(1600,75),v.CUIVRE,2.)
	v.mot(Vector2(26,24),"TABLEAU ANIMÉ   /   ÎLE-DE-FRANCE   /   1er MARS 1607",13,v.OR,v.gras)
	v.mot(Vector2(25,58),"Siège · "+TITRES10[variante10] if siege else "Plaine · Les Deux-Ponts",29,v.IVOIRE,v.titre)
	for i in 2:
		var x := 430.+i*204
		v.draw_rect(Rect2(x,29,16,16),Color("5089e0") if i==0 else Color("ea5544"))
		v.mot(Vector2(x+27,46),["France     ","Angleterre     "][i]+str(3*lots12())+" 000",17,v.IVOIRE,v.gras)
	v.bouton(Rect2(838,10,158,34),"ordre11","Réinitialiser" if temps>0. and temps<duree() else ["Départ groupé","Nord en tête","Sud en tête"][priorite],false,14)
	v.bouton(Rect2(1004,10,65,34),"rythme11","×"+str(rythme),false,16)
	v.mot(Vector2(841,64),"Marche   %d / %d s" % [int(temps),int(duree())],14,v.PALE,v.texte)
	v.bouton(Rect2(1084,17,190,42),"pas04","Rejouer" if temps>=duree() else ("Pause" if marche else ("Reprendre" if pause else "Animer")),true,17)
	if siege and variante10!=2:
		v.bouton(Rect2(1285,17,165,42),"visite12",NOMS12[repere]+"   ›",false,15)
	v.bouton(Rect2(1460,17,118,42),"retour04","Échap",false,16)
	v.draw_rect(Rect2(0,826,1600,74),v.NUIT)
	v.draw_line(Vector2(0,826),Vector2(1600,826),v.CUIVRE,2.)
	for i in 5:
		v.bouton(Rect2(22+i*112,843,105,39),["gauche07","centre07","droite07","bourg07","carte09"][i],["France","Porte" if siege else "Pont","Angleterre",("Cour" if variante10==2 else "Quartier") if siege else "Village","Plaine" if siege else "Siège"][i],i==4,15)
	for i in CIEL.size():
		v.bouton(Rect2(590+i*77,843,72,39),"ciel08/"+str(i),CIEL[i],meteo==i,15)
	if siege:
		for i in 3:
			v.bouton(Rect2(828+i*99,843,95,39),"site10/"+str(i),["Médiéval","Renaissance","Fort"][i],variante10==i,14)
	else:
		v.bouton(Rect2(835,843,276,39),"effectif12","Effectif    "+str(6*lots12())+" 000    ›",true,16)
	for i in 4:
		v.bouton(Rect2(1130+i*113,843,105,39),"zoom07/"+str(i),["Ensemble","Rangs","Figurines","×12"][i],is_equal_approx(zoom,NIVEAUX07[i]),14)
