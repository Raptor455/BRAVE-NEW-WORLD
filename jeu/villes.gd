extends RefCounted

# Les figurines sont des symboles à taille de lecture. Les alignements des
# routes, les points de mesure et les ordres gardent les coordonnées du lieu.
var etiquette := {}
var silhouettes := {}
var distances := {}
var etapes := false
var cadre := Vector2.INF
var echelle := 0.
var zone_choisie := ""
var portee := 0.
var regle := 0.
var origine := Vector2.INF
var anneaux := []
var reperes := []
var points := PackedVector2Array()
var proches := []
var fenetre := Rect2()
var source := []
var largeurs := {}

# Conserver une marge autour du cadre. Au panoramique on ne parcourt
# plus toutes les villes de l'Atlantique à chaque image.
func cadrer(carte,lieux: Array,z: float):
	if not is_same(source,lieux):
		source=lieux
		fenetre=Rect2()
		largeurs.clear()
		points.clear()
		for n in lieux:
			points.append(carte.vec(n.p))
	var demi := Vector2(840,500)/z
	var champ := Rect2(cadre-demi,demi*2)
	if fenetre.encloses(champ) and fenetre.size.x<champ.size.x*3:
		return
	fenetre=champ.grow(190./z)
	proches.clear()
	for i in points.size():
		if fenetre.has_point(points[i]):
			proches.append(source[i])

func identifier(c, point: Vector2) -> String:
	if c.centre!=cadre or c.zoom!=echelle:
		return ""
	for id in etiquette:
		if etiquette[id].has_point(point):
			return id
	for id in silhouettes:
		if silhouettes[id].has_point(point):
			return id
	return ""

static func mesure(jeu,n: Dictionary) -> float:
	if not jeu.troupes.has(jeu.choix):
		return -1
	var a: Vector2=jeu.terrain.vec(jeu.troupes[jeu.choix].km)
	return a.distance_to(jeu.terrain.vec(n.km))

static func intervalle(longueur: float) -> float:
	var puissance := pow(10.,floorf(log(maxf(.001,longueur))/log(10.)))
	var ratio: float=longueur/puissance
	return puissance*(5 if ratio>=5 else (2 if ratio>=2 else 1))

func graduations(v):
	reperes.clear()
	var carte=v.carte
	if not v.jeu.troupes.has(v.jeu.choix):
		return
	var km: Vector2=carte.vec(v.jeu.troupes[v.jeu.choix].km)
	var rayon: float=intervalle(172./carte.zoom)
	if origine!=km or portee!=rayon:
		origine=km
		portee=rayon
		anneaux.clear()
		# Espacement en km de la simulation, reprojeté point par point.
		for rang in range(1,4):
			var pts := PackedVector2Array()
			for i in 129:
				pts.append(carte.geo.nord(km+Vector2.from_angle(i*TAU/128.)*rang*rayon))
			anneaux.append(pts)
	var trans := Transform2D(0,Vector2.ONE*carte.zoom,0,carte.MILIEU-carte.centre*carte.zoom)
	var libres := obstacles(v)
	for i in anneaux.size():
		var ligne: PackedVector2Array=trans*anneaux[i]
		v.draw_polyline(ligne,Color("27352f8c"),3.,true)
		v.draw_polyline(ligne,Color("fff1afd4"),1.3,true)
		for k in [7,4,12,119,56,37,72,99,85]:
			var q := ligne[k]
			var rect := Rect2(q-Vector2(35,12),Vector2(70,24))
			if not possible(rect.grow(4),libres):
				continue
			libres.append(rect)
			reperes.append(rect)
			v.boite(rect,v.NUIT,v.OR,10)
			v.mot(q+Vector2(0,5),"%d km"%roundi((i+1)*rayon),13,v.OR,v.gras,true)
			break

func obstacles(v) -> Array:
	var jeu=v.jeu
	var pris := [Rect2(0,0,1600,82),Rect2(1022,93,574,74),Rect2(1170,646,430,254)]
	if v.avis.has_area():
		pris.append(v.avis.grow(3))
	if etapes and not jeu.marine.active:
		pris.append_array(reperes)
	if not jeu.marine.active or not jeu.coop.is_empty() or etapes:
		pris.append(Rect2(16,88,400,73))
	if not jeu.cartes.examen.is_empty():
		pris.append(jeu.cartes.fenetre.grow(6))
	if jeu.courbes:
		pris.append(Rect2(1105,160,411,88))
	if jeu.marine.active:
		pris.append(Rect2(14,277,450,608))
	else:
		var dy: int=70*(clampi(jeu.troupes.size()-5*v.page_arm,2,5)-2)
		pris.append(Rect2(8,657-dy,401,240+dy))
		pris.append(Rect2(410,570,760,320) if not jeu.projet.is_empty() else Rect2(465,777,670,120))
	for u in jeu.troupes.values():
		pris.append(Rect2(v.fanion(u)-Vector2(99,20),Vector2(198,40)))
		if not u.route.is_empty():
			var p: Vector2=jeu.terrain.ecran(jeu.position_dessinee(u))
			var k := clampf(.33+.017*jeu.terrain.zoom,.35,1.5)
			pris.append(Rect2(p-Vector2(55,64)*k,Vector2(110,77)*k))
	pris.append_array(jeu.cartes.zones_pays.values())
	return pris

func possible(rect: Rect2,reserves: Array) -> bool:
	if not Rect2(6,81,1588,811).encloses(rect):
		return false
	for r in reserves:
		if r.intersects(rect):
			return false
	return true

func dessiner(v):
	var carte=v.carte
	var jeu=v.jeu
	var z: float=carte.zoom
	cadre=carte.centre
	echelle=z
	etiquette.clear()
	silhouettes.clear()
	distances.clear()
	var lecture: bool=etapes and not jeu.marine.active and jeu.troupes.has(jeu.choix)
	var loin: bool=z<.7
	var politique: bool=carte.geo.poids>.7
	var pris := obstacles(v)
	var lots := [[],[],[],[]]
	var survol := ""
	var souris: Vector2=v.get_local_mouse_position()
	if jeu.survol.is_empty() and not jeu.cartes.mesurer:
		survol=zone_choisie
	cadrer(carte,jeu.campagne.lieux,z)
	var ateliers := {}
	var grues := {}
	for a in jeu.campagne.get("travauxVilles",[]):
		if jeu.campagne.jour<a.fin:
			ateliers[a.id]="Chantier · "+a.nom
			grues[a.id]=true
		else:
			ateliers[a.id]=a.nom
	for a in jeu.campagne.get("chantiers",[]):
		ateliers[a.ville]="Chantier naval"
		grues[a.ville]=true
	for n in proches:
		if loin and not n.capitale:
			continue
		var p: Vector2=carte.ecran(n.p)
		if p.x< -32 or p.x>1632 or p.y<52 or p.y>920:
			continue
		var priorite: int=0 if n.capitale or n.id==jeu.projet.get("vers","") else (1 if n.taille>=2 else (2 if n.pays==jeu.campagne.pays else 3))
		lots[priorite].append([n,p])
	for lot in lots:
		for entree in lot:
			var n: Dictionary=entree[0]
			var p: Vector2=entree[1]
			var large := (96. if n.capitale else (76. if n.taille>=2 else 55.))*smoothstep(.82,2.45,z)
			large*=1.-smoothstep(6.,11.,z)
			var dessin := Rect2(p-Vector2(large*.5,large*.54),Vector2(large,large*.682))
			var couleur: Color=carte.geo.couleurs.get(n.pays,Color("8f6356"))
			if not politique and large>20. and possible(dessin.grow(-3),pris):
				v.draw_texture_rect(v.gravure.ville(n),dessin,false)
				if n.id in grues:
					v.draw_texture_rect(v.gravure.chantier(),Rect2(dessin.position+Vector2(large*.01,0),Vector2.ONE*large*.46),false)
				silhouettes[n.id]=dessin
				pris.append(dessin.grow(-2))
			elif z<8 or politique:
				var r := 7. if n.capitale else 4.
				v.draw_circle(p,r+2.,v.NUIT,true,-1,true)
				v.draw_circle(p,r+1.,v.OR,true,-1,true)
				v.draw_circle(p,r,Color("224479") if n.pays=="fra" else couleur.darkened(.39),true,-1,true)
				if n.capitale:
					v.draw_circle(p,3.,v.IVOIRE,true,-1,true)
				pris.append(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2))
	for lot in lots:
		for entree in lot:
			var n: Dictionary=entree[0]
			var p: Vector2=entree[1]
			var active: bool=jeu.projet.get("vers","")==n.id or jeu.cartes.examen.get("id","")==n.id
			var pointe: bool=(p.distance_to(souris)<19 or survol==n.id) and jeu.survol.is_empty()
			var taille := 21 if n.capitale else (17 if n.taille>=2 or n.pays==jeu.campagne.pays else 15)
			var nom: String=n.nom
			var pictogramme: bool=n.port or n.capitale
			var detail: bool=lecture and (not loin or n.capitale)
			if detail:
				distances[n.id]=mesure(jeu,n)
			var cle: String=nom+str(taille)
			if not largeurs.has(cle):
				largeurs[cle]=ceilf(v.titre.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x)
			var largeur: float=largeurs[cle]+20+(20 if pictogramme else 0)
			var activite: String=ateliers.get(n.id,"") if z>=1.35 and not detail and n.pays==jeu.campagne.pays else ""
			var h := 28 if n.capitale else 24
			if activite:
				h+=19
				largeur=maxf(largeur,v.gras.get_string_size(activite,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+18)
			if detail:
				h+=19
				largeur=maxf(largeur,89.)
			var symbole: Rect2=silhouettes.get(n.id,Rect2(p-Vector2.ONE*6,Vector2.ONE*12))
			var bord := maxf(10.,z*(.55+n.taille*.55)) if not politique else 9.
			var bas := p+Vector2(-largeur*.5,bord+5)
			var decal := maxf(bord,symbole.size.x*.45)+6
			var lieux := [bas,p+Vector2(decal,-h*.5),p-Vector2(decal+largeur,h*.5),Vector2(bas.x,minf(symbole.position.y,p.y-bord)-h-5)]
			for ancre in lieux:
				var rect := Rect2(ancre.round(),Vector2(largeur,h))
				if not possible(rect.grow(2),pris):
					continue
				pris.append(rect)
				etiquette[n.id]=rect
				var sol: Color = Color("192638f4") if n.capitale else Color("192824df")
				if politique:
					sol=Color("152029cd")
				var filet := Color("9a875780") if not n.capitale else Color("e8bf73")
				if pointe or active:
					sol=Color("163e4b")
					filet=Color("ffdf8c")
				var parchemin: bool=n.pays==jeu.campagne.pays and not politique and not (pointe or active or detail)
				if parchemin:
					sol=Color("f5dfab")
					filet=Color("60401f")
				v.boite(rect,sol,filet,3)
				if parchemin:
					v.draw_line(rect.position+Vector2(3,2),Vector2(rect.end.x-3,rect.position.y+2),Color("fff5cf"),1.)
					v.draw_line(Vector2(rect.position.x+3,rect.end.y-3),rect.end-Vector2(3,3),Color("b88949"),1.)
				var texte := rect.position+Vector2(largeur*.5,(h-19 if detail or activite else h)*.5+taille*.34)
				if pictogramme:
					v.icone("couronne" if n.capitale else "marine",rect.position+Vector2(14,14 if n.capitale else 12),16,Color("80401d") if parchemin else v.OR)
					texte.x+=10
				v.mot(texte,nom,taille,Color("2a241e") if parchemin else v.IVOIRE,v.titre,true)
				if activite:
					v.mot(Vector2(rect.get_center().x,rect.end.y-7),activite,13,Color("73301e") if parchemin else v.OR,v.gras,true)
				if detail:
					v.mot(Vector2(rect.get_center().x,rect.end.y-5),("%.1f km"%distances[n.id]).replace(".",","),14,Color("aee7db"),v.gras,true)
				break
	if z>1.95 and z<8.5 and not politique and not lecture and not jeu.cartes.mesurer:
		faubourgs(v,pris,z)
	zone_choisie=identifier(carte,souris)

# Les faubourgs viennent en dernier. Ils ne changent ni le placement des
# noms, ni les surfaces cliquables, ni la position réelle des villes.
func faubourgs(v,pris: Array,z: float):
	var jeu=v.jeu
	var etat: Dictionary=jeu.campagne
	var villes: Dictionary=etat.get("essor120",{})
	var postes: Array=etat.get("postes",[])
	if villes.is_empty() and postes.is_empty():
		return
	# Ne pas masquer la route en cours. Pendant un aperçu, les jalons
	# de marche et la comparaison ont la priorité sur le décor.
	if not jeu.projet.is_empty():
		return
	for u in jeu.troupes.values():
		if u.route.is_empty():
			continue
		var depart: Vector2=v.carte.ecran(jeu.position_dessinee(u))
		for pt in u.route:
			var fin: Vector2=v.carte.ecran(pt)
			var troncon := Rect2(depart,fin-depart).abs().grow(3)
			if Rect2(0,0,1600,900).intersects(troncon):
				pris.append(troncon)
			depart=fin
	var fondu := smoothstep(1.95,2.75,z)*(1.-smoothstep(6.,8.5,z))
	var facteur := lerpf(.82,1.12,smoothstep(2.,5.,z))
	# Les navires et les postes sont peints ensuite par l'état-major.
	# Réserver leur médaillon et leur cartouche sans déplacer le reste.
	for mer in [false,true]:
		var unites: Array=etat.get("affretements",[]) if mer else postes
		for u in unites:
			var p: Vector2=v.carte.ecran(u.p)
			if not Rect2(15,90,1570,787).has_point(p):
				continue
			pris.append(Rect2(p-Vector2.ONE*15,Vector2.ONE*30))
			var nom: String=str(u.nom)+("   ·   %d %%"%int(u.avancement) if mer else "   ·   %d hab."%int(u.population))
			var largeur := ceilf(v.gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+20
			if p.x+18+largeur<=1590:
				pris.append(Rect2(p.x+18,p.y-14,largeur,28))
	for poste in postes:
		var p: Vector2=v.carte.ecran(poste.p)
		if not Rect2(15,90,1570,787).has_point(p):
			continue
		# Même progression que CO_KPOP pour une colonie encore autonome.
		var pop := int(poste.population)
		var rang := 3 if pop>=1000 else (2 if pop>=400 else 1)
		var bases := Rect2(p-Vector2.ONE*15,Vector2.ONE*30)
		quartier(v,bases,pris,rang,false,false,poste.get("alerte",false),facteur,fondu)
	if villes.is_empty():
		return
	var moulins := {}
	for a in etat.get("travauxVilles",[]):
		if int(a.get("genre",-1))==0 and etat.jour>=a.fin:
			moulins[a.id]=true
	# Seules les gravures visibles de la couronne peuvent recevoir une
	# extension. Ne jamais déduire l'état d'une ville des pays voisins.
	for id in silhouettes:
		if not villes.has(id) or not jeu.villes.has(id) or jeu.villes[id].pays!=etat.pays:
			continue
		var e: Dictionary=villes[id]
		var pop := int(e.population)
		var rang := 3 if pop>=16000 else (2 if pop>=6500 else 1)
		var moulin: bool=moulins.has(id)
		if moulin or e.chantier:
			rang=maxi(rang,2)
		quartier(v,silhouettes[id],pris,rang,moulin,e.commerce,int(e.ordre)<35,facteur,fondu)

func quartier(v,base: Rect2,pris: Array,rang: int,moulin: bool,commerce: bool,fragile: bool,facteur: float,fondu: float):
	var format := Vector2(21,17) if rang==1 else (Vector2(35,26) if rang==2 else Vector2(47,31))
	var taille := (format*facteur).round()
	var centre := base.get_center()
	var ecart := (base.size+taille)*.5+Vector2.ONE*2
	# Privilégier les flancs de la ville. À la côte vérifier les deux
	# extrémités du sol, et ne rien ajouter si la place manque.
	for axe in [Vector2(-1,.23),Vector2(1,.23),Vector2(-1,-.32),Vector2(1,-.32),Vector2(0,-1)]:
		var boite := Rect2((centre+axe*ecart-taille*.5).round(),taille)
		if not possible(boite.grow(1),pris):
			continue
		var sol := boite.position+taille*Vector2(.5,.80)
		var largeur := Vector2(taille.x*.34,0)
		if not sol_connu(v.carte,sol-largeur) or not sol_connu(v.carte,sol+largeur):
			continue
		pris.append(boite)
		var teinte := Color("baada2") if fragile else Color.WHITE
		teinte.a=fondu
		if rang>1:
			var dimension := Vector2(minf(taille.x,taille.y*80./58.),taille.y)
			v.draw_texture_rect(v.gravure.hameau(moulin),Rect2(boite.position,dimension),false,teinte)
		if rang!=2 or commerce:
			var pied := boite.end-Vector2(10.,2.)*facteur
			maison(v,pied,facteur,commerce,teinte)
		return

func sol_connu(carte,p: Vector2) -> bool:
	var q: Vector2=carte.carte(p)
	var sol: Dictionary=carte.geo.point(q)
	return sol.get("terre",false) and carte.geo.revele(sol.km)

# Toiture d'ardoise ou toile rayée du comptoir. Le filet ivoire suit le
# faîte et les ouvertures se ternissent en période de désordre.
func maison(v,p: Vector2,k: float,commerce: bool,t: Color):
	var encre := Color("412c24")*t
	v.draw_set_transform(p,0.,Vector2.ONE*k)
	v.draw_rect(Rect2(-8,-2,17,3),Color("33241980")*t)
	v.draw_rect(Rect2(-7,-8,14,8),encre)
	v.draw_rect(Rect2(-6,-7,12,6),Color("e2b877")*t)
	v.draw_rect(Rect2(-5,-5,3,4),encre)
	v.draw_rect(Rect2(2,-5,3,2),Color("fff1b2")*t)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-9,-6),Vector2(-4,-13),Vector2(5,-13),Vector2(9,-6)]),encre)
	v.draw_colored_polygon(PackedVector2Array([Vector2(-7,-7),Vector2(-4,-12),Vector2(5,-12),Vector2(7,-7)]),Color("a64d33" if commerce else "54525a")*t)
	v.draw_line(Vector2(-4,-12),Vector2(5,-12),Color("f4d397")*t,1.,true)
	if commerce:
		for i in 5:
			v.draw_rect(Rect2(-7.5+i*3,-8,3,3),Color("fff0bd" if i%2==0 else "923522")*t)
	v.draw_set_transform(Vector2.ZERO)
