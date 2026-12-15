extends "res://etat_major.gd"

# La vue d’ensemble est dans la projection de calcul du jeu, en kilomètres.
# Une loupe indépendante permet de consulter l’Atlantique sans déplacer l’armée.
const MONDE := Vector2(11400,14700)
const TOTAL := Rect2(62,119,570,735)
const LOUPE := Rect2(682,184,856,456)
const PAS := [8.,5.,2.5,1.]
var ici := Vector2.ZERO
var origine := Vector2.ZERO
var niveau := 1
var cible_ville := ""
var supports := []
var meridiens := PackedVector2Array()
var vue_initiale := PackedVector2Array()

func _ready():
	super()
	visible=false
	var encre := Shader.new()
	encre.code=FileAccess.get_file_as_string("res://atlas.gdshader")
	for cadre in [TOTAL,LOUPE]:
		var page := ColorRect.new()
		page.position=cadre.position
		page.size=cadre.size
		page.show_behind_parent=true
		page.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader=encre
		page.material=mat
		add_child(page)
		supports.append(mat)

func limites(a: Vector2,b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var coins := [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y),a]
	for j in 4:
		for i in 24:
			var repere: Vector2=carte.geo.km(coins[j].lerp(coins[j+1],i/24.))
			pts.append(TOTAL.position+repere.clamp(Vector2.ZERO,MONDE)/20.)
	pts.append(pts[0])
	return pts

func ouvrir():
	carte=jeu.terrain
	if not carte.geo.disponibles:
		return
	jeu.rythme(0)
	jeu.glisse=false
	jeu.cartes.effacer()
	jeu.annuler()
	jeu.survol=""
	meridiens=limites(Vector2(-2600,-2200),Vector2(3150,2050))
	var marge: Vector2=carte.MILIEU/carte.zoom
	vue_initiale=limites(carte.centre-marge,carte.centre+marge)
	for mat in supports:
		for cle in ["globale","provinces","proprietaires","exploration","grain"]:
			mat.set_shader_parameter(cle,carte.geo.mat.get_shader_parameter(cle))
	supports[0].set_shader_parameter("debut",Vector2.ZERO)
	supports[0].set_shader_parameter("etendue",MONDE)
	supports[0].set_shader_parameter("unite",20.)
	niveau=1
	viser(carte.geo.km(carte.centre))
	visible=true

func viser(p: Vector2):
	ici=p.clamp(Vector2.ZERO,MONDE-Vector2.ONE)
	cible_ville=""
	var marge: Vector2=LOUPE.size*PAS[niveau]*.5
	origine=(ici-marge).clamp(Vector2.ZERO,MONDE-2*marge)
	supports[1].set_shader_parameter("debut",origine)
	supports[1].set_shader_parameter("etendue",2*marge)
	supports[1].set_shader_parameter("unite",PAS[niveau])
	var dist := 1e9
	for n in jeu.villes.values():
		if not n.has("km"):
			continue
		var d: float=carte.vec(n.km).distance_to(ici)
		if d<dist and d<minf(15*PAS[niveau],56):
			cible_ville=n.id
			dist=d
	queue_redraw()

func point_vise() -> Vector2:
	return ici if cible_ville=="" else carte.vec(jeu.villes[cible_ville].km)

func accessible() -> bool:
	var p: Vector2=carte.geo.nord(point_vise())
	return Rect2(-2600,-2200,5750,4250).has_point(p) and carte.geo.revele(point_vise())

func entree(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_J: visible=false
			KEY_ENTER,KEY_KP_ENTER: rejoindre()
			KEY_PLUS,KEY_KP_ADD: echelle(1)
			KEY_MINUS,KEY_KP_SUBTRACT: echelle(-1)
	elif e is InputEventMouseMotion:
		jeu.survol=cible(e.position)
		queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			echelle(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			var cle := cible(e.position)
			match cle:
				"retour": visible=false
				"ouvrir": rejoindre()
				"ici": viser(carte.geo.km(carte.centre))
				"plus": echelle(1)
				"moins": echelle(-1)
				_:
					if TOTAL.has_point(e.position):
						viser((e.position-TOTAL.position)*20.)
					elif LOUPE.has_point(e.position):
						viser(origine+(e.position-LOUPE.position)*PAS[niveau])

func echelle(sens: int):
	niveau=clampi(niveau+sens,0,PAS.size()-1)
	viser(ici)

func rejoindre():
	if not accessible():
		return
	jeu.suivi=false
	var p: Vector2=carte.geo.nord(point_vise())
	carte.situer([p.x,p.y],3 if cible_ville!="" else 1.35)
	visible=false

func epingle(p: Vector2,r: float):
	draw_circle(p,r+1,NUIT,false,4,true)
	draw_circle(p,r,OR,false,2,true)
	draw_circle(p,2,IVOIRE,true,-1,true)

func _draw():
	if not visible:
		return
	zones.clear()
	# Les deux cadres laissent apparaître les cartes derrière les légendes.
	for r in [Rect2(0,0,62,900),Rect2(62,0,570,119),Rect2(62,854,570,46),Rect2(632,0,50,900),
		Rect2(682,0,856,184),Rect2(682,640,856,260),Rect2(1538,0,62,900)]:
		draw_rect(r,NUIT)
	for r in [TOTAL,LOUPE]:
		draw_rect(r.grow(1),CUIVRE,false,1.5)
	mot(Vector2(62,58),"L’Atlas de la Couronne",35,IVOIRE,titre)
	mot(Vector2(63,92),"FRANCE    /    "+jeu.campagne.date.to_upper()+"    /    ATLANTIQUE ET EUROPE",14,OR,gras)
	mot(Vector2(682,56),"Carte générale et carte de détail",25,IVOIRE,titre)
	mot(Vector2(682,93),"Cliquez sur une carte pour déplacer la loupe. La molette règle le grossissement.",17,PALE)
	bouton(Rect2(1350,30,188,45),"retour","Fermer   ·   Échap")
	draw_line(Vector2(682,117),Vector2(1538,117),TRAIT)
	mot(Vector2(682,158),"LOUPE     /     "+("%.1f km par pixel"%PAS[niveau]).replace(".",","),15,OR,gras)
	bouton(Rect2(1253,131,180,38),"ici","Revenir au cadrage")
	bouton(Rect2(1440,131,45,38),"moins","−",false,20)
	bouton(Rect2(1493,131,45,38),"plus","+",false,20)
	draw_polyline(meridiens,Color("fff1caad"),1.4,true)
	draw_polyline(vue_initiale,Color("fffae8"),2,true)
	draw_rect(Rect2(TOTAL.position+origine/20.,LOUPE.size*PAS[niveau]/20.),OR,false,2)
	epingle(TOTAL.position+point_vise()/20.,5)
	var point: Vector2 = LOUPE.position+(point_vise()-origine)/PAS[niveau]
	var pris := [Rect2(point-Vector2(22,22),Vector2(44,44))]
	var liste: Array = jeu.villes.values()
	liste.sort_custom(func(a,b):return int(a.get("capitale",false))>int(b.get("capitale",false)))
	for n in liste:
		if not n.has("km") or n.id==cible_ville:
			continue
		var p: Vector2=LOUPE.position+(carte.vec(n.km)-origine)/PAS[niveau]
		if not LOUPE.grow(-6).has_point(p):
			continue
		var important: bool=n.get("capitale",false)
		draw_circle(p,4 if important else 2,NUIT,true,-1,true)
		draw_circle(p,2.6 if important else 1.5,IVOIRE,true,-1,true)
		if not important and niveau<2:
			continue
		var taille := 17 if important else 14
		var nom := Rect2(p+Vector2(7,-13),Vector2(texte.get_string_size(n.nom,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x,24))
		if LOUPE.encloses(nom) and not pris.any(func(rect):return rect.intersects(nom)):
			pris.append(nom.grow(6))
			mot(p+Vector2(7,5),n.nom,taille,IVOIRE,texte,false,4)
	epingle(point,10)
	var rubrique := "Point de la carte"
	if cible_ville!="":
		rubrique=jeu.villes[cible_ville].nom
	elif not carte.geo.revele(ici):
		rubrique="Région inexplorée"
	elif not accessible():
		rubrique="Hors de la zone de commandement"
	mot(Vector2(682,693),rubrique,27,IVOIRE,titre)
	var km: Vector2=carte.geo.km(carte.centre)
	mot(Vector2(682,725),"À "+entier(km.distance_to(point_vise()))+" km du centre de la vue actuelle    ·    Distance sur la carte de campagne",16,PALE)
	draw_line(Vector2(682,755),Vector2(1538,755),TRAIT)
	mot(Vector2(682,793),"Le contour blanc délimite le secteur jouable.",16,IVOIRE)
	mot(Vector2(682,822),"Les hachures cachent les terres et mers inconnues au départ.",15,PALE)
	if accessible():
		bouton(Rect2(1200,777,338,62),"ouvrir","Centrer la campagne   ·   Entrée",true,17)
	else:
		mot(Vector2(1370,813),"Consultation uniquement",17,OR,gras,true)
	mot(Vector2(62,880),"Projection de campagne   ·   Carreaux de 1 000 km",14,PALE)
