extends Node2D

const OR := Color("e9c184")
const IVOIRE := Color("fff0cd")
const CUIVRE := Color("ac8857")
const ARDOISE := Color("10232bec")
const NUIT := Color("09171f")
const PALE := Color("bfd1cc")
const AZUR := Color("304d85")
const MER := Color("264b52")
const TRAIT := Color("b294635c")
const ECRAN := Rect2(-50,-50,1700,1000)
var gravure := preload("res://gravures.gd").new()
const AtlasMilitaire := preload("res://atlas_militaire.gd")
var bourgs := preload("res://villes.gd").new()
var titre := SystemFont.new()
var texte := SystemFont.new()
var gras := SystemFont.new()
var zones := []
var jeu
var carte
var styles := {}
var gouttes := []
var page_arm := 0
var cartouche := SystemFont.new()
var avis := Rect2()

func _ready():
	titre.font_names = PackedStringArray(["Georgia","Liberation Serif","serif"])
	texte.font_names = PackedStringArray(["Segoe UI","DejaVu Sans"])
	gras.font_names = texte.font_names
	gras.font_weight = 600
	cartouche.font_names=titre.font_names
	cartouche.font_italic=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var brise := RandomNumberGenerator.new()
	brise.seed=16070301
	for i in 820:
		gouttes.append(Vector3(brise.randf()*1630,brise.randf()*930,brise.randf_range(.6,1.15)))

func blason() -> Texture2D:
	return jeu.depart.blason(gravure,jeu.campagne.get("pays","fra"))

func cible(pos: Vector2) -> String:
	for i in range(zones.size()-1,-1,-1):
		if zones[i][0].has_point(pos):
			return zones[i][1]
	return ""

func zone(rect: Rect2, cle: String):
	zones.append([rect,cle])

func boite(r: Rect2, fond:=ARDOISE, bord:=CUIVRE, rayon:=5, ombre:=false):
	var cle := [fond,bord,rayon,ombre]
	if not styles.has(cle):
		var s := StyleBoxFlat.new()
		s.bg_color = fond
		s.border_color = bord
		s.set_border_width_all(1)
		s.set_corner_radius_all(rayon)
		if ombre:
			s.shadow_color = Color("02090d70")
			s.shadow_size = 9
			s.shadow_offset = Vector2(0,3)
		styles[cle] = s
	draw_style_box(styles[cle],r)

func mot(p: Vector2, valeur: String, corps:=16, couleur:=IVOIRE, police: Font=texte, centre:=false, filet:=0):
	var a := p.round()
	if centre:
		a.x -= roundf(police.get_string_size(valeur,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x/2)
	if filet:
		draw_string_outline(police,a,valeur,HORIZONTAL_ALIGNMENT_LEFT,-1,corps,filet,Color("0a1921dc"))
	draw_string(police,a,valeur,HORIZONTAL_ALIGNMENT_LEFT,-1,corps,couleur)

func bouton(r: Rect2, cle: String, label: String, actif:=false, taille:=15):
	var hover: bool = jeu.survol==cle
	boite(r,OR if actif else (MER if hover else Color("132d35ed")),OR if actif or hover else TRAIT,4)
	mot(r.get_center()+Vector2(0,taille*.36),label,taille,NUIT if actif else IVOIRE,gras,true)
	zone(r,cle)

func entier(n) -> String:
	var s := str(int(n))
	return s.insert(s.length()-3," ") if s.length()>3 else s

func fleur(p: Vector2, k: float):
	# Fleur de lys du pavillon français.
	draw_set_transform(p,0,Vector2(k,k))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(3,-6),Vector2(0,4),Vector2(-3,-6)]),OR)
	for f in [-1,1]:
		draw_polyline(PackedVector2Array([Vector2(f*1,4),Vector2(f*4,-2),Vector2(f*7,-3),Vector2(f*8,1),Vector2(f*6,3)]),OR,2.6,true)
		draw_line(Vector2(0,3),Vector2(f*4,8),OR,2,true)
	draw_line(Vector2(-5,4),Vector2(5,4),OR,2,true)
	draw_line(Vector2(0,3),Vector2(0,11),OR,2,true)
	draw_set_transform(Vector2.ZERO)

func icone(cle: String,p: Vector2,largeur: float,couleur:=OR):
	draw_texture_rect(gravure.signe(cle),Rect2(p-Vector2.ONE*largeur*.5,Vector2.ONE*largeur),false,couleur)

func losange(p: Vector2,ton:=OR,r:=3.0):
	draw_colored_polygon([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r],ton)

func filet(a: Vector2,longueur: float):
	draw_line(a,a+Vector2(longueur,0),Color("cb9b566e"))
	losange(a+Vector2(longueur*.5,0),CUIVRE,2.5)

func ecrin(r: Rect2):
	boite(r,Color("0d202afa"),Color("bd975b"),7,true)
	boite(r.grow(-4),Color.TRANSPARENT,Color("b68b4e52"),4)
	for x in [r.position.x+7,r.end.x-7]:
		for y in [r.position.y+7,r.end.y-7]:
			losange(Vector2(x,y),OR,2.6)
	zone(r,"fond")

func outil(r: Rect2,cle: String,nom: String,actif:=false,taille:=14):
	var survole: bool=jeu.survol==cle
	if actif or survole:
		boite(r,Color("28505a") if not actif else Color("354948"),OR if actif else CUIVRE,4)
	var largeur := gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x
	var pt := r.get_center()-Vector2((largeur+25)*.5,0)
	icone(cle,pt+Vector2(9,0),18,OR if not actif else Color("ffdc89"))
	mot(pt+Vector2(25,taille*.34),nom,taille,OR if actif else IVOIRE,gras)
	zone(r,cle)

func figurine(u: Dictionary,x: float,y: float,largeur: float):
	# Même planche, même tenue et même enseigne que la colonne sur la carte.
	for cle in u.get("rangs",[]):
		var plan: Dictionary=jeu.armees.planches.get(cle,{})
		if plan.is_empty() or not plan.get("image"):
			continue
		jeu.armees.silhouette(self,plan,0,0,Vector2(x,y),largeur)
		return
	draw_texture_rect(blason(),Rect2(x-17,y-41,34,38),false)

func chariots():
	if jeu.marine.active:
		return
	for c in jeu.campagne.get("chariots",[]):
		var p: Vector2=carte.ecran(c.p)
		if not Rect2(20,80,1560,750).has_point(p):
			continue
		draw_set_transform(p,0,Vector2.ONE*clampf(carte.zoom,0.68,1.35))
		draw_circle(Vector2.ZERO,15,Color("081b24cc"))
		draw_rect(Rect2(-11,-7,22,11),Color("a96b3b"))
		draw_rect(Rect2(-10,-9,20,8),IVOIRE)
		for x in [-7,7]:
			draw_line(Vector2(x,-9),Vector2(x,-1),CUIVRE,2)
			draw_circle(Vector2(x,5),5,NUIT)
			draw_arc(Vector2(x,5),4,0,TAU,14,OR,1.5,true)
		draw_set_transform(Vector2.ZERO)
		if carte.zoom>=1.4:
			mot(p+Vector2(0,-24),"%d vivres"%int(c.rations),14,IVOIRE,gras,true,4)

func _draw():
	if not jeu or jeu.campagne.is_empty():
		return
	carte = jeu.terrain
	zones.clear()
	if jeu.conseil.visible and jeu.conseil.greniers.actif:
		jeu.conseil.greniers.dessiner(self,jeu.conseil)
		return
	avis=Rect2()
	if jeu.temps<jeu.fin_avis and not jeu.marine.active:
		var w := maxf(320,texte.get_string_size(jeu.avis,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+54)
		var limites := bourgs.obstacles(self)
		for x in [800.,1022.-w*.5,420.+w*.5]:
			var r := Rect2(x-w*.5,103,w,44)
			if bourgs.possible(r,limites):
				avis=r
				break
		if avis.size.x==0:
			avis=Rect2(800-w*.5,206,w,44)
	if bourgs.etapes and not jeu.marine.active:
		bourgs.graduations(self)
	itineraires()
	jeu.cartes.noms(self)
	bourgs.dessiner(self)
	for u in jeu.campagne.unites:
		colonne(u)
	expeditions()
	chariots()
	jeu.marine.flottes(self)
	jeu.registre.agenda.signaler(self)
	pluie()
	entete()
	if not jeu.marine.active:
		commandement()
	navigation()
	jeu.marine.panneau(self)
	if jeu.marine.monde.actif:
		return
	jeu.cartes.dessiner(self)
	if jeu.aide:
		if jeu.livre.touches:
			guide()
		else:
			jeu.livre.dessiner(self)
	jeu.armees.dessiner(self)
	jeu.session.dessiner(self)
	if jeu.fiche and jeu.troupes.has(jeu.choix):
		jeu.revue.dessiner(self,jeu.troupes[jeu.choix])
	if jeu.registre.ouvert:
		jeu.registre.dessiner(self)

func expeditions():
	for nombre in 2:
		var mer := nombre==1
		var liste: Array=jeu.campagne.get("affretements" if mer else "postes",[])
		for unite in liste:
			var pos: Vector2=carte.ecran(unite.p)
			if not Rect2(15,90,1570,787).has_point(pos):
				continue
			var couleur: Color=Color("ffa078") if unite.get("alerte",false) or unite.get("attente",false) else OR
			draw_circle(pos,14,NUIT,true,-1,true)
			draw_circle(pos,14,couleur,false,1.5,true)
			icone("marine" if mer else "grain",pos,17)
			var etiquette: String=str(unite.nom)+("   ·   %d %%"%int(unite.avancement) if mer else "   ·   %d hab."%int(unite.population))
			var largeur := ceilf(gras.get_string_size(etiquette,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+20
			var rect := Rect2(pos.x+18,pos.y-14,largeur,28)
			if carte.zoom>=1.3 and rect.end.x<=1590:
				boite(rect,ARDOISE,couleur,4)
				mot(rect.position+Vector2(10,19),etiquette,14,IVOIRE,gras)
				zone(rect,"suivre_convoi" if mer else "suivre_poste")
			zone(Rect2(pos-Vector2(14,14),Vector2(28,28)),"suivre_convoi" if mer else "suivre_poste")

func itineraires():
	for id in jeu.troupes:
		var u: Dictionary = jeu.troupes[id]
		var p: Vector2 = carte.ecran(jeu.position_dessinee(u))
		var proposition: bool = id==jeu.choix and not jeu.projet.is_empty()
		var route: Array = jeu.projet.route if proposition else u.route
		var fil := Color("a5f6db") if proposition else OR
		if proposition and jeu.projet.has("comparaison"):
			var dernier := p
			for pt in jeu.projet.comparaison.route:
				var q: Vector2 = carte.ecran(pt)
				if ECRAN.intersects(Rect2(dernier,q-dernier).abs().grow(2)):
					draw_line(dernier,q,Color("0c1d24b0"),4,true)
					draw_line(dernier,q,Color("e8c48ee4"),2,true)
				dernier=q
		for pt in route:
			var q: Vector2 = carte.ecran(pt)
			if not ECRAN.intersects(Rect2(p,q-p).abs().grow(2)):
				p=q
				continue
			draw_line(p,q,Color("091b25c0"),5,true)
			draw_dashed_line(p,q,fil,2.3,7,true,true)
			p = q
		if proposition:
			var derniere := Vector2(-1000,-1000)
			var jalons: Array=jeu.projet.get("jalons",[])
			for i in jalons.size():
				var repere: Vector2=carte.ecran(jalons[i])
				if not ECRAN.has_point(repere) or repere.distance_to(derniere)<13 or repere.distance_to(p)<22:
					continue
				derniere=repere
				draw_circle(repere,4,NUIT,true,-1,true)
				draw_circle(repere,2.4,fil,true,-1,true)
				if (i+1)%5==0 and carte.zoom>=2:
					var badge := repere+Vector2(0,-19)
					boite(Rect2(badge-Vector2(21,11),Vector2(42,22)),NUIT,fil,9)
					mot(badge+Vector2(0,4),"J+"+str(i+1),12,fil,gras,true)
		if route.size():
			draw_arc(p,12,0,TAU,32,fil,2,true)
			draw_arc(p,16,0,TAU,32,Color(fil,.52),1,true)

func fanion(u: Dictionary) -> Vector2:
	var p: Vector2 = jeu.terrain.ecran(jeu.position_dessinee(u))
	if jeu.terrain.zoom<.7 and jeu.campagne.chefs.size()>1 and u.id==jeu.campagne.chefs[1]:
		return p+Vector2(0,29)
	if not u.get("route",[]).is_empty():
		return p+Vector2(0,-maxf(44,36+72*clampf(jeu.terrain.zoom*.017+.33,.35,1.5)))
	var z: float=jeu.terrain.zoom
	var haut := 40.+38.*smoothstep(.82,2.45,z)*(1.-smoothstep(6.,11.,z))
	return p+Vector2(0,-maxf(haut,z*1.96+36) if u.get("lieu","")!="" else -44)

func garde(u: Dictionary,p: Vector2,drapeau: Texture2D):
	# Une escorte symbolique aux portes. Seuls les régiments présents
	# fournissent les figurines, y compris leurs tenues personnalisées.
	var monture := {}
	var pied := {}
	for cle in u.get("rangs",[]):
		var plan: Dictionary=jeu.armees.planches.get(cle,{})
		if not plan.get("image"):
			continue
		if plan.k in ["cav","lcav"] and monture.is_empty():
			monture=plan
		if plan.k in ["inf","skirm"] and pied.is_empty():
			pied=plan
	if pied.is_empty() and monture.is_empty():
		return
	var z: float=carte.zoom
	var e := clampf(.84+.018*z,.85,1.32)
	var ecart := maxf(49.,z*(jeu.villes[u.lieu].taille*.55+.55))
	var ancre := Vector2.ZERO
	var sens := 1
	var obstacles := bourgs.etiquette.values()+bourgs.silhouettes.values()+bourgs.obstacles(self)
	for face in [1,-1]:
		var q := p+Vector2(face*(ecart+39.*e),maxf(15.*e,86.*e-absf(fanion(u).y-p.y)+22.))
		var rect := Rect2(q+Vector2(-39,-83)*e,Vector2(82,98)*e)
		if z>=9.:
			rect = rect.expand(q+Vector2(face*117.,0)*e)
		if bourgs.possible(rect,obstacles):
			ancre=q
			sens=face
			break
	if ancre==Vector2.ZERO:
		return
	if z>=9.:
		var abri := ancre+Vector2(76*sens,-5)*e
		AtlasMilitaire.camp(self,abri,e,Color("274774"))
		jeu.armees.nouvelles.append([abri-Vector2(0,12)*e,(32*e)**2,int(u.id)])
	else:
		draw_set_transform(ancre+Vector2(0,4)*e,0,Vector2(1.,.28)*e)
		draw_circle(Vector2.ZERO,39,Color("39241477"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	var hampe := ancre+Vector2(-14*sens,-80)*e
	draw_line(hampe,hampe+Vector2(0,80)*e,Color("392315"),3.,true)
	draw_line(hampe,hampe+Vector2(0,80)*e,OR,1.,true)
	draw_circle(hampe,2.5,OR,true,-1,true)
	var haut := hampe+Vector2(-42 if sens<0 else 0,3)*e
	jeu.armees.pavillon(self,drapeau,haut,46.*e,jeu.temps if jeu.vitesse else 0.)
	var rangs := []
	if not monture.is_empty():
		rangs.append([ancre+Vector2(6*sens,0)*e,monture,80.])
	if not pied.is_empty():
		for i in (3 if z>=9. else 2):
			rangs.append([ancre+Vector2((-22+17*i)*sens,5+3*i)*e,pied,65.])
	for rang in rangs:
		draw_set_transform(rang[0],0,Vector2(1.,.27)*e)
		draw_circle(Vector2.ZERO,18,Color("302115b5"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
		jeu.armees.silhouette(self,rang[1],0,0,rang[0],rang[2]*e,sens)
		jeu.armees.nouvelles.append([rang[0]-Vector2(0,20*e),(22*e)**2,int(u.id)])

func colonne(u: Dictionary):
	if jeu.armees.colonne(self,u):
		return
	var p: Vector2 = carte.ecran(jeu.position_dessinee(u))
	if not ECRAN.has_point(p):
		return
	if u.get("partenaire",false):
		var f := fanion(u)
		draw_line(p,f,Color("82dfc1"),1.8,true)
		boite(Rect2(f-Vector2(81,14),Vector2(162,28)),MER,Color("82dfc1"),5)
		mot(f+Vector2(0,5),u.nom+"   ·   Allié",14,IVOIRE,gras,true)
		return
	if not u.get("commandable",false):
		if u.get("compagnie",false):
			if carte.zoom<.7:
				return
			var recrue: bool = jeu.campagne.commission!=null and jeu.campagne.commission.id==u.id
			var q := p+Vector2(29,-23)
			draw_line(p,q,CUIVRE,1,true)
			draw_circle(q,10,NUIT,true,-1,true)
			draw_arc(q,10,0,TAU,20,OR if recrue else PALE,1.6,true)
			mot(q+Vector2(0,5),"C",13,OR if recrue else PALE,titre,true)
			if recrue:
				mot(q+Vector2(0,-16),u.nom,14,OR,gras,true,4)
		elif not u.get("incertain",false) and carte.zoom>=.9 and u.has("pays"):
			draw_circle(p,5,NUIT,true,-1,true)
			draw_circle(p,3,OR,true,-1,true)
			draw_line(p,p-Vector2(0,24),NUIT,3,true)
			draw_line(p,p-Vector2(0,24),OR,1,true)
			draw_texture_rect(gravure.enseigne(u.pays),Rect2(p-Vector2(0,23),Vector2(28,14)),false)
		else:
			draw_circle(p,8,NUIT)
			mot(p+Vector2(0,5),"?" if u.get("incertain",false) else "•",14,OR,gras,true)
		return
	var select: bool = int(u.id)==jeu.choix
	var f := fanion(u)
	if select:
		var rayon := maxf(13.,minf(carte.zoom*2.4,33.))
		if u.route.is_empty() and u.lieu in jeu.villes:
			rayon=maxf(rayon,carte.zoom*(jeu.villes[u.lieu].taille*.55+.55))
		if carte.zoom<1.6 or not u.route.is_empty() or carte.zoom>=9.:
			for i in 4:
				var a := TAU*(i+.5)*.25
				draw_arc(p,rayon,a-.28,a+.28,15,Color("451d0dbc"),4.,true)
				draw_arc(p,rayon,a-.28,a+.28,15,Color("ffe097"),1.9,true)
	var drapeau: Texture2D
	for cle in u.get("rangs",[]):
		drapeau=jeu.armees.planches.get(cle,{}).get("drapeau")
		if drapeau:
			break
	if not drapeau:
		drapeau=gravure.enseigne(u.pays)
	if carte.zoom<1.6:
		var zone_pion := AtlasMilitaire.pion(self,f,drapeau,u.nom if carte.zoom>=.7 else "",entier(u.hommes),select)
		jeu.armees.nouvelles.append([f,0.,int(u.id),zone_pion])
		return
	var sens := -1 if f.y>p.y else 1
	var w := maxf(166.,titre.get_string_size(u.nom,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+gras.get_string_size(entier(u.hommes),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+84)
	var rect := Rect2(f-Vector2(w*.5,17),Vector2(w,34))
	var bord := OR if select else CUIVRE
	draw_colored_polygon([f+Vector2(-9,16*sens),f+Vector2(9,16*sens),f+Vector2(0,25*sens)],bord)
	boite(rect,Color("111e2d"),bord,4,true)
	var origine := rect.position
	if (select or carte.zoom>=2.5) and u.route.is_empty() and u.lieu in jeu.villes and carte.zoom>=1.6 and not jeu.marine.active:
		garde(u,p,drapeau)
	if drapeau:
		draw_line(origine+Vector2(9,6),origine+Vector2(9,29),OR,1.6,true)
		jeu.armees.pavillon(self,drapeau,origine+Vector2(10,7),32.,0.)
	else:
		draw_texture_rect(blason(),Rect2(origine+Vector2(11,2),Vector2(27,30)),false)
	if carte.zoom>=.7:
		mot(origine+Vector2(50,23),u.nom,17,IVOIRE,titre)
	var nombre := entier(u.hommes)
	mot(Vector2(rect.end.x-12-gras.get_string_size(nombre,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,f.y+5),nombre,15,OR,gras)

func pluie():
	if carte.zoom<8.0:
		return
	for orage in jeu.campagne.meteo:
		var p: Vector2 = carte.ecran(orage.p)
		var r: float = orage.r*carte.zoom
		if p.distance_to(Vector2(800,450))>r+980:
			continue
		for goutte in gouttes:
			var t: float = jeu.temps*goutte.z
			var q := Vector2(fposmod(goutte.x-280*t,1630),fposmod(goutte.y+870*t,930))
			if q.distance_to(p)<r:
				draw_line(q,q+Vector2(-4,13)*goutte.z,Color("d5ecfa50"),1,true)


func entete():
	zone(Rect2(0,0,1600,80),"fond")
	draw_rect(Rect2(0,0,1600,77),Color("0b1b27"))
	draw_rect(Rect2(0,0,1600,4),Color("1d3843"))
	for i in [6,72,76]:
		draw_line(Vector2(0,i),Vector2(1600,i),TRAIT if i==6 else CUIVRE)
	for x in [195,333,1105,1510]:
		draw_line(Vector2(x,17),Vector2(x,61),TRAIT)
		losange(Vector2(x,39),CUIVRE,2.7)
	var patrie: String=jeu.campagne.get("pays","fra")
	var pays: String=jeu.campagne.get("nation","France")
	var prive: bool=jeu.campagne.get("capitaine",false)
	if patrie=="fra":
		draw_texture_rect(blason(),Rect2(21,5,63,71),false)
	else:
		draw_texture_rect(jeu.depart.blason(gravure,patrie),Rect2(18,6,57,66),false)
	var long_nom := pays.length()>8
	mot(Vector2(86,36),"Compagnie" if prive else pays,16 if long_nom else 23,IVOIRE,titre)
	mot(Vector2(87,57),"CAPITAINE" if prive else ("RÉPUBLIQUE" if patrie=="hol" else "ROYAUME"),12,OR,gras)
	var cour := Rect2(202,12,125,53)
	if jeu.survol=="conseil":
		boite(cour,MER,TRAIT)
	zone(cour,"conseil")
	icone("conseil",Vector2(223,39),23)
	mot(Vector2(244,32),"MAISON · G" if prive else "CONSEIL · G",12,PALE,gras)
	mot(Vector2(244,54),entier(jeu.campagne.or)+" or",18,OR,titre)
	outil(Rect2(343,18,155,42),"compagnies","Contrats · C" if prive else "Compagnies · C",jeu.campagne.get("commission")!=null)
	outil(Rect2(505,18,126,42),"batailles","Batailles · B")
	# Date dans un cartouche aux extrémités biseautées.
	var plaque := PackedVector2Array([Vector2(645,6),Vector2(955,6),Vector2(940,38),Vector2(955,72),Vector2(645,72),Vector2(660,38)])
	draw_colored_polygon(plaque,Color("172f3d"))
	for j in [-1,1]:
		var p := Vector2(800+j*140,38)
		draw_polyline([p+Vector2(15*j,-32),p,p+Vector2(15*j,34)],CUIVRE,1.4,true)
		losange(p,OR,5.)
		losange(p,NUIT,2.4)
		draw_line(p-Vector2(j*9,0),p-Vector2(j*32,0),TRAIT)
	mot(Vector2(800,28),"B R A V E   N E W   W O R L D",13,OR,titre,true)
	mot(Vector2(800,56),jeu.campagne.date,25,IVOIRE,titre,true)
	outil(Rect2(963,18,136,42),"gestion","Partie · F2")
	if jeu.partenaire:
		mot(Vector2(1305,45),"L’hôte contrôle l’horloge",18,OR,titre,true)
	else:
		mot(Vector2(1174,46),"En pause" if jeu.vitesse==0 else "En marche",18,OR,cartouche,true)
		for i in 4:
			var n: int=[0,1,4,10][i]
			var cle := "v"+str(n)
			var actif: bool=jeu.vitesse==n
			var r := Rect2(1247+i*62,20,56,38)
			zone(r,cle)
			boite(r,OR if actif else (MER if jeu.survol==cle else Color("142a37")),OR if actif else TRAIT,4)
			var ton := NUIT if actif else IVOIRE
			if i==0:
				for dx in [-5,1]:
					draw_rect(Rect2(r.get_center()+Vector2(dx,-7),Vector2(4,14)),ton)
			else:
				var p := r.position+Vector2(9,14)
				draw_colored_polygon([p,p+Vector2(8,5),p+Vector2(0,10)],ton)
				mot(r.get_center()+Vector2(6,5),"×"+str(n),15,ton,gras,true)
	bouton(Rect2(1531,20,44,38),"aide","?",false,19)

func commandement():
	var n: int = jeu.troupes.size()
	if page_arm*5>=n:
		page_arm=0
	var depart := page_arm*5
	var dy := 70*(mini(5,maxi(2,n-depart))-2)
	var r := Rect2(22,665-dy,381,214+dy)
	ecrin(r)
	mot(Vector2(43,699-dy),"Ma compagnie" if jeu.campagne.get("capitaine",false) else "Armées de terre",21,IVOIRE,titre)
	bouton(Rect2(228,678-dy,158,30),"atelier","Carrière  ·  T" if jeu.campagne.get("capitaine",false) else "+   Régiment  ·  T",false,14)
	if n>5:
		bouton(Rect2(23,625-dy,175,34),"liste","Autres armées   ›",false,14)
	var i := 0
	for id in jeu.troupes.keys().slice(depart,depart+5):
		var u: Dictionary = jeu.troupes[id]
		var y := 719+i*70-dy
		var rect := Rect2(36,y,353,65)
		var actif: bool = jeu.choix==id
		var cle := "a:"+str(id)
		zone(rect,cle)
		boite(rect,Color("203e4b") if actif else Color("10232e"),OR if actif else TRAIT,4)
		if jeu.survol==cle:
			draw_rect(rect,Color("f5e5bb15"))
		var medaille := Vector2(73,y+33)
		draw_circle(medaille,26,Color("a9814b") if actif else Color("68593e"),true,-1,true)
		draw_circle(medaille,24,Color("e5c892") if actif else Color("bba887"),true,-1,true)
		draw_circle(medaille+Vector2(0,4),19,Color("79503849"),true,-1,true)
		figurine(u,73,y+56,59.)
		mot(Vector2(112,y+25),jeu.armees.court(self,u.nom,152,19,titre),19,IVOIRE,titre)
		var effectif := entier(u.hommes)
		mot(Vector2(374-gras.get_string_size(effectif,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,y+25),effectif,17,OR,gras)
		var ou: String = "En campagne"
		if u.lieu in jeu.villes:
			ou=jeu.villes[u.lieu].nom
		if u.vers in jeu.villes and u.route.size():
			ou="Vers "+jeu.villes[u.vers].nom
		ou+="   ·   %d rég."%int(u.regiments)
		mot(Vector2(112,y+49),jeu.armees.court(self,ou,171,14),14,PALE)
		var vivres := Color("ff9a79") if u.vivres<10 else Color("d6d9ab")
		icone("grain",Vector2(328,y+44),17,vivres)
		mot(Vector2(339,y+49),"%d j"%floori(u.vivres),14,vivres,gras)
		i+=1
	if not jeu.troupes.has(jeu.choix):
		return
	var unite: Dictionary = jeu.troupes[jeu.choix]
	if not jeu.projet.is_empty():
		proposition(unite)
	else:
		var panneau := Rect2(481,784,638,95)
		ecrin(panneau)
		var dest := "Rouen" if jeu.choix==int(jeu.campagne.chefs[0]) and unite.lieu!="rouen" else "Paris"
		if jeu.pont.pret:
			var campagne: bool = unite.route.size()>0
			var consigne: String = unite.nom+"   ·   Clic droit sur la carte pour préparer un trajet"
			if campagne:
				var objectif: String = jeu.villes[unite.vers].nom if jeu.villes.has(unite.vers) else "la campagne"
				consigne = "Vers "+objectif+"   ·   Clic droit pour changer de cap"
			mot(Vector2(800,813),consigne,17,IVOIRE,cartouche,true)
			outil(Rect2(496,825,112,38),"suivre","Suivre · F",jeu.suivi,14)
			outil(Rect2(611,825,108,38),"fiche","État · I",unite.get("allure")=="force",14)
			if campagne:
				bouton(Rect2(743,826,107,35),"halte","Halte  ·  H")
				if jeu.partenaire:
					mot(Vector2(961,850),"Horloge de l’hôte",16,PALE,texte,true)
				else:
					bouton(Rect2(859,826,204,35),"pause","Reprendre  ·  Espace" if jeu.vitesse==0 else "Pause  ·  Espace",true)
			else:
				if jeu.campagne.pays=="fra" and unite.p[0]>-2400:
					bouton(Rect2(731,824,369,39),"marche","Préparer la marche vers "+dest+"    ›",true,16)
				elif jeu.coop.is_empty():
					bouton(Rect2(731,824,369,39),"bureaux","Ouvrir les registres   ·   F7",true,16)
		elif jeu.pont.processus.is_empty():
			if OS.get_environment("BNW_COOP").is_empty():
				mot(Vector2(800,814),"Repartir au 1er mars, puis F9 pour charger le dernier point.",15,PALE,texte,true)
				bouton(Rect2(660,825,280,36),"relancer","Relancer la simulation",true)
			else:
				mot(Vector2(800,835),"Rouvrez les deux postes pour reprendre.",16,PALE,texte,true)
		else:
			mot(Vector2(800,826),"Ouverture de la campagne…",20,OR,titre,true)
			mot(Vector2(800,854),"La carte est déjà accessible.",15,PALE,texte,true)
	if avis.has_area():
		boite(avis,ARDOISE,CUIVRE,20,true)
		mot(avis.get_center()+Vector2(0,6),jeu.avis,17,IVOIRE,texte,true)

func proposition(unite: Dictionary):
	var ordre: Dictionary = jeu.projet
	var avec: bool = ordre.has("comparaison")
	var etranger: bool = ordre.get("autorisation")!=null
	var fond := Rect2(413,579,754,301)
	ecrin(fond)
	var nom: String = ordre.nom if ordre.vers!="" else "un point de campagne"
	var forcee: bool=ordre.get("allure")=="force"
	figurine(unite,466,643,58.)
	mot(Vector2(508,605),"ORDRE DE MARCHE    /    "+str(unite.nom).to_upper(),12,OR,gras)
	mot(Vector2(508,636),jeu.armees.court(self,"Vers "+nom,383,25,titre),25,IVOIRE,titre)
	if not ordre.get("inverse",{}).is_empty():
		bouton(Rect2(906,596,249,42),"allure_prevue","Marche forcée   ·   Q" if forcee else "Marche normale   ·   Q",forcee,16)
	var indication := "Fatigue projetée et vivres sans ravitaillement"
	if ordre.get("ralentie",false):
		indication="Marche ralentie après 70   ·   Vivres sans ravitaillement"
	mot(Vector2(448,661),("%.1f km à vol d’oiseau     ·     "%ordre.ligne).replace(".",",")+indication,15,OR if ordre.get("ralentie",false) else PALE)
	for titre_col in [[464,"ITINÉRAIRE"],[641,"DISTANCE"],[736,"DURÉE"],[812,"ARRIVÉE ESTIMÉE"],[976,"FATIGUE"],[1075,"VIVRES"]]:
		mot(Vector2(titre_col[0],690),titre_col[1],12,PALE,gras)
	for j in (2 if avec else 1):
		var proposition: Dictionary = ordre.comparaison if j else ordre
		var y := 700+48*j
		var r := Rect2(444,y,712,43)
		var cle := "variante" if j else "fond"
		zone(r,cle)
		boite(r,MER if not j or jeu.survol==cle else NUIT,OR if not j else TRAIT,4)
		var via := "Trajet direct" if not proposition.via else "Via "+str(jeu.villes[proposition.via].nom)
		var restant: float = proposition.vivres
		var f: int=roundi(proposition.get("fatigue",0))
		draw_circle(Vector2(462,y+22),6,Color("a5f6db") if not j else OR,not j,-1 if not j else 1.3,true)
		draw_string(gras,Vector2(480,y+27),via,HORIZONTAL_ALIGNMENT_LEFT,154,16,IVOIRE if not j else PALE)
		mot(Vector2(641,y+27),("%.1f km"%proposition.km).replace(".",","),15,IVOIRE)
		mot(Vector2(736,y+27),("%.1f j"%proposition.jours).replace(".",","),15,IVOIRE)
		mot(Vector2(812,y+27),proposition.arrivee,15,PALE)
		var ton := Color("ffae8c") if f>70 else (OR if f>=45 else Color("ace7c8"))
		mot(Vector2(977,y+24),str(f)+" / 100" if proposition.has("fatigue") else "—",14,ton,gras)
		draw_rect(Rect2(977,y+31,61,3),Color("536665"))
		draw_rect(Rect2(977,y+31,.61*f,3),ton)
		mot(Vector2(1075,y+27),"%d j"%floori(restant),16,Color("ace7c8") if restant>=0 else Color("ffb397"),gras)
	if etranger:
		var texte_ord: String = ordre.pays+"   ·   "+("Territoire ennemi. Un combat est possible." if ordre.hostile else "Risque de guerre. Une seconde confirmation est requise.")
		mot(Vector2(800,785),texte_ord,16,Color("ffb397"),gras,true)
	elif not avec:
		mot(Vector2(800,785),"L’allure choisie sera appliquée à la confirmation de l’ordre.",15,PALE,texte,true)
	bouton(Rect2(463,807,188,48),"annuler","Annuler  ·  Échap")
	if avec:
		bouton(Rect2(660,807,166,48),"variante","Permuter  ·  Tab")
	bouton(Rect2(835 if avec else 661,807,302 if avec else 476,48),"valider","Confirmer le risque  ·  Entrée" if jeu.avertissement else "Confirmer la marche  ·  Entrée",true,16)

func navigation():
	var echelle: String = "Royaumes" if carte.zoom<.707 else ("Campagne" if carte.zoom<11.314 else "Terrain")
	var r := Rect2(1179,716,399,163)
	ecrin(r)
	bouton(Rect2(1194,730,34,32),"moins","−",false,21)
	bouton(Rect2(1529,730,34,32),"plus","+",false,21)
	mot(Vector2(1242,751),echelle+"  ×"+str(snappedf(carte.zoom,.01)).replace(".",","),15,IVOIRE,gras)
	# La graduation suit la projection, y compris loin de Paris.
	var largeur: float=carte.geo.km(carte.centre+Vector2.RIGHT*100./carte.zoom).distance_to(carte.geo.km(carte.centre))
	var km: float=bourgs.intervalle(largeur)
	var longueur := km*100./maxf(.001,largeur)
	var origine := Vector2(1460-longueur*.5,755)
	draw_line(origine,origine+Vector2(longueur,0),OR,1.5)
	for i in 3:
		var p := origine+Vector2(i*longueur*.5,0)
		draw_line(p,p-Vector2(0,5 if i!=1 else 3),OR,1.4)
	mot(Vector2(1460,746),str(roundi(km))+" km",13,OR,gras,true)
	filet(Vector2(1196,771),364)
	outil(Rect2(1191,782,120,34),"marine","Marine · N",jeu.marine.active)
	outil(Rect2(1317,782,98,34),"pluie","Pluie",not jeu.campagne.meteo.is_empty())
	outil(Rect2(1421,782,143,34),"etapes","Escales · E" if jeu.marine.active else "Étapes · E",jeu.marine.escales if jeu.marine.active else bourgs.etapes)
	for i in 4:
		var nom: String = ["Europe","Paris","Rouen","Lyon"][i]
		var cle := nom.to_lower()
		var ici: bool = carte.zoom<.51 if i==0 else (carte.centre.distance_to(carte.vec(jeu.villes[cle].p))<.05 and carte.zoom>.51)
		bouton(Rect2(1194+i*94,827,87,35),cle,nom,ici,14)
	draw_texture_rect(gravure.boussole(),Rect2(1482,92,96,96),false)
	var nord := Vector2(1530,109)
	mot(nord,"N",14,OR,titre,true,4)
	if not jeu.marine.active:
		ecrin(Rect2(1028,99,449,55))
		outil(Rect2(1034,109,115,35),"journal","Journal · U",jeu.registre.ouvert)
		outil(Rect2(1149,109,108,35),"grain","Vivres · X")
		outil(Rect2(1257,109,108,35),"courbes","Relief · K",jeu.courbes)
		outil(Rect2(1365,109,104,35),"atlas","Atlas · J")
		if jeu.courbes:
			boite(Rect2(1103,161,372,66),NUIT,CUIVRE,6,true)
			zone(Rect2(1103,161,372,66),"fond")
			mot(Vector2(1118,183),"ALTITUDE    /    COURBES DE 100 M" if carte.zoom>=1.8 else "ALTITUDE    /    ZOOMEZ POUR LES COURBES",13,OR,gras)
			for i in 4:
				var x := 1119+88*i
				draw_rect(Rect2(x,197,16,13),Color(["b7c491","dcbe7a","ac7046","f3e5c7"][i]))
				mot(Vector2(x+22,209),["0 m","750 m","2 000 m","3 000 m"][i],13,IVOIRE)
		if jeu.registre.cible>=0 and jeu.vitesse>0:
			boite(Rect2(628,164,344,35),NUIT,OR,6)
			mot(Vector2(800,187),"Pause prévue le "+jeu.Calendrier.date(jeu.registre.cible),16,OR,gras,true)
	else:
		boite(Rect2(1340,105,133,42))
		outil(Rect2(1340,105,133,42),"atlas","Atlas · J")
	if bourgs.etapes and not jeu.marine.active and jeu.troupes.has(jeu.choix):
		var nom: String=jeu.troupes[jeu.choix].nom
		ecrin(Rect2(22,98,373,56))
		icone("etapes",Vector2(53,126),25)
		mot(Vector2(81,121),jeu.armees.court(self,"Depuis "+nom,255,17,titre),17,IVOIRE,titre)
		mot(Vector2(81,141),"À vol d’oiseau   ·   Cercles de %d km"%int(bourgs.portee),14,OR,gras)
		bouton(Rect2(348,110,32,32),"etapes","×",false,20)
	elif jeu.coop.is_empty() and not jeu.marine.active:
		ecrin(Rect2(22,99,388 if jeu.campagne.get("capitaine",false) else 548,55))
		outil(Rect2(29,109,104,35),"depart","Départ · F4")
		if jeu.campagne.get("capitaine",false):
			outil(Rect2(135,109,108,35),"conseil","Maison · G")
		else:
			var s: Dictionary=jeu.campagne.get("suivi",{})
			outil(Rect2(135,109,117,35),"buts","Buts %d · F3"%int(s.get("score",0)),s.get("alerte",false))
		outil(Rect2(253,109,151,35),"bureaux","Registres · F7")
		if not jeu.campagne.get("capitaine",false):
			var dossier_urgent: bool=not str(jeu.campagne.get("alerte130","")).is_empty()
			bouton(Rect2(406,109,158,35),"couronnes","Décision · F8" if dossier_urgent else "Couronne · F8",dossier_urgent,16)
	elif not jeu.coop.is_empty():
		var poste: String = "INVITÉ" if jeu.partenaire else "HÔTE"
		mot(Vector2(32,112),("DEUX COURONNES   /   " if jeu.coop.get("couronnes",false) else "COOPÉRATION   /   ")+poste+"    ·    "+jeu.coop.nom.to_upper(),15,IVOIRE,gras,false,4)

func guide():
	draw_rect(Rect2(0,0,1600,900),Color("041017a6"))
	zone(Rect2(0,0,1600,900),"fond")
	ecrin(Rect2(214,94,1172,709))
	draw_texture_rect(blason(),Rect2(246,113,70,80),false)
	mot(Vector2(800,145),"Commandes de campagne",31,IVOIRE,titre,true)
	mot(Vector2(800,176),"F3  Buts    ·    F4  Départ    ·    F6  Québec    ·    F7  Registres",16,PALE,texte,true)
	var gauche := [
		["Molette","Zoomer sur le point visé"],
		["Bouton central","Faire glisser la carte"],
		["Clic gauche","Sélectionner une armée ou un lieu"],
		["Double clic","Centrer la carte sur une ville"],
		["Ctrl + F","Rechercher une ville par son nom"],
		["A, P, O, L","Europe, Paris, Rouen, Lyon"],
		["M  /  V","Changer de vue  /  Afficher les routes"],
		["J  /  D","Atlas  /  Mesurer entre deux points"],
		["F","Suivre le général ou l’escadre"],
		["Espace","Suspendre ou reprendre la marche"],
		["1, 2, 3","Accélérer le temps  ×1, ×4, ×10"],
		["K  /  U","Relief  /  Journal et pause programmée"]]
	var droite := [
		["Clic droit","Préparer un trajet sur la carte"],
		["Tab  /  Q","Changer d’itinéraire  /  Comparer les allures"],
		["Entrée, Échap","Confirmer ou renoncer à l’ordre"],
		["I  /  H","Revue des troupes  /  Halte"],
		["G  /  X","Conseil du royaume  /  Carte des vivres"],
		["T","Dessiner et lever un régiment"],
		["C","Engager une compagnie libre"],
		["N","Commander la marine et les chantiers"],
		["B","Jouer un siège ou un exercice"],
		["F2","Partie, archives et reprises"],
		["F5  /  F9","Enregistrer  /  Charger après confirmation"],
		["E  /  Y","Étapes ou escales  /  Dépêches"]]
	for col in 2:
		var x := 260+col*570
		var liste: Array = droite if col else gauche
		mot(Vector2(x,223),"ORDRES ET ROYAUME" if col else "CARTE ET CALENDRIER",15,OR,gras)
		draw_line(Vector2(x,239),Vector2(x+510,239),TRAIT)
		for i in liste.size():
			mot(Vector2(x,271+i*33),liste[i][0],16,OR,gras)
			mot(Vector2(x+147,271+i*33),liste[i][1],16,IVOIRE)
	draw_line(Vector2(800,213),Vector2(800,620),TRAIT)
	var note := "Les vivres projetés supposent une marche sans ravitaillement. Les distances sont celles de la carte de campagne."
	if not jeu.coop.is_empty():
		note="En coopération, l’hôte gère le temps et la Couronne. Chacun commande son général pendant la pause."
	mot(Vector2(800,670),note,16,PALE,texte,true)
	bouton(Rect2(397,705,394,51),"livre:touches","Livre de campagne  ·  Tab",false)
	bouton(Rect2(807,705,396,51),"aide","Revenir à la carte  ·  Échap",true)
