extends "res://comptes.gd"

# Les écritures passent par la même campagne que les ordres sur la carte.
# Chaque clic vise exclusivement la révision de formulaire affichée.
const CADRE := Rect2(258,76,1320,758)
const ROYAUME := [
	["","COMMANDEMENT"],["armee","Armée sélectionnée"],["generaux","Généraux"],["ville","Ville et dépôt"],
	["","ATLANTIQUE"],["site","Reconnaître le site"],["lieux","Établissements"],["atlantique","Affréter un convoi"],["commerce","Commerce maritime"],["flotte","Amirauté"],
	["","GOUVERNEMENT"],["comptes","Comptes et impôts"],["partis","Conseil politique"],["agents","Agents"],["diplomatie","Traités des cours"],["nations","Peuples et nations"],
	["","ARCHIVES"],["chroniques","Chroniques"],["journal","Journal de campagne"]]
const MAISON := [["","COMPAGNIE LIBRE"],["maison","Conseil de la maison"],["carriere","Carrière"],["missions","Contrats"],["camp","Intendance"],["armee","Ma compagnie"],["recit","Journal de la maison"]]
var rubrique := ""
var page := {}
var vignette: ImageTexture
var attente := false
var ville := ""
var pointe := ""
var differe := ""
var creation := false

func _ready():
	super()
	visible=false

func ouvrir(cle: String=""):
	if not jeu.pont.pret or not jeu.coop.is_empty():
		return
	if not visible:
		jeu.vitesse=0
		jeu.glisse=false
		jeu.annuler()
		ville=jeu.cartes.examen.get("id","")
		if ville.is_empty() and jeu.troupes.has(jeu.choix):
			ville=jeu.troupes[jeu.choix].get("lieu","")
		jeu.cartes.effacer()
		page={}
		vignette=null
		creation=cle=="creation"
	if cle=="comptes":
		cite=ville
		rang=0
		tri="revenu"
	visible=true
	rubrique=cle if cle!="" else ("maison" if jeu.campagne.get("capitaine",false) else "armee" if jeu.troupes.has(jeu.choix) else "villes")
	transmettre({"action":"ouvrir","cle":rubrique,"chef":jeu.choix,"ville":ville})

func transmettre(champs: Dictionary):
	if attente:
		return
	attente=true
	champs.type="registres"
	champs.vue=page.get("vue",0)
	jeu.pont.ajouter(champs)
	queue_redraw()

func recevoir(r: Dictionary):
	attente=false
	var info: Dictionary=r.get("registres",{})
	if info.has("fin") or r.has("refus"):
		visible=false
		page={}
		vignette=null
		differe=""
		var message: String=info.get("motif",r.get("refus",""))
		if not message.is_empty():
			jeu.annoncer(message,5)
		return
	if info.has("regimes"):
		vignette=null
		page=info
		taux=info.actif
		if page.regimes[taux].villes.is_empty():
			cite=""
		elif not page.regimes[taux].villes.any(func(n):return n.id==cite):
			cite=ordonner(page)[0].id
		var index:=ordonner(page).find_custom(func(n):return n.id==cite)
		rang=floori(maxi(0,index)/7.0)
	elif info.has("png"):
		var image := Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(info.png))!=OK:
			transmettre({"action":"fermer"})
			return
		info.erase("png")
		vignette=ImageTexture.create_from_image(image)
		page=info
	if not differe.is_empty():
		var morceaux := differe.left(40)
		differe=differe.substr(40)
		transmettre({"action":"texte","texte":morceaux})
	queue_redraw()

func entree(e):
	if e is InputEventMouseMotion:
		var dessus := cible(e.position)
		if dessus!=pointe:
			pointe=dessus
			sur_compte=dessus
			queue_redraw()
		return
	if e is InputEventKey and e.pressed:
		if attente:
			if page.get("entree",false) and e.unicode>=32 and not e.ctrl_pressed and differe.length()<80:
				differe+=char(e.unicode)
			return
		if e.keycode==KEY_ESCAPE or (e.keycode==KEY_F7 and not creation):
			transmettre({"action":"fermer"})
		elif page.has("regimes"):
			if e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
				feuille(1 if e.keycode==KEY_PAGEDOWN else -1)
		elif e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			transmettre({"action":"roule","sens":1 if e.keycode==KEY_PAGEDOWN else -1,"x":7,"y":200})
		elif page.get("entree",false):
			if e.ctrl_pressed and e.keycode==KEY_A:
				transmettre({"action":"texte","touche":"tout"})
			elif e.keycode in [KEY_BACKSPACE,KEY_DELETE]:
				transmettre({"action":"texte","touche":"effacer"})
			elif e.unicode>=32 and not e.ctrl_pressed:
				transmettre({"action":"texte","texte":char(e.unicode)})
		return
	if not e is InputEventMouseButton or not e.pressed or attente:
		return
	var point: Vector2=e.position
	if page.has("regimes") and CADRE.has_point(point):
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			feuille(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		elif e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
			decision(cible(point))
		return
	if CADRE.has_point(point):
		var coord := {"x":floori(point.x-CADRE.position.x),"y":floori(point.y-CADRE.position.y)}
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			coord.action="roule"
			coord.sens=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		elif e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
			coord.action="clic"
		else:
			return
		transmettre(coord)
	elif e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
		var cle := cible(point)
		if cle=="retour":
			transmettre({"action":"fermer"})
		elif cle!="":
			ouvrir(cle)

func _draw():
	if not visible:
		return
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("071722"))
	draw_line(Vector2(21,65),Vector2(1578,65),TRAIT,1.5)
	mot(Vector2(26,44),"Registres",32,OR,titre)
	var pays: String=jeu.campagne.get("nation","France")
	var sous_titre: String="Fondation de la maison" if creation else pays+"    /    "+jeu.campagne.date+"    /    "+entier(page.get("or",jeu.campagne.or))+" or"
	mot(Vector2(263,44),sous_titre,20,IVOIRE,titre)
	bouton(Rect2(1368,14,210,39),"retour","Carte   ·   Échap",false,16)
	var choix: Array=MAISON if jeu.campagne.get("capitaine",false) else ROYAUME
	if creation:
		choix=[["","NOUVELLE PARTIE"],["","Capitaine indépendant"]]
	var y := 83
	for ligne in choix:
		var cle: String=ligne[0]
		if cle=="":
			mot(Vector2(31,y+21),ligne[1],13,OR,gras)
			y+=35
		else:
			var actif := rubrique==cle
			var rect := Rect2(21,y,221,39)
			zone(rect,cle)
			boite(rect,OR if actif else (MER if pointe==cle else Color("112833")),CUIVRE if actif else TRAIT,3)
			mot(Vector2(33,y+25),ligne[1],16,NUIT if actif else IVOIRE,gras)
			y+=41
	if page.has("regimes"):
		ecrire_tableau(page)
	elif vignette:
		draw_texture_rect(vignette,CADRE,false)
	if attente:
		draw_rect(CADRE,Color("07172242"))
		mot(Vector2(1336,872),"Lecture en cours…",16,OR,gras)
	elif page.get("bas",false):
		mot(Vector2(1340,872),"Suite du registre   ↓",16,OR,gras)
	mot(Vector2(26,870),"F7    /    EN PAUSE",14,OR,gras)
	mot(Vector2(259,870),"Choisissez un taux pour comparer. Seule la signature change les impôts." if page.has("regimes") else "Molette pour défiler    ·    Les choix validés s’appliquent immédiatement à la partie.",16,PALE,texte)

func feuille(delta: int):
	var table:=ordonner(page)
	rang=clampi(rang+delta,0,maxi(0,ceili(table.size()/7.)-1))
	if not table.is_empty():
		cite=table[rang*7].id
	queue_redraw()

func decision(cle: String):
	if cle.begins_with("t_"):
		taux=cle.substr(2)
		var index:=ordonner(page).find_custom(func(n):return n.id==cite)
		rang=floori(maxi(0,index)/7.0)
	elif cle.begins_with("c_"):
		cite=cle.substr(2)
	elif cle.begins_with("tri_"):
		tri=cle.substr(4)
		feuille(-999)
	elif cle=="preceder" or cle=="suivre_page":
		feuille(1 if cle=="suivre_page" else -1)
	elif cle=="signer" and taux!=page.actif:
		transmettre({"action":"signer","taux":taux})
	elif cle=="localiser":
		transmettre({"action":"localiser","ville":cite})
	elif cle=="administrer":
		ville=cite
		ouvrir("ville")
	queue_redraw()
