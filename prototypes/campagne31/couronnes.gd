extends "res://etat_major.gd"

# Le Grand Siècle · huit dossiers, un seul ordre signé à la fois.
const NOMS := ["Trésor","Provinces","Convois","Commerce","Escadres","Régiments","Ambassades","Colonies"]
var portraits:=preload("res://portraits120.gd").new()
const TEINTES := ["ebc480","9cd3ae","e7b884","87ccca","92bfde","f0b398","e7c588","b1d398"]
const CONSEILS := [
	"Surveillez le mois où la caisse passe sous zéro. F7 permet aussi de comparer les impôts.",
	"Comparez les villes avant d’investir. La carte situe les places dont la valeur est connue.",
	"Contrôlez les réserves du dépôt et la durée du trajet avant de reprendre la marche.",
	"Les liaisons relient les marchés. Leur tracé schématique ne donne pas une distance de marche.",
	"Vérifiez les escales avec N. Un navire indisponible ne pourra pas protéger les transports.",
	"Retrouvez les formations sur la carte avec I. Consultez les pertes avant de choisir les vétérans.",
	"Une ambassade prend trois clôtures. Le conseil G permet de proposer d’autres traités.",
	"F4 puis Québec et F6 pour guider Champlain. Une pénurie freine l’arrivée des familles."
]
var etat150:=preload("res://commandement150.gd").new()
var lateral:=preload("res://volet160.gd").new()
var volet := 114
var strategie := true

func synthese() -> bool:
	return strategie and volet in [112,113,114]
var dossier := {}
var feuille := 0
var attente := false
var signature := ""
var legende := ""
var aide_locale := false
var carte_locale := false

func _ready():
	super()
	visible=false

func ouvrir(n:=0,lieu:=""):
	if attente:
		return
	lateral.grand=false
	lateral.cle=""
	lateral.actualiser=false
	etat150.depart=""
	etat150.glisse=false
	etat150.en_attente=""
	etat150.actif=false
	if not str(jeu.campagne.get("alerte130","")).is_empty():
		volet=112
		strategie=true
	if n>0:
		volet=n
		strategie=false
	jeu.annuler()
	jeu.cartes.effacer()
	jeu.glisse=false
	visible=true
	if n==-3:
		etat150.actif=true
		etat150.chef=jeu.choix
		etat150.onglet=3
		etat150.page=0
		consulter(116)
	elif n==-1:
		etat150.ouvrir(self)
	else:
		consulter(volet,lieu)

func consulter(v: int,id: String="",acte: String=""):
	if attente:
		return
	if v!=volet or id.is_empty():
		feuille=0
	signature=""
	aide_locale=false
	carte_locale=false
	volet=v
	attente=true
	jeu.pont.ajouter({"type":"couronnes120","volet":v,"strategie":synthese(),"id":id,"action":acte,"numero":dossier.get("numero",0)}.merged(etat150.question()))
	queue_redraw()

func recevoir(r: Dictionary):
	attente=false
	if not visible:
		return
	lateral.jour=floori(jeu.campagne.jour)
	dossier=r.get("dossier",{})
	if etat150.actif:
		etat150.chef=int(dossier.get("chefId",0))
		if etat150.en_attente!="":
			for a in dossier.get("actions",[]):
				if a.id==etat150.en_attente:
					signature=a.id
			etat150.en_attente=""
	if dossier.is_empty():
		visible=false
		jeu.annoncer(r.get("refus","Le conseil est interrompu."))
	if etat150.actif and jeu.troupes.has(etat150.chef) and jeu.choix!=etat150.chef:
		jeu.selection(etat150.chef,false)
	feuille=clampi(feuille,0,derniere())
	if feuille==0 and dossier.has("id"):
		var index: int=dossier.get("lignes",[]).find_custom(func(l):return str(l.id)==str(dossier.id))
		if index>5:
			feuille=floori(index/6.)
	queue_redraw()

func derniere() -> int:
	return maxi(0,ceili(dossier.get("lignes",[]).size()/6.0)-1)

func fermer160():
	visible=false
	jeu.survol=""
	etat150.depart=""
	etat150.glisse=false
	signature=""
	lateral.cle=""

func agrandir():
	lateral.grand=not lateral.grand
	lateral.cle=""
	jeu.survol=""
	signature=""
	carte_locale=false
	aide_locale=false
	if lateral.grand:
		jeu.rythme(0)
	queue_redraw()

func suivre160():
	if not visible or lateral.grand:
		return
	if jeu.campagne.arret or jeu.bataille.visible:
		fermer160()
		return
	if lateral.cle!="" and not lateral.affiche and Time.get_ticks_msec()-lateral.debut>450:
		lateral.affiche=true
		queue_redraw()
	if attente or etat150.depart!="":
		return
	if etat150.actif and jeu.choix!=etat150.chef:
		etat150.chef=jeu.choix
		etat150.page=0
		etat150.unite=0
		consulter(116)
	elif lateral.actualiser or floori(jeu.campagne.jour)!=lateral.jour:
		lateral.actualiser=false
		var reseau:=carte_locale
		consulter(volet,str(dossier.get("id","")))
		carte_locale=reseau

func intercepter(e) -> bool:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and cible(e.position)=="retour":
		fermer160()
		return true
	if e is InputEventKey:
		if e.pressed and not e.echo and e.keycode==KEY_F11:
			agrandir()
			return true
		if not lateral.grand and e.keycode in [KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_PLUS,KEY_MINUS,KEY_KP_ADD,KEY_KP_SUBTRACT,KEY_P,KEY_L,KEY_O,KEY_A,KEY_ENTER,KEY_KP_ENTER,KEY_F,KEY_H,KEY_TAB,KEY_Q,KEY_K]:
			if e.pressed and not e.echo:
				signature=""
				queue_redraw()
			return false
		if not lateral.grand and e.pressed and not e.echo and e.keycode==KEY_F10 and etat150.actif:
			fermer160()
			return true
		if not lateral.grand and e.pressed and not e.echo and e.keycode in [KEY_I,KEY_F7,KEY_F10,KEY_G,KEY_T,KEY_F2,KEY_U,KEY_Y,KEY_B,KEY_X]:
			if attente:
				return true
			fermer160()
			return false
		if e.pressed and e.keycode==KEY_ESCAPE and not jeu.projet.is_empty() and signature=="":
			jeu.annuler()
			return true
	if not lateral.grand and (e is InputEventMouseMotion or e is InputEventMouseButton):
		if e is InputEventMouseMotion:
			lateral.mouvement(self,e)
		if jeu.glisse:
			return false
		if not lateral.CADRE.has_point(e.position) and etat150.depart=="":
			if e is InputEventMouseButton and e.pressed:
				var k: String=jeu.vue.cible(e.position)
				if k=="couronnes":
					fermer160()
					return true
				if k!="" and not k in ["fond","plus","moins","paris","lyon","europe","rouen","pause","v1","v4","v10","v0","suivre","marche","halte","valider","annuler","variante","allure_prevue","etapes","vue","routes","courbes","pluie"]:
					fermer160()
				signature=""
				queue_redraw()
			return false
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and jeu.vitesse>0 and (cible(e.position).begins_with("acte:") or (etat150.actif and etat150.onglet==0 and cible(e.position).begins_with("ligne:"))):
			jeu.rythme(0)
			lateral.actualiser=true
			jeu.annoncer("Pause pour consulter les ordres à jour.")
			return true
	entree(e)
	return true

func entree(e):
	if etat150.actif and not attente and etat150.entree(self,e):
		return
	if e is InputEventMouseMotion:
		jeu.survol=cible(e.position)
		queue_redraw()
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE,KEY_F8]:
			if signature!="":
				signature=""
			elif carte_locale or aide_locale:
				carte_locale=false
				aide_locale=false
			else:
				fermer160()
			queue_redraw()
		elif not attente and e.keycode in [KEY_RIGHT,KEY_LEFT]:
			consulter(111+posmod(volet-111+(1 if e.keycode==KEY_RIGHT else -1),8))
		return
	if not (e is InputEventMouseButton and e.pressed) or attente:
		return
	var k:=cible(e.position)
	if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		k="suite" if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else "avant"
	elif e.button_index!=MOUSE_BUTTON_LEFT:
		return
	if k=="grand":
		agrandir()
	elif k=="comparer160":
		jeu.selection(int(dossier.id),true)
	elif k=="situer":
		jeu.selection(etat150.chef,true)
	elif k in ["revue160","conseil160","archives160"]:
		fermer160()
		jeu.action({"revue160":"fiche","conseil160":"conseil","archives160":"bureaux"}[k])
	elif k=="commandement":
		etat150.ouvrir(self)
	elif k=="retour":
		visible=false
		jeu.survol=""
	elif k=="aide":
		aide_locale=not aide_locale
		signature=""
	elif k=="carte":
		carte_locale=not carte_locale
		signature=""
	elif k in ["suite","avant"]:
		feuille=clampi(feuille+(1 if k=="suite" else -1),0,derniere())
		signature=""
	elif k=="niveau":
		strategie=not strategie
		consulter(volet)
	elif k.begins_with("onglet:"):
		consulter(int(k.substr(7)))
	elif k.begins_with("ligne:"):
		consulter(volet,k.substr(6))
	elif k.begins_with("acte:"):
		var a:=k.substr(5)
		if signature==a:
			consulter(volet,str(dossier.id),a)
		else:
			signature=a
			aide_locale=false
	queue_redraw()

func abrege(s,w: float,taille: int,police: Font) -> String:
	return jeu.armees.court(self,str(s),w,taille,police)

func bloc(p: Vector2,s: String,w: int,taille: int,teinte: Color,maximum: int):
	var lignes: Array[String]=[]
	for paragraphe in s.split("\n",false):
		var ligne:=""
		for terme in paragraphe.split(" ",false):
			var essai:=ligne+" "+terme if ligne!="" else terme
			if texte.get_string_size(essai,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x>w and ligne!="":
				lignes.append(ligne)
				ligne=terme
			else:
				ligne=essai
		lignes.append(ligne)
	for i in mini(lignes.size(),maximum):
		var fin: String="…" if i==maximum-1 and lignes.size()>maximum else ""
		mot(p+Vector2(0,i*22),abrege(lignes[i]+fin,w,taille,texte),taille,teinte,texte)

func tendances(valeurs: Array,teinte: Color):
	if valeurs.size()<2:
		return
	var bas:=minf(0,float(valeurs.min()))
	var haut:=maxf(bas+1,float(valeurs.max()))
	var y0:=495.0+bas*39.0/(haut-bas)
	draw_line(Vector2(743,y0),Vector2(1495,y0),TRAIT,1)
	var precedent:=Vector2.ZERO
	for i in valeurs.size():
		var p:=Vector2(749+736.0*i/(valeurs.size()-1),y0-float(valeurs[i])*39.0/(haut-bas))
		if i>0:
			draw_line(precedent,p,teinte,2.4,true)
		draw_circle(p,3.5,teinte if valeurs[i]>=0 else Color("ef9380"))
		precedent=p
	mot(Vector2(747,516),str(roundi(valeurs[0])),14,PALE,gras)
	mot(Vector2(1463,516),str(roundi(valeurs[-1])),14,teinte,gras,true)

func carte_economique():
	var sites: Dictionary={}
	for t in dossier.get("routes",[]):
		for id in [t.de,t.vers]:
			if jeu.villes.has(id):
				sites[id]=jeu.terrain.vec(jeu.villes[id].p)
	for t in dossier.get("points",[]):
		if jeu.villes.has(t.ville):
			sites[t.ville]=jeu.terrain.vec(jeu.villes[t.ville].p)
	if sites.is_empty():
		mot(Vector2(1110,394),"Aucune place connue à situer",19,PALE,titre,true)
		return
	var cadre:=Rect2(sites.values()[0],Vector2.ZERO)
	for p in sites.values():
		cadre=cadre.expand(p)
	var echelle:=minf(602/maxf(1,cadre.size.x),323/maxf(1,cadre.size.y))
	for id in sites:
		sites[id]=Vector2(1115,502)+(sites[id]-cadre.get_center())*echelle
	for i in 9:
		draw_line(Vector2(770+i*87,300),Vector2(770+i*87,710),TRAIT)
	for i in 6:
		draw_line(Vector2(730,320+i*72),Vector2(1508,320+i*72),TRAIT)
	for t in dossier.get("routes",[]):
		if sites.has(t.de) and sites.has(t.vers):
			draw_dashed_line(sites[t.de],sites[t.vers],OR,2,6)
	for id in sites:
		draw_circle(sites[id],5,IVOIRE)
	for t in dossier.get("points",[]):
		if sites.has(t.ville):
			draw_circle(sites[t.ville],4+10*clampf(float(t.valeur),0,1),Color("87cfa9cc"))
	var poses: Array[Rect2]=[]
	for id in sites:
		var p: Vector2=sites[id]
		var r:=Rect2(p.x-56,p.y-31,112,22)
		if poses.any(func(o):return o.intersects(r)):
			continue
		poses.append(r)
		mot(p-Vector2(0,14),abrege(jeu.villes[id].nom,110,14,texte),14,IVOIRE,texte,true,3)
	mot(Vector2(1110,756),"Nord en haut    ·    "+("Richesse relative par place" if volet==112 else "Remplissage des dépôts" if volet==113 else "Liaisons schématiques"),16,OR,gras,true)

func _draw():
	zones.clear()
	if not visible:
		return
	if not lateral.grand:
		lateral.dessiner(self)
		return
	var accent:=Color(TEINTES[volet-111])
	draw_rect(ECRAN,Color("041019bb"))
	boite(Rect2(46,39,1508,822),Color("0a1d26fa"),CUIVRE,9,true)
	draw_rect(Rect2(58,51,1484,798),TRAIT,false,1)
	draw_texture_rect(blason(),Rect2(83,66,61,71),false)
	mot(Vector2(165,86),("ÉTAT-MAJOR     /     " if etat150.actif else "CONSEIL DE LA COURONNE     /     ")+str(jeu.campagne.date).to_upper(),15,OR,gras)
	mot(Vector2(163,129),abrege(dossier.get("titre",NOMS[volet-111]),440 if not etat150.actif else 680,34,titre),34,IVOIRE,titre)
	bouton(Rect2(1150,79,165,42),"grand","Réduire  ·  F11",false,16)
	bouton(Rect2(1328,79,186,42),"retour","Retour   ·   Échap",false,16)
	if etat150.actif:
		etat150.barre(self)
	else:
		bouton(Rect2(633,79,171,42),"commandement","État-major",false,17)
	for i in range(0 if etat150.actif else 8):
		var libelle: String=({1:"Conseil",2:"Intendance",3:"Marchés"}.get(i,NOMS[i]) if strategie else NOMS[i])
		bouton(Rect2(83+180*i,156,172,43),"onglet:"+str(111+i),libelle,volet==111+i,17)
	if volet in [112,113,114]:
		bouton(Rect2(891,79,243,42),"niveau",("Voir les provinces" if volet==112 else "Gérer les dépôts" if volet==113 else "Voir les échanges") if strategie else "Revenir à la synthèse",false,16)
	if attente:
		mot(Vector2(800,430),"Consultation des registres…",28,IVOIRE,titre,true)
		return
	var lignes: Array=dossier.get("lignes",[])
	var choix: String=NOMS[volet-111]
	for ligne in lignes:
		if str(ligne.id)==dossier.id:
			choix=str(ligne.nom)
	var nom_liste: String={112:"DÉCISIONS",113:"ARMÉES",114:"BASSINS"}.get(volet,"DOSSIERS") if synthese() else "DOSSIERS"
	if etat150.actif:
		nom_liste=["RÉGIMENTS","COMMANDEMENTS","ARMÉES PROCHES ET LOINTAINES","VILLES","MOBILISATION","ORDRES","RÉFORMES","LIVRET DE SERVICE"][etat150.onglet]
	mot(Vector2(89,247),nom_liste+"    /    "+str(lignes.size()),15,accent,gras)
	for i in range(feuille*6,mini(lignes.size(),feuille*6+6)):
		var l: Dictionary=lignes[i]
		var y:=269+(i%6)*78
		var k:="ligne:"+str(l.id)
		var actif: bool=str(l.id)==dossier.id
		var r:=Rect2(84,y,600,72)
		boite(r,Color("203f46") if actif else MER if jeu.survol==k else Color("102932"),accent if actif else TRAIT,4)
		if actif:
			draw_rect(Rect2(84,y,4,72),accent)
		mot(Vector2(105,y+29),abrege(l.nom,550,21,titre),21,IVOIRE,titre)
		mot(Vector2(105,y+55),abrege(l.texte,552,16,texte),16,PALE,texte)
		zone(r,k)
	if feuille>0:
		bouton(Rect2(84,747,139,37),"avant","‹  Précédent")
	if feuille<derniere():
		bouton(Rect2(545,747,139,37),"suite","Suivant  ›")
	if lignes.size()>0:
		mot(Vector2(385,772),"%d   /   %d"%[feuille+1,derniere()+1],16,PALE,gras,true)
	draw_line(Vector2(707,224),Vector2(707,780),TRAIT)
	mot(Vector2(735,251),abrege(choix,528,26,titre),26,accent,titre)
	if dossier.get("points",[]).size()+dossier.get("routes",[]).size()>0:
		bouton(Rect2(1338,218,173,40),"carte","Détails" if carte_locale else "Voir la carte",carte_locale)
	if volet==115:
		jeu.marine.navire(self,Vector2(1297,255),1.04,1,accent,0.0)
	if volet==116 and not etat150.actif:
		if dossier.has("chef"):
			portraits.dessiner(self,str(dossier.chef),str(jeu.campagne.pays),Vector2(1077,99),44.0,int(dossier.get("chevrons",0)),bool(dossier.get("legende",false)))
			var chef:=abrege(dossier.chef,190,19,titre)
			mot(Vector2(916,95),"COMMANDEMENT",13,PALE,gras,true)
			mot(Vector2(916,120),chef,19,OR,titre,true)
		var plan: Dictionary=jeu.armees.planches.get(dossier.get("figurine",""),{})
		if plan.get("image"):
			for i in 3:
				jeu.armees.silhouette(self,plan,0,0,Vector2(1330+i*25,259),57)
		if plan.get("drapeau"):
			draw_texture_rect(plan.drapeau,Rect2(1425,210,63,48),false)
	if carte_locale:
		carte_economique()
	else:
		for i in mini(dossier.get("indicateurs",[]).size(),4):
			var t: Dictionary=dossier.indicateurs[i]
			var x:=735+i*197
			boite(Rect2(x,270,186,75),Color("112e38"),TRAIT,4)
			mot(Vector2(x+12,296),abrege(str(t.nom).to_upper(),165,14,gras),14,PALE,gras)
			mot(Vector2(x+12,329),abrege(t.valeur,165,22,titre),22,IVOIRE,titre)
		var valeurs: Array=dossier.get("serie",[])
		bloc(Vector2(739,374),str(dossier.get("detail","")),763,16 if valeurs.size()>1 else 17,IVOIRE,4 if valeurs.size()>1 or synthese() else 7)
		if synthese():
			resume130()
		if etat150.actif:
			etat150.corps(self)
		tendances(valeurs,accent)
		for i in mini(4,dossier.get("actions",[]).size()):
			var a: Dictionary=dossier.actions[i]
			var y:=534+63*i
			var actif:=signature==str(a.id)
			var r:=Rect2(735,y,778,56)
			var k:="acte:"+str(a.id)
			boite(r,accent if actif else MER if jeu.survol==k else Color("16343e"),accent if actif else TRAIT,4)
			mot(Vector2(751,y+34),"Signer l’ordre" if actif else abrege(a.nom,277,17,gras),17,NUIT if actif else OR,gras)
			mot(Vector2(1042,y+34),abrege(a.texte,454,16,texte),16,NUIT if actif else IVOIRE,texte)
			zone(r,k)
	draw_line(Vector2(85,793),Vector2(1512,793),TRAIT)
	var info:=str(dossier.get("message",""))
	if info=="":
		info="Sélectionnez un ordre, puis signez-le pour le confirmer.    ·    ←  →  Changer de dossier"
	if etat150.actif and not dossier.get("message",""):
		info="‹  ›  Changer d’armée     ·     ←  →  Changer de rubrique     ·     Cliquez deux fois sur un ordre pour le signer."
	if signature!="":
		info="Cliquez de nouveau sur l’ordre pour le signer.    ·    Échap pour annuler."
	if aide_locale:
		info="Officiers pour nommer un second, Régiments pour glisser un régiment vers un corps, Transferts pour le retour." if etat150.actif else CONSEILS[volet-111]
		if synthese():
			info={112:"Choisissez un mandat. Les provinces restent accessibles en haut du conseil.",113:"L’intendant puise dans les dépôts à 12 jours de vivres, ou 18 en hiver. Reprenez la main pour suspendre ses envois.",114:"Les ports, le commerce et la flotte donnent de l’influence. Une charte transforme votre part en revenus."}[volet]
	mot(Vector2(800,828),abrege(info,1410,17,texte),17,accent if signature!="" or aide_locale else PALE,texte,true)

func resume130():
	if volet==114:
		jeu.marine.navire(self,Vector2(844,126),1.15,1,OR,0.0)
		var x:=739.0
		var parts: Array=dossier.get("parts",[])
		var teintes: Dictionary={"fra":"649ee0","ang":"d4776b","esp":"edc065","por":"6db498","hol":"d58c48","sue":"9a8cce","dan":"b75c88"}
		for i in parts.size():
			var t: Dictionary=parts[i]
			var couleur:=Color(teintes.get(t.pays,"819da3"))
			var w:=760.0*float(t.part)/100.0
			draw_rect(Rect2(x,452,maxf(1,w-2),15),couleur)
			x+=w
			if i<8:
				var p:=Vector2(740+(i%4)*192,490+int(i/4.0)*23)
				draw_circle(p+Vector2(5,-5),5,couleur)
				mot(p+Vector2(16,0),abrege(t.nom,116,14,texte),14,IVOIRE,texte)
				mot(p+Vector2(139,0),str(floori(t.part))+" %",14,couleur,gras)
	elif volet==113 and dossier.has("jours"):
		var couleur:=Color(["84cda4","e0c975","e29d60","eb7567","c483a1"][int(dossier.niveau)])
		var total:=int(dossier.jours)
		for i in 35:
			draw_rect(Rect2(741+i*21.6,455,18,16),couleur if i<total else TRAIT)
		mot(Vector2(740,501),"Autonomie actuelle   ·   "+str(total)+" jours",16,couleur,gras)
		mot(Vector2(1205,501),"Une graduation par jour",15,PALE,texte)
