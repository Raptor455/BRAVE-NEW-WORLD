extends RefCounted

# L’ordre de la liste est celui de la colonne. Les filtres ne modifient
# ni les rangs de l’armée ni la simulation.
const PAGE := 8
const FAMILLES := ["Tous","À pied","À cheval","Artillerie"]
const COULEURS := ["f7d999","9bdec6","f1c376","dba3a1"]
var filtre := 0
var index := -1
var page := 0
var groupes := []
var vitesse := 0.
var paysage: Texture2D

func ouvrir():
	filtre=0
	page=0
	index=-1
	groupes.clear()

static func famille(plan: Dictionary) -> int:
	return 2 if plan.k in ["cav","lcav"] else (3 if plan.k=="art" else 1)

func entree(j,e: InputEvent) -> bool:
	var cle := ""
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_TAB:
				for k in range(1,5):
					var n := posmod(filtre+k*(-1 if e.shift_pressed else 1),4)
					if groupes.size()>n and not groupes[n].is_empty():
						cle="corps:"+str(n)
						break
			KEY_UP: cle="haut"
			KEY_DOWN: cle="bas"
			KEY_PAGEUP: cle="moins"
			KEY_PAGEDOWN: cle="plus"
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: cle=j.vue.cible(e.position)
			MOUSE_BUTTON_WHEEL_UP: cle="moins"
			MOUSE_BUTTON_WHEEL_DOWN: cle="plus"
	if cle.begins_with("corps:"):
		var groupe := cle.get_slice(":",1).to_int()
		if groupes.size()>groupe and not groupes[groupe].is_empty():
			filtre=groupe
			index=-1
			page=0
		return true
	if cle.begins_with("rang:"):
		index=cle.get_slice(":",1).to_int()
		return true
	if cle in ["plus","moins","haut","bas"] and groupes.size()>filtre:
		var liste: Array=groupes[filtre]
		if liste.is_empty():
			return true
		var pas := (PAGE if cle in ["plus","moins"] else 1)*(1 if cle in ["plus","bas"] else -1)
		var i := clampi(liste.find(index)+pas,0,liste.size()-1)
		index=liste[i]
		page=floori(i/float(PAGE))
		return true
	if cle=="voir_levee":
		j.fiche=false
		j.action("atelier")
		return true
	return false

func recenser(v,u: Dictionary):
	groupes=[[],[],[],[]]
	vitesse=INF
	for i in u.get("rangs",[]).size():
		var plan: Dictionary=v.jeu.armees.planches.get(u.rangs[i],{})
		if not plan.has("vitesse") or i>=u.get("effectifs",[]).size():
			continue
		groupes[0].append(i)
		groupes[famille(plan)].append(i)
		vitesse=minf(vitesse,plan.vitesse)
	if groupes[filtre].is_empty():
		filtre=0
	var liste: Array=groupes[filtre]
	if not liste.has(index):
		index=liste[0] if not liste.is_empty() else -1
	page=maxi(0,floori(liste.find(index)/float(PAGE)))

func horizon(v):
	if paysage:
		return
	var s := '<rect width="530" height="145" fill="#ebcd91"/><circle cx="408" cy="45" r="30" fill="#fff2bd"/>'
	for i in 11:
		s+='<path d="M0 %dH530" stroke="#a66539" stroke-width=".8" opacity=".19"/>'%(3+i*6)
	s+='<path d="M0 49L56 65 120 51 198 70 302 56 344 66 395 54 530 39V145H0Z" fill="#b8a570"/><path d="M0 80Q90 53 189 87T398 80Q472 65 530 78V145H0Z" fill="#86834e"/>'
	for i in 18:
		var x := i*37%530
		var h := 4+i*13%9
		s+='<path transform="translate(%d %d)" d="M-6 0L0 -%d 7 0Z" fill="#575934"/>'%[x,97-i*7%18,h+5]
	s+='<path d="M0 87Q145 108 260 93T530 97V145H0Z" fill="#b2a059"/><path d="M0 108Q120 94 250 111T530 102V136Q239 124 0 136Z" fill="#d4ad6d"/>'
	for i in 105:
		s+='<path d="M%d %dh%d" stroke="#76552c" opacity=".43"/>'%[(i*73)%530,96+(i*23)%49,4+i%13]
	paysage=v.gravure.planche("horizon",530,145,s)

func parade(v,u: Dictionary,plan: Dictionary):
	horizon(v)
	var p := Vector2(856,173)
	v.boite(Rect2(p-Vector2.ONE,Vector2(532,147)),v.NUIT,v.CUIVRE,2)
	v.draw_texture_rect(paysage,Rect2(p,Vector2(530,145)),false)
	var lieu: Dictionary=v.jeu.villes.get(u.lieu,{})
	if not lieu.is_empty() and u.route.is_empty():
		v.draw_texture_rect(v.gravure.ville(lieu),Rect2(p+Vector2(422,31),Vector2(96,65)),false,Color(1,1,.95,.84))
	var hampe := p+Vector2(42,11)
	v.draw_line(hampe,hampe+Vector2(0,110),Color("553322"),3.,true)
	v.draw_circle(hampe,4,Color("89603b"),true,-1,true)
	v.jeu.armees.pavillon(v,plan.drapeau if plan.drapeau else v.gravure.enseigne(),hampe+Vector2(0,4),86.,v.jeu.temps*.43)
	var cav := famille(plan)==2
	var nombre := 3 if cav else (2 if famille(plan)==3 else 6)
	for i in nombre:
		var pos := p+Vector2(272+(i-(nombre-1)*.5)*(106 if cav else (144 if nombre==2 else 56)),120+(i%2)*7)
		v.draw_set_transform(pos,0,Vector2(1,.21))
		v.draw_circle(Vector2.ZERO,41 if cav or nombre==2 else 22,Color("45251985"),true,-1,true)
		v.draw_set_transform(Vector2.ZERO)
		v.jeu.armees.silhouette(v,plan,0,i*2,pos,126. if cav else 119.)

func tableau(v,u: Dictionary):
	var armees=v.jeu.armees
	var liste: Array=groupes[filtre]
	for k in 4:
		var r := Rect2(211+146*k,178,139,37)
		var label: String=FAMILLES[k]+"  "+str(groupes[k].size())
		if groupes[k].is_empty():
			v.mot(r.get_center()+Vector2(0,5),label,14,Color("7d98a0"),v.gras,true)
		else:
			v.bouton(r,"corps:"+str(k),label,k==filtre,14)
	v.mot(Vector2(224,245),"RANG",12,v.OR,v.gras)
	v.mot(Vector2(325,245),"RÉGIMENT",12,v.OR,v.gras)
	v.mot(Vector2(595,245),"HOMMES",12,v.OR,v.gras)
	v.mot(Vector2(699,245),"KM / JOUR",12,v.OR,v.gras)
	for i in range(page*PAGE,mini((page+1)*PAGE,liste.size())):
		var id: int=liste[i]
		var plan: Dictionary=armees.planches[u.rangs[id]]
		var cle := "rang:"+str(id)
		var r := Rect2(211,256+i%PAGE*56,577,52)
		var actif := id==index
		var ton: Color=v.OR if actif else v.PALE
		v.boite(r,Color("284854") if actif else (v.MER if v.jeu.survol==cle else Color("142c37")),v.OR if actif else v.TRAIT,4)
		v.zone(r,cle)
		var y := r.position.y
		v.mot(Vector2(241,y+32),"%02d"%(id+1),15,ton,v.gras,true)
		armees.silhouette(v,plan,0,0,Vector2(291,y+46),57.)
		v.mot(Vector2(325,y+32),armees.court(v,plan.nom,221,17,v.titre),17,v.IVOIRE,v.titre)
		if plan.drapeau:
			armees.pavillon(v,plan.drapeau,Vector2(548,y+16),34,0)
		var val: int=u.effectifs[id]
		v.mot(Vector2(623,y+31),v.entier(val),16,v.IVOIRE,v.gras,true)
		v.draw_line(Vector2(588,y+40),Vector2(658,y+40),v.NUIT,3)
		v.draw_line(Vector2(588,y+40),Vector2(588+70*clampf(val/maxf(1.,plan.plein),0,1),y+40),Color(COULEURS[famille(plan)]),3)
		v.mot(Vector2(729,y+32),str(snappedf(plan.vitesse,.1)).trim_suffix(".0").replace(".",","),17,v.OR if plan.vitesse==vitesse else v.PALE,v.gras,true)
		if plan.vitesse==vitesse:
			v.losange(Vector2(758,y+26),v.OR,3.5)
	if index<0:
		v.mot(Vector2(231,318),"La composition est en cours de lecture.",17,v.PALE)
		return
	if mini(liste.size()-page*PAGE,PAGE)<=5:
		# Part de l’effectif et allure des trois corps, même après filtrage.
		v.boite(Rect2(211,546,577,148),Color("122a33"),v.TRAIT)
		v.mot(Vector2(228,574),"EFFECTIF DE L’ARMÉE",13,v.OR,v.gras)
		var x := 228.
		var effectif := [0,0,0,0]
		for i in range(1,4):
			for id in groupes[i]:
				effectif[i]+=int(u.effectifs[id])
			var largeur: float=542.*effectif[i]/maxf(1,u.hommes)
			if largeur>0:
				v.draw_rect(Rect2(x,589,largeur,10),Color(COULEURS[i]))
				x+=largeur
			var ancre := 231.+(i-1)*184.
			v.losange(Vector2(ancre,626),Color(COULEURS[i]),4)
			v.mot(Vector2(ancre+12,631),FAMILLES[i],15,v.PALE,v.gras)
			v.mot(Vector2(ancre+12,668),v.entier(effectif[i]),23,v.IVOIRE,v.titre)
			var part := "%.1f %%"%(100.*effectif[i]/maxf(1,u.hommes))
			v.mot(Vector2(ancre+88,668),part.replace(".",","),15,Color(COULEURS[i]),v.gras)
	var total := 0
	for id in liste:
		total+=int(u.effectifs[id])
	v.mot(Vector2(214,731),("%s hommes   ·   %d régiment"%[v.entier(total),liste.size()])+("s" if liste.size()>1 else ""),16,v.PALE,v.gras)
	if liste.size()>PAGE:
		v.bouton(Rect2(638,708,42,33),"moins","‹",false,19)
		v.mot(Vector2(711,731),"%d / %d"%[page+1,ceili(liste.size()/float(PAGE))],15,v.IVOIRE,v.gras,true)
		v.bouton(Rect2(746,708,42,33),"plus","›",false,19)
	v.losange(Vector2(218,771),v.OR,4)
	v.mot(Vector2(232,776),"Allure de base du régiment le plus lent, avant terrain et fatigue.",15,v.PALE)
	v.mot(Vector2(213,807),"Tab   ·   Filtrer les corps        ↑  ↓   ·   Parcourir les rangs",14,v.OR,v.gras)

func dessiner(v,u: Dictionary):
	recenser(v,u)
	var j=v.jeu
	v.draw_rect(Rect2(0,0,1600,900),Color("031016bc"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.ecrin(Rect2(174,48,1252,804))
	v.draw_texture_rect(v.gravure.ecu(),Rect2(207,69,62,70),false)
	var lieu: String=j.villes[u.lieu].nom if u.lieu in j.villes else "En campagne"
	if not u.route.is_empty():
		lieu="Vers "+j.villes[u.vers].nom if u.vers in j.villes else "En marche"
	v.mot(Vector2(283,92),"REVUE DES TROUPES    /    "+j.campagne.date.to_upper(),14,v.OR,v.gras)
	v.mot(Vector2(282,132),j.armees.court(v,u.nom+"    ·    "+lieu,530,29,v.titre),29,v.IVOIRE,v.titre)
	for info in [[906,"EFFECTIF",v.entier(u.hommes)],[1066,"MORAL",str(roundi(u.moral))+" / 100" if u.get("moral")!=null else "—"],[1245,"VIVRES",("%.1f j"%u.vivres).replace(".",",")]]:
		v.mot(Vector2(info[0],94),info[1],13,v.OR,v.gras,true)
		v.mot(Vector2(info[0],128),info[2],23,v.IVOIRE,v.titre,true)
	v.bouton(Rect2(1344,79,43,43),"retour_carte","×",false,23)
	v.filet(Vector2(210,153),1178)
	v.draw_line(Vector2(820,175),Vector2(820,814),v.TRAIT)
	tableau(v,u)
	if index>=0:
		var plan: Dictionary=j.armees.planches[u.rangs[index]]
		parade(v,u,plan)
		v.mot(Vector2(856,352),j.armees.court(v,plan.nom,400,23,v.titre),23,v.IVOIRE,v.titre)
		v.mot(Vector2(1335,351),"N° %02d"%(index+1),16,v.OR,v.gras,true)
		var description := "%s sur %s hommes    ·    %s km/j de base"%[v.entier(u.effectifs[index]),v.entier(plan.plein),str(snappedf(plan.vitesse,.1)).trim_suffix(".0").replace(".",",")]
		v.mot(Vector2(857,380),description,16,v.PALE)
	v.filet(Vector2(856,400),530)
	var fatigue: float=u.fatigue
	var ton: Color=Color("9bdec6") if fatigue<45 else (v.OR if fatigue<=70 else Color("ffa486"))
	v.mot(Vector2(856,432),"FATIGUE DE LA COLONNE",14,v.OR,v.gras)
	v.mot(Vector2(1340,432),"%d / 100"%roundi(fatigue),17,ton,v.gras,true)
	v.draw_rect(Rect2(856,448,530,7),v.MER)
	v.draw_rect(Rect2(856,448,530*clampf(fatigue/100.,0,1),7),ton)
	v.draw_rect(Rect2(1227,444,2,15),v.IVOIRE)
	v.mot(Vector2(856,483),"Au-delà de 70, la marche ralentit de 15 %.",16,v.PALE)
	for i in 2:
		var x := 856+270*i
		v.bouton(Rect2(x,507,260,43),"force" if i else "norm","Marche forcée" if i else "Allure normale",(u.allure=="force")==bool(i),17)
		v.mot(Vector2(x+5,581),"+25 % de vitesse, +50 % d’usure" if i else "Vitesse de référence",15,v.IVOIRE)
		v.mot(Vector2(x+5,606),"+9 de fatigue par jour sur route" if i else "+4 de fatigue par jour sur route",15,v.PALE)
	v.filet(Vector2(856,630),530)
	var repos := "Dans une place française, les hommes récupèrent jusqu’à 20 points de fatigue par jour."
	if not u.route.is_empty():
		repos="H arrête la colonne sur la carte. Elle pourra alors se reposer dès le jour suivant."
	elif u.camp=="possible":
		repos="En rase campagne, établir un camp porte le repos quotidien de 8 à 15 points dès la fin des travaux."
	elif u.camp=="travaux":
		repos="Camp en construction. Un départ mettra fin aux travaux."
	elif u.camp=="pret":
		repos="Camp établi. Repos de 15 points par jour jusqu’au départ."
	v.mot(Vector2(856,660),"HALTE ET REPOS",14,v.OR,v.gras)
	v.draw_multiline_string(v.texte,Vector2(856,692),repos,HORIZONTAL_ALIGNMENT_LEFT,525,17,3,v.IVOIRE)
	if u.camp=="possible" and u.route.is_empty():
		v.bouton(Rect2(856,757,255,54),"camp","Établir un camp   ·   1 jour")
	elif not j.partenaire:
		v.bouton(Rect2(856,757,255,54),"voir_levee","Atelier des régiments")
	v.bouton(Rect2(1123,757,263,54),"retour_carte","Retour à la carte   ·   Échap",true,16)
