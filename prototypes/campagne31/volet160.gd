extends RefCounted

# Toutes les mesures sont dans le repère logique 1600 × 900 de la campagne.
const CADRE := Rect2(18,92,448,788)
const CONSEIL := ["Trésor","Provinces","Dépôts","Commerce","Escadres","Régiments","Diplomatie","Colonies"]
const ARMEE := ["Régiments","Officiers","Transferts","Recruter","Réserves","Missions","Doctrines"]
var affiche:=false
var grand:=false
var infos: Dictionary={}
var pointe:=Vector2.ZERO
var debut:=0
var cle:=""
var jour:=-1
var actualiser:=false

func mouvement(v,e):
	pointe=e.position
	var k: String=v.cible(pointe)
	if k!=cle:
		cle=k
		affiche=false
		debut=Time.get_ticks_msec()
		v.queue_redraw()

func barre(v,armee: bool):
	var d: Dictionary=v.dossier
	var etat=v.etat150
	v.boite(CADRE,Color("0a1e28"),v.CUIVRE,7,true)
	v.draw_rect(CADRE.grow(-5),v.TRAIT,false,1)
	var pays: String=v.jeu.campagne.pays
	if armee and etat.onglet==7 and d.has("insigne"):
		var u: Dictionary=v.jeu.troupes.get(etat.chef,{})
		var rangs: Array=u.get("rangs",[])
		var plan: Dictionary=v.jeu.armees.planches.get(rangs[int(d.unite)] if int(d.unite)<rangs.size() else "",{})
		v.draw_circle(Vector2(62,135),31,v.CUIVRE)
		v.draw_circle(Vector2(62,135),29,Color("263e44"))
		if plan.get("drapeau"):
			v.draw_texture_rect(plan.drapeau,Rect2(41,116,45,33),false)
		else:
			v.draw_texture_rect(v.blason(),Rect2(49,115,26,32),false)
		for i in int(d.insigne):
			v.mot(Vector2(47+10*i,159),"›",18,v.OR,v.gras)
	elif armee and v.jeu.troupes.has(etat.chef):
		var u: Dictionary=v.jeu.troupes[etat.chef]
		v.portraits.dessiner(v,str(u.nom),pays,Vector2(62,135),31.,0,false)
	else:
		v.draw_texture_rect(v.blason() if pays=="fra" else v.jeu.depart.blason(v.gravure,pays),Rect2(37,107,46,54),false)
	v.mot(Vector2(102,124),"LIVRET DE SERVICE" if armee and etat.onglet==7 else "ÉTAT-MAJOR" if armee else "COURONNE",13,v.OR,v.gras)
	var nom: String=d.get("titre","Consultation…")
	v.mot(Vector2(101,153),v.abrege(nom,234,22,v.titre),22,v.IVOIRE,v.titre)
	v.zone(Rect2(100,129,230,30),"titre160")
	infos.titre160=nom
	for i in 3:
		v.bouton(Rect2(337+i*38,111,34,36),["aide","grand","retour"][i],["?","⤢","×"][i],v.aide_locale and i==0,19)
	infos.grand="Agrandir le registre   ·   F11"
	infos.retour="Fermer et revenir à la carte   ·   Échap"
	infos.aide="Conseil pour cette rubrique"
	var lib: Array=ARMEE.duplicate() if armee else CONSEIL.duplicate()
	if armee:
		lib.append("Couronne")
	elif v.strategie:
		lib[1]="Décisions"
		lib[2]="Intendance"
		lib[3]="Marchés"
	for i in 8:
		var k: String=("cabinet" if i==7 else "section:"+str(i)) if armee else "onglet:"+str(111+i)
		v.bouton(Rect2(33+106*(i%4),175+35*floori(i/4.),103,31),k,lib[i],(i==etat.onglet and i!=7) if armee else i==v.volet-111,14)
		infos[k]=lib[i]+"   ·   ←  →  Changer de rubrique"
	if armee:
		v.bouton(Rect2(33,251,40,32),"precedent","‹",false,20)
		v.bouton(Rect2(77,251,40,32),"suivant","›",false,20)
		infos.precedent="Armée précédente"
		infos.suivant="Armée suivante"
		v.bouton(Rect2(122,251,117,32),"situer","Localiser",false,14)
		if etat.onglet==0:
			v.bouton(Rect2(244,251,207,32),"section:7","Livret du régiment  ›",false,14)
			infos["section:7"]="Carrière, distinctions et priorité des renforts du régiment sélectionné"
		elif etat.onglet==7:
			v.bouton(Rect2(244,251,207,32),"unite","Régiment suivant  ›" if d.get("suivante",0)!=d.get("unite",0) else "Régiment unique",false,14)
		elif etat.onglet==3:
			v.bouton(Rect2(244,251,100,32),"atelier150","Atelier",false,14)
			if int(d.get("pages",0))>1:
				v.bouton(Rect2(349,251,102,32),"types","Levées %d/%d"%[etat.page+1,int(d.pages)],false,14)
		elif etat.onglet==2 and d.has("suivante") and d.suivante!=d.unite:
			v.bouton(Rect2(244,251,207,32),"unite","Régiment suivant  ›",false,14)
		else:
			v.bouton(Rect2(244,251,207,32),"revue160","Revue complète   ·   I",false,14)
	else:
		v.bouton(Rect2(33,251,134,32),"commandement","État-major  ·  F10",false,14)
		if v.volet in [112,113,114]:
			v.bouton(Rect2(172,251,143,32),"niveau",("Provinces" if v.volet==112 else "Dépôts" if v.volet==113 else "Échanges") if v.strategie else "Synthèse",false,14)
		else:
			v.bouton(Rect2(172,251,143,32),"conseil160","Grand conseil",false,14)
		if d.get("points",[]).size()+d.get("routes",[]).size()>0:
			v.bouton(Rect2(320,251,131,32),"carte","Sur la carte",v.carte_locale,14)
		else:
			v.bouton(Rect2(320,251,131,32),"archives160","Registres  ·  F7",false,14)

func dessiner(v):
	infos.clear()
	var d: Dictionary=v.dossier
	var armee: bool=v.etat150.actif
	barre(v,armee)
	var accent:=Color(v.TEINTES[v.volet-111])
	if d.is_empty():
		v.mot(Vector2(240,400),"Lecture des registres…",19,v.OR,v.titre,true)
		return
	for i in mini(4,d.get("indicateurs",[]).size()):
		var t: Dictionary=d.indicateurs[i]
		var x:=34+i*106
		v.mot(Vector2(x,306),v.abrege(str(t.nom).to_upper(),101,12,v.gras),12,v.PALE,v.gras)
		v.mot(Vector2(x,330),v.abrege(str(t.valeur),101,18,v.titre),18,v.IVOIRE,v.titre)
		v.zone(Rect2(x,287,104,47),"chiffre"+str(i))
		infos["chiffre"+str(i)]=str(t.nom)+"   ·   "+str(t.valeur)
	var lignes: Array=d.get("lignes",[])
	var selection: String=""
	for i in range(v.feuille*6,mini(lignes.size(),v.feuille*6+6)):
		var l: Dictionary=lignes[i]
		var y:=342+(i%6)*34
		var r:=Rect2(33,y,418,32)
		var actif: bool=str(l.id)==d.id
		var k:="ligne:"+str(l.id)
		v.boite(r,Color("24454c") if actif else v.MER if v.jeu.survol==k else Color("112c35"),accent if actif else v.TRAIT,3)
		if actif:
			selection=l.nom
			v.draw_rect(Rect2(33,y,3,32),accent)
		v.mot(Vector2(44,y+22),v.abrege(l.nom,163,16,v.titre),16,v.IVOIRE,v.titre)
		v.mot(Vector2(213,y+21),v.abrege(l.texte,228,14,v.texte),14,v.PALE,v.texte)
		v.zone(r,k)
		infos[k]=l.nom+"\n"+l.texte
	var bas:=342+34*mini(6,lignes.size())
	if v.derniere()>0:
		v.bouton(Rect2(33,bas+2,62,27),"avant","‹",false,18)
		v.bouton(Rect2(389,bas+2,62,27),"suite","›",false,18)
		v.mot(Vector2(242,bas+21),"%d / %d    ·    %d entrées"%[v.feuille+1,v.derniere()+1,lignes.size()],14,v.PALE,v.gras,true)
		bas+=32
	var corps: Array=d.get("corps",[])
	if armee and corps.size()>0:
		var largeur:=422./corps.size()
		for i in corps.size():
			var c: Dictionary=corps[i]
			var k:="cible:"+str(i)
			var r:=Rect2(33+i*largeur,bas+4,largeur-4,43)
			v.boite(r,Color("27504d") if v.jeu.survol==k else Color("172f3b"),v.OR if v.etat150.glisse else v.TRAIT,3)
			v.mot(r.position+Vector2(7,16),("CHEF" if i==0 else "CORPS "+str(i))+"  ·  "+str(int(c.effectif)),12,v.OR,v.gras)
			v.mot(r.position+Vector2(7,35),v.abrege(c.nom,int(largeur)-17,15,v.titre),15,v.IVOIRE,v.titre)
			v.zone(r,k)
			infos[k]="Glissez un régiment ici pour le confier à "+c.nom+"."
		bas+=50
	var ordres: Array=d.get("actions",[])
	var haut:=828-44*mini(4,ordres.size())
	var detail: String=d.get("detail","")
	if armee and v.etat150.onglet==2 and v.jeu.troupes.has(int(d.id)) and haut-bas>=155:
		var a: Dictionary=v.jeu.troupes[int(d.id)]
		var b: Dictionary=v.jeu.troupes.get(v.etat150.chef,{})
		for i in 2:
			var u: Dictionary=b if i==0 else a
			if u.is_empty():
				continue
			var r:=Rect2(33+212*i,bas+5,206,68)
			v.boite(r,Color("16343e"),v.TRAIT,4)
			v.mot(r.position+Vector2(10,23),v.abrege(u.nom,182,17,v.titre),17,v.OR,v.titre)
			v.mot(r.position+Vector2(10,47),"%d h  ·  %d rég.  ·  %d j"%[int(u.hommes),int(u.regiments),int(u.vivres)],14,v.IVOIRE,v.texte)
			if i==1:
				v.zone(r,"comparer160")
				infos.comparer160="Sélectionner et situer "+u.nom
		bas+=78
	if v.synthese() and haut-bas>=118 and (d.has("parts") or d.has("jours")):
		var x:=35.
		v.draw_rect(Rect2(x,bas+9,414,10),v.TRAIT)
		if d.has("parts"):
			var couleurs: Dictionary={"fra":"649ee0","ang":"d4776b","esp":"edc065","por":"6db498","hol":"d58c48","sue":"9a8cce","dan":"b75c88"}
			for t in d.parts:
				var w:=4.14*float(t.part)
				if w>1.:
					v.draw_rect(Rect2(x,bas+9,w-1,10),Color(couleurs.get(t.pays,"819da3")))
					v.zone(Rect2(x,bas+5,w,18),"part_"+str(t.pays))
					infos["part_"+str(t.pays)]=str(t.nom)+"   ·   "+str(t.part)+" % du marché"
				x+=w
		else:
			v.draw_rect(Rect2(x,bas+9,414.*clampf(float(d.jours)/35.,0.,1.),10),Color(["84cda4","e0c975","e29d60","eb7567","c483a1"][int(d.niveau)]))
		bas+=24
	if not selection.is_empty() and haut-bas>82:
		v.mot(Vector2(36,bas+22),v.abrege(selection,406,18,v.titre),18,accent,v.titre)
		bas+=26
	var place:=maxi(1,floori((haut-bas-4)/22.))
	v.bloc(Vector2(36,bas+19),detail,410,15,v.IVOIRE,place)
	v.zone(Rect2(33,bas,418,haut-bas),"detail160")
	infos.detail160=detail
	for i in mini(4,ordres.size()):
		var a: Dictionary=ordres[i]
		var k:="acte:"+str(a.id)
		var actif: bool=v.signature==str(a.id)
		var y:=haut+i*44
		var r:=Rect2(33,y,418,40)
		v.boite(r,accent if actif else v.MER if v.jeu.survol==k else Color("183742"),accent if actif else v.TRAIT,4)
		v.mot(Vector2(44,y+25),"Signer l’ordre" if actif else v.abrege(a.nom,178,15,v.gras),15,v.NUIT if actif else v.OR,v.gras)
		v.mot(Vector2(228,y+25),v.abrege(a.texte,212,14,v.texte),14,v.NUIT if actif else v.IVOIRE,v.texte)
		v.zone(r,k)
		infos[k]=a.nom+"\n"+a.texte
	var info: String=d.get("message","")
	if info.is_empty():
		info="Survolez les détails   ·   F11 pour agrandir"
	if v.signature!="":
		info="Confirmez l’ordre ou annulez avec Échap."
	if v.attente:
		info="Actualisation…"
	v.mot(Vector2(36,856),v.abrege(info,410,14,v.gras),14,v.OR if v.signature!="" else v.PALE,v.gras)
	v.zone(Rect2(33,830,418,37),"etat160")
	infos.etat160=info
	if v.etat150.glisse:
		v.draw_line(v.etat150.origine,v.etat150.curseur,v.OR,2,true)
		v.draw_circle(v.etat150.curseur,5,v.OR)
	elif v.aide_locale:
		bulle(v,"Glissez un régiment sur un corps. Sélectionnez un ordre, puis signez-le. F10 ouvre l’état-major." if armee else v.CONSEILS[v.volet-111],185)
	elif cle!="" and cle==v.jeu.survol and Time.get_ticks_msec()-debut>450:
		bulle(v,infos.get(cle,""),pointe.y)

func bulle(v,s: String,y: float):
	if s.is_empty():
		return
	var n:=0
	for ligne in s.split("\n"):
		n+=1+floori(v.texte.get_string_size(ligne,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x/356.)
	var h:=mini(16,n+1)*22+19
	var top:=clampf(y-20,93,876-h)
	v.boite(Rect2(477,top,414,h),Color("0c212cfb"),v.CUIVRE,5,true)
	v.bloc(Vector2(492,top+25),s,384,15,v.IVOIRE,mini(16,n+1))

func reseau(v,d: Dictionary):
	var j=v.jeu
	for t in d.get("routes",[]):
		if j.villes.has(t.de) and j.villes.has(t.vers):
			var a: Vector2=j.terrain.ecran(j.villes[t.de].p)
			var b: Vector2=j.terrain.ecran(j.villes[t.vers].p)
			v.draw_line(a,b,Color("0d202998"),3.5,true)
			v.draw_dashed_line(a,b,v.OR,2,7)
	for t in d.get("points",[]):
		if j.villes.has(t.ville):
			var p: Vector2=j.terrain.ecran(j.villes[t.ville].p)
			v.draw_arc(p,12+10*clampf(float(t.valeur),0.,1.),0,TAU,40,Color("75efe1"),3,true)
