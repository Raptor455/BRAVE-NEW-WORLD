extends RefCounted

# Réserver seulement les bandes de l’écran touchées par chaque étiquette.
class Obstacles:
	var lignes:={}
	func append(r: Rect2):
		for y in range(floori(r.position.y/48.),floori(r.end.y/48.)+1):
			if not lignes.has(y):
				lignes[y]=[]
			lignes[y].append(r)
	func append_array(rectangles: Array):
		for r in rectangles:
			append(r)
	func possible(rect: Rect2) -> bool:
		if not Rect2(6,81,1588,811).encloses(rect):
			return false
		for y in range(floori(rect.position.y/48.),floori(rect.end.y/48.)+1):
			for r in lignes.get(y,[]):
				if r.intersects(rect):
					return false
		return true

const Atlas := preload("res://lieux180.gd")
const Royaume:=preload("res://royaume210.gd")
var REGIONS := {"normandie":"Normandie","picardie":"Picardie","ile":"Île-de-France"}
const TYPES := {"chef":"Ville de campagne","ville":"Ville","bourg":"Bourg","village":"Village","pont":"Passage","domaine":"Exploitation"}
const SEUIL := {"ville":1.55,"pont":3.25,"bourg":3.6,"village":5.4,"domaine":6.8}
const TAILLE := {"ville":36.,"pont":30.,"bourg":31.,"village":26.,"domaine":28.}
var TEINTES := {"normandie":"eab36c","picardie":"85c3c2","ile":"acb6ed"}
const CONTOUR := Rect2(-720,-310,1260,1090)
const PAS:=4.
var limites:={}
var groupes:={}
var centres:={}
var fenetre:=Rect2()
var proches:=[]
var segments:=[]
var indice:={}
var index_axes:={}
const CASE:=128.
const PALETTE:=["d59379","e4cc7a","a3c584","b498c9","ce8394","9fb8cf","aca46c","77b9ad","d4ac8f","bda4db","db9866","88b8c9"]

func _init():
	REGIONS.merge(Royaume.REGIONS)
	var i:=0
	for cle in Royaume.REGIONS:
		TEINTES[cle]=PALETTE[i%PALETTE.size()]
		i+=1

func inscrire(table: Dictionary,zone: Rect2,id: int):
	var debut:=Vector2i((zone.position/CASE).floor())
	var fin:=Vector2i((zone.end/CASE).floor())
	for y in range(debut.y,fin.y+1):
		for x in range(debut.x,fin.x+1):
			var cle:=Vector2i(x,y)
			if not table.has(cle):
				table[cle]=[]
			table[cle].append(id)

func visibles(rect: Rect2):
	if fenetre.encloses(rect) and fenetre.size.x<rect.size.x*2.5+200.:
		return
	fenetre=rect.grow(46.)
	proches.clear()
	segments.clear()
	var debut:=Vector2i((fenetre.position/CASE).floor())
	var fin:=Vector2i((fenetre.end/CASE).floor())
	var ids:=[]
	var vus:={}
	for y in range(debut.y,fin.y+1):
		for x in range(debut.x,fin.x+1):
			var cle:=Vector2i(x,y)
			for i in indice.get(cle,[]):
				if fenetre.has_point(liste[i].p):
					ids.append(i)
			for k in index_axes.get(cle,[]):
				if not vus.has(k):
					vus[k]=true
					segments.append(axes[k] if k<axes.size() else europe.axes[k-axes.size()])
	ids.sort()
	for i in ids:
		proches.append(liste[i])
const CADRE := Rect2(22,170,378,405)
var europe:=preload("res://europe240.gd").new()
var vie:=preload("res://ligne230.gd").new()
var fronts:=preload("res://fronts220.gd").new()
var missions:=preload("res://missions200.gd").new()
var places:=preload("res://places190.gd").new()
const SELECTEUR := Rect2(1106,592,472,50)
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
	vie.fermer()
	source=donnees
	fronts.ouvert=false
	lieux.clear()
	liste.clear()
	axes.clear()
	provinces.clear()
	choix=""
	calque=null
	limites.clear()
	groupes.clear()
	centres.clear()
	indice.clear()
	index_axes.clear()
	fenetre=Rect2()
	secteur=""
	for l in Atlas.LIEUX+Royaume.LIEUX:
		var chef: bool=l[6]=="chef"
		var pos:=Vector2((l[2]-2.35)*90.,(48.86-l[3])*111.195)
		if chef and j.villes.has(l[0]):
			pos=j.terrain.vec(j.villes[l[0]].p)
		var n:={"id":l[0],"nom":l[1],"p":pos,"km":j.terrain.geo.km(pos),"region":l[4],"province":l[5],
			"genre":l[6],"bien":l[7],"pays":"fra","capitale":false,"voisins":[]}
		lieux[n.id]=n
		if not limites.has(n.region):
			limites[n.region]=Rect2(pos,Vector2.ZERO)
			groupes[n.region]=[]
		limites[n.region]=limites[n.region].expand(pos)
		if not groupes[n.region].has(n.province):
			groupes[n.region].append(n.province)
		centres[n.province]=centres.get(n.province,Vector2.ZERO)+pos
		if not chef:
			liste.append(n)
		if not provinces.has(n.province):
			provinces[n.province]=[]
		provinces[n.province].append(n.id)
	liste.sort_custom(func(a,b):return SEUIL[a.genre]<SEUIL[b.genre])
	for province in centres:
		centres[province]/=provinces[province].size()
	for i in liste.size():
		inscrire(indice,Rect2(liste[i].p,Vector2.ZERO),i)
	var vus:={}
	for chaine in Atlas.ROUTES+Royaume.ROUTES:
		for i in range(1,chaine.size()):
			var a: Dictionary=lieux[chaine[i-1]]
			var b: Dictionary=lieux[chaine[i]]
			var k: String=minimal(a.id,b.id)
			if vus.has(k):
				continue
			vus[k]=true
			inscrire(index_axes,Rect2(a.p,b.p-a.p).abs(),axes.size())
			axes.append([a,b])
			a.voisins.append(b.id)
			b.voisins.append(a.id)

	europe.inscrire(j,self)

func site(id: String) -> Dictionary:
	return lieux[id] if lieux.has(id) else europe.lieux.get(id,{})

func minimal(a: String,b: String) -> String:
	return a+"/"+b if a<b else b+"/"+a

# Les couleurs indiquent des bassins de proximité, pas des limites juridiques.
# Un seul calcul par atlas, dans le repère nord de la carte.
func construire(j):
	var depart:=Time.get_ticks_usec()
	var pas:=PAS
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
		for y in range(maxi(0,int(pos.y)-18),mini(taille.y,int(pos.y)+19)):
			var dy:=y+.5-pos.y
			var rayon:=sqrt(maxf(0.,324.-dy*dy))
			for x in range(maxi(0,floori(pos.x-rayon)),mini(taille.x,ceili(pos.x+rayon))):
				var dx:=x+.5-pos.x
				var d:=dx*dx+dy*dy
				var k:=x+y*taille.x
				if d<324 and d<distances[k]:
					distances[k]=d
					indices[k]=indice
	var geo=j.terrain.geo
	var proprietaires=geo.references.proprietaires
	var grille: Image=geo.provinces
	var eau=geo.eau
	var coin:=Vector2(geo.coin*geo.COTE)
	for y in range(1,taille.y):
		for x in range(1,taille.x):
			var k:=x+y*taille.x
			var indice:=indices[k]
			if indice<0:
				continue
			var pos:=CONTOUR.position+Vector2(x+.5,y+.5)*pas
			# Cette vue ne lit que la propriété et la terre, sans échantillonner le relief.
			var km: Vector2=geo.km(pos)
			var pixel:=grille.get_pixel(int(km.x/3.),int(km.y/3.))
			var parcelle:=pixel.r8+pixel.g8*256-1
			if parcelle<0 or parcelle>=proprietaires.size() or proprietaires[parcelle]!="fra":
				continue
			var local:=km-coin
			var terre: bool=eau.get_pixel(int(local.x*2),int(local.y*2)).r>.5 if eau!=null and Rect2(0,0,1152,1152).has_point(local) else pixel.b>.5
			if not terre:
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
	if administratif and not europe.ouvert and CONTOUR.intersects(Rect2(centre-Vector2(850,480)/z,Vector2(1700,960)/z)):
		if not calque:
			construire(j)
		var cadre:=Rect2(t.ecran(CONTOUR.position),Vector2(calque.get_size())*PAS*z)
		v.draw_texture_rect(calque,cadre,false)
		conflits(v,j.campagne.get("controle190",{}),cadre)
	if z<1.4:
		return
	visibles(Rect2(centre-Vector2(850,480)/z,Vector2(1700,960)/z))
	if z<2. or not t.paysage.routes:
		flux(v,j)
		return
	var visible:=Rect2(-5,75,1610,830)
	for paire in segments:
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

	flux(v,j)

func flux(v,j):
	var c: Dictionary=j.campagne.get("controle190",{})
	if choix=="" and not administratif and not missions.ouvert:
		return
	if europe.lieux.has(choix) or (europe.ouvert and administratif) or (missions.ouvert and j.campagne.pays!="fra"):
		c=j.campagne.get("europe240",{})
	fronts.tracer(v,self,c)
	if vie.ouvert and c.get("lieux",{}).has(choix):
		vie.tracer(v,self,site(choix),c.lieux[choix])

func symboles(v):
	var j=v.jeu
	if not dispo(j):
		return
	var t=j.terrain
	var z: float=t.zoom
	if z<1.4 and not administratif:
		return
	if proches.is_empty() and not administratif:
		return
	var pris:=Obstacles.new()
	pris.append_array(v.bourgs.obstacles(v))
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
	var exterieurs: Dictionary=j.campagne.get("europe240",{}).get("lieux",{})
	var ravitaillement: Array=etats.get(choix,exterieurs.get(choix,{})).get("ligne",[])
	var rempart: Array=etats.get(choix,exterieurs.get(choix,{})).get("rempart",[]) if vie.ouvert else []
	var objectif: String=missions.active(j).get("cible","")
	if administratif and europe.ouvert and choix=="" and z<3.6 and j.campagne.has("europe240"):
		europe.reperes(v,self,pris)
		if z<1.4:
			return
	if administratif and not europe.ouvert and z<1.4:
		for k in REGIONS:
			var pos: Vector2=t.ecran(limites[k].get_center())
			var nom: String="AUVERGNE" if k=="auvergne" else REGIONS[k].to_upper()
			var taille: float=v.gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+16
			for offset in [0,-23,23,-46,46,-69,69]:
				var r:=Rect2(pos+Vector2(-taille/2.,offset-11),Vector2(taille,22))
				if pris.possible(r):
					v.boite(r,Color("122734ec"),Color(TEINTES[k]),3)
					v.mot(r.get_center()+Vector2(0,5),nom,13,Color(TEINTES[k]),v.gras,true)
					v.zone(r,"p180:"+k)
					pris.append(r)
					break
		temps_us=Time.get_ticks_usec()-debut_us
		return
	if administratif and not europe.ouvert and z<3.6:
		var ordre:=provinces.keys()
		ordre.sort_custom(func(a,b):return c.get("provinces",{}).get(a,{}).get("conteste",false) and not c.get("provinces",{}).get(b,{}).get("conteste",false))
		for province in ordre:
			var ids: Array=provinces[province]
			var p: Vector2=t.ecran(centres[province])
			if not Rect2(-100,70,1800,830).has_point(p):
				continue
			var conteste: bool=c.get("provinces",{}).get(province,{}).get("conteste",false)
			var nom: String=province.to_upper()+("  !" if conteste else "")
			var w: float=v.gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+12
			var r:=Rect2(p-Vector2(w*.5,11),Vector2(w,22))
			if pris.possible(r):
				if conteste:
					v.boite(r,Color("803529"),v.OR,4)
				v.mot(p+Vector2(0,5),nom,14,Color("ffefc7"),v.gras,true,0 if conteste else 4)
				pris.append(r)
				touches.append([r,ids[0]])
	if administratif and z<2.:
		return
	for n in proches:
		var d: Dictionary=etats.get(n.id,{}) if n.pays=="fra" else exterieurs.get(n.id,{})
		var marque: bool=n.id in rempart or n.id in ravitaillement or not d.get("relie",true) or n.id==choix or n.id==objectif or n.id==cible_route or d.get("attaque","")!="" or d.get("occupe",false)
		if not champ.has_point(n.p) or (not marque and z<SEUIL[n.genre]):
			continue
		var p: Vector2=t.ecran(n.p)
		var taille: float=clampf(TAILLE[n.genre]*sqrt(z/6.),16.,50.)
		var r:=Rect2(p-Vector2.ONE*taille*.46,Vector2.ONE*taille*.92)
		if not pris.possible(r):
			continue
		zones.append([n,p,taille,marque])
		pris.append(r.grow(1))
		touches.append([r,n.id])
		gravure.dessiner(v,p,n.genre,n.bien,taille,marque or j.survol=="lieu180:"+n.id)
		if n.id==objectif:
			missions.reperer(v,p,taille)
		if not d.get("relie",true):
			fronts.signaler(v,p,d,taille)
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
			if not pris.possible(r.grow(1)):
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
	v.bouton(Rect2(1115,601,69,32),"p180:europe","Pays",europe.ouvert and administratif and not fronts.ouvert,13)
	var delegue:=not missions.active(j).is_empty()
	v.bouton(Rect2(1188,601,92,32),"p180:mode","Provinces · Z",administratif,13)
	v.bouton(Rect2(1284,601,59,32),"p180:region","Région",false,13)
	v.bouton(Rect2(1347,601,50,32),"p180:local","Local",false,13)
	var crise:=false
	for r in j.campagne.get("controle190",{}).get("regions",{}).values():
		if r.occupes or r.sieges:
			crise=true
			break
	if j.campagne.pays!="fra":
		crise=j.campagne.get("europe240",{}).get("pays",{}).get(j.campagne.pays,{}).get("conteste",false)
	v.bouton(Rect2(1401,601,63,32),"p180:fronts","Fronts !" if crise else "Fronts",fronts.ouvert and administratif and choix=="",13)
	v.bouton(Rect2(1468,601,100,32),"m200:ouvrir","Délégué · W" if delegue else "Missions · W",missions.ouvert or delegue,13)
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
	elif europe.lieux.has(choix) and j.campagne.has("europe240"):
		var etat: Dictionary=j.campagne.europe240
		europe.fiche(v,self,europe.lieux[choix],etat.lieux[choix],etat)
	elif choix=="" and europe.ouvert and not fronts.ouvert and j.campagne.has("europe240"):
		europe.atlas(v,self,j.campagne.europe240)
	elif choix=="" and fronts.ouvert:
		fronts.panneau(v,self,c if j.campagne.pays=="fra" else j.campagne.europe240)
	elif choix=="":
		places.resume(v,self,c)
	elif vie.ouvert and c.lieux.has(choix):
		vie.panneau(v,self,lieux[choix],c.lieux[choix],c.provinces[lieux[choix].province])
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
	if site(id).is_empty():
		return
	europe.confirmer=false
	europe.ouvert=europe.lieux.has(id)
	if europe.ouvert:
		administratif=false
		secteur=""
	j.suivi=false
	j.cartes.effacer()
	j.annuler()
	missions.ouvert=false
	choix=id
	vie.fermer()
	places.voisins=false
	places.profil=false
	places.confirmation=false
	if placer:
		j.terrain.situer(site(id).p,8.)

func proposer(j,id: String):
	var n: Dictionary=site(id)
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
	if k.begins_with("province/"):
		europe.ouvrir_province(j,self,k.trim_prefix("province/"))
		return
	if k=="europe" or k.begins_with("pays/"):
		var pays:=k.trim_prefix("pays/") if k!="europe" else ""
		if pays=="" or europe.groupes.has(pays):
			europe.choisir(j,self,pays)
		return
	if k in REGIONS or k in ["fermer","fronts","mode","royaume"]:
		europe.ouvert=false
	if k in REGIONS or k in ["fermer","fronts","mode","royaume","ordre"]:
		vie.fermer()
	if k in REGIONS or k in ["mode","royaume","fermer"]:
		fronts.ouvert=false
	if k in REGIONS:
		secteur=k
		places.page=0
		places.tranche=0
		administratif=true
		choix=""
		var zone: Rect2=limites[k]
		var z:=clampf(minf(965./(zone.size.x+42.),565./(zone.size.y+40.)),1.5,4.5)
		j.terrain.situer(zone.get_center()-Vector2(100.,-8.)/z,z)
		return
	if k in ["mode","royaume"]:
		missions.ouvert=false
	match k:
		"eutravaux","euannuler":
			europe.confirmer=k=="eutravaux"
		"euconfirmer":
			if europe.confirmer and europe.lieux.has(choix) and j.pont.pret and not j.campagne.arret:
				europe.confirmer=false
				j.pont.ajouter({"type":"europe240","id":choix,"action":"ameliorer"})
		"vie":
			vie.ouvert=not vie.ouvert
			vie.confirmer=false
		"secours","annuleraide":
			vie.confirmer=k=="secours"
		"verser":
			if vie.ouvert and vie.confirmer and not site(choix).is_empty() and j.pont.pret and not j.campagne.arret:
				vie.confirmer=false
				j.pont.ajouter({"type":"controle190" if lieux.has(choix) else "europe240","id":choix,"action":"secours"})
		"fronts":
			var fermer: bool=fronts.ouvert and administratif and choix==""
			missions.ouvert=false
			fronts.ouvert=not fermer
			administratif=not fermer
			fronts.page=0
			choix=""
			secteur=""
			if not fermer:
				var pays: String=j.campagne.pays
				if pays!="fra":
					europe.choisir(j,self,pays)
					fronts.ouvert=true
				var c: Dictionary=j.campagne.get("controle190" if pays=="fra" else "europe240",{})
				if c.has("lieux"):
					fronts.actualiser(self,c,pays)
					if not fronts.alertes.is_empty():
						j.terrain.situer(site(fronts.alertes[0]).p,6.)
					elif pays=="fra":
						j.terrain.situer([-90,235],.66)
		"secourir":
			if not fronts.alertes.is_empty() and missions.active(j).is_empty():
				var id: String=fronts.alertes[0]
				missions.agir(j,self,"ouvrir")
				if missions.ouvert:
					missions.agir(j,self,"rouvrir")
					missions.agir(j,self,lieux[id].region if lieux.has(id) else europe.lieux[id].province)
		"frontsuite":
			fronts.page+=1
		"ligne":
			if not site(choix).is_empty():
				var etat: Dictionary=j.campagne.controle190.lieux[choix] if lieux.has(choix) else j.campagne.europe240.lieux[choix]
				var zone:=Rect2(site(choix).p,Vector2.ZERO)
				for id in etat.get("ligne",[]):
					zone=zone.expand(site(id).p)
				var z:=clampf(minf(850./(zone.size.x+48.),505./(zone.size.y+46.)),1.45,8.)
				j.terrain.situer(zone.get_center()-Vector2(42.,-8.)/z,z)
		"renforcer","retirer","voisins","provinces","suivant","profil","ameliorer","confirmer","annuler":
			places.agir(j,self,k)
		"mode","royaume":
			places.page=0
			places.tranche=0
			secteur=""
			administratif=k=="royaume" or not administratif
			choix=""
			if administratif:
				j.terrain.situer([-90,235],.66)
		"fermer":
			choix=""
			administratif=false
		"local","region":
			var p: Vector2=j.terrain.centre if choix=="" else site(choix).p
			j.terrain.situer(p,6. if k=="region" else (18. if j.terrain.zoom>=8. else 10.))
		"ordre":
			if not site(choix).is_empty():
				proposer(j,choix)
		"plus":
			logements[choix]=int(logements.get(choix,0))+4 if int(logements.get(choix,0))+4<lieux[choix].voisins.size() else 0
		_:
			if k.begins_with("voir/"):
				montrer(j,k.substr(5),true)
