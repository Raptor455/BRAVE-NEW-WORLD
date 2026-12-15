extends RefCounted

# La carte lit le même relevé que le Conseil. Elle ne dispose d’aucune
# commande de signature. Le numéro d’acte reste lié au marché sélectionné.
const SURFACE := Rect2(18,99,1094,707)
const BON := Color("a4e3bf")
const FRAGILE := Color("ffcd7f")
const PENURIE := Color("ff947a")
var actif := false
var demande := ""
var retour := {}
var etiquettes := {}
var liens := []
var positions := {}
var tri := []
var rare := false
var nom_pointe := ""
var dernier := Vector2.INF
var niveau := -1.
var glisse := false

func ouvrir(c):
	var j=c.jeu
	var carte=j.terrain
	var id := demande
	demande=""
	if c.etat.marches.is_empty():
		c.messages="Aucun marché intérieur disponible."
		return
	tri.clear()
	for m in c.etat.marches:
		tri.append(m.id)
	if id!="*" and not id in tri:
		c.messages="Ce marché ne relève pas du Conseil."
		return
	retour={"centre":carte.centre,"zoom":carte.zoom,"suivi":j.suivi}
	j.suivi=false
	j.glisse=false
	actif=true
	rare=false
	glisse=false
	nom_pointe=""
	c.agir("marche:"+(str(tri[0]) if id=="*" else id))
	cadrer(c)

func cadrer(c):
	var j=c.jeu
	var carte=j.terrain
	var points := PackedVector2Array()
	for id in tri:
		if j.villes.has(id):
			points.append(carte.vec(j.villes[id].p))
	if points.is_empty():
		return
	var r := Rect2(points[0],Vector2.ZERO)
	for p in points:
		r=r.expand(p)
	var z := clampf(minf((SURFACE.size.x-275)/maxf(r.size.x,1),(SURFACE.size.y-80)/maxf(r.size.y,1)),.38,1.4)
	carte.situer(r.get_center()+(carte.MILIEU-SURFACE.get_center())/z,z)
	dernier=Vector2.INF

func fermer(c):
	demande=""
	if not actif:
		return
	actif=false
	glisse=false
	c.jeu.terrain.situer(retour.centre,retour.zoom)
	c.jeu.suivi=retour.suivi
	c.jeu.survol=""
	c.zones.clear()
	c.queue_redraw()

func choisir(c,id: String):
	if not id in tri:
		return
	c.agir("marche:"+id)
	dernier=Vector2.INF
	var j=c.jeu
	if j.villes.has(id) and not SURFACE.grow(-45).has_point(j.terrain.ecran(j.villes[id].p)):
		var z: float=j.terrain.zoom
		j.terrain.situer(j.terrain.vec(j.villes[id].p)+(j.terrain.MILIEU-SURFACE.get_center())/z,z)

func commande(c,cle: String):
	match cle:
		"fermer":
			c.fermer()
		"dossier":
			fermer(c)
		"bilan":
			fermer(c)
			c.agir("page:vivres")
		"risque":
			rare=not rare
			dernier=Vector2.INF
		"recentrer":
			cadrer(c)
		"precedent","suivant":
			var i := tri.find(c.selection().id)
			choisir(c,tri[posmod(i+(1 if cle=="suivant" else -1),tri.size())])
		_:
			if cle.begins_with("bourg/"):
				choisir(c,cle.get_slice("/",1))
			elif cle.begins_with("acte:"):
				var i := cle.get_slice(":",1).to_int()
				var actions: Array=c.liste_actes()
				if i>=0 and i<actions.size() and actions[i].numero>=0:
					c.agir(cle)

func entree(c,e: InputEvent):
	var j=c.jeu
	var carte=j.terrain
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if c.projet.is_empty():
					c.fermer()
				else:
					c.agir("annuler")
			KEY_X: c.fermer()
			KEY_LEFT: commande(c,"precedent")
			KEY_RIGHT: commande(c,"suivant")
			KEY_V: commande(c,"bilan")
		return
	if e is InputEventMouseMotion:
		if glisse:
			carte.centre-=e.relative/carte.zoom
			carte.ajuster()
		j.survol=j.vue.cible(e.position)
		nom_pointe=j.survol.trim_prefix("bourg/") if j.survol.begins_with("bourg/") else ""
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_MIDDLE:
			glisse=e.pressed and e.position.x<1124
			carte.cible=carte.zoom
		if not e.pressed:
			return
		if e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
			commande(c,j.vue.cible(e.position))
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.position.x<1124:
			carte.pointer(e.position,pow(1.28,e.factor*(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)))

func couleur(c,q: Dictionary) -> Color:
	if q.manque[0]>0:
		return PENURIE
	return FRAGILE if c.jours_de_grains(q)<30 else BON

func etiqueter(v,c):
	var j=v.jeu
	var carte=j.terrain
	if niveau==carte.zoom and dernier==carte.centre:
		return
	dernier=carte.centre
	niveau=carte.zoom
	etiquettes.clear()
	liens.clear()
	positions.clear()
	var pris := []
	var ordre := []
	for m in c.etat.marches:
		if not j.villes.has(m.id):
			continue
		if rare and m.id!=c.selection().id and couleur(c,m)==BON:
			continue
		var p: Vector2=carte.ecran(j.villes[m.id].p)
		if not SURFACE.has_point(p):
			continue
		positions[m.id]=p
		pris.append(Rect2(p-Vector2.ONE*7,Vector2.ONE*14))
		if m.id==c.selection().id:
			ordre.push_front(m)
		else:
			ordre.append(m)
	for m in ordre:
		var p: Vector2=positions[m.id]
		var w := clampf(v.titre.get_string_size(m.nom,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+72,110,188)
		var trouve := false
		var gauche := p.x<560
		for dy in [0.,-37.,37.,-74.,74.,-111.,111.]:
			for cote in [-1,1] if gauche else [1,-1]:
				var a := p+Vector2(15 if cote==1 else -w-15,dy-16)
				var r := Rect2(a.round(),Vector2(w,32))
				if not SURFACE.encloses(r) or not v.bourgs.possible(r.grow(2),pris):
					continue
				etiquettes[m.id]=r
				liens.append([p,r.get_center(),m])
				pris.append(r)
				trouve=true
				break
			if trouve:
				break

func reperes(v,c):
	etiqueter(v,c)
	var id: String=c.selection().id
	for lien in liens:
		v.draw_line(lien[0],lien[1],v.NUIT,3.,true)
		v.draw_line(lien[0],lien[1],couleur(c,lien[2]),1.3,true)
	for m in c.etat.marches:
		if not positions.has(m.id):
			continue
		var p: Vector2=positions[m.id]
		var ton := couleur(c,m)
		var actif_ici: bool=m.id==id
		if actif_ici:
			v.draw_arc(p,12,0,TAU,32,v.NUIT,4,true)
			v.draw_arc(p,12,0,TAU,32,v.OR,2,true)
		v.draw_circle(p,7,v.NUIT,true,-1,true)
		v.draw_circle(p,5,ton,true,-1,true)
		var cle: String="bourg/"+m.id
		v.zone(Rect2(p-Vector2.ONE*7,Vector2.ONE*14),cle)
		if not etiquettes.has(m.id):
			continue
		var r: Rect2=etiquettes[m.id]
		var fond: Color=v.MER if m.id==nom_pointe else (Color("274755") if actif_ici else Color("0c1c27f6"))
		v.boite(r,fond,v.OR if actif_ici else v.CUIVRE if m.id==nom_pointe else Color("8c906e"),4,actif_ici)
		v.zone(r,cle)
		v.mot(r.position+Vector2(10,22),v.jeu.armees.court(v,m.nom,r.size.x-66,16,v.titre),16,v.IVOIRE,v.titre)
		var jours: int=c.jours_de_grains(m)
		v.mot(r.position+Vector2(r.size.x-29,21),"%d j"%jours if jours>=0 else "—",14,ton,v.gras,true)

func fiche(v,c,m: Dictionary):
	var j=v.jeu
	var ville: Dictionary=j.villes.get(m.id,{})
	var plan: Dictionary=c.prevision.get("ville",{})
	var comparatif: bool=not c.projet.is_empty() and plan.get("id")==m.id
	v.ecrin(Rect2(1122,95,456,786))
	v.bouton(Rect2(1146,114,40,38),"precedent","‹",false,22)
	v.mot(Vector2(1350,142),j.armees.court(v,m.nom,292,25,v.titre),25,v.IVOIRE,v.titre,true)
	v.bouton(Rect2(1513,114,40,38),"suivant","›",false,22)
	j.revue.horizon(v)
	var bande := Rect2(1147,169,406,107)
	v.draw_texture_rect(j.revue.paysage,bande,false)
	if not ville.is_empty():
		v.draw_texture_rect(v.gravure.ville(ville),Rect2(1260,164,154,105),false)
	v.draw_texture_rect(v.gravure.hameau(true),Rect2(1454,210,73,53),false)
	v.mot(Vector2(1150,307),j.armees.court(v,m.region+"   ·   "+m.etat,399,16),16,v.PALE)
	v.icone("grain",Vector2(1160,344),24)
	v.mot(Vector2(1181,349),"RÉSERVES À LA CLÔTURE",14,v.OR,v.gras)
	var valeur: int=c.jours_de_grains(m)
	var terme: int=c.jours_de_grains(plan) if comparatif else valeur
	var titre := ("%d → %d j"%[valeur,terme] if comparatif else "%d jours"%valeur) if valeur>=0 else "—"
	v.mot(Vector2(1486,350),titre,20,couleur(c,plan if comparatif else m),v.titre,true)
	var pas := 402./maxf(60,maxf(valeur,terme))
	v.draw_rect(Rect2(1149,365,402,10),v.NUIT)
	v.draw_rect(Rect2(1149,365,maxf(0,valeur)*pas,10),couleur(c,m))
	if comparatif:
		v.draw_rect(Rect2(1149,378,maxf(0,terme)*pas,7),couleur(c,plan))
	v.draw_line(Vector2(1149+pas*30,362),Vector2(1149+pas*30,388),v.IVOIRE,2)
	v.mot(Vector2(1150,410),"Repère de 30 jours   ·   "+c.etat.cloture,15,v.PALE)
	var q: Dictionary=plan if comparatif else m
	for i in 3:
		var x := 1150+i*137
		var nom: String=["LOTS STOCKÉS","LOTS REQUIS","OR / LOT"][i]
		var donnee: String=[c.lots(q.stock[0]),c.lots(q.besoin[0]),c.prix(q.prix[0])][i]
		v.mot(Vector2(x,444),nom,13,v.PALE,v.gras)
		v.mot(Vector2(x,472),donnee,21,v.IVOIRE,v.titre)
	v.filet(Vector2(1149,490),402)
	v.mot(Vector2(1149,519),"SIMULER UNE DÉCISION",14,v.OR,v.gras)
	for i in mini(4,m.actes.size()):
		var a: Dictionary=m.actes[i]
		var r := Rect2(1148+i%2*205,533+floori(i/2.)*48,198,42)
		var label: String=a.nom+("  ·  %d or"%a.cout if a.cout else "")
		if a.numero>=0:
			v.bouton(r,"acte:"+str(i),j.armees.court(v,label,182,14,v.gras),c.projet.get("numero")==a.numero,14)
		else:
			v.boite(r,v.NUIT,v.TRAIT,4)
			v.mot(r.get_center()+Vector2(0,5),j.armees.court(v,a.nom+" · indisponible",180,13),13,v.PALE,v.texte,true)
	var info: String=m.chantier if not m.chantier.is_empty() else "Les prix et réserves dépendent des échanges."
	var note := "Aucun engagement sur la carte."
	if comparatif:
		var calcul: Dictionary=c.estimation()
		info="Trésor   %d → %d or"%[c.etat.or,calcul.apres]
		note="Solde prévu   "+c.nombre(c.etat.solde,true)+" → "+c.nombre(calcul.solde,true)+" or / mois"
	elif not c.projet.is_empty():
		info="Calcul des échanges…"
	v.mot(Vector2(1149,664),j.armees.court(v,info,402,17,v.gras),17,v.IVOIRE,v.gras)
	v.mot(Vector2(1149,693),note,16,v.PALE)
	v.mot(Vector2(1149,735),"Seule la signature au Conseil engage le royaume.",15,v.OR)
	v.bouton(Rect2(1147,755,405,48),"dossier","Examiner au Conseil" if not c.projet.is_empty() else "Ouvrir ce marché au Conseil",true,16)
	v.bouton(Rect2(1147,813,405,43),"bilan","Bilan de toutes les réserves   ·   V",false,15)

func dessiner(v,c):
	var j=v.jeu
	v.zone(Rect2(0,0,1600,900),"fond")
	v.draw_rect(Rect2(0,0,1600,900),Color("1521201a"))
	reperes(v,c)
	v.draw_rect(Rect2(0,0,1600,77),Color("0b1b27"))
	v.draw_line(Vector2(0,76),Vector2(1600,76),v.OR,2)
	v.draw_texture_rect(v.gravure.ecu(),Rect2(24,8,52,60),false)
	v.mot(Vector2(91,32),"FRANCE    /    "+j.campagne.date.to_upper(),13,v.OR,v.gras)
	v.mot(Vector2(90,61),"Greniers du royaume",25,v.IVOIRE,v.titre)
	v.mot(Vector2(430,32),"PRÉVISION AU "+c.etat.cloture.to_upper(),13,v.OR,v.gras)
	var faibles := 0
	for m in c.etat.marches:
		if couleur(c,m)!=BON:
			faibles+=1
	var phrase := "%d marchés   ·   "%tri.size()+("1 marché sous le seuil" if faibles==1 else "%d sous le seuil"%faibles)
	v.mot(Vector2(430,59),phrase,17,v.IVOIRE,v.gras)
	v.bouton(Rect2(831,18,198,42),"risque","Risques + sélection",rare,15)
	v.bouton(Rect2(1039,18,179,42),"recentrer","Vue du royaume")
	v.bouton(Rect2(1305,18,272,42),"fermer","Retour à la campagne   ·   X")
	v.ecrin(Rect2(23,816,1076,65))
	for legende in [[49,PENURIE,"Pénurie"],[178,FRAGILE,"Moins de 30 jours"],[376,BON,"30 jours ou plus"]]:
		v.losange(Vector2(legende[0],849),legende[1],5)
		v.mot(Vector2(legende[0]+15,854),legende[2],15,v.IVOIRE,v.gras)
	v.mot(Vector2(592,854),"Molette pour zoomer    ·    Clic central maintenu pour déplacer",15,v.PALE)
	fiche(v,c,c.selection())
