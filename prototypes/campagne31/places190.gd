extends RefCounted

const ROUGE:=Color("ffab83")
const BLEU:=Color("92d7d1")
const VERMILLON:=Color("9b4334")
const ENCRE:=Color("102834")
const OR:=Color("ecc581")
var voisins:=false
var profil:=false
var confirmation:=false
const ROMAIN:=["","I","II","III"]
var page:=0
var tranche:=0
var dernier:=""

func reception(j,r):
	if r.has("lieux"):
		voisins=false
		page=0
		tranche=0
		dernier=""
	if not j.coop.is_empty():
		return
	if r.has("message190"):
		j.annoncer(r.message190)
	var avis: String=r.get("controle190",{}).get("nouvelle","")
	if avis!="" and avis!=dernier and not r.has("lieux") and not r.has("message190"):
		j.annoncer(avis,6)
	if r.has("controle190"):
		dernier=avis

func agir(j,a,k: String):
	if k=="voisins":
		voisins=not voisins
		profil=false
		confirmation=false
	elif k=="profil":
		profil=not profil
		voisins=false
		confirmation=false
	elif k=="ameliorer":
		confirmation=true
	elif k=="annuler":
		confirmation=false
	elif k=="confirmer" and confirmation and a.lieux.has(a.choix) and j.pont.pret and not j.campagne.arret:
		confirmation=false
		j.pont.ajouter({"type":"controle190","id":a.choix,"action":"ameliorer"})
	elif k=="provinces":
		tranche+=1
	elif k=="suivant":
		page+=1
	elif k in ["renforcer","retirer"] and a.lieux.has(a.choix) and j.pont.pret and not j.campagne.arret:
		j.pont.ajouter({"type":"controle190","id":a.choix,"action":k})

func etat(d: Dictionary) -> String:
	if d.get("attaque","")!="":
		return "Siège" if d.fort else "Prise en cours"
	if d.occupe:
		return "Occupé"
	if d.fort:
		return "Renforcé" if d.renfort else "Place forte"
	return "Libre"

func fanion(v,p: Vector2,d: Dictionary,taille: float):
	if d.is_empty():
		return
	var attaque: bool=d.attaque!=""
	if not (attaque or d.occupe or d.fort):
		return
	var q:=p+Vector2(taille*.44,-taille*.44)
	var bord:=ROUGE if attaque or d.occupe else (BLEU if d.renfort else OR)
	var ecusson:=PackedVector2Array([q+Vector2(-9,-9),q+Vector2(9,-9),q+Vector2(9,4),q+Vector2(0,11),q+Vector2(-9,4),q+Vector2(-9,-9)])
	v.draw_colored_polygon(ecusson,VERMILLON if attaque or d.occupe else ENCRE)
	v.draw_polyline(ecusson,bord,1.6,true)
	if attaque or d.occupe:
		v.mot(q+Vector2(0,5),"!" if attaque else "×",15,Color.WHITE,v.gras,true)
	else:
		v.draw_rect(Rect2(q+Vector2(-5,-2),Vector2(10,7)),bord)
		for x in [-5,-1,3]:
			v.draw_rect(Rect2(q+Vector2(x,-5),Vector2(2,4)),bord)
		v.draw_rect(Rect2(q+Vector2(-1,1),Vector2(2,4)),ENCRE)
	if d.fort and taille>25 and not attaque:
		var niveau:=int(d.get("niveau",1))
		for i in niveau:
			v.draw_circle(q+Vector2((i-(niveau-1)*.5)*5,13),2.6,ENCRE)
			v.draw_circle(q+Vector2((i-(niveau-1)*.5)*5,13),1.6,bord)
	if attaque:
		v.draw_arc(p,taille*.52,-PI/2,1.5*PI,40,ENCRE,4,true)
		v.draw_arc(p,taille*.52,-PI/2,TAU*clampf(float(d.jours)/maxf(d.duree,1),0,1)-PI/2,40,ROUGE,3,true)

func raccourci(v,a,c):
	var liste:=[]
	var reserves:=[]
	for id in c.lieux:
		if not a.lieux.has(id) or (a.secteur!="" and a.lieux[id].region!=a.secteur):
			continue
		var d: Dictionary=c.lieux[id]
		if d.attaque!="":
			liste.push_front(id)
		elif d.occupe:
			liste.append(id)
		elif d.fort:
			reserves.append(id)
	liste.append_array(reserves)
	if liste.is_empty():
		return
	var pages:=ceili(liste.size()/2.)
	page=page%pages
	v.mot(Vector2(41,468),"PLACES ET ALERTES    ·    "+str(page+1)+" / "+str(pages),12,OR,v.gras)
	v.bouton(Rect2(286,446,96,30),"p180:suivant","Suite   ›",false,14)
	for k in mini(2,liste.size()-2*page):
		var id: String=liste[2*page+k]
		var d: Dictionary=c.lieux[id]
		var r:=Rect2(40,483+38*k,342,34)
		v.boite(r,v.MER if v.jeu.survol=="p180:voir/"+id else ENCRE,v.TRAIT,4)
		var couleur:=ROUGE if d.attaque!="" or d.occupe else (BLEU if d.renfort else OR)
		v.mot(r.position+Vector2(9,23),v.jeu.armees.court(v,a.lieux[id].nom,160,16,v.titre),16,v.IVOIRE,v.titre)
		v.mot(r.position+Vector2(175,22),etat(d)+("  "+str(int(d.jours))+"/"+str(int(d.duree))+" j" if d.attaque!="" else ""),14,couleur,v.gras)
		v.zone(r,"p180:voir/"+id)

func grille(v,a,c,y: int,mission:=false,selection:=""):
	var i:=0
	for k in a.REGIONS:
		var d: Dictionary=c.regions.get(k,{})
		var r:=Rect2(39+116*(i%3),y+33*floori(i/3.),111,30)
		var cle: String=("m200:" if mission else "p180:")+k
		var actif: bool=selection==k
		var alerte: bool=d.get("conteste",false)
		var fond: Color=OR if actif else (v.MER if v.jeu.survol==cle else (Color("66332a") if alerte else ENCRE))
		v.boite(r,fond,OR if actif else v.TRAIT,4)
		v.draw_rect(Rect2(r.position,Vector2(4,30)),ROUGE if alerte else Color(a.TEINTES[k]))
		v.mot(r.get_center()+Vector2(2,5),"Auvergne" if k=="auvergne" else a.REGIONS[k],13,ENCRE if actif else (ROUGE if alerte else v.IVOIRE),v.gras,true)
		v.zone(r,cle)
		i+=1

func resume(v,a,c):
	var k: String=a.secteur
	v.mot(Vector2(40,201),"ATLAS DU ROYAUME    /    1607",13,OR,v.gras)
	if k=="":
		v.mot(Vector2(40,236),"%d régions    ·    %d provinces"%[a.REGIONS.size(),a.provinces.size()],23,v.IVOIRE,v.titre)
		v.mot(Vector2(41,259),"%d lieux    ·    %d liaisons    ·    %d/3 réserves"%[a.lieux.size(),a.axes.size(),c.renforts],14,v.PALE,v.texte)
		grille(v,a,c,273)
	else:
		var d: Dictionary=c.regions[k]
		v.mot(Vector2(40,236),v.jeu.armees.court(v,a.REGIONS[k],221,23,v.titre),23,v.IVOIRE,v.titre)
		v.bouton(Rect2(265,213,117,29),"p180:royaume","‹   Royaume",false,13)
		v.mot(Vector2(41,261),"%s  %d %%  ·  %s"%[d.nation,d.part,("%d sièges  −%d or/m"%[d.sieges,d.perte]) if d.sieges or d.perte else "Stable"],14,ROUGE if d.conteste else v.PALE,v.gras)
		var noms: Array=a.groupes[k]
		var nb:=ceili(noms.size()/5.)
		tranche=tranche%nb
		if nb>1:
			v.bouton(Rect2(297,246,85,24),"p180:provinces","%d / %d   ›"%[tranche+1,nb],false,13)
		var debut: int=tranche*5
		for i in mini(5,noms.size()-debut):
			var nom: String=noms[debut+i]
			var p: Dictionary=c.provinces[nom]
			var r:=Rect2(40,272+i*33,342,30)
			var id: String=a.provinces[nom][0]
			for lieu in a.provinces[nom]:
				if c.lieux[lieu].fort:
					id=lieu
					break
			var cle: String="p180:voir/"+id
			v.boite(r,v.MER if v.jeu.survol==cle else ENCRE,v.TRAIT,4)
			v.mot(r.position+Vector2(8,20),v.jeu.armees.court(v,nom,150,14,v.gras),14,ROUGE if p.conteste else v.IVOIRE,v.gras)
			v.mot(r.position+Vector2(164,20),("%s · %d isolés"%[p.phase,p.isoles]) if p.get("isoles",0)>0 else (p.phase if p.conteste and p.has("phase") else p.economie+" · "+p.militaire),13,ROUGE if p.conteste else BLEU,v.texte)
			v.zone(r,cle)
	raccourci(v,a,c)

func fiche(v,a,n,c):
	var j=v.jeu
	var d: Dictionary=c.lieux[n.id]
	var prov: Dictionary=c.provinces[n.province]
	var attaque: bool=d.attaque!=""
	var alerte: bool=attaque or d.occupe
	var couleur:=ROUGE if alerte else BLEU
	v.mot(Vector2(41,201),a.REGIONS[n.region].to_upper()+"   /   "+a.TYPES[n.genre].to_upper(),13,Color(a.TEINTES[n.region]),v.gras)
	v.mot(Vector2(40,239),j.armees.court(v,n.nom,335,25,v.titre),25,v.IVOIRE,v.titre)
	v.mot(Vector2(41,264),n.province+"   ·   "+n.bien,15,v.PALE,v.texte)
	v.filet(Vector2(40,277),341)
	var niveau:=int(d.get("niveau",0))
	var titre: String=("Garnison de " if attaque else etat(d)+"   ·   ")+d.get("nation",str(d.pays).to_upper())
	if d.fort:
		titre+="   ·   "+ROMAIN[niveau]
	v.mot(Vector2(41,301),j.armees.court(v,titre,338,17,v.gras),17,couleur,v.gras)
	if attaque:
		var phrase: String="%s   ·   %d / %d jours"%[d.get("assaillant",str(d.attaque).to_upper()),d.jours,d.duree]
		v.mot(Vector2(41,324),j.armees.court(v,phrase,336,15),15,v.IVOIRE,v.texte)
		v.draw_rect(Rect2(41,333,338,5),Color("493733"))
		v.draw_rect(Rect2(41,333,338*clampf(float(d.jours)/maxf(1,d.duree),0,1),5),ROUGE)
	else:
		var statut: String="Occupation au contact   ·   2 jours"
		if d.fort:
			statut="Garnison de %d hommes   ·   siège de %d jours"%[d.garnison,d.duree]
		elif n.genre=="pont":
			statut="Pont tenu   ·   +0,10 jour de vivres à %d km"%prov.rayon if d.get("relie",false) else "Passage sans soutien français"
		elif n.genre=="chef":
			statut="Ville principale   ·   siège de campagne"
		v.mot(Vector2(41,327),statut,15,v.IVOIRE,v.texte)
	var situation: String=("Province "+str(prov.get("phase","Sûre")).to_lower())+"   ·   "+str(prov.pays).to_upper()+" "+str(roundi(prov.part))+" %"
	if prov.perte>0:
		situation+="   ·   −%d or/m"%prov.perte
	v.mot(Vector2(41,360),situation,14,ROUGE if prov.conteste else v.PALE,v.gras)
	if profil:
		v.mot(Vector2(41,387),prov.economie+"   ·   "+prov.militaire,16,OR,v.gras)
		v.mot(Vector2(41,411),prov.effet,15,v.IVOIRE,v.texte)
		v.mot(Vector2(41,434),"Les bourgs amis fournissent aussi des vivres." if prov.militaire=="Milices" else "Rayon de soutien des forts et passages amis.",14,v.PALE,v.texte)
	elif voisins:
		a.liaisons(v,n,379)
	elif confirmation and d.fort and d.cout>0 and not attaque:
		v.mot(Vector2(41,386),"Travaux permanents   ·   +100 hommes, +4 jours",14,OR,v.gras)
		v.bouton(Rect2(40,399,107,38),"p180:annuler","Annuler",false,14)
		v.bouton(Rect2(154,399,228,38),"p180:confirmer","Niveau "+ROMAIN[niveau+1]+"   ·   %d or"%d.cout,true,15)
	else:
		var info: String="Centre de ravitaillement"
		if d.get("priorite",0)>0:
			info="Reprise   ·   %d lieux à reconnecter"%d.priorite
		elif alerte:
			info="Ligne coupée   ·   %d isolés dans la province"%prov.get("isoles",0)
		elif d.get("relie",false):
			info="Vivres via "+str(d.source)
			if d.get("impact",0)>0:
				info+="   ·   %d en aval"%d.impact
		elif n.genre!="chef":
			info="Isolé   ·   soutien local suspendu"
			if d.fort:
				info+="   ·   −2 j"
		v.mot(Vector2(41,384),j.armees.court(v,info,338,14,v.gras),14,ROUGE if alerte or not d.get("relie",true) else BLEU,v.gras)
		if d.fort and not attaque and d.pays==j.campagne.pays:
			v.bouton(Rect2(40,397,168,39),"p180:retirer" if d.renfort else "p180:renforcer","Retirer la réserve" if d.renfort else "Réserve   ·   10 or",false,14)
			if d.cout>0:
				v.bouton(Rect2(214,397,168,39),"p180:ameliorer","Fort "+ROMAIN[niveau+1]+"   ·   %d or"%d.cout,true,15)
			else:
				v.mot(Vector2(239,422),"Niveau maximal",15,BLEU,v.gras)
		else:
			var msg: String="Armée à l’arrêt   ·   rayon de 4 km"
			if n.genre=="chef":
				msg="Siège de campagne   ·   sélectionnez la ville." if attaque else "Sélectionnez la ville sur la carte."
			elif attaque:
				msg="Garnison   ·   %d hommes   ·   Envoyez du secours"%d.garnison if d.fort else "Éloignez l’ennemi pour interrompre la prise."
			elif d.occupe and d.pays!=j.campagne.pays:
				msg="Reprenez le lieu avec une armée sur place."
			elif n.genre=="pont":
				msg="Armée ennemie   ·   −0,35 jour de vivres/j"
			v.mot(Vector2(41,421),j.armees.court(v,msg,338,14),14,OR,v.texte)
	var u: Dictionary=j.troupes.get(j.choix,{})
	if not u.is_empty():
		var distance: float=j.terrain.vec(u.km).distance_to(n.km)
		v.mot(Vector2(41,471),j.armees.court(v,str(u.nom)+"   ·   "+("%.1f km à vol d’oiseau"%distance).replace(".",","),334,15),15,v.PALE,v.texte)
	v.bouton(Rect2(40,484,80,29),"p180:voisins","Défense" if voisins else "Voisins",voisins,14)
	v.bouton(Rect2(124,484,86,29),"p180:profil","Défense" if profil else "Province",profil,14)
	v.bouton(Rect2(214,484,67,29),"p180:ligne","Ligne" if d.get("relie",false) else "Centrer",false,13)
	v.bouton(Rect2(285,484,97,29),"p180:local","Approcher",false,14)
	if not u.is_empty():
		v.bouton(Rect2(40,521,342,38),"p180:ordre","Préparer la marche",true,15)
