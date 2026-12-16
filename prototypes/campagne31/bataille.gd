extends "res://registre_batailles.gd"

# Les positions, formations et effectifs sont ceux des moteurs de bataille.
# Le repère tactique tourne à l'écran pour garder le nord en haut. Les ordres
# empruntent exactement le chemin inverse de l'affichage.
const MILIEU := Vector2(642,454)
const CHAMP := Rect2(0,74,1284,762)
const MINI := Rect2(1304,693,276,129)
const BLEU := Color("255aab")
const ROUGE := Color("a13b33")
const BLEU_CLAIR := Color("a7dbff")
const ROSE := Color("ffc1ab")
const SAUGE := Color("95bcb0")
const VERDURE := Color("a2a66c")
const FORMES := [
	["ligne","Ligne"],["rangs2","Deux rangs"],["rangs3","Trois rangs"],
	["croissant","Croissant"],["tenaille","Tenaille"],["coin","Coin"],
	["damier","Damier"],["orbe","Orbe"],["colonne","Colonne"],
	["hold","Tenir"],["push","Pousser"],["back","Repli"]
]
const ESCADRE := [
	["ligne","Ligne"],["colonne","Colonne"],["halte","Halte"],
	["feu","Feu"],["abordage","Abordage"],["voile","Voilure"],["allure","Pleine voile"]
]

# Masques calculés par les critères de la bataille 1607.
const MANOEUVRES := [
	["roul",1,"Feu roulant"],["salve",1,"Salve"],["hold",1,"Feu retenu"],
	["h",2,"Hérisson   H"],["dig",4,"Retrancher   B"],["carac",8,"Caracole   C"]
]
const TOUCHES_ORDRES := {KEY_G:"cycle",KEY_H:"h",KEY_B:"dig",KEY_C:"carac"}
const VITESSES := ["v:1","v:8","v:40"]

var etat := {}
var centre := Vector2.ZERO
var zoom := 1.0
var nord := 0.0
var naval := false
var sol: Texture2D
var iles := []
var selection := []
var par_carre := false
var raccourcis := {}
var avis_groupe := ""
var fin_avis_groupe := -1.0
var repere := -1
var page := 0
var cadence := 0
var reprise := 8
var retard := 0.0
var glisse := false
var souris := Vector2.ZERO
var rectangle := false
var premier := Vector2.ZERO
var suivre := false
var attente := ""
var debut_ordre := 0.0
var precedent := {}
var secondes := 0.0
var duree_transition := 0.0
var transition := 0.0
var marque := Vector2.ZERO
var derniere_marque := -5.0
var vagues := []
var confirmation := false

# L'ondulation n'a pas d'effet de simulation. Les caps et le vent arrivent
# de naval.html et les coordonnées de texture suivent le déplacement du plan.
const MER_ANIMEE := """
shader_type canvas_item;
uniform vec2 centre;
uniform float zoom;
uniform vec2 vent;
float valeur(vec2 p){
	vec3 q = fract(p.xyx*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float bruit(vec2 p){
	vec2 q=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(valeur(q),valeur(q+vec2(1,0)),f.x),mix(valeur(q+vec2(0,1)),valeur(q+vec2(1,1)),f.x),f.y);
}
void fragment(){
	vec2 p=(UV*vec2(1600.0,900.0)-vec2(642.0,454.0))/zoom+centre;
	vec2 dir=vec2(vent.y,-vent.x);
	vec2 ondulation=vec2(dot(dir,p),dot(vent,p)+TIME*7.0);
	float prof=bruit(p*.0014)*.6+bruit(p*.003)*.4;
	float houle=bruit(ondulation*vec2(.007,.026));
	float detail=bruit(ondulation*vec2(.03,.155)+houle*1.8);
	float crete=bruit(ondulation*vec2(.016,.08)+houle*2.5);
	vec3 eau=mix(vec3(.10,.245,.316),vec3(.19,.408,.462),prof);
	eau+=.042*(houle-.25)+.026*(detail-.5)+.10*smoothstep(.7,1.0,crete)*detail;
	eau*=1.0-.13*length(UV-.5);
	COLOR=vec4(eau,1.0);
}
"""

var eau := ColorRect.new()
var surface := ShaderMaterial.new()
var planches := {}
var pavillons := {}

func _init():
	hide()

func _ready():
	super()
	var onde := Shader.new()
	onde.code = MER_ANIMEE
	surface.shader = onde
	eau.material = surface
	eau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eau.size = Vector2(1600,900)
	eau.show_behind_parent = true
	eau.hide()
	add_child(eau)
	var vent := RandomNumberGenerator.new()
	vent.seed = 1607
	for i in 850:
		vagues.append(Vector3(vent.randf_range(-2000,8000),vent.randf_range(-1800,5800),vent.randf_range(.3,1.0)))

func envoyer(action: String, champs:={}):
	var paquet := {"type":"bataille","action":action}
	paquet.merge(champs,true)
	jeu.pont.ajouter(paquet)

func ouvrir():
	if visible or not jeu.pont.pret or jeu.campagne.arret:
		return
	jeu.vitesse = 0
	jeu.projet.clear()
	jeu.glisse = false
	jeu.survol = ""
	show()
	etat = {"phase":"attente"}
	attente = "Réunion des commandants"
	envoyer("choix",{"id":jeu.choix})
	queue_redraw()

var revue04: RefCounted

func terminer():
	revue04 = null
	registre.clear()
	feuillet = -1
	cadence = 0
	attente = ""
	jeu.survol = ""
	etat = {}
	sol = null
	planches.clear()
	pavillons.clear()
	eau.hide()
	iles.clear()
	precedent.clear()
	selection.clear()
	raccourcis.clear()
	zones.clear()
	hide()

func texture_png(base64: String) -> Texture2D:
	var im := Image.new()
	if im.load_png_from_buffer(Marshalls.base64_to_raw(base64))!=OK:
		return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func recevoir(cmd: Dictionary, r: Dictionary) -> bool:
	if not r.has("bataille"):
		if cmd.type=="bataille" and r.has("jour"):
			terminer()
		return false
	var b: Dictionary = r.bataille
	if b.phase=="ferme":
		terminer()
		return true
	jeu.vitesse = 0
	jeu.projet.clear()
	jeu.glisse = false
	show()
	attente = ""
	if b.phase=="choix":
		ouvrir_registre()
		cadence = 0
		etat = b
		eau.hide()
		confirmation = false
	elif b.has("depart"):
		feuillet = -1
		etat = b
		naval = b.mode=="mer"
		eau.visible = naval
		nord = float(b.get("angle",0))
		iles.clear()
		sol = null
		if naval:
			for ile in b.iles:
				var contour := PackedVector2Array()
				for point in ile:
					contour.append(vec(point))
				if contour.size()>2:
					iles.append(contour)
		else:
			var image := Image.new()
			if image.load_jpg_from_buffer(Marshalls.base64_to_raw(b.sol))==OK:
				image.generate_mipmaps()
				sol = ImageTexture.create_from_image(image)
			etat.erase("sol")
			for id in b.planches:
				var fiche: Dictionary = b.planches[id]
				planches[id] = texture_png(fiche.png)
				if not fiche.drapeau.is_empty():
					pavillons[id] = texture_png(fiche.drapeau)
			etat.erase("planches")
		cadence = 0
		retard = 0
		reprise = 8
		page = 0
		glisse = false
		rectangle = false
		suivre = false
		confirmation = false
		precedent.clear()
		derniere_marque = -5
		selection.clear()
		par_carre = false
		raccourcis.clear()
		avis_groupe = ""
		repere = -1
		for p in b.pieces:
			if not p[2]:
				choisir(p,false,false)
				break
		recentrer(true)
	else:
		precedent.clear()
		if cmd.get("action")=="pas" and cadence>0 and etat.temps>0:
			for p in etat.pieces:
				precedent[int(p[0])] = position_piece(p)
		duree_transition = clampf((b.temps-etat.temps)/maxi(1,cadence),0,.22)
		transition = secondes
		var premier_rapport := b.has("rapport") and not etat.has("rapport")
		etat.merge(b,true)
		if premier_rapport:
			enregistrer_rapport(etat)
		if b.has("rapport"):
			cadence = 0
			confirmation = false
		var survivants := {}
		for p in b.pieces:
			if not p[2] and p[8]!=1:
				survivants[identifiant(p)] = true
		selection = selection.filter(func(i): return survivants.has(i))
		if selection.is_empty():
			suivre = false
	queue_redraw()
	return true

func vec(p: Array) -> Vector2:
	return Vector2(p[0],p[1])

func position_piece(p: Array) -> Vector2:
	return Vector2(p[3],p[4])

func interpolee(p: Array) -> Vector2:
	var but := position_piece(p)
	if cadence==0 or duree_transition<=0 or secondes-transition>=duree_transition:
		return but
	var origine: Vector2 = precedent.get(int(p[0]),but)
	return origine.lerp(but,(secondes-transition)/duree_transition)

func ecran(p: Vector2) -> Vector2:
	return MILIEU+(p-centre).rotated(nord)*zoom

func monde(p: Vector2) -> Vector2:
	return centre+((p-MILIEU)/zoom).rotated(-nord)

func ajuster():
	var bas := Vector2.ZERO if naval else Vector2(-1100,-1100)
	var haut := Vector2(6000,4000) if naval else Vector2(4300,3100)
	centre = centre.clamp(bas,haut)

func pointer(p: Vector2, facteur: float):
	var ancre := monde(p)
	zoom = clampf(zoom*facteur,.11,4.0 if naval else 16.0)
	centre += ancre-monde(p)
	ajuster()
	suivre = false

func recadrer(points: Array, limite: float):
	if points.is_empty():
		return
	var borne := Rect2(points[0].rotated(nord),Vector2.ZERO)
	for p in points:
		borne = borne.expand(p.rotated(nord))
	centre = borne.get_center().rotated(-nord)
	zoom = clampf(minf(1110/maxf(1,borne.size.x),560/maxf(1,borne.size.y)),.11,limite)
	ajuster()

func recentrer(debut:=false):
	var points := []
	if etat.has("place"):
		points.append(vec(etat.place.p))
		for acces in etat.place.postes:
			points.append(vec(acces))
	for p in etat.pieces:
		if not debut or naval or not p[2]:
			points.append(position_piece(p))
	if not naval and not debut:
		for camp in etat.camps:
			points.append(vec(camp))
	recadrer(points,.41 if naval else (1.26 if debut else .8))
	suivre = false

func identifiant(p: Array) -> int:
	return int(p[1] if naval else p[0])

func elus() -> Array:
	return etat.pieces.filter(func(p): return not p[2] and selection.has(identifiant(p)))

func choisir(p: Array, ajouter: bool, unique: bool):
	if not ajouter:
		selection.clear()
	if p.is_empty() or p[2] or p[8]==1:
		return
	# Conserver la portée au carré dans les sélections mixtes par Maj.
	par_carre = not naval and (unique or ajouter and par_carre and not selection.is_empty())
	var retirer := ajouter and selection.has(identifiant(p))
	for q in etat.pieces:
		if q[2] or q[1]!=p[1] or q[8]==1 or (unique and not naval and q[0]!=p[0]):
			continue
		var id := identifiant(q)
		if retirer:
			selection.erase(id)
		elif not selection.has(id):
			selection.append(id)
	var rang := groupes_amis().find(int(p[1]))
	page = maxi(0,floori(rang/8.0))

func groupes_amis() -> Array:
	var liste := []
	for p in etat.pieces:
		if not p[2] and not liste.has(int(p[1])):
			liste.append(int(p[1]))
	liste.sort()
	return liste

# Conserver les identifiants, jamais la copie d'une unité. Au rappel, seules
# les unités encore commandables reviennent dans la sélection.
func groupe_numero(n: int, affecter: bool, ajouter: bool):
	var nom := "Groupe %d"%n
	if affecter:
		if selection.is_empty():
			raccourcis.erase(n)
			avis_groupe = nom+" libéré."
		else:
			raccourcis[n] = {"ids":selection.duplicate(),"isole":par_carre}
			avis_groupe = nom+" enregistré. Appuyez sur %d pour le rappeler."%n
	elif raccourcis.has(n):
		var groupe: Dictionary = raccourcis[n]
		var disponibles := []
		for p in etat.pieces:
			var id := identifiant(p)
			if not p[2] and p[8]!=1 and groupe.ids.has(id) and not disponibles.has(id):
				disponibles.append(id)
		if disponibles.is_empty():
			avis_groupe = nom+" indisponible. Ctrl + %d pour le remplacer."%n
		else:
			if not ajouter:
				selection.clear()
			par_carre = groupe.isole or (ajouter and par_carre and not selection.is_empty())
			for id in disponibles:
				if not selection.has(id):
					selection.append(id)
			var premier_groupe := int(elus()[0][1])
			page = maxi(0,floori(groupes_amis().find(premier_groupe)/8.0))
			avis_groupe = nom+(" ajouté à la sélection." if ajouter else " rappelé.")
	else:
		avis_groupe = nom+" libre. Ctrl + %d pour y affecter la sélection."%n
	fin_avis_groupe = secondes+3
	queue_redraw()

func compatible(p: Array, masque: int) -> bool:
	return not naval and not p[2] and p[8]!=1 and p.size()>13 and p[13] is Array and (int(p[13][0])&masque)!=0

func posture(cle: String):
	if naval:
		return
	for cmd in MANOEUVRES:
		if cle==cmd[0] or (cle=="cycle" and cmd[0]=="roul"):
			if elus().any(func(p): return compatible(p,cmd[1])):
				ordre("ps:"+cle)
			return

func proche(pos: Vector2, camp: int) -> Array:
	var meilleur := []
	var distance := maxf(13,zoom*(27 if naval else 11))
	for p in etat.pieces:
		if p[2]!=camp:
			continue
		var ecart := ecran(interpolee(p)).distance_to(pos)
		if ecart<distance:
			distance = ecart
			meilleur = p
	return meilleur

func ordre(cle: String, but:=Vector2.ZERO, cible_id:=-1):
	if selection.is_empty():
		return
	envoyer("ordre",{"ids":selection.duplicate(),"cle":cle,"x":but.x,"y":but.y,"cible":cible_id,"alt":par_carre})
	if cle in ["marche","attaque"]:
		marque = but
		derniere_marque = secondes

func action_tactique(cle: String):
	if not attente.is_empty():
		return
	match cle:
		"registre","precedent","suivant","refermer":
			feuilleter(cle)
		"champ07":
			var champ = preload("res://champ07.gd").new()
			if champ.charger():
				revue04 = champ
			else:
				etat.erreur = "Décor du val indisponible"
		"revue04":
			var revue = preload("res://regiment04.gd").new()
			if revue.charger():
				revue04 = revue
			else:
				etat.erreur = "Illustrations de la revue indisponibles"
		"terre","mer":
			attente = "Préparation du champ de bataille" if cle=="terre" else "Rassemblement des escadres"
			envoyer("ouvrir",{"mode":cle})
		"exercices":
			etat.voir_exercices = not etat.get("voir_exercices",false)
			confirmation = false
		"siege":
			if not confirmation:
				confirmation = true
			else:
				attente = "Réunion du conseil de guerre"
				envoyer("siege",{"confirmer":true})
		"citadelle":
			repere = -1
			suivre = false
			centre = vec(etat.place.p)
			zoom = 1.1
			ajuster()
		"portes":
			if etat.has("place"):
				var reperes: Array = etat.place.postes + etat.place.entrees
				if reperes:
					repere = (repere+1)%reperes.size()
					centre = vec(reperes[repere])
					suivre = false
					zoom = maxf(zoom,1.1)
					ajuster()
		"fermer","deleguer":
			attente = "Retour à la campagne"
			envoyer("retour" if cle=="fermer" else "deleguer")
		"sortir":
			confirmation = true
			cadence = 0
		"rester": confirmation = false
		"pause":
			cadence = reprise if cadence==0 else 0
			retard = 0
		"auto":
			envoyer("auto")
			if not etat.auto and cadence==0:
				cadence = reprise
		"avant": page = maxi(0,page-1)
		"apres": page += 1
		"tous":
			par_carre = false
			selection.clear()
			for p in etat.pieces:
				if not p[2] and p[8]!=1 and not selection.has(identifiant(p)):
					selection.append(identifiant(p))
		"ensemble": recentrer()
		"suivre":
			if not selection.is_empty():
				suivre = not suivre
				if suivre:
					recadrer(elus().map(position_piece),1.2 if naval else 2.5)
		_:
			if cle.begins_with("v:"):
				reprise = cle.substr(2).to_int()
				cadence = reprise
			elif cle.begins_with("ps:"):
				posture(cle.substr(3))
			elif cle.begins_with("o:"):
				ordre(cle.substr(2))
			elif cle.begins_with("g:"):
				for p in etat.pieces:
					if int(p[1])==cle.substr(2).to_int() and p[8]!=1:
						choisir(p,false,false)
						recadrer(elus().map(position_piece),maxf(zoom,.6))
						break
	queue_redraw()

func gerer(event: InputEvent) -> bool:
	var touche: bool = event is InputEventKey and event.pressed and not event.echo
	if not visible:
		if touche and event.keycode==KEY_B and not jeu.marche and not jeu.aide:
			ouvrir()
			return true
		return false
	if not attente.is_empty():
		return true
	if revue04:
		if not revue04.entree(self,event):
			revue04 = null
			jeu.survol = ""
		queue_redraw()
		return true
	var partie: bool = etat.phase=="jeu" and not etat.has("rapport") and not confirmation
	if touche:
		if feuillet>=0:
			match event.keycode:
				KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER: feuilleter("refermer")
				KEY_LEFT: feuilleter("precedent")
				KEY_RIGHT: feuilleter("suivant")
			return true
		if not partie:
			if confirmation and event.keycode==KEY_ESCAPE:
				action_tactique("rester")
			elif etat.has("rapport") and event.keycode in [KEY_ENTER,KEY_ESCAPE,KEY_KP_ENTER]:
				action_tactique("fermer")
			elif event.keycode==KEY_ESCAPE and etat.mode=="exercice":
				action_tactique("fermer")
		else:
			var code: int = event.keycode
			var numero := code-KEY_0 if code>=KEY_1 and code<=KEY_9 else 0
			if code>=KEY_KP_1 and code<=KEY_KP_9:
				numero = code-KEY_KP_0
			if not numero and event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_9:
				numero = event.physical_keycode-KEY_0
			if numero:
				var affecter: bool = event.ctrl_pressed or event.meta_pressed
				if numero<=3 and not affecter and not event.shift_pressed and (event.alt_pressed or not raccourcis.has(numero)):
					action_tactique(VITESSES[numero-1])
				elif not event.alt_pressed:
					groupe_numero(numero,affecter,event.shift_pressed)
				return true
			if TOUCHES_ORDRES.has(code) and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed):
				posture(TOUCHES_ORDRES[code])
				return true
			match event.keycode:
				KEY_SPACE: action_tactique("pause")
				KEY_BACKSPACE: ordre("halte")
				KEY_P: action_tactique("portes")
				KEY_A: action_tactique("tous")
				KEY_F: action_tactique("suivre")
				KEY_HOME: action_tactique("ensemble")
				KEY_ESCAPE:
					cadence = 0
					if etat.exercice:
						action_tactique("sortir")
		return true
	if event is InputEventMouseMotion:
		souris = event.position
		jeu.survol = cible(souris)
		if partie and glisse:
			suivre = false
			centre -= event.relative.rotated(-nord)/zoom
			ajuster()
		queue_redraw()
	if event is InputEventMouseButton:
		souris = event.position
		var cle := cible(souris)
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_MIDDLE:
				glisse = false
			if event.button_index==MOUSE_BUTTON_LEFT and rectangle:
				rectangle = false
				if partie and CHAMP.has_point(souris):
					if premier.distance_to(souris)<6:
						choisir(proche(souris,0),event.shift_pressed,event.alt_pressed)
					else:
						var cadre := Rect2(premier,souris-premier).abs()
						if not event.shift_pressed:
							selection.clear()
						var un_seul: bool = event.alt_pressed and not naval
						if not event.shift_pressed:
							par_carre = un_seul
						for p in etat.pieces:
							if p[2] or p[8]==1 or selection.has(identifiant(p)):
								continue
							if cadre.has_point(ecran(interpolee(p))):
								choisir(p,true,un_seul)
				queue_redraw()
			return true
		if not cle.is_empty():
			if partie and cle.begins_with("num:") and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				var n := cle.substr(4).to_int()
				var memoriser: bool = event.ctrl_pressed or event.meta_pressed or event.button_index==MOUSE_BUTTON_RIGHT or not raccourcis.has(n)
				groupe_numero(n,memoriser,event.shift_pressed)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				action_tactique(cle)
			return true
		if not partie:
			return true
		if MINI.has_point(souris) and event.button_index==MOUSE_BUTTON_LEFT:
			centre = origine_mini()+((souris-MINI.get_center())/echelle_mini()).rotated(-nord)
			ajuster()
			suivre = false
			queue_redraw()
		if not CHAMP.has_point(souris):
			return true
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				pointer(souris,pow(1.26,event.factor*(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)))
			MOUSE_BUTTON_MIDDLE: glisse = true
			MOUSE_BUTTON_LEFT:
				rectangle = true
				premier = souris
			MOUSE_BUTTON_RIGHT:
				var e := proche(souris,1)
				if not e.is_empty() and (naval or etat.temps>0):
					ordre("attaque",position_piece(e),identifiant(e))
				else:
					ordre("marche",monde(souris))
		queue_redraw()
	return true

func _process(dt):
	if not visible:
		return
	secondes += dt
	if not avis_groupe.is_empty() and secondes>=fin_avis_groupe:
		avis_groupe = ""
		queue_redraw()
	if not jeu.pont.pret:
		terminer()
		return
	if revue04:
		if revue04.actualiser(dt):
			queue_redraw()
		return
	if etat.phase!="jeu" or etat.has("rapport") or not attente.is_empty():
		return
	if cadence>0:
		retard = minf(10.0,retard + minf(dt,.1)*cadence)
		if retard>=.1 and jeu.pont.libre():
			var pas := mini(100,floori(retard*10.0))
			retard -= pas*.1
			envoyer("pas",{"n":pas})
	if suivre:
		var groupe := elus()
		if not groupe.is_empty():
			var c := Vector2.ZERO
			for p in groupe:
				c += interpolee(p)
			centre = centre.lerp(c/groupe.size(),minf(dt*8,1))
	if cadence>0 or naval or suivre or secondes-derniere_marque<1:
		queue_redraw()

func _draw():
	zones.clear()
	if not visible:
		return
	if revue04:
		revue04.dessiner(self)
		return
	if etat.phase=="jeu":
		if naval:
			littoral()
		else:
			plaine()
		ordres_visibles()
		formations()
		if repere>=0 and etat.has("place"):
			repere_acces(etat.place)
		legende()
		panneau()
		commandes()
		if etat.has("rapport"):
			draw_rect(ECRAN,Color("06151cac"))
			afficher_rapport(releve(etat),false)
		elif confirmation:
			question()
	else:
		draw_rect(ECRAN,Color("041016ae"))
		if etat.phase=="choix":
			if feuillet>=0:
				afficher_rapport(registre[feuillet],true)
			else:
				conseil_combat(etat,confirmation)
	if not attente.is_empty():
		zones.clear()
		draw_rect(ECRAN,Color("03101ac8"))
		boite(Rect2(485,387,630,126),NUIT,CUIVRE,6,true)
		mot(Vector2(800,434),"É T A T - M A J O R",14,OR,gras,true)
		mot(Vector2(800,474),attente+"…",25,IVOIRE,titre,true)

func plaine():
	draw_rect(ECRAN,Color("223338"))
	draw_set_transform(ecran(Vector2.ZERO),nord,Vector2.ONE*zoom)
	if sol:
		draw_texture_rect_region(sol,Rect2(-1190,-1190,5580,4380),Rect2(44,44,2232,1752))
		draw_rect(Rect2(-1190,-1190,5580,4380),CUIVRE,false,2/zoom)
	else:
		draw_rect(Rect2(-1300,-1300,5800,4600),VERDURE)
	draw_rect(Rect2(-1100,-1100,5400,4200),Color("3c432b99"),false,2/zoom)
	draw_set_transform(Vector2.ZERO)
	if etat.temps==0 and etat.zone:
		var d: Dictionary = etat.zone
		var p := Vector2(d.mid.x,d.mid.y)
		var n := Vector2(d.n.x,d.n.y)
		var t := n.orthogonal()*2500.0
		var a := ecran(p+n*d.gap-t)
		var b := ecran(p+n*d.gap+t)
		var c := ecran(p+n*d.back+t)
		var f := ecran(p+n*d.back-t)
		draw_colored_polygon([a,b,c,f],Color("f9ebc932"))
		draw_dashed_line(a,b,Color("faf2cbd0"),2,10)
		draw_dashed_line(f,c,Color("faf2cba0"),1.5,10)
	for i in etat.camps.size():
		var camp: Array = etat.camps[i]
		var p := ecran(vec(camp))
		var w: float = camp[2]*zoom
		var h: float = camp[3]*zoom
		var r := Rect2(-w/2,-h/2,w,h)
		draw_set_transform(p,float(camp[4]))
		draw_rect(r,Color("65442799") if camp[5] else Color("55452452"))
		draw_rect(r,Color("3b3626"),false,maxf(2,5*zoom))
		draw_rect(r.grow(-2*zoom),Color("b59864"),false,maxf(1,2*zoom))
		if w>75 and not camp[5]:
			for j in 2:
				var decalage := (-1 if j==0 else 1)*h*.37
				for k in 12:
					if k in [5,6]:
						continue
					var x := (k-5.5)*w/13
					var a := Vector2(x,decalage)
					var b := Vector2(7,5)*zoom
					AtlasMilitaire.tente(self,a+Vector2(0,b.y*.6),b.x*.84,BLEU if i==0 else ROUGE)
		draw_set_transform(Vector2.ZERO)
		if w>50:
			mot(p+Vector2(0,5),"Pillé" if camp[5] else "Camp de "+etat.pays[i],14,IVOIRE if i==0 else ROSE,gras,true,4)
	if etat.brume:
		draw_rect(CHAMP,Color("e0ebea30"))
	if etat.has("place"):
		repere_ville(etat.place)

func repere_ville(place: Dictionary):
	var cible_ville := ecran(vec(place.p))
	var rayon := maxf(14,place.rayon*zoom)
	var couleur := ROSE if place.defense else BLEU_CLAIR
	draw_arc(cible_ville,rayon,0,TAU,80,Color("252629d9"),4,true)
	draw_arc(cible_ville,rayon,0,TAU,80,IVOIRE,1,true)
	if place.tenue>0:
		draw_arc(cible_ville,rayon,-PI/2,TAU*place.tenue-PI/2,80,couleur,5,true)
	mot(cible_ville-Vector2(0,rayon+8),str(place.nom).capitalize(),16,IVOIRE,gras,true,4)
	for poste in place.postes:
		if poste[2]>=1:
			continue
		var p := ecran(vec(poste))
		draw_circle(p,7,NUIT)
		draw_rect(Rect2(p-Vector2(3,3),Vector2(6,7)),OR)
		draw_rect(Rect2(p+Vector2(-1,0),Vector2(2,4)),NUIT)
		if poste[2]>0:
			draw_arc(p,9,-PI/2,TAU*poste[2]-PI/2,36,couleur,3,true)
	for ouverture in place.entrees:
		var p := ecran(vec(ouverture))
		draw_circle(p,6,NUIT)
		draw_arc(p,4,0,TAU,24,SAUGE,2,true)
		if zoom>.66:
			mot(p+Vector2(0,-12),"Passage",14,IVOIRE,gras,true,4)

func repere_acces(place: Dictionary):
	var reperes: Array = place.postes + place.entrees
	if repere>=reperes.size():
		return
	var point: Array = reperes[repere]
	var pos := ecran(vec(point))
	if not CHAMP.has_point(pos):
		return
	var texte_poste := "Passage ouvert"
	var tenue := 1.0
	if repere<place.postes.size():
		tenue = clampf(point[2],0,1)
		texte_poste = "Porte ouverte" if tenue>=1 else "Poste de porte   ·   %.1f / 12 s"%(12*tenue)
	var couleur := SAUGE if tenue>=1 else OR
	draw_arc(pos,15,0,TAU,40,NUIT,4,true)
	draw_arc(pos,15,0,TAU,40,couleur,2,true)
	# Les carrés se massent autour du poste. Garder le relevé sous le
	# bandeau supérieur pour ne cacher ni le passage ni les unités.
	boite(Rect2(483,90,318,56),NUIT,couleur,6,true)
	mot(Vector2(642,118),texte_poste.replace(".",","),17,IVOIRE,gras,true)
	draw_rect(Rect2(503,130,278,5),TRAIT)
	draw_rect(Rect2(503,130,278*tenue,5),couleur)

func littoral():
	surface.set_shader_parameter("zoom",zoom)
	surface.set_shader_parameter("centre",centre)
	surface.set_shader_parameter("vent",Vector2.from_angle(etat.angleVent))
	# Le trait de côte correspond aux polygones réellement utilisés par naval.html.
	draw_set_transform(ecran(Vector2.ZERO),0,Vector2.ONE*zoom)
	for contour in iles:
		var rive: PackedVector2Array = contour.duplicate()
		rive.append(contour[0])
		for i in 5:
			draw_polyline(rive,Color("82ccba12"),(5-i)*52)
		draw_polyline(rive,Color("bddece99"),10+3/zoom,true)
		if not Geometry2D.triangulate_polygon(contour).is_empty():
			draw_colored_polygon(contour,Color("95a274"))
			draw_polyline(rive,Color("e3c896"),5+1.5/zoom,true)
	draw_set_transform(Vector2.ZERO)
	for vague in vagues:
		var p := ecran(Vector2(vague.x,vague.y))
		if not CHAMP.grow(20).has_point(p):
			continue
		var k: float = vague.z
		var a := sin(secondes*1.4*k+p.x*.03+p.y)
		p.y += 2*a
		var v := Vector2(16,-4)*k
		draw_line(p-v,p+v,Color(.76,.88,.86,.1+.05*a),1.4,true)
		draw_line(p-v*.5+Vector2(0,4),p+v*.6+Vector2(0,4),Color("0d3f521e"),1.0,true)

func ordres_visibles():
	var debut := Vector2.ZERO
	var fin := Vector2.ZERO
	var n := 0
	for p in elus():
		if p[12]==null:
			continue
		var a := ecran(interpolee(p))
		var b := ecran(vec(p[12]))
		debut += a
		fin += b
		n += 1
		if n<36:
			draw_line(a,b,Color("ffe5a754"),1,true)
			draw_circle(b,2.4,OR)
	if n>0:
		debut /= n
		fin /= n
		var dir := (fin-debut).normalized()
		draw_dashed_line(debut,fin,Color("fff0cdcf"),2.3,9)
		if debut.distance_to(fin)>18:
			var p := fin-dir*14
			draw_colored_polygon([fin,p+dir.orthogonal()*6,p-dir.orthogonal()*6],IVOIRE)
	if secondes-derniere_marque<.9:
		draw_arc(ecran(marque),11+15*(secondes-derniere_marque),0,TAU,36,IVOIRE,2.2,true)

func formations():
	var sur := proche(souris,0)
	if sur.is_empty():
		sur = proche(souris,1)
	var etiquettes := {}
	var fanions := {}
	for p in etat.pieces:
		var pos := ecran(interpolee(p))
		var choisi: bool = not p[2] and selection.has(identifiant(p))
		var montre: bool = not sur.is_empty() and sur[1]==p[1]
		if not CHAMP.grow(150).has_point(pos) and not (montre or choisi):
			continue
		var teinte := ROUGE if p[2] else BLEU
		if p[8]==1:
			teinte = teinte.lerp(Color("a3946d"),.75)
		if naval:
			navire(p,pos,teinte,choisi,montre)
		else:
			carre(p,pos,teinte,choisi,montre)
			if zoom>=1.16 and p[6]>0 and CHAMP.has_point(pos):
				var cle := int(p[1])
				if not fanions.has(cle) or pos.y<fanions[cle][0].y:
					fanions[cle] = [pos,teinte]
		if choisi or montre or naval:
			var id := int(p[1])
			if not etiquettes.has(id):
				etiquettes[id] = [Vector2.ZERO,0,0,montre,choisi,p[2],pos.x]
			etiquettes[id][0] += pos
			etiquettes[id][1] += 1
			etiquettes[id][2] += p[6]
			etiquettes[id][6] = maxf(etiquettes[id][6],pos.x)
	# Une enseigne par régiment, indépendante de la sélection et des ordres.
	for drap in fanions.values():
		var ancre: Vector2 = drap[0]-Vector2(0,zoom*7)
		var haut := ancre-Vector2(0,clampf(zoom*8,15,34))
		if not CHAMP.grow(-20).has_point(haut):
			continue
		var k := clampf(zoom*.45,.78,1.45)
		draw_line(ancre,haut,Color("29180e"),3,true)
		draw_line(ancre,haut,OR,1,true)
		draw_set_transform(haut,0,Vector2.ONE*k)
		draw_colored_polygon([Vector2.ZERO,Vector2(19,2),Vector2(16,7),Vector2(19,13),Vector2(0,11)],drap[1])
		draw_polyline([Vector2.ZERO,Vector2(19,2),Vector2(16,7),Vector2(19,13),Vector2(0,11),Vector2.ZERO],IVOIRE,1,true)
		draw_line(Vector2(3,6),Vector2(13,7),IVOIRE,1.5,true)
		draw_line(Vector2(8,2),Vector2(8,11),IVOIRE,1.5,true)
		draw_set_transform(Vector2.ZERO)
	for id in etiquettes:
		var tab: Array = etiquettes[id]
		if naval and not tab[3] and etat.temps>0 and not tab[4]:
			continue
		if not naval and etiquettes.size()>1 and not tab[3]:
			continue
		var cible_texte: Vector2 = tab[0]/tab[1]
		var nom: String = etat.groupes[str(id)][0]
		if naval:
			var autre := int(tab[5])==1
			var etiquette := court(nom,18)+"   ·   "+str(tab[1])
			var x: float = tab[6]+maxf(24,zoom*32)
			if x+175>CHAMP.end.x:
				x = cible_texte.x-192
			if autre and cible_texte.x<MILIEU.x:
				x = cible_texte.x-215
			var taille := gras.get_string_size(etiquette,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
			var r := Rect2(x,cible_texte.y-16,taille.x+26,32)
			boite(r,ARDOISE,ROUGE if autre else (OR if tab[4] else BLEU),4)
			mot(r.get_center()+Vector2(0,5),etiquette,15,ROSE if autre else IVOIRE,gras,true)
			continue
		nom += "   ·   "+entier(tab[2])
		mot(cible_texte-Vector2(0,clampf(23*zoom+20,38,98)),nom,16,IVOIRE,gras,true,5)
	if rectangle:
		var cadre := Rect2(premier,souris-premier).abs()
		draw_rect(cadre,Color("d6f4f42d"))
		draw_rect(cadre,IVOIRE,false,1.5)

func carre(p: Array, pos: Vector2, teinte: Color, choisi: bool, montre: bool):
	var d := maxf(4.2,15.4*zoom)
	var h := d*.5
	var r := Rect2(-h,-h,d,d)
	var avant := ROSE if p[2] else BLEU_CLAIR
	draw_set_transform(pos,nord+p[5]*.001+PI/2)
	var fiche: Array = etat.groupes[str(int(p[1]))]
	var detail := d>=18 and planches.get(fiche[3])!=null
	draw_rect(r.grow(1),Color("281d1428") if detail else Color("281d14a8"))
	draw_rect(r,Color(teinte,.32 if d<35 else .13) if detail else teinte)
	if detail:
		draw_rect(r,teinte,false,1.2)
	elif d>=10:
		draw_rect(r,Color("102433"),false,1)
		var l := h*.73
		var couleur := Color("fff5dee0")
		match p[9]:
			"cav","lcav": draw_line(Vector2(-l,l),Vector2(l,-l),couleur,maxf(1.4,d*.1),true)
			"art": draw_circle(Vector2.ZERO,l*.64,couleur)
			"skirm":
				for i in 3:
					draw_circle(Vector2((i-1)*l*.8,0),d*.07,couleur)
			_:
				draw_line(Vector2(-l,l),Vector2(l,-l),couleur,maxf(1.1,d*.07),true)
				draw_line(Vector2(-l,-l),Vector2(l,l),couleur,maxf(1.1,d*.07),true)
	if detail:
		draw_set_transform(Vector2.ZERO)
		rangs(p,pos,d)
		draw_set_transform(pos,nord+p[5]*.001+PI/2)
	if choisi or montre:
		if detail:
			var l := minf(d*.23,12.)
			for coin in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
				var a: Vector2 = coin*(h-.5)
				draw_polyline([a-Vector2(coin.x*l,0),a,a-Vector2(0,coin.y*l)],OR if choisi else IVOIRE,1.6,true)
		else:
			draw_rect(r,Color("ffdd78") if choisi else IVOIRE,false,1.2)
	draw_line(Vector2(-h,-h),Vector2(h,-h),teinte if detail else avant,clampf(d*.1,1.2,4))
	if d>=14:
		var marque := clampf(d*.19,2,7)
		draw_colored_polygon([Vector2(-marque,-h+marque),Vector2(0,-h),Vector2(marque,-h+marque)],IVOIRE if choisi else avant)
	if p[8]==2:
		draw_circle(Vector2(0,-h),maxf(2,d*.12),Color("ff9358"))
	draw_set_transform(Vector2.ZERO)

func rangs(p: Array, pos: Vector2, d: float):
	var fiche: Array = etat.groupes[str(int(p[1]))]
	var planche: Texture2D = planches.get(fiche[3])
	if not planche:
		return
	var rotation: float = nord+p[5]*.001+PI/2
	var cavalerie: bool = p[9] in ["cav","lcav"]
	var canons: bool = p[9]=="art"
	var proche_vue := d>=58
	var files := 1 if canons else (3 if cavalerie else (5 if proche_vue else 3))
	var lignes := 1 if canons else (3 if proche_vue else 2)
	var pas := d/files
	var cote := pas*(.8 if canons else (1.65 if cavalerie else 2.55))
	var groupe := []
	var n := mini(int(p[6]),files*lignes)
	for i in n:
		var point := Vector2((i%files+.5)*pas-d*.5,(floorf(float(i)/files)+.5)*d/lignes-d*.5)
		groupe.append(pos+point.rotated(rotation))
	groupe.sort_custom(func(a,b): return a.y<b.y)
	for i in groupe.size():
		var a: Vector2 = groupe[i]
		var phase := 0
		if p[8] in [2,3] and cadence>0:
			phase = 1+(floori(secondes*9)+int(p[0])+i)%4
		if proche_vue:
			draw_set_transform(a,0,Vector2(1,.3))
			draw_circle(Vector2.ZERO,cote*.2,Color("24190880"),true,-1,true)
			draw_set_transform(Vector2.ZERO)
		var dest := Rect2(a-Vector2(.5,.69)*cote,Vector2.ONE*cote)
		var cote_pose := planche.get_height()
		draw_texture_rect_region(planche,dest,Rect2(phase*cote_pose,0,cote_pose,cote_pose))

func navire(p: Array, pos: Vector2, teinte: Color, choisi: bool, montre: bool):
	var k := clampf(zoom*1.8,.37,4.5)
	var bord := ROSE if p[2] else BLEU_CLAIR
	draw_set_transform(pos,p[5]*.001+PI/2,Vector2.ONE*k)
	if p[8]==3:
		draw_polyline([Vector2(-12,31),Vector2(-5,4),Vector2(5,4),Vector2(12,31)],Color("ebf2dc66"),1.4,true)
		draw_line(Vector2(0,16),Vector2(0,35),Color("90d3d25c"),3)
	if choisi or montre:
		draw_arc(Vector2.ZERO,19,0,TAU,36,OR if choisi else IVOIRE,1.5,true)
	var coque := PackedVector2Array([Vector2(0,-18),Vector2(7,-9),Vector2(7,10),Vector2(4,15),Vector2(-4,15),Vector2(-7,10),Vector2(-7,-9)])
	draw_colored_polygon(coque,Color("53311d"))
	draw_polyline(coque,NUIT,2,true)
	draw_line(Vector2(0,-15),Vector2(0,14),teinte,7)
	for i in 3:
		var y := -9+i*8
		var w := 9.0 if i==1 else 7.0
		draw_colored_polygon([Vector2(-w,y+2),Vector2(-w+1,y-2),Vector2(0,y-4),Vector2(w-1,y-2),Vector2(w,y+2)],IVOIRE)
		draw_line(Vector2(-w,y+2),Vector2(w,y+2),teinte,2,true)
	draw_set_transform(Vector2.ZERO)
	if k>.7 or p[6]<98:
		draw_rect(Rect2(pos.x-13,pos.y+18*k,26,4),NUIT)
		draw_rect(Rect2(pos.x-12,pos.y+18*k+1,24*clampf(p[6]*.01,0,1),2),bord)

func legende():
	var longueur := 1.0
	for m in [5,10,20,50,100,200,500,1000]:
		if m*zoom<170:
			longueur = m
	var l := longueur*zoom
	boite(Rect2(20,778,l+36,42),ARDOISE,TRAIT)
	draw_line(Vector2(38,807),Vector2(38+l,807),OR,2)
	for x in [38.0,38+l]:
		draw_line(Vector2(x,802),Vector2(x,812),OR,2)
	mot(Vector2(38+l/2,799),entier(longueur)+" m",14,IVOIRE,gras,true)
	boite(Rect2(20,95,57,75),ARDOISE,TRAIT)
	mot(Vector2(48,116),"N",16,IVOIRE,titre,true)
	draw_colored_polygon([Vector2(48,122),Vector2(59,155),Vector2(48,149),Vector2(37,155)],OR)
	draw_colored_polygon([Vector2(48,122),Vector2(59,155),Vector2(48,149)],CUIVRE)
	if naval:
		boite(Rect2(89,95,293,47),ARDOISE,TRAIT)
		var d := Vector2.from_angle(etat.angleVent)
		draw_line(Vector2(115,119)+d*12,Vector2(115,119)-d*12,OR,2)
		draw_colored_polygon([Vector2(115,119)-d*12,Vector2(115,119)-d*2+d.orthogonal()*6,Vector2(115,119)-d*2-d.orthogonal()*6],OR)
		mot(Vector2(138,124),etat.vent,15,IVOIRE,gras)
	elif etat.brume:
		boite(Rect2(89,95,227,40),ARDOISE,TRAIT)
		mot(Vector2(105,120),"Brume   ·   visibilité réduite",15,IVOIRE,gras)
	if not naval and etat.temps==0:
		boite(Rect2(309,783,676,36),ARDOISE,TRAIT)
		mot(Vector2(647,806),"Déploiement    ·    Clic droit dans la bande claire pour placer la formation",16,IVOIRE,gras,true)

func origine_mini() -> Vector2:
	return Vector2(3000,2000) if naval else Vector2(1600,1000)

func echelle_mini() -> float:
	return .028 if naval else .017

func miniature(p: Vector2) -> Vector2:
	return MINI.get_center()+(p-origine_mini()).rotated(nord)*echelle_mini()

func minicarte():
	boite(MINI,MER if naval else Color("6b7254"),CUIVRE)
	var k := echelle_mini()
	if sol:
		draw_set_transform(miniature(Vector2.ZERO),nord,Vector2.ONE*k)
		draw_texture_rect_region(sol,Rect2(-1190,-1190,5580,4380),Rect2(44,44,2232,1752))
		draw_set_transform(Vector2.ZERO)
	for p in etat.pieces:
		var q := miniature(position_piece(p))
		if MINI.has_point(q):
			draw_circle(q,2.8 if naval else 1.8,ROSE if p[2] else (OR if selection.has(identifiant(p)) else BLEU))
	var r := Rect2(miniature(centre)-CHAMP.size*.5*k/zoom,CHAMP.size*k/zoom)
	draw_rect(r.intersection(MINI),IVOIRE,false,1.1)

func court(s: String, limite: int) -> String:
	return s if s.length()<=limite else s.left(limite-1)+"…"

func panneau():
	draw_rect(Rect2(1284,74,322,762),Color("0f222a"))
	draw_line(Vector2(1284,74),Vector2(1284,836),CUIVRE,1)
	var liste := groupes_amis()
	var dernier := maxi(0,floori((liste.size()-1)/8.0))
	page = clampi(page,0,dernier)
	mot(Vector2(1305,108),"ESCADRES" if naval else "RÉGIMENTS",15,OR,gras)
	bouton(Rect2(1505,86,75,31),"tous","Tous   A",false,14)
	var choix := elus()
	var total := 0
	var moral := 0.0
	for p in choix:
		total += int(p[6])
		moral += float(p[7])/maxi(1,choix.size())
	var compte := effectif(choix.size(),true) if naval else effectif(total,false)
	mot(Vector2(1305,142),compte+"   ·   moral "+str(roundi(moral)) if not choix.is_empty() else "Aucune sélection",17,IVOIRE,gras)
	for i in 8:
		var index := i+page*8
		if index>=liste.size():
			break
		var groupe: int = liste[index]
		var composition: Array = etat.pieces.filter(func(p): return int(p[1])==groupe)
		var nb := 0
		var actifs := 0
		var selectionnes := 0
		for p in composition:
			nb += 1 if naval else p[6]
			if p[8]!=1:
				actifs += 1
			if selection.has(identifiant(p)):
				selectionnes += 1
		var y := 159+i*36
		var r := Rect2(1303,y,278,33)
		var cle := "g:"+str(groupe)
		var fiche: Array = etat.groupes[str(groupe)]
		boite(r,AZUR if selectionnes else (MER if jeu.survol==cle else Color("142d35")),OR if selectionnes else TRAIT,3)
		var couleur := PALE if actifs==0 else IVOIRE
		if not naval and pavillons.has(fiche[3]):
			draw_texture_rect(pavillons[fiche[3]],Rect2(1307,y+8,24,17),false)
		else:
			draw_rect(Rect2(1313,y+10,12,12),BLEU_CLAIR if actifs else CUIVRE)
		var nom: String = fiche[0]
		mot(Vector2(1335,y+22),court(nom,23),15,couleur,gras)
		mot(Vector2(1548,y+22),entier(nb),15,OR,gras,true)
		if actifs:
			zone(r,cle)
	if naval and liste.size()<=3 and not choix.is_empty():
		etat_de_mer(choix)
	if dernier:
		if page>0:
			bouton(Rect2(1303,448,39,26),"avant","‹")
		if page<dernier:
			bouton(Rect2(1542,448,39,26),"apres","›")
		mot(Vector2(1442,466),str(page+1)+" / "+str(dernier+1),14,PALE,gras,true)
	mot(Vector2(1305,496),"ORDRES DE FLOTTE" if naval else "FORMATION ET POSTURE",15,OR,gras)
	var commandes_dispo := ESCADRE if naval else FORMES
	for i in commandes_dispo.size():
		var cle: String = commandes_dispo[i][0]
		var label: String = commandes_dispo[i][1]
		var x := 1303+i%3*94
		var y := 504+floori(i/3.0)*34
		var r := Rect2(x,y,90,30)
		var actif := not choix.is_empty() and choix.all(func(p): return p[10]==cle or p[11]==cle)
		if cle in ["voile","allure"]:
			actif = not choix.is_empty() and choix.all(func(p): return p[13]==(1 if cle=="voile" else 2))
		if choix.is_empty() or not naval and i<9 and choix.size()<2:
			boite(r,NUIT,TRAIT,3)
			mot(r.get_center()+Vector2(0,5),label,14,Color("748684"),texte,true)
		else:
			bouton(r,"o:"+cle,label,actif,14)
	if naval:
		mot(Vector2(1304,626),"Clic droit pour engager une escadre.",14,PALE)
	mot(Vector2(1305,653),"GROUPES",14,OR,gras)
	droite_texte(1579,653,"Ctrl + 1…9 pour créer",14,PALE,texte)
	for n in range(1,10):
		var r := Rect2(1303+(n-1)*31.5,660,26,26)
		var cle := "num:"+str(n)
		var lie := raccourcis.has(n)
		var choisi: bool = lie and selection.size()==raccourcis[n].ids.size() and selection.all(func(id): return raccourcis[n].ids.has(id))
		var fond := OR if choisi else (AZUR if lie else NUIT)
		boite(r,fond,IVOIRE if jeu.survol==cle else (OR if lie else TRAIT),3)
		mot(r.get_center()+Vector2(0,5),str(n),14,ENCRE if choisi else (IVOIRE if lie else PALE),gras,true)
		zone(r,cle)
	minicarte()

func indications() -> String:
	if jeu.survol.begins_with("num:"):
		return "Clic pour créer ou rappeler   ·   Maj pour ajouter   ·   Clic droit pour remplacer ou vider avec une sélection vide."
	if jeu.survol.begins_with("v:"):
		return "Alt + 1, 2 ou 3 règle la vitesse même si ces chiffres sont affectés à un groupe."
	if not avis_groupe.is_empty():
		return avis_groupe
	if etat.has("place"):
		return ("Défendez le centre" if etat.place.defense else "Tenez le centre pendant 60 s")+"    ·    Poste tenu 12 s pour ouvrir la porte    ·    Passage ouvert en vert"
	if naval:
		return "Clic ou cadre pour choisir    ·    Maj pour ajouter    ·    Clic droit pour ordonner    ·    Molette pour zoomer    ·    Clic central pour déplacer"
	return "Alt + clic pour isoler un carré    ·    Maj pour ajouter    ·    Clic droit pour ordonner    ·    G pour changer de mode de feu"

func ordres_speciaux(x: int):
	var choix := elus()
	var aide := indications()
	var contact := x
	if not naval:
		for cmd in MANOEUVRES:
			var cibles := choix.filter(func(p): return compatible(p,cmd[1]))
			if cibles.is_empty():
				continue
			var cle: String = cmd[0]
			var etiquette: String = cmd[2]
			var actif: bool
			if cmd[1]==1:
				actif = cibles.all(func(p): return p[13][1]==cle)
			else:
				var index: int = {"h":2,"dig":3,"carac":4}[cle]
				actif = cibles.all(func(p): return p[13][index])
				if actif and cle!="carac":
					var total := 0
					for p in cibles:
						total += int(p[13][index+3])
					var avance := roundi(float(total)/cibles.size())
					if avance>0 and avance<100:
						etiquette = ("Hérisson" if cle=="h" else "Travaux")+"   %d %%"%avance
					elif avance==100 and cle=="dig":
						etiquette = "Retranchés"
			var largeur := 136 if etat.has("place") else 151
			bouton(Rect2(contact,843,largeur,30),"ps:"+cle,etiquette,actif,14)
			contact += largeur+6
			if jeu.survol=="ps:"+cle:
				var aide_cle: String = {
					"roul":"Feu continu, rang après rang.",
					"salve":"Les rangs agissent ensemble, puis attendent la recharge.",
					"hold":"La troupe suspend le feu. Choisissez un autre mode pour reprendre.",
					"h":"Le régiment s’immobilise. Renouvelez l’ordre pour lever le hérisson.",
					"dig":"Les travaux progressent à l’arrêt et sont interrompus en mouvement.",
					"carac":"Alternez approche et retrait. Renouvelez l’ordre pour revenir au comportement habituel."
				}[cle]
				aide = ("%d carrés concernés"%cibles.size() if cibles.size()>1 else "1 carré concerné")+"    ·    "+aide_cle
	var taille := 14 if contact!=x else 16
	mot(Vector2(x,891 if contact!=x else 875),ajuster_texte(aide,1585-x,taille,texte),taille,PALE,texte)

func etat_de_mer(choix: Array):
	var marins := 0
	var coque := 0.0
	var complet := 0
	for p in choix:
		marins += int(p[14])
		complet += int(p[15])
		coque += p[6]/choix.size()
	boite(Rect2(1304,284,276,176),Color("0b1d25"),TRAIT)
	mot(Vector2(1320,317),"ÉTAT DES NAVIRES CHOISIS",14,OR,gras)
	var lignes := [
		["Coque moyenne",str(roundi(coque))+" %",coque/100.0],
		["Équipage",entier(marins)+" / "+entier(complet),float(marins)/maxi(1,complet)]
	]
	for i in 2:
		var ligne: Array = lignes[i]
		var y := 350+i*53
		mot(Vector2(1320,y),ligne[0],15,PALE)
		mot(Vector2(1518,y),ligne[1],15,IVOIRE,gras,true)
		draw_rect(Rect2(1320,y+12,242,7),Color("2a4346"))
		draw_rect(Rect2(1320,y+12,242*clampf(ligne[2],0,1),7),SAUGE if ligne[2]>.5 else OR)

func effectif(n: int, flotte: bool) -> String:
	var unite := " navire" if flotte else " homme"
	return entier(n)+unite+("s" if n>1 else "")

func commandes():
	draw_rect(Rect2(-4,-4,1608,78),NUIT)
	draw_line(Vector2(0,73),Vector2(1600,73),CUIVRE,1.4)
	var type := "EXERCICE" if etat.exercice else "CAMPAGNE"
	mot(Vector2(23,26),type+"     /     "+etat.date.to_upper(),14,OR,gras)
	mot(Vector2(22,57),court(etat.titre,32),25,IVOIRE,titre)
	var effectifs := effectif(etat.disponibles,naval)
	var nom := court(etat.pays[0],16)
	var adversaire := court(etat.pays[1],16)
	draw_rect(Rect2(427,18,13,13),BLEU)
	draw_rect(Rect2(427,45,13,13),ROUGE)
	mot(Vector2(450,31),nom+"   ·   "+effectifs,16,BLEU_CLAIR,gras)
	mot(Vector2(450,57),adversaire+"   ·   "+entier(etat.depart[1])+" au départ",16,ROSE,gras)
	mot(Vector2(746,46),"%02d:%02d"%[floori(etat.temps/60.0),int(etat.temps)%60],24,IVOIRE,gras,true)
	var libelle := "Pause" if cadence else ("Lancer" if etat.temps==0 else "Reprendre")
	bouton(Rect2(804,17,120,41),"pause",libelle,cadence==0,17)
	for i in 3:
		var v: int = [1,8,40][i]
		bouton(Rect2(933+i*57,17,52,41),"v:"+str(v),"×"+str(v),cadence==v)
	bouton(Rect2(1117,17,157,41),"auto","Reprendre la main" if etat.auto else "Confier à l’IA",etat.auto,15)
	if etat.exercice:
		bouton(Rect2(1320,17,255,41),"sortir","Quitter l’exercice",false,16)
	else:
		mot(Vector2(1441,45),"Résultat appliqué à la campagne",16,OR,gras,true)
	draw_rect(Rect2(-4,836,1608,72),NUIT)
	draw_line(Vector2(0,836),Vector2(1600,836),CUIVRE,1)
	bouton(Rect2(20,850,141,36),"ensemble","Vue d’ensemble")
	bouton(Rect2(170,850,119,36),"suivre","Suivre   F",suivre)
	bouton(Rect2(298,850,88,36),"o:halte","Halte")
	if etat.has("place"):
		var lieu: Dictionary = etat.place
		bouton(Rect2(396,850,145,36),"citadelle","Centre   ·   "+str(roundi(lieu.tenue*100))+" %",false,15)
		var nb: int = lieu.postes.size()+lieu.entrees.size()
		if nb:
			var acces := "Accès   P" if repere<0 else "Accès %d/%d  P"%[repere+1,nb]
			bouton(Rect2(547,850,145,36),"portes",acces,repere>=0,15)
		ordres_speciaux(704)
	else:
		ordres_speciaux(402)

func question():
	zones.clear()
	draw_rect(ECRAN,Color("06151cac"))
	boite(Rect2(470,317,660,259),NUIT,CUIVRE,8,true)
	mot(Vector2(800,379),"Quitter l’exercice ?",31,IVOIRE,titre,true)
	mot(Vector2(800,428),"Les effectifs de campagne resteront intacts.",18,PALE,texte,true)
	bouton(Rect2(527,474,257,46),"rester","Continuer",true,17)
	bouton(Rect2(815,474,257,46),"fermer","Quitter",false,17)
