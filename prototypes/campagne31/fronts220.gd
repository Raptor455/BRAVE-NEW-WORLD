extends RefCounted

# Le moteur décide de la connectivité. Le volet classe les coupures
# et les relais vulnérables à partir du dernier état journalier.
const ENCRE:=Color("102733")
const OR:=Color("f5ca82")
const VERT:=Color("83e4cb")
const ROUGE:=Color("ff9974")
const AMBRE:=Color("ffcc6d")
var ouvert:=false
var page:=0
var ancien:={}
var alertes:=[]
var sensibles:=[]
var coupes:=[]
var isoles:=0
var relies:=0
var pertes:=0

func actualiser(a,c: Dictionary,pays: String):
	if is_same(ancien,c):
		return
	ancien=c
	alertes.clear()
	sensibles.clear()
	coupes.clear()
	isoles=0
	relies=0
	pertes=0
	for p in c.provinces.values():
		if p.get("origine","fra")==pays:
			pertes+=int(p.perte)
	var table: Dictionary=a.lieux if pays=="fra" else a.europe.lieux
	for n in table.values():
		if n.pays!=pays:
			continue
		var d: Dictionary=c.lieux.get(n.id,{})
		if d.get("occupe",false) or d.get("attaque","")!="":
			alertes.append(n.id)
		elif d.get("relie",false):
			relies+=1
			if d.get("impact",0)>0:
				sensibles.append(n.id)
		else:
			isoles+=1
			coupes.append(n.id)
	alertes.sort_custom(func(x,y):return c.lieux[x].get("priorite",0)>c.lieux[y].get("priorite",0))
	sensibles.sort_custom(func(x,y):return c.lieux[x].impact>c.lieux[y].impact)

func panneau(v,a,c):
	var pays: String=v.jeu.campagne.pays
	actualiser(a,c,pays)
	var calme:=alertes.is_empty()
	var ids: Array=sensibles if calme else alertes
	var teinte:=VERT if calme else ROUGE
	v.mot(Vector2(41,202),a.europe.Atlas.PAYS.get(pays,"France").to_upper()+"   /   VIVRES",13,OR,v.gras)
	v.mot(Vector2(40,237),"Relais à protéger" if calme else "Fronts actifs",25,v.IVOIRE,v.titre)
	v.bouton(Rect2(279,215,103,28),"p180:royaume" if pays=="fra" else "p180:pays/"+pays,"Atlas",false,14)
	v.mot(Vector2(41,265),"%d reliés    ·    %d isolés    ·    %d en conflit"%[relies,isoles,alertes.size()],15,teinte,v.gras)
	var total:=maxi(1,relies+isoles+alertes.size())
	var x:=41.
	for paire in [[relies,VERT],[isoles,AMBRE],[alertes.size(),ROUGE]]:
		var w: float=339.*paire[0]/total
		if w>0:
			v.draw_rect(Rect2(x,277,w,5),paire[1])
			x+=w
	v.mot(Vector2(41,306),"Relais classés par nombre de lieux exposés." if calme else "Pertes provinciales    ·    %d or par mois"%pertes,15,v.PALE,v.texte)
	var pages:=maxi(1,ceili(ids.size()/4.))
	page=page%pages
	for i in mini(4,ids.size()-4*page):
		var id: String=ids[i+4*page]
		var n: Dictionary=a.site(id)
		var d: Dictionary=c.lieux[id]
		var cle: String="p180:voir/"+id
		var r:=Rect2(40,319+i*49,342,45)
		v.boite(r,v.MER if v.jeu.survol==cle else ENCRE,v.TRAIT,4)
		v.draw_rect(Rect2(r.position,Vector2(3,45)),teinte)
		v.mot(r.position+Vector2(12,20),v.jeu.armees.court(v,n.nom,179,16,v.gras),16,v.IVOIRE,v.gras)
		v.mot(r.position+Vector2(12,37),v.jeu.armees.court(v,n.province,175,13),13,v.PALE,v.texte)
		var nb:=int(d.get("impact" if calme else "priorite",0))
		var libelle: String=("%d en aval"%nb) if calme else ("Siège" if d.attaque!="" else "Occupation")
		if not calme and nb>0:
			libelle="%d à reconnecter"%nb
		v.mot(r.position+Vector2(263,27),libelle,14,teinte,v.gras,true)
		v.zone(r,cle)
	if not calme and ids.size()<=2 and isoles>0:
		v.filet(Vector2(40,424),341)
		v.mot(Vector2(41,446),"SOUTIEN LOCAL SUSPENDU",12,AMBRE,v.gras)
		var noms:=PackedStringArray()
		for id in coupes.slice(0,4):
			noms.append(a.site(id).nom)
		v.mot(Vector2(41,468),v.jeu.armees.court(v,", ".join(noms),337,15),15,v.IVOIRE,v.texte)
		v.mot(Vector2(41,492),"Fort isolé au début du siège    ·    −2 jours",14,v.PALE,v.texte)
	if pages==1 and not calme and c.lieux[ids[0]].priorite>0 and a.missions.active(v.jeu).is_empty() and v.jeu.troupes.has(v.jeu.choix) and a.site(ids[0]).genre!="chef":
		v.bouton(Rect2(40,519,342,39),"p180:secourir","Préparer la réouverture",true,15)
		return
	v.mot(Vector2(41,544),"Points clés" if calme else "Priorité aux coupures",14,OR,v.gras)
	if pages>1:
		v.bouton(Rect2(256,520,126,35),"p180:frontsuite","%d / %d    ›"%[page+1,pages],false,14)

func segment(v,p: Vector2,q: Vector2,couleur: Color,rompu: bool):
	if not Rect2(p,q-p).abs().grow(5).intersects(Rect2(0,73,1600,827)):
		return
	v.draw_line(p,q,Color("142332de"),5.5,true)
	if rompu:
		v.draw_dashed_line(p,q,couleur,2.7,7)
	else:
		v.draw_line(p,q,couleur,2.6,true)
	var dir:=p.direction_to(q)
	var centre: Vector2=(p+q)*.5
	if p.distance_to(q)>52:
		for s in [-1,1]:
			var extremite: Vector2=centre+dir.orthogonal()*5*s
			if rompu:
				v.draw_line(extremite+dir*5,centre-dir*5-dir.orthogonal()*5*s,ENCRE,5,true)
				v.draw_line(extremite+dir*5,centre-dir*5-dir.orthogonal()*5*s,couleur,2.6,true)
			else:
				v.draw_line(centre+dir*4,extremite-dir*4,couleur,3,true)

func tracer(v,a,c):
	if not c.has("lieux"):
		return
	var t=v.jeu.terrain
	var id: String=a.choix
	var d: Dictionary=c.lieux.get(id,{})
	if id!="" and d.get("relie",false):
		var ids: Array=d.get("ligne",[])
		for i in range(1,ids.size()):
			segment(v,t.ecran(a.site(ids[i-1]).p),t.ecran(a.site(ids[i]).p),VERT,false)
	if id=="" and not a.administratif and not a.missions.ouvert:
		return
	for paire in a.segments:
		var gauche: Dictionary=c.lieux.get(paire[0].id,{})
		var droite: Dictionary=c.lieux.get(paire[1].id,{})
		if not gauche.get("front",false) and not droite.get("front",false):
			continue
		var g: bool=gauche.get("occupe",false) or gauche.get("attaque","")!=""
		var h: bool=droite.get("occupe",false) or droite.get("attaque","")!=""
		if g!=h:
			segment(v,t.ecran(paire[0].p),t.ecran(paire[1].p),ROUGE,true)

func signaler(v,p: Vector2,d: Dictionary,taille: float):
	if d.get("relie",true) or d.get("occupe",false) or d.get("attaque","")!="":
		return
	var rayon:=maxf(12.,taille*.61)
	for i in 6:
		v.draw_arc(p,rayon,i*PI/3.,i*PI/3.+.76,10,ENCRE,4,true)
		v.draw_arc(p,rayon,i*PI/3.,i*PI/3.+.76,10,AMBRE,2.2,true)
