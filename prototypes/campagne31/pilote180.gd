extends RefCounted

const Atlas := preload("res://lieux180.gd")
const REGIONS := {"normandie":"Normandie","picardie":"Picardie","ile":"Île-de-France"}
const TYPES := {"chef":"Ville de campagne","ville":"Ville","bourg":"Bourg","village":"Village","pont":"Passage","domaine":"Exploitation"}
const SEUIL := {"ville":1.55,"pont":3.25,"bourg":3.6,"village":5.4,"domaine":6.8}
const TAILLE := {"ville":36.,"pont":30.,"bourg":31.,"village":26.,"domaine":28.}
const TEINTES := {"normandie":"eab36c","picardie":"85c3c2","ile":"acb6ed"}
const CONTOUR := Rect2(-395,-263,609,438)
const CADRE := Rect2(22,170,378,405)
var missions:=preload("res://missions200.gd").new()
var places:=preload("res://places190.gd").new()
const SELECTEUR := Rect2(1179,592,399,50)
var gravure:=preload("res://bourgs180.gd").new()
var lieux:={}
var liste:=[]
var axes:=[]
var provinces:={}
var dessin:=[]
var touches:=[]
var source:=[]
var largeurs:={}
var actif:=true
var administratif:=false
var secteur:=""
var choix:=""
var echelle:=0.
var centre:=Vector2.INF
var calque: ImageTexture
var litiges:={}
var masque: ImageTexture
var zones_en_guerre:=[]
var logements:={}
var temps_us:=0
var debut_us:=0
var calcul_us:=0
var cible_route:=""
var avant:=false

func dispo(j) -> bool:
	return actif and j.coop.is_empty() and not j.marine.active and not j.campagne.get("capitaine",false) and not j.campagne.is_empty()

func preparer(j):
	var donnees: Array=j.campagne.get("lieux",[])
	if is_same(source,donnees) or donnees.is_empty():
		return
	source=donnees
	lieux.clear()
	liste.clear()
	axes.clear()
	provinces.clear()
	choix=""
	calque=null
	for l in Atlas.LIEUX:
		var chef: bool=l[6]=="chef"
		var pos:=Vector2((l[2]-2.35)*90.,(48.86-l[3])*111.195)
		if chef and j.villes.has(l[0]):
			pos=j.terrain.vec(j.villes[l[0]].p)
		var n:={"id":l[0],"nom":l[1],"p":pos,"km":j.terrain.geo.km(pos),"region":l[4],"province":l[5],
			"genre":l[6],"bien":l[7],"pays":"fra","capitale":false,"voisins":[]}
		lieux[n.id]=n
		if not chef:
			liste.append(n)
		if not provinces.has(n.province):
			provinces[n.province]=[]
		provinces[n.province].append(n.id)
	liste.sort_custom(func(a,b):return SEUIL[a.genre]<SEUIL[b.genre])
	var vus:={}
	for chaine in Atlas.ROUTES:
		for i in range(1,chaine.size()):
			var a: Dictionary=lieux[chaine[i-1]]
			var b: Dictionary=lieux[chaine[i]]
			var k: String=minimal(a.id,b.id)
			if vus.has(k):
				continue
			vus[k]=true
			axes.append([a,b])
			a.voisins.append(b.id)
			b.voisins.append(a.id)

func minimal(a: String,b: String) -> String:
	return a+"/"+b if a<b else b+"/"+a

# Les couleurs indiquent des bassins de proximité, pas des limites juridiques.
# Un seul calcul par atlas, dans le repère nord de la carte.
func construire(j):
	var depart:=Time.get_ticks_usec()
	var pas:=2.
	var taille:=Vector2i((CONTOUR.size/pas).ceil())
	var image:=Image.create(taille.x,taille.y,false,Image.FORMAT_RGBA8)
	var distances:=PackedFloat32Array()
	distances.resize(taille.x*taille.y)
	distances.fill(1.0e8)
	var indices:=PackedInt32Array()
	indices.resize(distances.size())
	indices.fill(-1)
	var noms:=provinces.keys()
	var couleurs:=[]
	litiges.clear()
	zones_en_guerre.clear()
	masque=null
	for i in noms.size():
		var n: Dictionary=lieux[provinces[noms[i]][0]]
		var c:=Color(TEINTES[n.region])
		c=c.lightened(.24) if i%2 else c.darkened(.13)
		c.a=.45
		couleurs.append(c)
		litiges[noms[i]]=[]
	for n in lieux.values():
		var pos: Vector2=(n.p-CONTOUR.position)/pas
		var indice:=noms.find(n.province)
		for y in range(maxi(0,int(pos.y)-19),mini(taille.y,int(pos.y)+20)):
			for x in range(maxi(0,int(pos.x)-19),mini(taille.x,int(pos.x)+20)):
				var d:=Vector2(x+.5,y+.5).distance_squared_to(pos)
				var k:=x+y*taille.x
				if d<361 and d<distances[k]:
					distances[k]=d
					indices[k]=indice
	for y in range(1,taille.y):
		for x in range(1,taille.x):
			var k:=x+y*taille.x
			var indice:=indices[k]
			if indice<0:
				continue
			var pos:=CONTOUR.position+Vector2(x+.5,y+.5)*pas
			if not j.terrain.geo.point(pos).get("terre",false):
				continue
			var bord: bool=indice!=indices[k-1] or indice!=indices[k-taille.x]
			image.set_pixel(x,y,Color("392f38aa") if bord else couleurs[indice])
			litiges[noms[indice]].append(Vector2i(x,y))
	calque=ImageTexture.create_from_image(image)
	calcul_us=Time.get_ticks_usec()-depart

# Les alertes suivent les mêmes contours que le fond. Un seul masque
# est recalculé si une province est nouvellement contestée ou libérée.
func conflits(v,c: Dictionary,cadre: Rect2):
	var actives: Array=[]
	for cle in c.get("provinces",{}):
		if c.provinces[cle].conteste and litiges.has(cle):
			actives.append(cle)
	if actives.is_empty():
		return
	if actives!=zones_en_guerre or masque==null:
		var im:=Image.create(calque.get_width(),calque.get_height(),false,Image.FORMAT_RGBA8)
		for cle in actives:
			for point in litiges[cle]:
				im.set_pixelv(point,Color("983627bc") if (point.x+point.y)%5<2 else Color("be482e56"))
		masque=ImageTexture.create_from_image(im)
		zones_en_guerre=actives
	v.draw_texture_rect(masque,cadre,false)

func fond(v):
	var j=v.jeu
	touches.clear()
	dessin.clear()
	if not dispo(j):
		return
	debut_us=Time.get_ticks_usec()
	preparer(j)
	var t=j.terrain
	var z: float=t.zoom
	centre=t.centre
	echelle=z
	if not CONTOUR.intersects(Rect2(centre-Vector2(850,480)/z,Vector2(1700,960)/z)):
		return
	if administratif:
		if not calque:
			construire(j)
		var cadre:=Rect2(t.ecran(CONTOUR.position),Vector2(calque.get_size())*2.*z)
		v.draw_texture_rect(calque,cadre,false)
		conflits(v,j.campagne.get("controle190",{}),cadre)
	if z<2. or not t.paysage.routes:
		return
	var visible:=Rect2(-5,75,1610,830)
	for paire in axes:
		var a: Dictionary=paire[0]
		var b: Dictionary=paire[1]
		var surbrillance: bool=choix==a.id or choix==b.id
		if not surbrillance and not administratif and z<3.8:
			continue
		var p: Vector2=t.ecran(a.p)
		var q: Vector2=t.ecran(b.p)
		if not Rect2(p,q-p).abs().grow(2).intersects(visible):
			continue
		if surbrillance:
			v.draw_line(p,q,Color("422d23cc"),4,true)
			v.draw_dashed_line(p,q,Color("ffe09b"),2.5,7)
		else:
			v.draw_dashed_line(p,q,Color("523d31b8"),2,5)
			v.draw_dashed_line(p,q,Color("f5d69eaa"),1.,5)

func symboles(v):
	var j=v.jeu
	if not dispo(j):
		return
	var t=j.terrain
	var z: float=t.zoom
	if z<1.4:
		return
	var pris: Array=v.bourgs.obstacles(v)
	pris.append_array(v.bourgs.etiquette.values())
	pris.append_array(v.bourgs.silhouettes.values())
	pris.append_array([Rect2(18,94,556,65),Rect2(1475,88,116,105),SELECTEUR])
	if not choix.is_empty() or administratif or missions.ouvert:
		pris.append(CADRE)
	if j.couronnes.visible:
		pris.append(Rect2(12,84,458,807))
	var champ:=Rect2(centre-Vector2(815,455)/z,Vector2(1630,910)/z)
	var zones:=[]
	var c: Dictionary=j.campagne.get("controle190",{})
	var etats: Dictionary=c.get("lieux",{})
	var objectif: String=missions.active(j).get("cible","")
	if administratif and z<3.6:
		var ordre:=provinces.keys()
		ordre.sort_custom(func(a,b):return c.get("provinces",{}).get(a,{}).get("conteste",false) and not c.get("provinces",{}).get(b,{}).get("conteste",false))
		for province in ordre:
			var somme:=Vector2.ZERO
			var ids: Array=provinces[province]
			for id in ids:
				somme+=lieux[id].p
			var p: Vector2=t.ecran(somme/ids.size())
			var conteste: bool=c.get("provinces",{}).get(province,{}).get("conteste",false)
			var nom: String=province.to_upper()+("  !" if conteste else "")
			var w: float=v.gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12
			var r:=Rect2(p-Vector2(w*.5,11),Vector2(w,22))
			if v.bourgs.possible(r,pris):
				if conteste:
					v.boite(r,Color("803529"),v.OR,4)
				v.mot(p+Vector2(0,5),nom,14,Color("ffefc7"),v.gras,true,0 if conteste else 4)
				pris.append(r)
				touches.append([r,ids[0]])
	if administratif and z<2.:
		return
	for n in liste:
		var d: Dictionary=etats.get(n.id,{})
		var marque: bool=n.id==choix or n.id==objectif or n.id==cible_route or d.get("attaque","")!="" or d.get("occupe",false)
		if not champ.has_point(n.p) or (not marque and z<SEUIL[n.genre]):
			continue
		var p: Vector2=t.ecran(n.p)
		var taille: float=clampf(TAILLE[n.genre]*sqrt(z/6.),16.,50.)
		var r:=Rect2(p-Vector2.ONE*taille*.46,Vector2.ONE*taille*.92)
		if not v.bourgs.possible(r,pris):
			continue
		zones.append([n,p,taille,marque])
		pris.append(r.grow(1))
		touches.append([r,n.id])
		gravure.dessiner(v,p,n.genre,n.bien,taille,marque or j.survol=="lieu180:"+n.id)
		if n.id==objectif:
			missions.reperer(v,p,taille)
		places.fanion(v,p,d,taille)
		if d.get("fort",false) or d.get("occupe",false) or d.get("attaque","")!="":
			pris.append(Rect2(p+Vector2(taille*.44,-taille*.44)-Vector2(10,10),Vector2(20,22)))
		dessin.append(n.id)
	for info in zones:
		var n: Dictionary=info[0]
		var p: Vector2=info[1]
		var taille: float=info[2]
		var actif_nom: bool=info[3] or j.survol=="lieu180:"+n.id
		if not actif_nom and z<SEUIL[n.genre]*1.15:
			continue
		var police: int=16 if n.genre=="ville" else 14
		if not largeurs.has(n.id):
			largeurs[n.id]=ceilf(v.titre.get_string_size(n.nom,HORIZONTAL_ALIGNMENT_LEFT,-1,police).x)+15.
		var w: float=largeurs[n.id]
		var haut:=23.
		for d in [Vector2(-w/2,(taille*.46+3)),Vector2(-w/2,-(taille*.46+3)-haut),Vector2((taille*.46+3),-haut/2),Vector2(-w-(taille*.46+3),-haut/2)]:
			var r:=Rect2(p+d,Vector2(w,haut))
			if not v.bourgs.possible(r.grow(1),pris):
				continue
			pris.append(r.grow(1))
			var important: bool=actif_nom or n.genre=="ville"
			if important:
				v.boite(r,Color("f6e3baf5") if not actif_nom else v.OR,Color("654832"),4)
			v.mot(r.get_center()+Vector2(0,5),n.nom,police,Color("342319") if important else Color("ffefc6"),v.titre,true,0 if important else 3)
			touches.append([r,n.id])
			break
	temps_us=Time.get_ticks_usec()-debut_us

func cible(t,p: Vector2) -> String:
	if t.centre==centre and t.zoom==echelle:
		for z in touches:
			if z[0].has_point(p):
				return z[1]
	return ""

func panneau(v):
	var j=v.jeu
	if not dispo(j) or j.cartes.trouve or j.cartes.mesurer or j.couronnes.visible or j.aide or j.fiche or j.session.ouverte or j.registre.ouvert or j.marche or j.bataille.visible:
		return
	v.ecrin(SELECTEUR)
	var delegue:=not missions.active(j).is_empty()
	v.bouton(Rect2(1189,601,111,32),"p180:mode","Provinces · Z",administratif,13)
	v.bouton(Rect2(1305,601,69,32),"p180:region","Région",false,13)
	v.bouton(Rect2(1379,601,63,32),"p180:local","Local",false,13)
	v.bouton(Rect2(1447,601,121,32),"m200:ouvrir","Délégué · W" if delegue else "Missions · W",missions.ouvert or delegue,14)
	if not j.cartes.examen.is_empty() or not j.projet.is_empty():
		if delegue and not j.projet.is_empty():
			v.boite(Rect2(1179,548,399,37),Color("142e38"),v.OR,4)
			v.mot(Vector2(1193,572),"Confirmer la marche met fin à la mission.",15,v.OR,v.gras)
		return
	if missions.ouvert:
		missions.panneau(v,self)
		return
	if choix=="" and not administratif:
		return
	v.ecrin(CADRE)
	v.bouton(Rect2(351,185,32,30),"p180:fermer","×",false,19)
	var c: Dictionary=j.campagne.get("controle190",{})
	if c.get("regions",{}).is_empty():
		v.mot(Vector2(41,230),"Chargement des provinces…",17,v.IVOIRE,v.texte)
	elif choix=="":
		places.resume(v,self,c)
	elif c.lieux.has(choix):
		places.fiche(v,self,lieux[choix],c)

func liaisons(v,n,y: int):
	var j=v.jeu
	var debut: int=int(logements.get(choix,0))
	for i in mini(4,n.voisins.size()-debut):
		var voisin: Dictionary=lieux[n.voisins[debut+i]]
		v.bouton(Rect2(40+153*(i%2),y+34*floori(i/2.),149,30),"p180:voir/"+voisin.id,j.armees.court(v,voisin.nom,135,14,v.gras),false,14)
	if n.voisins.size()>4:
		v.bouton(Rect2(347,y,36,63),"p180:plus","›",false,20)

func montrer(j,id: String,placer:=false):
	if not lieux.has(id):
		return
	j.suivi=false
	j.cartes.effacer()
	j.annuler()
	missions.ouvert=false
	choix=id
	places.voisins=false
	if placer:
		j.terrain.situer(lieux[id].p,8.)

func proposer(j,id: String):
	var n: Dictionary=lieux[id]
	if n.genre=="chef":
		j.proposer(id)
	else:
		j.proposer("",[n.p.x,n.p.y],"",id)
	choix=""

func action(j,k: String):
	if not dispo(j):
		return
	preparer(j)
	j.cartes.effacer()
	j.suivi=false
	if k=="mode":
		missions.ouvert=false
	match k:
		"renforcer","retirer","voisins","suivant":
			places.agir(j,self,k)
		"mode":
			places.page=0
			administratif=not administratif
			choix=""
			if administratif:
				j.terrain.situer([-154,-63],1.85)
		"normandie","picardie","ile":
			var id: String={"normandie":"rouen","picardie":"amiens","ile":"paris"}[k]
			var c: Vector2=lieux[id].p
			j.terrain.situer(c-Vector2(20,0),4.8)
			choix=""
		"fermer":
			choix=""
			administratif=false
		"local","region":
			var p: Vector2=j.terrain.centre if choix=="" else lieux[choix].p
			j.terrain.situer(p,6. if k=="region" else (18. if j.terrain.zoom>=8. else 10.))
		"ordre":
			if lieux.has(choix):
				proposer(j,choix)
		"plus":
			logements[choix]=int(logements.get(choix,0))+4 if int(logements.get(choix,0))+4<lieux[choix].voisins.size() else 0
		_:
			if k.begins_with("voir/"):
				montrer(j,k.substr(5),true)
