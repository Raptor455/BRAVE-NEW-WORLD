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
var page_arm := 0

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
	jeu.cartes.noms(self)
	localites()
	for u in jeu.campagne.unites:
		colonne(u)
	jeu.marine.flottes(self)
	pluie()
	entete()
	if not jeu.marine.active:
		commandement()
	navigation()
	jeu.marine.panneau(self)
	jeu.cartes.dessiner(self)
	if jeu.aide:
		guide()
	jeu.armees.dessiner(self)
	jeu.session.dessiner(self)
	if jeu.fiche and jeu.troupes.has(jeu.choix):
		etat_troupe(jeu.troupes[jeu.choix])
	if jeu.registre.ouvert:
		jeu.registre.dessiner(self)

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
		if carte.zoom<6 or carte.geo.poids>.7:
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
	return p+Vector2(0,-maxf(40,jeu.terrain.zoom*1.96+36) if u.get("lieu","")!="" else -44)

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
		else:
			draw_circle(p,8,NUIT)
			mot(p+Vector2(0,5),"?" if u.get("incertain",false) else "•",14,OR,gras,true)
		return
	var select: bool = int(u.id)==jeu.choix
	var f := fanion(u)
	if select:
		draw_arc(p,maxf(12,minf(carte.zoom*2.4,31)),0,TAU,64,OR,1.8,true)
	var sens := -1 if f.y>p.y else 1
	draw_line(f+Vector2(0,14*sens),f+Vector2(0,26*sens),NUIT,4,true)
	draw_line(f+Vector2(0,14*sens),f+Vector2(0,26*sens),OR,2,true)
	var w := 108.0 if carte.zoom<.7 else maxf(149.,gras.get_string_size(u.nom+"  ·  "+entier(u.hommes),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+54)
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
	zone(Rect2(264,9,102,55),"conseil")
	mot(Vector2(278,31),"CONSEIL  ·  G",12,OR if jeu.survol=="conseil" else PALE,gras)
	mot(Vector2(278,54),entier(jeu.campagne.or)+" or",18,OR,titre)
	bouton(Rect2(373,18,137,37),"compagnies","Compagnies  ·  C",jeu.campagne.get("commission")!=null,14)
	bouton(Rect2(517,18,113,37),"batailles","Batailles  ·  B",false,14)
	mot(Vector2(800,28),"B R A V E   N E W   W O R L D",17,OR,titre,true)
	mot(Vector2(800,56),jeu.campagne.date,22,IVOIRE,titre,true)
	for j in [-1,1]:
		var p := Vector2(800+j*155,36)
		draw_line(p,p+Vector2(j*9,0),TRAIT)
		draw_colored_polygon([p+Vector2(-4,0),p+Vector2(0,4),p+Vector2(4,0),p+Vector2(0,-4)],OR)
	bouton(Rect2(984,18,123,37),"gestion","Partie  ·  F2",false,14)
	if jeu.partenaire:
		mot(Vector2(1319,42),"L’hôte contrôle l’horloge",18,OR,titre,true)
		bouton(Rect2(1535,18,40,37),"aide","?",false,20)
		return
	mot(Vector2(1178,42),"En pause" if jeu.vitesse==0 else "En marche",16,OR,titre,true)
	bouton(Rect2(1249,18,70,37),"v0","Pause",jeu.vitesse==0)
	for i in 3:
		var n: int = [1,4,10][i]
		bouton(Rect2(1324+55*i,18,50,37),"v"+str(n),"×"+str(n),jeu.vitesse==n)
	bouton(Rect2(1535,18,40,37),"aide","?",false,20)

func commandement():
	var n: int = jeu.troupes.size()
	if page_arm*5>=n:
		page_arm=0
	var depart := page_arm*5
	var dy := 70*(mini(5,maxi(2,n-depart))-2)
	var r := Rect2(24,677-dy,373,198+dy)
	boite(r,ARDOISE,CUIVRE,8,true)
	zone(r,"fond")
	mot(Vector2(45,706-dy),"ARMÉES ROYALES",16,OR,titre)
	bouton(Rect2(223,685-dy,159,28),"atelier","Créer un régiment  ·  T",false,13)
	if n>5:
		bouton(Rect2(24,638-dy,175,34),"liste","Autres armées   ›",false,14)
	var i := 0
	for id in jeu.troupes.keys().slice(depart,depart+5):
		var u: Dictionary = jeu.troupes[id]
		var y := 720+i*70-dy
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
		mot(Vector2(55,y+49),ou+"   ·   "+str(int(u.regiments))+(" régiments" if u.regiments>1 else " régiment"),14,PALE)
		mot(Vector2(283,y+49),str(int(u.vivres))+" j de vivres",13,PALE)
		i+=1
	if not jeu.troupes.has(jeu.choix):
		return
	var unite: Dictionary = jeu.troupes[jeu.choix]
	if not jeu.projet.is_empty():
		proposition(unite)
	else:
		var panneau := Rect2(515,787,570,89)
		zone(panneau,"fond")
		boite(panneau,ARDOISE,CUIVRE,8,true)
		var dest := "Rouen" if jeu.choix==int(jeu.campagne.chefs[0]) and unite.lieu!="rouen" else "Paris"
		if jeu.pont.pret:
			var campagne: bool = unite.route.size()>0
			var consigne := "Clic droit sur une ville ou sur le terrain pour préparer la marche"
			if campagne:
				var objectif: String = jeu.villes[unite.vers].nom if jeu.villes.has(unite.vers) else "la campagne"
				consigne = "Vers "+objectif+"   ·   Clic droit pour changer de cap"
			mot(Vector2(800,814),consigne,16,IVOIRE,texte,true)
			bouton(Rect2(537,826,95,35),"suivre","Suivre  ·  F",jeu.suivi,14)
			bouton(Rect2(638,826,95,35),"fiche","État  ·  I",unite.get("allure")=="force",14)
			if campagne:
				bouton(Rect2(743,826,107,35),"halte","Halte  ·  H")
				bouton(Rect2(859,826,204,35),"pause","Reprendre  ·  Espace" if jeu.vitesse==0 else "Pause  ·  Espace",true)
			else:
				bouton(Rect2(743,826,320,35),"marche","Préparer la marche vers "+dest,true)
		elif jeu.pont.processus.is_empty():
			if OS.get_environment("BNW_COOP").is_empty():
				mot(Vector2(800,814),"Repartir au 1er mars, puis F9 pour charger le dernier point.",15,PALE,texte,true)
				bouton(Rect2(660,825,280,36),"relancer","Relancer la simulation",true)
			else:
				mot(Vector2(800,835),"Rouvrez les deux postes pour reprendre.",16,PALE,texte,true)
		else:
			mot(Vector2(800,826),"Ouverture de la campagne…",20,OR,titre,true)
			mot(Vector2(800,854),"La carte est déjà accessible.",15,PALE,texte,true)
	if jeu.temps < jeu.fin_avis:
		var w := maxf(320,texte.get_string_size(jeu.avis,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+54)
		boite(Rect2(800-w/2,103,w,44),ARDOISE,CUIVRE,20,true)
		mot(Vector2(800,131),jeu.avis,17,IVOIRE,texte,true)

func etat_troupe(u: Dictionary):
	var fatigue: float=u.get("fatigue",0)
	var forcee: bool=u.get("allure")=="force"
	var camp: String=u.get("camp","")
	var ton := Color("a3e3c0") if fatigue<45 else (OR if fatigue<=70 else Color("ffae8c"))
	var position: String=jeu.villes[u.lieu].nom if u.lieu in jeu.villes else "En campagne"
	if not u.route.is_empty():
		position="Vers "+jeu.villes[u.vers].nom if u.vers in jeu.villes else "En marche"
	draw_rect(Rect2(0,0,1600,900),Color("031016ac"))
	zone(Rect2(0,0,1600,900),"fond")
	boite(Rect2(432,134,736,632),NUIT,OR,9,true)
	mot(Vector2(474,178),"ÉTAT DE L’ARMÉE     /     "+jeu.campagne.date.to_upper(),14,OR,gras)
	mot(Vector2(474,225),u.nom,32,IVOIRE,titre)
	mot(Vector2(475,253),position+"    ·    "+entier(u.hommes)+" hommes    ·    %d régiments"%u.regiments,17,PALE)
	draw_line(Vector2(474,278),Vector2(1126,278),TRAIT)
	mot(Vector2(475,314),"Fatigue    %d / 100"%roundi(fatigue),18,ton,gras)
	mot(Vector2(868,314),("%.1f jours de vivres"%u.vivres).replace(".",","),18,IVOIRE,gras)
	draw_rect(Rect2(475,331,335,9),MER)
	draw_rect(Rect2(475,331,335*fatigue/100,9),ton)
	draw_rect(Rect2(475+335*.70,327,2,17),IVOIRE)
	mot(Vector2(868,341),"Sans ravitaillement",15,PALE)
	var effet := "La marche ralentit de 15 % au-delà de 70 de fatigue."
	if fatigue>70:
		effet="Fatigue élevée. La vitesse de marche est réduite de 15 %."
	mot(Vector2(475,375),effet,16,ton if fatigue>70 else PALE)
	mot(Vector2(475,429),"ALLURE DE MARCHE",15,OR,gras)
	for j in 2:
		var x := 475+333*j
		var active: bool=forcee if j else not forcee
		bouton(Rect2(x,445,317,43),"force" if j else "norm","Marche forcée" if j else "Allure normale",active,17)
		mot(Vector2(x+4,519),"+25 % de vitesse, +50 % d’usure" if j else "Vitesse de référence",16,IVOIRE)
		mot(Vector2(x+4,545),"+9 de fatigue par jour sur route" if j else "+4 de fatigue par jour sur route",15,PALE)
	draw_line(Vector2(475,570),Vector2(1125,570),TRAIT)
	mot(Vector2(475,602),"HALTE ET REPOS",15,OR,gras)
	var repos := "Sur une place française, les hommes récupèrent jusqu’à 20 points par jour."
	if not u.route.is_empty():
		repos="H arrête la colonne. Elle pourra se reposer dès le prochain jour."
	elif camp=="possible":
		repos="En campagne, le repos passe de 8 à 15 points par jour une fois le camp prêt."
		bouton(Rect2(475,662,315,55),"camp","Établir un camp   ·   1 jour")
	elif camp=="travaux":
		repos="Camp en construction. Un départ mettra fin aux travaux."
	elif camp=="pret":
		repos="Camp établi. Repos de 15 points par jour jusqu’au départ."
	mot(Vector2(475,632),repos,16,IVOIRE)
	bouton(Rect2(810,662,315,55),"retour_carte","Retour à la carte   ·   Échap",true,17)

func proposition(unite: Dictionary):
	var ordre: Dictionary = jeu.projet
	var avec: bool = ordre.has("comparaison")
	var etranger: bool = ordre.get("autorisation")!=null
	var fond := Rect2(413,579,754,301)
	boite(fond,Color("0b1c25fc"),OR,8,true)
	zone(fond,"fond")
	var nom: String = ordre.nom if ordre.vers!="" else "un point de campagne"
	var forcee: bool=ordre.get("allure")=="force"
	mot(Vector2(447,605),"ORDRE DE MARCHE    /    "+str(unite.nom).to_upper(),12,OR,gras)
	mot(Vector2(447,636),"Vers "+nom,25,IVOIRE,titre)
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
	bouton(Rect2(1175,766,100,36),"marine","Marine  ·  N",jeu.marine.active,14)
	bouton(Rect2(1281,766,66,36),"pluie","Pluie",not jeu.campagne.meteo.is_empty(),14)
	bouton(Rect2(1376,124,110,40),"atlas","Atlas   ·   J",false,15)
	var nord := Vector2(1536,146)
	draw_circle(nord,32,ARDOISE,true,-1,true)
	draw_arc(nord,32,0,TAU,64,OR,1.2,true)
	mot(nord+Vector2(0,-11),"N",16,OR,titre,true)
	draw_colored_polygon([nord+Vector2(0,-7),nord+Vector2(10,22),nord+Vector2(0,15),nord+Vector2(-10,22)],OR)
	draw_colored_polygon([nord+Vector2(0,-7),nord+Vector2(10,22),nord+Vector2(0,15)],CUIVRE)
	if not jeu.marine.active:
		bouton(Rect2(1114,124,118,40),"journal","Journal  ·  U",jeu.registre.ouvert,15)
		bouton(Rect2(1245,124,118,40),"courbes","Relief  ·  K",jeu.courbes,15)
		if jeu.courbes:
			boite(Rect2(1114,174,372,66),NUIT,CUIVRE,6,true)
			zone(Rect2(1114,174,372,66),"fond")
			mot(Vector2(1130,196),"ALTITUDE    /    COURBES DE 100 M" if carte.zoom>=1.8 else "ALTITUDE    /    ZOOMEZ POUR LES COURBES",13,OR,gras)
			for i in 4:
				var x := 1131+88*i
				draw_rect(Rect2(x,210,16,13),Color(["b7c491","dcbe7a","ac7046","f3e5c7"][i]))
				mot(Vector2(x+22,222),["0 m","750 m","2 000 m","3 000 m"][i],13,IVOIRE)
		if jeu.registre.cible>=0 and jeu.vitesse>0:
			boite(Rect2(628,164,344,35),NUIT,OR,6)
			mot(Vector2(800,187),"Pause prévue le "+jeu.Calendrier.date(jeu.registre.cible),16,OR,gras,true)
	if jeu.coop.is_empty():
		mot(Vector2(32,112),"CAMPAGNE   /   EUROPE OCCIDENTALE",13,IVOIRE,gras,false,4)
	else:
		var poste: String = "INVITÉ" if jeu.partenaire else "HÔTE"
		mot(Vector2(32,112),"COOPÉRATION   /   "+poste+"    ·    "+jeu.coop.nom.to_upper(),15,IVOIRE,gras,false,4)

func guide():
	draw_rect(Rect2(0,0,1600,900),Color("041017a6"))
	zone(Rect2(0,0,1600,900),"fond")
	boite(Rect2(214,94,1172,709),NUIT,OR,9,true)
	mot(Vector2(800,145),"Prendre le commandement",31,IVOIRE,titre,true)
	mot(Vector2(800,176),"France   ·   Campagne de 1607   ·   Nord en haut",16,PALE,texte,true)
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
		["I  /  H","État et allure de l’armée  /  Halte"],
		["G","Réunir le Conseil du royaume"],
		["T","Dessiner et lever un régiment"],
		["C","Engager une compagnie libre"],
		["N","Commander la marine et les chantiers"],
		["B","Jouer un siège ou un exercice"],
		["F2","Gérer la partie et les copies JSON"],
		["F5  /  F9","Enregistrer  /  Charger après confirmation"]]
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
	bouton(Rect2(602,705,396,51),"aide","Revenir à la carte  ·  Échap",true)
