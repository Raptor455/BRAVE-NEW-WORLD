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
var titre := SystemFont.new()
var texte := SystemFont.new()
var gras := SystemFont.new()
var zones := []
var jeu
var carte
var styles := {}
var gouttes := []

func _ready():
	titre.font_names = PackedStringArray(["Georgia","Liberation Serif","serif"])
	texte.font_names = PackedStringArray(["Segoe UI","DejaVu Sans"])
	gras.font_names = texte.font_names
	gras.font_weight = 600
	var brise := RandomNumberGenerator.new()
	brise.seed=16070301
	for i in 820:
		gouttes.append(Vector3(brise.randf()*1630,brise.randf()*930,brise.randf_range(.6,1.15)))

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

func _draw():
	if not jeu or jeu.campagne.is_empty():
		return
	carte = jeu.terrain
	zones.clear()
	itineraires()
	localites()
	for u in jeu.campagne.unites:
		colonne(u)
	pluie()
	entete()
	commandement()
	navigation()
	if jeu.aide:
		guide()
	if jeu.marche:
		compagnies()

func localites():
	var pris := []
	var loin: bool = carte.zoom<.70
	for n in jeu.campagne.lieux:
		if loin and not n.capitale:
			continue
		var p: Vector2 = carte.ecran(n.p)
		if not ECRAN.has_point(p) or p.y>864:
			continue
		var fr: bool = n.pays=="fra"
		var cible_ville: bool = jeu.projet.get("vers","")==n.id
		var approche: bool = p.distance_to(get_local_mouse_position())<33 and jeu.survol.is_empty()
		if cible_ville or approche:
			draw_arc(p,18,0,TAU,42,OR,2,true)
		if carte.zoom<10:
			var taille := 6.0 if n.capitale else 4.0
			draw_circle(p,taille+1,OR,true,-1,true)
			draw_circle(p,taille,AZUR if fr else NUIT,true,-1,true)
			if n.capitale:
				draw_circle(p,2.5,IVOIRE,true,-1,true)
		var nom: String = n.nom
		var taille_texte := 21 if n.capitale else (17 if fr else 15)
		var large := titre.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,taille_texte).x
		var bas := p+Vector2(0,maxf(25,carte.zoom*(.55+n.taille*.55)+19))
		var rect := Rect2(bas-Vector2(large/2+4,20),Vector2(large+8,24))
		var ok := true
		for r in pris:
			if r.intersects(rect):
				ok = false
				break
		if ok or approche:
			mot(bas,nom,taille_texte,IVOIRE if fr else Color("e1ded3"),titre,true,5)
			pris.append(rect)

func itineraires():
	for id in jeu.troupes:
		var u: Dictionary = jeu.troupes[id]
		var p: Vector2 = carte.ecran(jeu.position_dessinee(u))
		var proposition: bool = id==jeu.choix and not jeu.projet.is_empty()
		var route: Array = jeu.projet.route if proposition else u.route
		var fil := Color("a5f6db") if proposition else OR
		for pt in route:
			var q: Vector2 = carte.ecran(pt)
			draw_line(p,q,Color("091b25c0"),5,true)
			draw_dashed_line(p,q,fil,2.3,7,true,true)
			p = q
		if route.size():
			draw_arc(p,12,0,TAU,32,fil,2,true)
			draw_arc(p,16,0,TAU,32,Color(fil,.52),1,true)

func fanion(u: Dictionary) -> Vector2:
	var p: Vector2 = jeu.terrain.ecran(jeu.position_dessinee(u))
	if jeu.terrain.zoom<.7 and u.id==jeu.campagne.chefs[1]:
		return p+Vector2(0,29)
	return p+Vector2(0,-maxf(40,jeu.terrain.zoom*1.96+36) if u.get("lieu","")!="" else -44)

func colonne(u: Dictionary):
	var p: Vector2 = carte.ecran(jeu.position_dessinee(u))
	if not ECRAN.has_point(p):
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
		else:
			draw_circle(p,8,NUIT)
			mot(p+Vector2(0,5),"?" if u.get("incertain",false) else "•",14,OR,gras,true)
		return
	var select: bool = int(u.id)==jeu.choix
	var f := fanion(u)
	if u.route.size()>0:
		var dir: Vector2 = (carte.ecran(u.route[0])-p).normalized()
		var normal := dir.orthogonal()
		var k := clampf(carte.zoom*.10,.55,1.25)
		var phase: float = jeu.temps*11 if jeu.vitesse else 0.0
		for i in range(24 if carte.zoom>8 else 12):
			var base := p-(dir*(i/3)*10+normal*((i%3-1)*8))*k
			var pas := sin(phase+i*1.62)*k
			draw_line(base+Vector2(-3,1)*k,base+Vector2(4,1)*k,Color("0c1419a5"),3*k,true)
			for j in [-1,1]:
				draw_line(base-Vector2(0,5)*k,base+Vector2(j*(1.7*k+pas),0),NUIT,1.8*k,true)
			draw_line(base-Vector2(0,4)*k,base-Vector2(0,9)*k,Color("142c56"),5*k,true)
			draw_line(base-Vector2(2,9)*k,base+Vector2(2,-5)*k,IVOIRE,1.2*k,true)
			draw_circle(base-Vector2(0,11)*k,2.1*k,NUIT,true,-1,true)
			draw_line(base+Vector2(2,-5)*k,base+Vector2(4,-20)*k,Color("473429"),1.2*k,true)
	if select:
		draw_arc(p,maxf(12,minf(carte.zoom*2.4,31)),0,TAU,64,OR,1.8,true)
	var sens := -1 if f.y>p.y else 1
	draw_line(f+Vector2(0,14*sens),f+Vector2(0,26*sens),NUIT,4,true)
	draw_line(f+Vector2(0,14*sens),f+Vector2(0,26*sens),OR,2,true)
	var w := 108.0 if carte.zoom<.7 else 149.0
	boite(Rect2(f-Vector2(w/2,16),Vector2(w,32)),NUIT,OR if select else CUIVRE,4,true)
	boite(Rect2(f-Vector2(w/2-2,14),Vector2(27,28)),AZUR,Color("516a9b"),3)
	fleur(f-Vector2(w/2-15,0),.86)
	if carte.zoom<.7:
		mot(f+Vector2(14,6),entier(u.hommes),16,IVOIRE,gras,true)
	else:
		mot(f+Vector2(14,5),u.nom+"  ·  "+entier(u.hommes),13,IVOIRE,gras,true)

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
	zone(Rect2(0,0,1600,76),"fond")
	draw_rect(Rect2(0,0,1600,73),NUIT)
	draw_rect(Rect2(0,72,1600,1),CUIVRE)
	draw_rect(Rect2(0,76,1600,1),Color("ebbd7488"))
	draw_circle(Vector2(49,36),26,AZUR,true,-1,true)
	draw_arc(Vector2(49,36),26,0,TAU,60,OR,1.5,true)
	fleur(Vector2(49,36),1.75)
	mot(Vector2(91,34),"FRANCE",23,IVOIRE,titre)
	mot(Vector2(92,55),"CAMPAGNE   /   1607",13,OR,gras)
	draw_line(Vector2(255,17),Vector2(255,55),TRAIT)
	mot(Vector2(278,31),"TRÉSOR",12,PALE,gras)
	mot(Vector2(278,54),entier(jeu.campagne.or)+" or",18,OR,titre)
	bouton(Rect2(374,18,155,37),"compagnies","Compagnies  ·  C",jeu.campagne.get("commission")!=null)
	mot(Vector2(800,28),"B R A V E   N E W   W O R L D",17,OR,titre,true)
	mot(Vector2(800,56),jeu.campagne.date,22,IVOIRE,titre,true)
	for j in [-1,1]:
		var p := Vector2(800+j*155,36)
		draw_line(p,p+Vector2(j*80,0),TRAIT)
		draw_colored_polygon([p+Vector2(-4,0),p+Vector2(0,4),p+Vector2(4,0),p+Vector2(0,-4)],OR)
	mot(Vector2(1190,42),"En pause" if jeu.vitesse==0 else "En marche",16,OR,titre,true)
	bouton(Rect2(1249,18,70,37),"v0","Pause",jeu.vitesse==0)
	for i in 3:
		var n: int = [1,4,10][i]
		bouton(Rect2(1324+55*i,18,50,37),"v"+str(n),"×"+str(n),jeu.vitesse==n)
	bouton(Rect2(1535,18,40,37),"aide","?",false,20)

func commandement():
	var r := Rect2(24,677,373,198)
	boite(r,ARDOISE,CUIVRE,8,true)
	zone(r,"fond")
	mot(Vector2(45,706),"ARMÉES ROYALES",16,OR,titre)
	mot(Vector2(362,706),str(jeu.troupes.size()),16,OR,titre,true)
	var i := 0
	for id in jeu.troupes:
		var u: Dictionary = jeu.troupes[id]
		var y := 720+i*70
		var rect := Rect2(36,y,349,63)
		var actif: bool = jeu.choix==id
		var cle := "a:"+str(id)
		zone(rect,cle)
		boite(rect,MER if actif else NUIT,OR if actif else TRAIT,4)
		if jeu.survol==cle:
			draw_rect(rect,Color("f5e5bb15"))
		draw_rect(Rect2(38,y+3,3,57),OR if actif else AZUR)
		mot(Vector2(55,y+26),u.nom,20,IVOIRE,titre)
		mot(Vector2(318,y+26),entier(u.hommes),18,OR,gras,true)
		var ou: String = "En campagne"
		if u.lieu in jeu.villes:
			ou = jeu.villes[u.lieu].nom
		if u.vers in jeu.villes and u.route.size():
			ou = "Vers "+jeu.villes[u.vers].nom
		mot(Vector2(55,y+49),ou+"   ·   "+str(int(u.regiments))+" régiments",14,PALE)
		mot(Vector2(283,y+49),str(int(u.vivres))+" j de vivres",13,PALE)
		i+=1
	if not jeu.troupes.has(jeu.choix):
		return
	var unite: Dictionary = jeu.troupes[jeu.choix]
	if not jeu.projet.is_empty():
		var ordre: Dictionary = jeu.projet
		var panneau := Rect2(512,729,576,147)
		boite(panneau,ARDOISE,OR,8,true)
		zone(panneau,"fond")
		mot(Vector2(800,764),unite.nom+"   •   Marche sur "+jeu.villes[ordre.vers].nom,24,IVOIRE,titre,true)
		mot(Vector2(800,793),("%.1f"%ordre.jours).replace(".",",")+" jours   ·   Arrivée prévue le "+ordre.arrivee,17,PALE,texte,true)
		bouton(Rect2(546,812,182,44),"annuler","Annuler  ·  Échap")
		bouton(Rect2(741,812,313,44),"valider","Confirmer la marche  ·  Entrée",true,17)
	else:
		var panneau := Rect2(515,787,570,89)
		zone(panneau,"fond")
		boite(panneau,ARDOISE,CUIVRE,8,true)
		var dest := "Rouen" if jeu.choix==int(jeu.campagne.chefs[0]) and unite.lieu!="rouen" else "Paris"
		if jeu.pont.pret:
			var campagne: bool = unite.route.size()>0
			var consigne := "Clic droit sur une ville française pour préparer la marche"
			if campagne:
				consigne = "Vers "+jeu.villes[unite.vers].nom+"   ·   Clic droit sur une ville pour changer de cap"
			mot(Vector2(800,814),consigne,16,IVOIRE,texte,true)
			bouton(Rect2(537,826,195,35),"suivre","Suivre  ·  F",jeu.suivi)
			if campagne:
				bouton(Rect2(743,826,320,35),"pause","Reprendre  ·  Espace" if jeu.vitesse==0 else "Pause  ·  Espace",true)
			else:
				bouton(Rect2(743,826,320,35),"marche","Préparer la marche vers "+dest,true)
		else:
			mot(Vector2(800,826),"Ouverture de la campagne…",20,OR,titre,true)
			mot(Vector2(800,854),"La carte est déjà accessible.",15,PALE,texte,true)
	if jeu.temps < jeu.fin_avis:
		var w := maxf(320,texte.get_string_size(jeu.avis,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+54)
		boite(Rect2(800-w/2,103,w,44),ARDOISE,CUIVRE,20,true)
		mot(Vector2(800,131),jeu.avis,17,IVOIRE,texte,true)

func navigation():
	var cadre := Rect2(1175,822,401,53)
	zone(cadre,"fond")
	boite(cadre,ARDOISE,CUIVRE,7,true)
	for i in 4:
		var nom: String = ["Europe","Paris","Rouen","Lyon"][i]
		var cle := nom.to_lower()
		var ici: bool = carte.zoom<.51 if i==0 else (carte.centre.distance_to(carte.vec(jeu.villes[cle].p))<.05 and carte.zoom>.51)
		bouton(Rect2(1184+i*97,831,92,35),cle,nom,ici)
	var echelle: String = "Politique" if carte.zoom<.707 else ("Stratégie" if carte.zoom<11.314 else "Terrain")
	var r := Rect2(1354,760,222,48)
	zone(r,"fond")
	boite(r,ARDOISE,CUIVRE,6,true)
	bouton(Rect2(1361,767,35,34),"moins","−",false,20)
	bouton(Rect2(1534,767,35,34),"plus","+",false,20)
	mot(Vector2(1465,790),echelle+"  ×"+str(snappedf(carte.zoom,.01)).replace(".",","),15,IVOIRE,gras,true)
	bouton(Rect2(1225,766,116,36),"pluie","Pluie à Paris",not jeu.campagne.meteo.is_empty())
	var nord := Vector2(1536,146)
	draw_circle(nord,32,ARDOISE,true,-1,true)
	draw_arc(nord,32,0,TAU,64,OR,1.2,true)
	mot(nord+Vector2(0,-11),"N",16,OR,titre,true)
	draw_colored_polygon([nord+Vector2(0,-7),nord+Vector2(10,22),nord+Vector2(0,15),nord+Vector2(-10,22)],OR)
	draw_colored_polygon([nord+Vector2(0,-7),nord+Vector2(10,22),nord+Vector2(0,15)],CUIVRE)
	mot(Vector2(32,112),"GODOT   /   V31    •    ESSAI DE CAMPAGNE",13,IVOIRE,gras,false,4)
	if carte.zoom>carte.precision*2.2:
		mot(Vector2(32,137),"Détails en cours…" if carte.calcul else "Fond agrandi",14,IVOIRE,texte,false,4)

func guide():
	draw_rect(Rect2(0,0,1600,900),Color("04101799"))
	boite(Rect2(434,158,732,571),NUIT,OR,9,true)
	mot(Vector2(800,215),"Prendre le commandement",31,IVOIRE,titre,true)
	var lignes := [
		["Molette","Zoom sur le point visé, de ×0,38 à ×64"],
		["Molette maintenue","Déplacer la carte vers un autre secteur"],
		["Clic gauche","Sélectionner une armée ou identifier une ville"],
		["Clic droit","Préparer un ordre vers une ville française"],
		["Entrée  /  Échap","Confirmer la marche ou renoncer"],
		["Espace  /  1, 2, 3","Pause ou reprise  /  vitesses ×1, ×4, ×10"],
		["F","Suivre le général sélectionné"],
		["A, P, O, L","Europe, Paris, Rouen, Lyon"],
		["C","Consulter les compagnies et leurs commissions"],
		["F5  /  F9","Enregistrer ou reprendre le point d’essai"],
		["R","Recommencer l’essai depuis le 1er mars"]]
	for i in lignes.size():
		mot(Vector2(482,260+i*32),lignes[i][0],17,OR,gras)
		mot(Vector2(684,260+i*32),lignes[i][1],17,IVOIRE)
	mot(Vector2(800,624),"Essai solo de 40 jours. Les parties personnelles restent séparées.",16,PALE,texte,true)
	bouton(Rect2(602,656,396,45),"aide","Revenir à la carte  ·  Échap",true)


func compagnies():
	draw_rect(Rect2(0,0,1600,900),Color("04101799"))
	boite(Rect2(375,145,850,605),NUIT,OR,9,true)
	mot(Vector2(800,201),"Compagnies libres",32,IVOIRE,titre,true)
	var contrat = jeu.campagne.commission
	if contrat:
		mot(Vector2(800,287),contrat.nom,27,OR,titre,true)
		mot(Vector2(800,333),contrat.titre+"   ·   30 jours",22,IVOIRE,titre,true)
		mot(Vector2(800,393),"%d or réservés   ·   %d or versés"%[contrat.prime,contrat.verse],19,PALE,texte,true)
		mot(Vector2(800,453),"Présence cette quinzaine   ·   %d jours sur 15"%contrat.presence,19,IVOIRE,texte,true)
		mot(Vector2(800,525),"Le général doit rester à 15 km ou moins de la compagnie",17,PALE,texte,true)
		mot(Vector2(800,550),"au moins dix jours par quinzaine pour conserver son soutien.",17,PALE,texte,true)
	else:
		var offres: Array = jeu.campagne.offres
		mot(Vector2(800,238),"Au service de "+jeu.troupes[jeu.choix].nom+"   ·   30 jours   ·   Une commission à la fois",18,PALE,texte,true)
		mot(Vector2(800,267),"Le trésor réserve la solde. Gardez la compagnie à 15 km ou moins durant 10 jours sur 15.",15,OR,texte,true)
		for i in range(jeu.page*5,mini(offres.size(),jeu.page*5+5)):
			var ligne: Dictionary = offres[i]
			var y := 291+74*(i%5)
			boite(Rect2(409,y,782,65),ARDOISE,TRAIT,4)
			mot(Vector2(430,y+28),ligne.nom,20,IVOIRE,titre)
			mot(Vector2(430,y+51),"%s   ·   %d km   ·   %d hommes"%[ligne.lieu,ligne.km,ligne.hommes],15,PALE)
			if jeu.campagne.or>=ligne.cout:
				bouton(Rect2(922,y+11,250,43),"b:"+str(int(ligne.id)),"Engager pour %d or"%ligne.cout,false,16)
			else:
				mot(Vector2(1047,y+38),"Fonds insuffisants",16,PALE,texte,true)
		if offres.is_empty():
			mot(Vector2(800,460),"Aucune compagnie libre dans les 420 km.",19,PALE,texte,true)
		if jeu.page>0:
			bouton(Rect2(409,682,176,42),"avant","Précédentes")
		if offres.size()>5*(jeu.page+1):
			bouton(Rect2(1015,682,176,42),"apres","Suivantes")
	bouton(Rect2(654,682,292,42),"fermer","Retour à la carte  ·  Échap",true)
