extends RefCounted

const ROUGE:=Color("ffab83")
const BLEU:=Color("92d7d1")
const VERMILLON:=Color("9b4334")
const ENCRE:=Color("102834")
const OR:=Color("ecc581")
var voisins:=false
var page:=0
var dernier:=""

func reception(j,r):
	if r.has("lieux"):
		voisins=false
		page=0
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
	if attaque:
		v.draw_arc(p,taille*.52,-PI/2,1.5*PI,40,ENCRE,4,true)
		v.draw_arc(p,taille*.52,-PI/2,TAU*clampf(float(d.jours)/maxf(d.duree,1),0,1)-PI/2,40,ROUGE,3,true)

func raccourci(v,a,c):
	var liste:=[]
	var reserves:=[]
	for id in c.lieux:
		if not a.lieux.has(id):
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

func resume(v,a,c):
	v.mot(Vector2(40,201),"CONTRÔLE TERRITORIAL    /    1607",13,OR,v.gras)
	v.mot(Vector2(40,238),"Marches du royaume",25,v.IVOIRE,v.titre)
	v.mot(Vector2(41,263),"23 provinces   ·   138 lieux   ·   "+str(int(c.get("renforts",0)))+"/3 renforts",15,v.PALE,v.texte)
	var i:=0
	for k in a.REGIONS:
		var d: Dictionary=c.regions[k]
		var r:=Rect2(39,278+54*i,343,49)
		v.boite(r,v.MER if v.jeu.survol=="p180:"+k else ENCRE,v.TRAIT,4)
		v.draw_rect(Rect2(r.position,Vector2(4,49)),Color(a.TEINTES[k]))
		v.mot(r.position+Vector2(13,22),a.REGIONS[k],18,v.IVOIRE,v.titre)
		var couleur:=ROUGE if d.conteste else BLEU
		v.mot(r.position+Vector2(164,21),("Disputée · "+str(d.pays).to_upper() if d.conteste else str(d.pays).to_upper())+"  "+str(roundi(d.part))+" %",14,couleur,v.gras)
		var info: String="%d lieu%s occupé%s   ·   %d siège%s   ·   −%d or/mois"%[d.occupes,"" if d.occupes==1 else "x","" if d.occupes==1 else "s",d.sieges,"" if d.sieges==1 else "s",d.perte]
		if d.occupes==0 and d.sieges==0:
			info="Aucun siège   ·   recettes intactes"
		v.mot(r.position+Vector2(13,40),info,13,v.PALE,v.texte)
		v.zone(r,"p180:"+k)
		i+=1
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
	var titre: String=("Garnison de " if attaque else etat(d)+"   ·   ")+d.get("nation",str(d.pays).to_upper())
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
			statut="Pont tenu   ·   +0,10 jour de vivres à 8 km"
		elif n.genre=="chef":
			statut="Ville principale   ·   siège de campagne"
		v.mot(Vector2(41,327),statut,15,v.IVOIRE,v.texte)
	var situation: String=("Province contestée" if prov.conteste else "Contrôle provincial")+"   ·   "+str(prov.pays).to_upper()+" "+str(roundi(prov.part))+" %"
	v.mot(Vector2(41,360),situation,15,ROUGE if prov.conteste else v.PALE,v.gras)
	if voisins:
		a.liaisons(v,n,379)
	else:
		var info: String="Aucune perte fiscale dans la province"
		if prov.perte>0:
			info="Perte fiscale   ·   "+str(int(prov.perte))+" or par mois"
		v.mot(Vector2(41,384),info,14,v.PALE,v.texte)
		if d.fort and not attaque and d.pays==j.campagne.pays:
			v.bouton(Rect2(40,397,342,39),"p180:retirer" if d.renfort else "p180:renforcer","Retirer les renforts   ·   sans remboursement" if d.renfort else "Renforcer   ·   +100 hommes   ·   10 or",not d.renfort,14)
		else:
			var msg: String="Armée à l’arrêt   ·   rayon de 4 km"
			if n.genre=="chef":
				msg="Sélectionnez la ville sur la carte."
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
	v.bouton(Rect2(40,484,166,29),"p180:voisins","Défense" if voisins else "Lieux voisins",voisins,14)
	v.bouton(Rect2(214,484,168,29),"p180:local","Approcher",false,14)
	if not u.is_empty():
		v.bouton(Rect2(40,521,342,38),"p180:ordre","Préparer la marche",true,15)
