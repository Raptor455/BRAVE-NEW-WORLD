extends Node2D

# Le choix et la comparaison restent locaux tant que le joueur n’a pas
# confirmé. Le moteur ouvre le même scénario que le sélecteur d’origine.
const Gravures := preload("res://gravures.gd")
const Calendrier := preload("res://calendrier.gd")
const NOMS := {"fra":"France","ang":"Angleterre","esp":"Espagne","hol":"Provinces-Unies","por":"Portugal","franc":"Compagnie libre"}
const CAPITALES := {"fra":"paris","ang":"londres","esp":"madrid","hol":"amsterdam","por":"lisbonne"}
const MODES := {"couronne":"Puissances","quebec":"Québec guidé","capitaine":"Capitaine"}
const NIVEAUX := {"facile":"Facile","normal":"Normal","difficile":"Difficile"}
const AIDE := {
	"facile":"Les autres puissances perçoivent 20 % de moins. Vos chances en bataille augmentent.",
	"normal":"Revenus et chances de victoire suivent les règles ordinaires de la campagne.",
	"difficile":"Les autres puissances perçoivent 25 % de plus. Les batailles serrées vous sont moins favorables."
}
# Registre initial du scénario 1607, blocs 100 et 101.
const RANGS := {
	"fra":["Henri IV",700,"Sully","De l’Acadie au Saint-Laurent","Consolidez les finances de la France. À Port-Royal, Champlain cherche un appui pour s’établir sur le Saint-Laurent."],
	"ang":["Jacques Ier",600,"Horace Vere","Les colons de Jamestown","La paix de Londres laisse le champ libre en Virginie. Soutenez les colons de Jamestown et négociez avec les Powhatans."],
	"esp":["Philippe III",900,"Ambrogio Spinola","La trêve de Flandre","Les convois d’argent des Indes financent votre empire. Profitez du cessez-le-feu avec les Provinces-Unies pour ménager le trésor."],
	"hol":["Maurice de Nassau",800,"Maurice de Nassau","Les marchands d’Amsterdam","Négociez la paix avec l’Espagne ou gardez vos troupes en Flandre. En mer, ouvrez de nouveaux débouchés aux marchands."],
	"por":["Philippe II de Portugal",450,"Cristóvão de Moura","Les routes du sucre","Sous le même roi que l’Espagne, Lisbonne conserve ses flottes et ses comptoirs. Protégez les cargaisons de sucre venues du Brésil."]
}
const ETAPES := ["Choisissez Champlain","Fondez le premier village","Affrétez le premier convoi","Scellez l’alliance avec les Innus","Passez l’hiver"]
const SOUS_TITRES := ["Québec, 3 juillet 1608","Côte de Beaupré","Honfleur vers Québec","Ambassade à Tadoussac","Printemps 1609"]
const OR := Color("e9c184")
const BORD := Color("ac8857")
const FILET := Color("ae95615c")
const TEXTE := Color("fff0cd")
const PALE := Color("bfd1cc")
const VERT := Color("93d9b4")
const SAUMON := Color("ffa98a")
const NUIT := Color("081921")
const BLEU := Color("0d2530")
const ACTIF := Color("204756")
const FOND := Color("102c3a")
var jeu
var gravure := Gravures.new()
var titre := SystemFont.new()
var texte := SystemFont.new()
var gras := SystemFont.new()
var port: Texture2D
var capitaine: Texture2D
var zones := {}
var styles := {}
var survol := ""
var pays := "fra"
var mode := "couronne"
var difficulte := "normal"
var attente := false
var message := ""
var confirmer := ""
var guide := {}
var ouverture := -1

# Écus de repérage. Le menu d’archives reprend les mêmes couleurs et signes.
static func blason(g, cle: String) -> Texture2D:
	if cle=="fra":
		return g.ecu()
	var id := "ecu79_"+cle
	if g.images.has(id):
		return g.images[id]
	var motif := ""
	var fond := "#a13630"
	match cle:
		"ang":
			fond="#f9ead0"
			motif='<path stroke="#ac222b" stroke-width="10" d="M32 12V62M10 33H54"/>'
		"esp":
			motif='<path fill="#fed17a" d="M17 47V26H21V21H25V26H29V17H35V26H39V21H43V26H47V47Z"/><path fill="#7f2527" d="M27 47V39A5 5 0 0 1 37 39V47Z"/>'
		"hol":
			fond="#da7a34"
			motif='<path fill="#fff2cb" d="M9 28H55V42H9Z"/><path fill="#224483" d="M10 42H54Q52 56 32 65Q12 56 10 42"/>'
		"por":
			fond="#f8e9c9"
			motif='<path fill="none" stroke="#ab282c" stroke-width="5" d="M12 19Q24 19 32 13Q40 19 52 19L50 42Q49 54 32 62Q15 54 14 42Z"/>'
			for p in ["32 24","22 35","32 35","42 35","32 46"]:
				motif+='<path transform="translate('+p+')" fill="#163d79" d="M-4 -5H4V1Q4 4 0 5Q-4 4 -4 1Z"/>'
		_:
			fond="#3b4850"
			motif='<path stroke="#eac782" stroke-width="4" d="M20 51V19M22 21Q35 28 46 21V37Q34 44 22 37Z"/>'
	var corps := '<path fill="#102536" stroke="#edbd75" stroke-width="2" d="M5 12Q23 14 32 5Q41 14 59 12L57 43Q56 60 32 69Q8 60 7 43Z"/>'
	corps+='<path fill="'+fond+'" stroke="#f7dc99" d="M9 16Q24 17 32 10Q40 17 55 16L53 43Q52 57 32 65Q12 57 11 43Z"/>'
	return g.planche(id,64,72,corps+motif)

func illustration(fichier: String) -> Texture2D:
	var chemin := ProjectSettings.globalize_path("res://moteur/monde/carte/art/"+fichier)
	if not FileAccess.file_exists(chemin):
		chemin = OS.get_environment("BNW_MONDE").path_join("carte/art/"+fichier)
	if not FileAccess.file_exists(chemin):
		return null
	var im := Image.load_from_file(chemin)
	if im==null or im.is_empty():
		return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _ready():
	titre.font_names = PackedStringArray(["Georgia","Liberation Serif","serif"])
	texte.font_names = PackedStringArray(["Segoe UI","DejaVu Sans"])
	gras.font_names = texte.font_names
	gras.font_weight = 600
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index=75
	hide()

func montrer(nouveau: String):
	if not jeu.coop.is_empty() or attente:
		return
	jeu.vitesse=0
	jeu.glisse=false
	jeu.annuler()
	jeu.survol=""
	mode=nouveau
	survol=""
	message=""
	confirmer=""
	ouverture=Engine.get_process_frames()
	zones.clear()
	show()
	queue_redraw()

func ouvrir():
	if not jeu.pont.pret:
		jeu.annoncer("La campagne finit de se préparer.")
		return
	pays=jeu.campagne.get("pays","fra")
	if not CAPITALES.has(pays):
		pays="fra"
	difficulte=jeu.campagne.get("difficulte","normal")
	if not NIVEAUX.has(difficulte):
		difficulte="normal"
	montrer("couronne")

func suivre():
	if guide.is_empty():
		jeu.annoncer("Choisissez Québec guidé dans Nouvelle campagne avec F4.")
		return
	montrer("suivi")

func fermer():
	attente=false
	confirmer=""
	zones.clear()
	hide()

func recevoir(cmd: Dictionary,r: Dictionary):
	if r.has("guide") and r.guide is Dictionary:
		var rappeler: bool = not guide.is_empty() and not visible and (
			(r.guide.get("partage",0)==1 and guide.get("partage",0)!=1) or
			(r.guide.get("fin",false) and not guide.get("fin",false)))
		guide=r.guide
		if rappeler:
			jeu.vitesse=0
			jeu.annoncer("Québec   ·   F6 pour retrouver le journal de Champlain",10)
	elif r.has("pays") and not r.get("quebec",false):
		guide={}
	if cmd.type not in ["depart","guide"]:
		if visible and mode=="suivi":
			queue_redraw()
		return
	attente=false
	confirmer=""
	zones.clear()
	if r.has("refus"):
		message=r.refus
	elif cmd.type=="depart":
		fermer()
		if r.get("quebec",false) and not guide.is_empty():
			suivre()
		return
	elif guide.is_empty():
		fermer()
	else:
		message=guide.get("avis","")
	queue_redraw()

func cible(pos: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(pos):
			return cle
	return ""

func agir(cle: String):
	if attente or cle.is_empty():
		return
	if cle=="retour":
		if confirmer.is_empty():
			fermer()
			return
		confirmer=""
	elif not confirmer.is_empty() and cle!="valider":
		return
	elif cle.begins_with("mode:"):
		mode=cle.get_slice(":",1)
	elif cle.begins_with("pays:"):
		pays=cle.get_slice(":",1)
	elif cle.begins_with("dif:"):
		difficulte=cle.get_slice(":",1)
	elif cle=="commencer":
		confirmer="depart"
	elif cle=="temps":
		fermer()
		jeu.action("pause")
		return
	elif cle.begins_with("guide:"):
		var a: Dictionary = guide.actions[cle.get_slice(":",1).to_int()]
		if a.id in ["choisir","marcher"]:
			envoyer(a)
			return
		confirmer=cle
	elif cle=="valider":
		if confirmer=="depart":
			envoyer()
		elif confirmer.begins_with("guide:"):
			envoyer(guide.actions[confirmer.get_slice(":",1).to_int()])
		return
	message=""
	survol=""
	zones.clear()
	queue_redraw()

func envoyer(a: Dictionary={}):
	confirmer=""
	if not jeu.pont.libre() or not jeu.pont.pret:
		message="Attendez la fin du calcul de la campagne."
	else:
		attente=true
		if a.is_empty():
			jeu.pont.ajouter({"type":"depart","mode":mode,"pays":"fra" if mode=="quebec" else pays,
				"difficulte":"facile" if mode=="quebec" else difficulte})
		else:
			jeu.pont.ajouter({"type":"guide","action":a.id,"jour":guide.jour,"phase":int(guide.etape),"cout":int(a.cout)})
	zones.clear()
	queue_redraw()

func entree(event):
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if attente:
		return
	if event is InputEventMouseMotion:
		var cle := cible(event.position)
		if cle!=survol:
			survol=cle
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not event.double_click:
		agir(cible(event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_F4,KEY_F6]:
			agir("retour")
		elif confirmer.is_empty() and mode!="suivi":
			match event.keycode:
				KEY_TAB:
					var i := posmod(MODES.keys().find(mode)+(-1 if event.shift_pressed else 1),MODES.size())
					agir("mode:"+MODES.keys()[i])
				KEY_UP,KEY_DOWN:
					if mode=="couronne":
						var i := posmod(CAPITALES.keys().find(pays)+(-1 if event.keycode==KEY_UP else 1),CAPITALES.size())
						agir("pays:"+CAPITALES.keys()[i])
				KEY_LEFT,KEY_RIGHT:
					if mode!="quebec":
						var i := posmod(NIVEAUX.keys().find(difficulte)+(-1 if event.keycode==KEY_LEFT else 1),NIVEAUX.size())
						agir("dif:"+NIVEAUX.keys()[i])
				KEY_ENTER,KEY_KP_ENTER:
					agir("commencer")

func _unhandled_input(event):
	if visible and ouverture!=Engine.get_process_frames():
		entree(event)

func boite(r: Rect2,fond: Color,bord:=FILET,rayon:=6):
	var cle := [fond,bord,rayon]
	if not styles.has(cle):
		var style := StyleBoxFlat.new()
		style.bg_color=fond
		style.border_color=bord
		style.set_border_width_all(1)
		style.set_corner_radius_all(rayon)
		styles[cle]=style
	draw_style_box(styles[cle],r)

func mot(x: float,y: float,s: String,w: int,t:=17,c:=TEXTE,police: Font=texte,alignement:=HORIZONTAL_ALIGNMENT_LEFT):
	while t>13 and police.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,t).x>w:
		t-=1
	draw_string(police,Vector2(x,y),s,alignement,w,t,c)

func centre(x: int,y: int,s: String,w: int,t:=17,c:=TEXTE,police: Font=gras):
	mot(x-w/2.0,y,s,w,t,c,police,HORIZONTAL_ALIGNMENT_CENTER)

func paragraphe(x: int,y: int,s: String,w: int,t:=17,c:=PALE):
	var ligne := ""
	for terme in s.split(" ",false):
		var apres := terme if ligne.is_empty() else ligne+" "+terme
		if not ligne.is_empty() and texte.get_string_size(apres,HORIZONTAL_ALIGNMENT_LEFT,-1,t).x>w:
			mot(x,y,ligne,w,t,c)
			ligne=terme
			y+=t+6
		else:
			ligne=apres
	mot(x,y,ligne,w,t,c)

func bouton(r: Rect2,cle: String,s: String,actif:=false,t:=17):
	if not attente:
		zones[cle]=r
	var p := r.get_center()
	boite(r,OR if actif else ACTIF if survol==cle else FOND,OR if actif or survol==cle else BORD)
	centre(int(p.x),int(p.y)+6,s,int(r.size.x)-22,t,NUIT if actif else TEXTE)

func filet(x: int,y: int,w: int):
	draw_line(Vector2(x,y),Vector2(x+w,y),FILET)

func dessin_port():
	if port==null:
		port=illustration("port-1607.jpg")
	if mode=="capitaine" and capitaine==null:
		capitaine=illustration("capitaine.png")
	var image := capitaine if mode=="capitaine" else port
	var cadre := Rect2(656,221,788,203)
	if image:
		var haut := 101 if mode=="capitaine" else 211
		var largeur := image.get_width()
		draw_texture_rect_region(image,cadre,Rect2(0,haut,largeur,largeur*203.0/788))
	else:
		boite(cadre,FOND)
		draw_texture_rect(gravure.boussole(),Rect2(976,247,151,151),false)
	boite(cadre,Color.TRANSPARENT,BORD,0)

func _draw():
	if not visible:
		return
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("04121dd3"))
	boite(Rect2(109,70,1382,760),NUIT,BORD,12)
	boite(Rect2(115,76,1370,748),BLEU,FILET,8)
	draw_texture_rect(gravure.boussole(),Rect2(150,110,75,75),false)
	mot(245,135,"B R A V E    N E W    W O R L D",379,15,OR,gras)
	mot(244,174,"Journal de Champlain" if mode=="suivi" else "Nouvelle campagne",392,32,TEXTE,titre)
	if mode=="suivi":
		mot(885,145,"NOUVELLE-FRANCE    ·    F6",553,15,OR,gras,HORIZONTAL_ALIGNMENT_RIGHT)
		mot(836,175,Calendrier.date(guide.jour)+"     ·     %d or"%jeu.campagne.or,602,22,TEXTE,titre,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var i := 0
		for k in MODES:
			bouton(Rect2(782+i*224,123,212,53),"mode:"+k,MODES[k],mode==k,18)
			i+=1
	filet(151,199,1296)
	draw_line(Vector2(626,221),Vector2(626,686),FILET)
	match mode:
		"couronne":
			couronnes()
		"capitaine":
			compagnie()
		"quebec","suivi":
			quebec()
	filet(151,710,1296)
	if attente:
		centre(800,770,"Préparation de la campagne…" if mode!="suivi" else "Transmission de la décision…",1000,21,OR,titre)
	elif not confirmer.is_empty():
		confirmation()
	elif mode=="suivi":
		decisions()
	else:
		bouton(Rect2(151,742,236,50),"retour","Retour à la carte   ·   Échap",false,16)
		var aide := "Tab   ·   Parcours         ↑ ↓   Puissance         ← →   Difficulté" if mode=="couronne" else "Tab   ·   Changer de parcours"
		centre(787,773,message if message else aide,697,16,SAUMON if message else PALE,texte)
		bouton(Rect2(1175,742,270,50),"commencer","Créer la compagnie" if mode=="capitaine" else "Commencer",true,18)

func couronnes():
	mot(154,241,"CHOISISSEZ UNE PUISSANCE",360,15,OR,gras)
	mot(494,241,"TRÉSOR",90,14,PALE,gras,HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for k in CAPITALES:
		var cle: String = "pays:"+k
		var r := Rect2(151,257+87*i,447,78)
		var y := int(r.position.y)
		if not attente:
			zones[cle]=r
		boite(r,ACTIF if k==pays else FOND if cle==survol else NUIT,OR if k==pays or cle==survol else FILET)
		if k==pays:
			draw_rect(Rect2(r.position.x+2,y+7,3,64),OR)
		draw_texture_rect(blason(gravure,k),Rect2(169,y+9,52,59),false)
		mot(236,y+32,NOMS[k],226,22,OR if k==pays else TEXTE,titre)
		mot(236,y+58,RANGS[k][0],239,16,PALE)
		mot(479,y+45,"%d or"%RANGS[k][1],96,19,TEXTE,gras,HORIZONTAL_ALIGNMENT_RIGHT)
		i+=1
	dessin_port()
	var ligne: Array = RANGS[pays]
	mot(660,458,"1er MARS 1607    ·    "+CAPITALES[pays].to_upper(),438,14,OR,gras)
	mot(1091,458,ligne[2],349,16,PALE,gras,HORIZONTAL_ALIGNMENT_RIGHT)
	mot(659,496,ligne[3],777,28,TEXTE,titre)
	paragraphe(660,529,ligne[4],775,18)
	difficulte_choisie()

func difficulte_choisie():
	filet(659,576,785)
	mot(659,620,"Difficulté",160,23,TEXTE,titre)
	var i := 0
	for k in NIVEAUX:
		bouton(Rect2(861+198*i,590,185,45),"dif:"+k,NIVEAUX[k],difficulte==k)
		i+=1
	paragraphe(660,664,AIDE[difficulte],776,16)

func compagnie():
	mot(154,241,"UNE CARRIÈRE INDÉPENDANTE",427,15,OR,gras)
	var lignes := [
		["couronne","Capitaine","Choisissez votre nom, votre âge et votre entourage."],
		["marche","Quartiers","Partez d’une ville d’Europe ou d’un port ouvert sur l’Atlantique."],
		["journal","Contrats","Les puissances restent autonomes. Vous choisissez qui servir."]
	]
	for i in lignes.size():
		var y := 295+139*i
		var ligne: Array = lignes[i]
		draw_texture_rect(gravure.signe(ligne[0]),Rect2(159,y-23,36,36),false,OR)
		mot(220,y,ligne[1],370,23,TEXTE,titre)
		paragraphe(221,y+30,ligne[2],361,17)
		if i<2:
			filet(154,y+95,430)
	dessin_port()
	mot(660,458,"1er MARS 1607    ·    COMPAGNIE LIBRE",770,14,OR,gras)
	mot(659,496,"36 hommes, 85 or et 12 jours de vivres",777,27,TEXTE,titre)
	paragraphe(660,529,"Gardez de quoi payer vos hommes et nourrir la compagnie. Un contrat lointain peut rapporter davantage, mais la marche coûte des vivres.",775,18)
	difficulte_choisie()

func quebec():
	var lecture := mode=="suivi"
	var etape := int(guide.etape) if lecture else -1
	mot(154,241,"LES CINQ ÉTAPES",365,15,OR,gras)
	if lecture:
		mot(485,241,"%d / 5"%mini(5,etape+1),96,16,OR,gras,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var y := 295+84*i
		var c := VERT if i<etape else OR if i==etape else PALE
		if i==etape:
			boite(Rect2(150,y-33,448,78),ACTIF,BORD)
		if i<4:
			draw_line(Vector2(188,y+20),Vector2(188,y+69),FILET)
		draw_circle(Vector2(188,y+4),18,NUIT)
		draw_arc(Vector2(188,y+4),18,0,TAU,40,c,1.2,true)
		centre(188,y+10,"✓" if i<etape else str(i+1),32,16,c)
		mot(222,y,ETAPES[i],361,18,c if i<=etape else TEXTE,gras)
		mot(222,y+26,SOUS_TITRES[i],361,16,PALE)
	fleuve(etape)
	if not lecture:
		mot(660,460,"3 JUILLET 1608    ·    FRANCE    ·    FACILE",744,15,OR,gras)
		mot(659,503,"Un premier hiver à Québec",773,30,TEXTE,titre)
		paragraphe(660,541,"Champlain débarque avec vingt-huit compagnons. Fondez un village sur la côte de Beaupré et faites venir des vivres de Honfleur avant les glaces.",755,18)
		filet(659,597,785)
		paragraphe(660,634,"Le journal s’ouvre avec F6. Chaque étape reprend les règles de la campagne française, qui continue après le printemps 1609.",755,17)
		return
	var titre_etape: String = "Le printemps est revenu" if guide.fin else "Les Innus demandent des vivres" if guide.partage==1 else ETAPES[etape]
	mot(658,468,titre_etape,760,27,TEXTE,titre)
	paragraphe(660,505,guide.conseil,775,18)
	filet(659,575,785)
	var rubriques := [["Compagnons",str(int(guide.compagnons))],["Habitants",str(int(guide.habitants))],["Grains",str(int(guide.grains))],
		["Convoi","Livré" if guide.livre else "En route" if etape>=3 else "À quai"]]
	for i in rubriques.size():
		mot(662+i*196,612,rubriques[i][0],183,16,PALE,gras)
		mot(662+i*196,651,rubriques[i][1],183,26,SAUMON if i==2 and guide.famine else OR,titre)
	var info: String = guide.nom+("    ·    Le fleuve est pris par les glaces." if guide.glaces and not guide.fin else "")
	mot(662,687,info,770,16,PALE)

func fleuve(etape: int):
	# Carte schématique des étapes, indépendante du champ de vision tactique.
	boite(Rect2(656,221,788,203),Color("254844"),BORD,1)
	var rive := PackedVector2Array([Vector2(657,382),Vector2(761,355),Vector2(813,316),Vector2(861,328),Vector2(928,306),Vector2(970,313),Vector2(1090,265),Vector2(1187,261),Vector2(1233,222),Vector2(1443,222),Vector2(1443,391),Vector2(1371,369),Vector2(1282,379),Vector2(1216,355),Vector2(1131,338),Vector2(1040,372),Vector2(903,384),Vector2(829,352),Vector2(780,386),Vector2(692,423),Vector2(657,423)])
	draw_colored_polygon(rive,Color("163449"))
	draw_polyline(rive.slice(0,9),OR,1.6,true)
	draw_polyline(rive.slice(10),BORD,1.5,true)
	for i in 13:
		var x := 1072+(i*63)%354
		var y := 305+(i*11)%27
		draw_line(Vector2(x,y),Vector2(x+11,y-3),Color("9baea958"),1,true)
	draw_dashed_line(Vector2(819,333),Vector2(1216,284),OR,1.5,6)
	for p in [[813,320,"Québec"],[935,308,"Beaupré"],[1172,261,"Tadoussac"]]:
		var pos := Vector2(p[0],p[1])
		draw_circle(pos,8,NUIT,true,-1,true)
		draw_circle(pos,5,OR,true,-1,true)
		centre(p[0],p[1]-17,p[2],126,17,TEXTE,titre)
	draw_texture_rect(gravure.boussole(),Rect2(1332,234,82,82),false)
	mot(681,250,"NOUVELLE-FRANCE",265,13,OR,gras)
	mot(829,406,"Rives du Saint-Laurent   ·   Schéma",367,15,PALE)
	mot(1248,344,"Vers Honfleur   ›",176,17,TEXTE,titre)
	if etape>=2:
		draw_texture_rect(gravure.signe("marine"),Rect2(1096,294,32,32),false,VERT)

func decisions():
	bouton(Rect2(151,742,233,50),"retour","Carte   ·   Échap",false,17)
	var actions: Array = guide.actions
	var statut: String = message if message else guide.attente
	if statut:
		mot(404,773,statut,400,16,SAUMON if message else PALE,gras)
	elif actions.is_empty():
		mot(404,773,"F6   ·   Rouvrir le journal",390,16,PALE)
	if guide.attente and not guide.fin:
		bouton(Rect2(823 if actions else 1130,742,277 if actions else 315,50),"temps","Reprendre le temps",actions.is_empty())
	for i in actions.size():
		var a: Dictionary = actions[i]
		var libelle: String = a.nom+("    ·    %d or"%a.cout if a.cout else "")
		bouton(Rect2(1114-345*(actions.size()-i-1),742,331,50),"guide:"+str(i),libelle,i==0,16)

func confirmation():
	zones.clear()
	var question := "Commencer une nouvelle campagne ?"
	var detail := "La progression non enregistrée sera perdue. Le point F5 et vos archives sont conservés."
	var libelle := "Commencer"
	if confirmer=="depart":
		if mode=="capitaine":
			libelle="Créer le capitaine"
		elif mode=="quebec":
			libelle="Commencer à Québec"
		else:
			libelle="Jouer   ·   "+NOMS[pays]
	else:
		var a: Dictionary = guide.actions[confirmer.get_slice(":",1).to_int()]
		question=a.nom+" ?"
		detail="Confirmez votre décision pour la transmettre à Champlain."
		if a.cout:
			detail="Trésor    ·    %d → %d or"%[jeu.campagne.or,jeu.campagne.or-a.cout]
		elif a.id=="offrir":
			detail="En cas d’accord, la France livrera 30 or de cadeaux à chaque printemps pendant deux ans."
		elif a.id=="don":
			detail="Le village partage trois unités de son grenier avec les familles innues."
		libelle="Confirmer"
	mot(154,756,question,745,21,OR,titre)
	mot(154,785,detail,763,16,PALE)
	bouton(Rect2(950,742,179,50),"retour","Annuler   ·   Échap",false,16)
	bouton(Rect2(1144,742,301,50),"valider",libelle,true,18)
