extends RefCounted

const Atlas:=preload("res://atlas240.gd")
const OR:=Color("ecc581")
const NUIT:=Color("102834")
const VERT:=Color("92d7c5")
const ROUGE:=Color("ffab83")
const NIVEAUX:=["","I","II","III"]
var lieux:={}
var axes:=[]
var groupes:={}
var provinces:={}
var limites:={}
var ouvert:=false
var code:=""
var confirmer:=false
var province_active:=""

func inscrire(j,a):
	lieux.clear()
	axes.clear()
	provinces.clear()
	groupes.clear()
	limites.clear()
	ouvert=false
	code=""
	confirmer=false
	for l in Atlas.LIEUX:
		var pos:=Vector2((l[2]-2.35)*90.,(48.86-l[3])*111.195)
		if l[6]=="chef" and j.villes.has(l[0]):
			pos=j.terrain.vec(j.villes[l[0]].p)
		var n:={"id":l[0],"nom":l[1],"p":pos,"km":j.terrain.geo.km(pos),"pays":l[4],"province":l[5],"genre":l[6],"bien":l[7],"capitale":false,"voisins":[]}
		lieux[n.id]=n
		if not groupes.has(n.pays):
			groupes[n.pays]=[]
			limites[n.pays]=Rect2(pos,Vector2.ZERO)
		limites[n.pays]=limites[n.pays].expand(pos)
		if not provinces.has(n.province):
			provinces[n.province]=[]
			groupes[n.pays].append(n.province)
		provinces[n.province].append(n.id)
		if n.genre!="chef":
			a.inscrire(a.indice,Rect2(pos,Vector2.ZERO),a.liste.size())
			a.liste.append(n)
	var vus:={}
	for chaine in Atlas.ROUTES:
		for i in range(1,chaine.size()):
			var n: Dictionary=lieux[chaine[i-1]]
			var b: Dictionary=lieux[chaine[i]]
			var cle: String=a.minimal(n.id,b.id)
			if vus.has(cle):
				continue
			vus[cle]=true
			a.inscrire(a.index_axes,Rect2(n.p,b.p-n.p).abs(),a.axes.size()+axes.size())
			axes.append([n,b])
			n.voisins.append(b.id)
			b.voisins.append(n.id)

func choisir(j,a,k: String):
	a.vie.fermer()
	a.fronts.ouvert=false
	a.missions.ouvert=false
	a.choix=""
	a.secteur=""
	a.administratif=true
	ouvert=true
	confirmer=false
	province_active=""
	code=k
	if code=="":
		j.terrain.situer([180,-60],.38)
	else:
		var zone: Rect2=limites[k]
		var z:=clampf(minf(895./(zone.size.x+60.),512./(zone.size.y+55.)),.55,5.)
		j.terrain.situer(zone.get_center()-Vector2(8.,35.)/z,z)

func reperes(v,a,pris):
	var t=v.jeu.terrain
	var c: Dictionary=v.jeu.campagne.europe240
	var noms: Array=groupes.keys() if code=="" else groupes[code]
	for k in noms:
		var national:=code==""
		# Le fond politique nomme déjà les pays. Pour les territoires
		# dispersés, ancrer l’alerte sur le premier front et non au centroïde.
		var ancre: String=k
		if national:
			ancre=""
			for nom in groupes[k]:
				if c.provinces[nom].conteste:
					ancre=nom
					break
			if ancre=="":
				continue
		var pos: Vector2=lieux[provinces[ancre][0]].p
		var titre: String=" !  "+Atlas.PAYS[k] if national else k
		var alerte: bool=c.pays[k].conteste if national else c.provinces[k].conteste
		var w: float=v.gras.get_string_size(titre,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16
		for dy in [0,-31,31,-56,56,-81,81]:
			var r:=Rect2(t.ecran(pos)+Vector2(-w/2,dy-13),Vector2(w,26))
			if pris.possible(r):
				v.boite(r,NUIT,ROUGE if alerte else OR,5)
				v.mot(r.get_center()+Vector2(0,5),titre,14,ROUGE if alerte else OR,v.gras,true)
				v.zone(r,"p180:pays/"+k if national else "p180:voir/"+prioritaire(k,c))
				pris.append(r)
				break

func prioritaire(nom: String,c: Dictionary) -> String:
	var cible: String=provinces[nom][0]
	var poids:=-1
	for id in provinces[nom]:
		var d: Dictionary=c.lieux[id]
		var score:=100*int(d.get("priorite",0))+20*int(d.attaque!="" or d.occupe)+int(d.niveau)
		if score>poids:
			cible=id
			poids=score
	return cible

func ouvrir_province(j,a,id: String):
	if not lieux.has(id):
		return
	var n: Dictionary=lieux[id]
	choisir(j,a,n.pays)
	province_active=n.province
	var zone:=Rect2(n.p,Vector2.ZERO)
	for k in provinces[province_active]:
		zone=zone.expand(lieux[k].p)
	var z:=clampf(minf(925./(zone.size.x+18.),530./(zone.size.y+18.)),.55,8.)
	j.terrain.situer(zone.get_center()-Vector2(160.,8.)/z,z)

func registre(v,a,c):
	var p: Dictionary=c.provinces[province_active]
	v.mot(Vector2(40,202),"PROVINCE    /    "+Atlas.PAYS[code].to_upper(),13,OR,v.gras)
	v.mot(Vector2(40,237),v.jeu.armees.court(v,province_active,217,20,v.titre),20,v.IVOIRE,v.titre)
	v.bouton(Rect2(261,213,120,30),"p180:pays/"+code,"‹   Pays",false,14)
	v.mot(Vector2(41,261),"%d %% de contrôle    ·    %d isolés    ·    %d sièges"%[p.part,p.isoles,p.sieges],14,VERT if not p.conteste else ROUGE,v.gras)
	var i:=0
	for id in provinces[province_active]:
		var n: Dictionary=lieux[id]
		var d: Dictionary=c.lieux[id]
		var statut: String="Fort "+NIVEAUX[int(d.niveau)] if d.fort else ("Chef-lieu" if n.genre=="chef" else a.TYPES[n.genre])
		var danger: bool=d.occupe or d.attaque!="" or not d.relie
		var etat: String="Relié"
		if d.attaque!="":
			etat="Siège" if d.fort or n.genre=="chef" else "Attaque"
		elif d.occupe:
			etat="Occupé"
		elif not d.relie:
			etat="Isolé"
		elif d.impact>0:
			etat="%d en aval"%d.impact
		elif d.appui!="":
			etat="Appui"
		var r:=Rect2(40,271+32*i,342,29)
		var cle: String="p180:voir/"+id
		v.boite(r,v.MER if v.jeu.survol==cle else NUIT,ROUGE if danger else v.TRAIT,4)
		v.mot(r.position+Vector2(8,20),v.jeu.armees.court(v,n.nom,149,14,v.gras),14,v.IVOIRE,v.gras)
		v.mot(r.position+Vector2(162,20),statut,13,OR if d.fort else v.PALE,v.texte)
		v.mot(r.position+Vector2(257,20),etat,13,ROUGE if danger else VERT,v.gras)
		v.zone(r,cle)
		i+=1

func atlas(v,a,c):
	if province_active!="":
		registre(v,a,c)
		return
	v.mot(Vector2(40,202),"ATLAS D’EUROPE    /    1607",13,OR,v.gras)
	if code=="":
		v.mot(Vector2(40,237),"%d puissances    ·    %d provinces"%[groupes.size()+1,provinces.size()+a.provinces.size()],21,v.IVOIRE,v.titre)
		v.mot(Vector2(41,260),"%d lieux   ·   %d liaisons locales"%[lieux.size()+a.lieux.size(),axes.size()+a.axes.size()],14,VERT,v.gras)
		var i:=0
		for pays in ["fra"]+groupes.keys():
			var r:=Rect2(40+174*(i%2),277+40*floori(i/2.),168,36)
			var nom: String="France" if pays=="fra" else Atlas.PAYS[pays]
			var cle: String="p180:royaume" if pays=="fra" else "p180:pays/"+pays
			var nb: int=a.provinces.size() if pays=="fra" else groupes[pays].size()
			var actif: bool=v.jeu.campagne.pays==pays
			v.boite(r,v.MER if v.jeu.survol==cle else NUIT,OR if actif else v.TRAIT,4)
			v.mot(r.position+Vector2(8,23),nom,13,OR if actif else v.IVOIRE,v.gras)
			v.mot(r.position+Vector2(149,23),str(nb),14,ROUGE if pays!="fra" and c.pays[pays].conteste else VERT,v.gras,true)
			v.zone(r,cle)
			i+=1
		return
	v.bouton(Rect2(261,213,120,30),"p180:europe","‹   Europe",false,14)
	v.mot(Vector2(40,237),Atlas.PAYS[code],22,v.IVOIRE,v.titre)
	var p: Dictionary=c.pays[code]
	var total:=0
	for nom in groupes[code]:
		total+=provinces[nom].size()
	v.mot(Vector2(41,261),"%d lieux    ·    %d isolés    ·    %d sièges"%[total,p.isoles,p.sieges],14,VERT,v.gras)
	for i in groupes[code].size():
		var nom: String=groupes[code][i]
		var d: Dictionary=c.provinces[nom]
		var r:=Rect2(40,275+36*i,263,32)
		var cle: String="p180:voir/"+prioritaire(nom,c)
		v.boite(r,v.MER if v.jeu.survol==cle else NUIT,v.TRAIT,4)
		v.mot(r.position+Vector2(10,21),v.jeu.armees.court(v,nom,151,15,v.gras),15,v.IVOIRE,v.gras)
		v.mot(r.position+Vector2(171,21),"%d %%  %s"%[d.part,"!" if d.conteste else ""],14,ROUGE if d.conteste else VERT,v.texte)
		v.zone(r,cle)
		v.bouton(Rect2(308,r.position.y,74,32),"p180:province/"+provinces[nom][0],"%d lieux"%provinces[nom].size(),false,14)

func fiche(v,a,n,d,c):
	var j=v.jeu
	var p: Dictionary=c.provinces[n.province]
	if a.vie.ouvert:
		a.vie.panneau(v,a,n,d,p)
		return
	v.mot(Vector2(41,202),Atlas.PAYS[n.pays].to_upper()+"    /    "+a.TYPES[n.genre].to_upper(),13,OR,v.gras)
	v.mot(Vector2(40,239),j.armees.court(v,n.nom,214,25,v.titre),25,v.IVOIRE,v.titre)
	v.bouton(Rect2(261,216,120,30),"p180:province/"+n.id,"Province",false,14)
	v.mot(Vector2(41,263),n.province+"    ·    "+n.bien,15,v.PALE,v.texte)
	v.filet(Vector2(40,276),341)
	var statut: String=d.nation+"    ·    "+p.phase
	if d.fort:
		statut+="    ·    Fort "+NIVEAUX[int(d.niveau)]
	v.mot(Vector2(41,302),j.armees.court(v,statut,339,17,v.gras),17,ROUGE if d.occupe else VERT,v.gras)
	var detail: String="Garnison de %d hommes    ·    %d jours"%[d.garnison,d.duree] if d.fort else ("Ville principale" if n.genre=="chef" else "Prise au contact    ·    2 jours")
	if d.attaque!="":
		detail="%s    ·    %d / %d jours"%[d.assaillant,d.jours,d.duree]
	v.mot(Vector2(41,328),detail,15,v.IVOIRE,v.texte)
	var vivres: String="Vivres via "+d.source if d.relie else "Ligne coupée"
	if d.priorite>0:
		vivres+="    ·    %d à reconnecter"%d.priorite
	elif d.impact>0:
		vivres+="    ·    %d en aval"%d.impact
	v.mot(Vector2(41,354),j.armees.court(v,vivres,338,15,v.gras),15,VERT if d.relie else ROUGE,v.gras)
	v.mot(Vector2(41,379),"Stabilité %d    ·    Population %d    ·    −%d or/m"%[p.stabilite,p.population,p.perte],14,v.PALE,v.texte)
	if d.fort and d.cout>0 and d.pays==j.campagne.pays and d.attaque=="":
		if confirmer:
			v.bouton(Rect2(40,396,102,39),"p180:euannuler","Annuler",false,14)
			v.bouton(Rect2(149,396,232,39),"p180:euconfirmer","Confirmer    ·    %d or"%d.cout,true,15)
		else:
			v.bouton(Rect2(40,396,341,39),"p180:eutravaux","Fort "+NIVEAUX[int(d.niveau)+1]+"    ·    %d or"%d.cout,false,15)
	else:
		v.mot(Vector2(41,419),"Contrôle    ·    %s   %d %%"%[p.nation,p.part],15,v.PALE,v.gras)
	v.bouton(Rect2(40,449,341,30),"p180:pays/"+n.pays,"‹   "+Atlas.PAYS[n.pays],false,14)
	v.bouton(Rect2(40,485,108,29),"p180:ligne","Ligne" if d.relie else "Centrer",false,14)
	v.bouton(Rect2(155,485,109,29),"p180:vie","Front",false,14)
	v.bouton(Rect2(271,485,110,29),"p180:local","Approcher",false,14)
	if j.troupes.has(j.choix):
		v.bouton(Rect2(40,521,342,38),"p180:ordre","Préparer la marche",true,15)
