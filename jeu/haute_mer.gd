extends RefCounted

# Reprendre les deux projections de l'atlas et les positions de la simulation.
# La loupe ne modifie ni la caméra de la campagne, ni le tracé des ordres.
const MONDE := Vector2(11400,14700)
const TOTAL := Rect2(102,188,342,441)
const LOUPE := Rect2(463,188,630,441)
const PAGE := 6
const MER := Color("0a2531")
const CYAN := Color("91e8d6")
const ALERTE := Color("ffb59d")
var actif := false
var port := ""
var filtre := 0
var mode := "cote"
var page := 0
var ports := []
var origine := Vector2.ZERO
var unite := 1.
var vue: SubViewport
var encre: ShaderMaterial
var globale: ShaderMaterial
var trace := PackedVector2Array()
var selection := []

func fond(cadre: Rect2) -> ShaderMaterial:
	var page_atlas := ColorRect.new()
	page_atlas.position=cadre.position-TOTAL.position
	page_atlas.size=cadre.size
	page_atlas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=FileAccess.get_file_as_string("res://atlas.gdshader")
	page_atlas.material=mat
	vue.add_child(page_atlas)
	return mat

func preparer(j):
	if not is_instance_valid(vue):
		vue=SubViewport.new()
		vue.size=Vector2i(LOUPE.end-TOTAL.position)
		vue.disable_3d=true
		vue.transparent_bg=true
		vue.render_target_update_mode=SubViewport.UPDATE_DISABLED
		j.add_child(vue)
		globale=fond(TOTAL)
		globale.set_shader_parameter("debut",Vector2.ZERO)
		globale.set_shader_parameter("etendue",MONDE)
		globale.set_shader_parameter("unite",MONDE.x/TOTAL.size.x)
		encre=fond(LOUPE)
	for mat in [globale,encre]:
		for cle in ["globale","provinces","proprietaires","exploration","grain"]:
			mat.set_shader_parameter(cle,j.terrain.geo.mat.get_shader_parameter(cle))

func cadrer(centre: Vector2,echelle: float):
	unite=clampf(echelle,.8,MONDE.x/LOUPE.size.x)
	var etendue := LOUPE.size*unite
	origine=(centre-etendue*.5).clamp(Vector2.ZERO,MONDE-etendue)
	encre.set_shader_parameter("debut",origine)
	encre.set_shader_parameter("etendue",etendue)
	encre.set_shader_parameter("unite",unite)
	vue.render_target_update_mode=SubViewport.UPDATE_ONCE

func ajuster():
	if trace.size()<2:
		cadrer(trace[0],4.)
		return
	var r := Rect2(trace[0],Vector2.ZERO)
	for p in trace:
		r=r.expand(p)
	var rapport := r.size/(LOUPE.size-Vector2(100,100))
	cadrer(r.get_center(),maxf(rapport.x,rapport.y))

func route(j,m,chemin: Array):
	var c=j.terrain
	trace=PackedVector2Array([c.vec(m.escadres[m.flotte].km)])
	for p in chemin:
		trace.append(c.geo.km(c.vec(p)))
	ajuster()

func ouvrir(j,m):
	if not m.escadres.has(m.flotte) or not j.pont.pret or j.campagne.arret:
		m.signaler(j,"Choisissez une escadre pour consulter la carte maritime.")
		return
	m.annuler()
	j.vitesse=0
	j.glisse=false
	j.annuler()
	j.cartes.effacer()
	j.survol=""
	actif=true
	page=0
	filtre=0
	port=""
	ports=[]
	selection=[]
	preparer(j)
	route(j,m,m.escadres[m.flotte].route)
	m.envoyer(j,"ports")

func distance(p: Dictionary) -> float:
	var route_active: Dictionary=p[mode] if p[mode]!=null else (p.large if p.large!=null else p.cote)
	return float(route_active.km)

func filtrer():
	page=0
	ports.sort_custom(func(a,b):return distance(a)>distance(b))
	selection=ports.filter(func(p):return filtre==0 or (distance(p)>=2000.)==(filtre==1))

func escales(j,m):
	m.escales=false
	mode=m.escadres[m.flotte].mode
	ports=m.ports.filter(func(p):return j.villes.has(p.id))
	filtrer()

func tracer(j,m):
	if m.intention.get("port","")==port and not port.is_empty():
		route(j,m,m.offre.route)

func fermer(m):
	actif=false
	m.annuler()

func entree(j,m,e) -> bool:
	if not actif:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: fermer(m)
			KEY_ENTER,KEY_KP_ENTER: agir(j,m,"cap")
			KEY_LEFT: agir(j,m,"avant")
			KEY_RIGHT: agir(j,m,"apres")
			KEY_PLUS,KEY_KP_ADD: agir(j,m,"plus")
			KEY_MINUS,KEY_KP_SUBTRACT: agir(j,m,"moins")
	elif e is InputEventMouseMotion:
		j.survol=j.vue.cible(e.position)
	elif e is InputEventMouseButton and e.pressed and not e.double_click:
		if e.button_index==MOUSE_BUTTON_LEFT:
			var cle: String=j.vue.cible(e.position)
			if cle=="large/monde":
				cadrer((e.position-TOTAL.position)*MONDE/TOTAL.size,4.)
			elif cle=="large/loupe":
				cadrer(origine+(e.position-LOUPE.position)*unite,unite)
			elif cle.begins_with("large/"):
				agir(j,m,cle.trim_prefix("large/"))
		elif LOUPE.has_point(e.position) and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var facteur := 1./1.5 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.5
			var point: Vector2 = e.position-LOUPE.position
			var niveau := clampf(unite*facteur,.8,MONDE.x/LOUPE.size.x)
			cadrer(origine+point*unite+(LOUPE.size*.5-point)*niveau,niveau)
	return true

func agir(j,m,cle: String):
	if cle=="fermer":
		fermer(m)
		return
	if not m.escadres.has(m.flotte):
		return
	var f: Dictionary=m.escadres[m.flotte]
	match cle.get_slice("/",0):
		"moins","plus":
			cadrer(origine+LOUPE.size*unite*.5,unite*(1.5 if cle=="moins" else 1./1.5))
		"centrer": ajuster()
		"avant","apres":
			page=posmod(page+(-1 if cle=="avant" else 1),maxi(1,ceili(selection.size()/float(PAGE))))
		"filtre":
			filtre=clampi(cle.get_slice("/",1).to_int(),0,2)
			filtrer()
		"port":
			var id := cle.get_slice("/",1)
			if not j.pont.libre() or not selection.any(func(p):return p.id==id and p[f.mode]!=null):
				return
			port=id
			m.tracer(j,{"port":id})
			actif=true
		"large","cote":
			if j.pont.libre() and cle!=f.mode:
				m.action(j,"mer:"+cle)
				mode=cle
				filtrer()
				actif=true
		"cap":
			if m.offre and m.intention.get("port","")==port and not port.is_empty() and j.pont.libre():
				actif=false
				m.action(j,"mer:confirmer")

func projeter(p: Vector2,cadre: Rect2) -> Vector2:
	if cadre==TOTAL:
		return TOTAL.position+p*TOTAL.size/MONDE
	return LOUPE.position+(p-origine)/unite

func marque(v,p: Vector2,nom: String,teinte: Color):
	var largeur: float=v.gras.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+20.
	var ancre := Vector2(clampf(p.x-largeur*.5,LOUPE.position.x+4,LOUPE.end.x-largeur-4),p.y-43 if p.y>LOUPE.position.y+50 else p.y+14)
	v.boite(Rect2(ancre,Vector2(largeur,27)),Color("061420ea"),teinte,4)
	v.mot(ancre+Vector2(10,19),nom,14,teinte,v.gras)

func tracer_carte(v,m,f: Dictionary,cadre: Rect2):
	var j=v.jeu
	var petit := cadre==TOTAL
	var teinte: Color=v.OR if m.offre else CYAN
	var largeur := 1.8 if petit else 3.
	var ligne := PackedVector2Array()
	for point in trace:
		ligne.append(projeter(point,cadre))
	if ligne.size()>1:
		var coins := PackedVector2Array([cadre.position,Vector2(cadre.end.x,cadre.position.y),cadre.end,Vector2(cadre.position.x,cadre.end.y)])
		for segment in Geometry2D.intersect_polyline_with_polygon(ligne,coins):
			if segment.size()>1:
				v.draw_polyline(segment,v.NUIT,largeur+2.5,true)
				v.draw_polyline(segment,teinte,largeur,true)
	for n in selection:
		if n[f.mode]==null:
			continue
		var p := projeter(j.terrain.vec(j.villes[n.id].km),cadre)
		if not cadre.grow(-4).has_point(p):
			continue
		var cle: String="large/port/"+n.id
		var choix: bool=n.id==port or cle==j.survol
		var rayon := (3. if petit else 5.)+(2. if choix else 0.)
		v.draw_circle(p,rayon+2.,v.NUIT,true,-1,true)
		v.draw_circle(p,rayon,v.OR if choix else v.IVOIRE,true,-1,true)
		if not petit:
			v.zone(Rect2(p-Vector2(10,10),Vector2(20,20)),cle)
			if choix:
				marque(v,p,n.nom,v.OR)
	var pivot: Vector2=ligne[0]
	if cadre.grow(-6).has_point(pivot):
		v.draw_circle(pivot,6 if petit else 9,v.NUIT,true,-1,true)
		v.draw_circle(pivot,4 if petit else 6,CYAN,true,-1,true)
		if not petit:
			v.draw_arc(pivot,12.,0,TAU,40,CYAN,1.2,true)
			var depart: String=j.villes[f.port].nom if j.villes.has(f.port) else "Votre escadre"
			if ligne.size()<2 or pivot.distance_to(ligne[-1])>147:
				marque(v,pivot,depart,CYAN)
	if petit:
		var r := Rect2(projeter(origine,TOTAL),LOUPE.size*unite*TOTAL.size/MONDE)
		v.draw_rect(r,v.NUIT,false,3.)
		v.draw_rect(r,v.OR,false,1.)
	elif ligne.size()>1:
		var bout: Vector2=ligne[-1]
		if cadre.grow(-10).has_point(bout):
			v.draw_arc(bout,10,0,TAU,40,teinte,2.,true)
			if not m.offre and j.villes.has(f.destination):
				marque(v,bout,j.villes[f.destination].nom,CYAN)
	v.draw_rect(cadre.grow(1),v.CUIVRE,false,1.)

func texte_court(v,s: String,maxi_px: int) -> String:
	var n := s.length()
	while n>0 and v.gras.get_string_size(s.left(n),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>maxi_px:
		n-=1
	return s if n==s.length() else s.left(n)+"…"

func liste_ports(v,m,f: Dictionary):
	var j=v.jeu
	v.mot(Vector2(1114,168),"Escales du royaume",21,v.IVOIRE,v.titre)
	for i in 3:
		v.bouton(Rect2(1114+i*129,188,121,38),"large/filtre/"+str(i),["Toutes","2 000 km et +","Plus près"][i],filtre==i,14)
	if selection.is_empty():
		var motif := "Aucune escale de ce type." if j.pont.libre() else "Recherche des escales…"
		v.mot(Vector2(1306,403),motif,17,v.PALE,v.texte,true)
	for i in PAGE:
		var k := page*PAGE+i
		if k>=selection.size():
			break
		var p: Dictionary=selection[k]
		var cle: String="large/port/"+p.id
		var y := 237+i*57
		var actif_ici: bool=p.id==port
		var possible: bool=p[f.mode]!=null
		var cadre := Rect2(1114,y,379,52)
		v.boite(cadre,Color("224955") if actif_ici or j.survol==cle else MER,v.OR if actif_ici else v.TRAIT,4)
		v.mot(Vector2(1129,y+22),texte_court(v,p.nom,217),16,v.OR if actif_ici else v.IVOIRE,v.gras)
		v.mot(Vector2(1129,y+42),v.entier(distance(p))+" km",14,v.PALE)
		var jours: String=("%.1f j"%p[f.mode].jours).replace(".",",") if possible else "Indisponible"
		v.mot(Vector2(1434,y+32),jours,16,CYAN if possible else ALERTE,v.gras,true)
		if possible:
			v.zone(cadre,cle)
	var pages := maxi(1,ceili(selection.size()/float(PAGE)))
	if pages>1:
		v.bouton(Rect2(1114,589,114,40),"large/avant","←   Préc.",false,15)
		v.bouton(Rect2(1380,589,113,40),"large/apres","Suiv.   →",false,15)
	v.mot(Vector2(1304,615),"%d / %d"%[page+1,pages],15,v.PALE,v.gras,true)

func bilan(v,m,f: Dictionary):
	var j=v.jeu
	var pret: bool=j.pont.libre() and not m.offre.is_empty() and not port.is_empty() and m.intention.get("port","")==port
	v.boite(Rect2(102,650,1391,94),MER,v.TRAIT,4)
	if pret:
		var r: Dictionary=m.offre
		v.mot(Vector2(127,689),"Cap sur "+r.nom,24,v.IVOIRE,v.titre)
		var jours: float=r.get("saison",r.jours)
		var facteur := "vents et saisons" if r.has("saison") else "allure actuelle"
		var duree := "%s km   ·   %.1f j estimés   ·   %s"%[v.entier(roundi(r.km)),jours,facteur]
		if f.heures:
			duree+="    ·    + %d h au port"%f.heures
		v.mot(Vector2(128,723),duree.replace(".",","),17,CYAN,v.gras)
		v.draw_line(Vector2(662,664),Vector2(662,731),v.TRAIT)
		var cale: bool=f.get("soute")!=null
		var titre := "CALE   ·   %d JOURS DE HAUTE MER"%f.soute if cale else "MARGE SANS RAVITAILLEMENT"
		var reste := "Si tout le trajet se fait au large   %+.1f j"%(f.soute-jours) if cale else "Eau   %+.1f j       Vivres   %+.1f j"%[f.eau-jours,f.vivres-jours]
		var provision: float=f.soute if cale else minf(f.eau,f.vivres)
		v.mot(Vector2(686,684),titre,14,v.OR,v.gras)
		v.mot(Vector2(686,720),reste.replace(".",","),17,ALERTE if provision<jours else CYAN,v.gras)
		v.bouton(Rect2(1142,669,325,56),"large/cap","Confirmer le cap   ·   Entrée",true,17)
	else:
		var titre := "Choisissez une escale pour vérifier le trajet."
		if not j.pont.libre():
			titre="Calcul des voies de mer…"
		elif not f.route.is_empty():
			titre="En route vers "+(j.villes[f.destination].nom if j.villes.has(f.destination) else "le point choisi")
		v.mot(Vector2(127,688),titre,23,v.IVOIRE,v.titre)
		v.mot(Vector2(128,721),"Cliquez sur la carte du monde pour déplacer la loupe, puis sur un port pour préparer le cap.",17,v.PALE)
		var reserve := "CALE   ·   %d JOURS AU LARGE"%f.soute if f.get("soute")!=null else "RÉSERVES À BORD"
		v.mot(Vector2(1287,688),reserve,14,v.OR,v.gras,true)
		v.mot(Vector2(1287,721),("Eau %.1f j   ·   Vivres %.1f j"%[f.eau,f.vivres]).replace(".",","),17,CYAN,v.gras,true)
	var note := "Le mode change dès le clic. Le cap reste à confirmer. Au large, la cale fournit l’eau et les vivres."
	if pret and m.offre.has("saison"):
		note="La liste suppose une allure constante. La prévision de traversée tient compte des vents et des saisons."
	if f.sillage and pret:
		note="Confirmer ce cap met fin au suivi de la flotte de tête."
	v.mot(Vector2(104,799),note,16,ALERTE if f.sillage and pret else v.PALE)
	v.bouton(Rect2(1156,769,337,48),"large/fermer","Retour à l’escadre   ·   Échap",false,16)

func dessiner(v,m):
	if not m.escadres.has(m.flotte) or not is_instance_valid(vue):
		return
	var f: Dictionary=m.escadres[m.flotte]
	v.draw_rect(Rect2(0,0,1600,900),Color("061721ca"))
	v.zone(Rect2(0,0,1600,900),"large/fond")
	v.ecrin(Rect2(63,52,1474,795))
	v.draw_texture_rect(v.gravure.boussole(),Rect2(102,73,61,61),false)
	v.mot(Vector2(180,115),"Grand large",33,v.IVOIRE,v.titre)
	v.mot(Vector2(414,109),texte_court(v,f.nom,347)+"    /    "+v.jeu.campagne.date,16,v.OR,v.gras)
	v.mot(Vector2(982,108),"NAVIGATION",14,v.PALE,v.gras)
	v.bouton(Rect2(1114,79,184,47),"large/cote","Cabotage",f.mode=="cote",16)
	v.bouton(Rect2(1309,79,184,47),"large/large","Haute mer",f.mode=="large",16)
	v.mot(Vector2(103,168),"Monde",21,v.IVOIRE,v.titre)
	v.mot(Vector2(281,166),"1 000 km par carreau",14,v.PALE)
	v.mot(Vector2(464,168),"Loupe",21,v.IVOIRE,v.titre)
	v.mot(Vector2(547,167),"%.0f km"%[unite*100.],14,v.PALE)
	v.draw_line(Vector2(643,162),Vector2(743,162),v.OR,1.8)
	for x in [643,743]:
		v.draw_line(Vector2(x,157),Vector2(x,167),v.OR,1.8)
	v.bouton(Rect2(800,142,171,35),"large/centrer","Recentrer",false,14)
	v.bouton(Rect2(980,142,52,35),"large/moins","−",false,19)
	v.bouton(Rect2(1041,142,52,35),"large/plus","+",false,19)
	v.draw_texture_rect(vue.get_texture(),Rect2(TOTAL.position,Vector2(vue.size)),false)
	v.zone(TOTAL,"large/monde")
	v.zone(LOUPE,"large/loupe")
	tracer_carte(v,m,f,TOTAL)
	tracer_carte(v,m,f,LOUPE)
	liste_ports(v,m,f)
	bilan(v,m,f)
