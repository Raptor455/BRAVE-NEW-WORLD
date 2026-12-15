extends Node2D

# La campagne reste en pause tant que le Conseil est ouvert. Le sélecteur et
# la proposition n'écrivent rien. Seule la signature renvoie un numéro d'acte.
const Intendance := preload("res://intendance.gd")
var greniers := preload("res://greniers.gd").new()
const FOND := Color("0b1e2c")
const CARTE := Color("102b3b")
const FEUILLE := Color("173849")
const SURVOL := Color("225365")
const NUIT := Color("071722")
const OR := Color("e9c184")
const IVOIRE := Color("fff0d0")
const PALE := Color("c2d5d1")
const DOUX := Color("93aeaf")
const CUIVRE := Color("ac8857")
const FILET := Color("b59a655c")
const VERT := Color("96dcba")
const SAUMON := Color("ffb095")
const PAGES := {
	"finances":"Trésor",
	"marches":"Marchés",
	"echanges":"Échanges",
	"vivres":"Bilan des vivres",
	"etats":"États du royaume",
	"province":"Provinces",
	"colonie":"Outre-mer",
	"armee":"Intendance",
	"maison":"Succession",
	"agents":"Crises",
	"cours":"Cours d’Europe",
	"journal":"Registre"
}
const SECTIONS := {0:"FINANCES",4:"GOUVERNEMENT",8:"POLITIQUE"}
const FILTRES := ["Tous","Intérieur","Entrée","Sortie"]
const LONGUEUR := 9
const CRITERES := {"tous":"Tous","reserve":"Sous 30 jours","ports":"Ports ouverts","atelier":"Atelier possible"}
const ACCENTS := {"a":"àáâäãå","c":"ç","e":"èéêë","i":"ìíîï","n":"ñ","o":"òóôöõ","u":"ùúûü","y":"ýÿ"}
# Pictogrammes originaux du Conseil, grille de 20 × 20.
const SIGNES := {
	"finances":[[2,8,2,6,5,3,15,3,18,6,18,17,2,17,2,8,18,8],[8,8,8,12,12,12,12,8],[6,4,6,8],[14,4,14,8]],
	"marches":[[1,8,4,3,16,3,19,8,1,8,2,10,5,10,7,8,9,10,11,10,13,8,15,10,18,10,19,8],[4,10,4,17,16,17,16,10],[8,17,8,13,12,13,12,17]],
	"echanges":[[2,6,18,6],[14,2,18,6,14,10],[18,14,2,14],[6,10,2,14,6,18]],
	"vivres":[[10,19,10,7,7,4,10,1,13,4,10,7],[10,12,5,10,3,6,7,7,10,12,13,7,17,6,15,10,10,12],[10,17,5,15,3,11,7,12,10,17,13,12,17,11,15,15,10,17]],
	"etats":[[1,7,10,2,19,7,1,7],[4,9,4,15],[8,9,8,15],[12,9,12,15],[16,9,16,15],[1,17,19,17]],
	"province":[[1,17,1,8,5,11,5,6,10,2,15,6,15,11,19,8,19,17,1,17],[7,7,13,7],[8,17,8,12,12,12,12,17]],
	"colonie":[[1,13,19,13,16,17,5,17,1,13],[10,1,10,13],[8,4,3,11,8,11],[12,3,17,11,12,11]],
	"armee":[[2,6,10,2,18,6,18,14,10,18,2,14,2,6,10,10,18,6],[6,4,14,8,14,12],[10,10,10,18]],
	"maison":[[2,5,6,10,10,3,14,10,18,5,16,14,4,14,2,5],[4,17,16,17]],
	"agents":[[10,2,18,5,17,12,14,16,10,18,6,16,3,12,2,5,10,2],[10,6,10,11],[10,13,10,15]],
	"cours":[[1,4,19,4,19,16,1,16,1,4,8,10],[19,4,12,10],[8,9,12,9,12,13,8,13,8,9]],
	"journal":[[1,3,6,3,10,5,14,3,19,3,19,16,14,16,10,18,6,16,1,16,1,3],[10,5,10,18],[3,7,6,7],[14,7,17,7]]
}
var symboles := {}
var jeu
var titre := SystemFont.new()
var texte := SystemFont.new()
var gras := SystemFont.new()
var etat := {}
var page := "finances"
var zones := {}
var styles := {}
var selections := {}
var projet := {}
var catalogue := false
var puissances := false
var confirmation := false
var indemnite := 0
var duree := 12
var attente := false
var serie := 0
var prevision := {}
var survol := ""
var filtre := "Tous"
var derniere := false
var debut := 0
var messages := ""
var saisie := false
var recherche := ""
var critere_marche := "tous"
var alphabetique := false
var arrivages := false
var mode_train := 0
var groupe := 0

func _ready():
	titre.font_names = PackedStringArray(["Georgia","Liberation Serif","serif"])
	texte.font_names = PackedStringArray(["Segoe UI","DejaVu Sans"])
	gras.font_names = texte.font_names
	gras.font_weight = 600
	for k in SIGNES:
		symboles[k]=[]
		for ligne in SIGNES[k]:
			var points := PackedVector2Array()
			for i in range(0,ligne.size(),2):
				points.append(Vector2(ligne[i],ligne[i+1]))
			symboles[k].append(points)
	hide()

func ouvrir(marche_demande:=""):
	if not jeu.pont.pret or visible:
		return
	greniers.demande=marche_demande
	if not jeu.pont.arrivee.is_connected(reception):
		jeu.pont.arrivee.connect(reception)
		jeu.pont.incident.connect(incident)
	projet = {}
	catalogue = false
	puissances = false
	arrivages = false
	confirmation = false
	indemnite = 0
	selections = {"armee":str(int(jeu.choix))}
	etat.clear()
	page = "finances"
	debut = 0
	filtre = "Tous"
	derniere = false
	survol = ""
	messages = ""
	zones.clear()
	attente = true
	show()
	serie += 1
	jeu.pont.ajouter({"type":"conseil","serie":serie})
	queue_redraw()

func fermer():
	greniers.fermer(self)
	hide()
	confirmation = false
	projet = {}
	catalogue = false
	zones.clear()

func incident(_message: String):
	if visible:
		fermer()

func reception(cmd: Dictionary, r: Dictionary, _ms: float):
	if cmd.type != "conseil" or cmd.get("serie")!=serie:
		return
	if cmd.has("apercu"):
		if visible and cmd.apercu==projet.get("numero") and cmd.generation==etat.get("generation"):
			prevision = r.get("conseil",{}).get("apercu",{})
			Intendance.apercu(prevision,etat)
			queue_redraw()
		return
	attente = false
	if not visible:
		return
	if not r.has("conseil") or not r.conseil.has("generation"):
		jeu.annoncer(r.get("conseil",{}).get("avis",r.get("refus","Le Conseil est indisponible.")))
		fermer()
		return
	etat = r.conseil
	Intendance.appliquer(etat)
	confirmation = false
	indemnite = 0
	zones.clear()
	projet = {}
	messages = etat.avis
	for cle in ["marches","province","colonie","armee","maison","agents","cours"]:
		var options: Array = etat[cle]
		if not options.is_empty() and indice(cle)<0:
			var alerte := options.find_custom(func(o): return o.get("alerte",false))
			selections[cle] = options[maxi(0,alerte)].id
	if not greniers.demande.is_empty():
		greniers.ouvrir(self)
	queue_redraw()

func indice(cle: String) -> int:
	return etat[cle].find_custom(func(o): return o.id==selections.get(cle))

func selection() -> Dictionary:
	if page=="vivres" or etat[page].is_empty():
		return {}
	if page=="etats":
		return etat.etats[0]
	return etat[page][maxi(0,indice(page))]

func liste_actes() -> Array:
	if page=="finances":
		return etat.finances.edits
	var q := selection()
	if page=="cours" and puissances and q.has("puissances"):
		var p: Dictionary = q.puissances
		var actes: Array = p.actes.duplicate()
		for a in p.paix:
			if a.or==indemnite:
				actes.push_front(a)
				break
		return actes
	if page=="cours" and q.get("durees",{}).has(str(duree)):
		return q.durees[str(duree)]+q.actes.slice(3)
	return q.get("actes",[])

func cible(p: Vector2) -> String:
	for cle in zones:
		if zones[cle].has_point(p):
			return cle
	return ""

func changer(cle: String):
	if cle=="vivres":
		if not etat.has("intendance"):
			return
		mode_train = etat.intendance.mode
		groupe = 0
	page = cle
	duree = 12
	indemnite = 0
	debut = 0
	projet = {}
	catalogue = false
	messages = ""
	survol = ""

# La liste garde les indices du registre. Trier ou filtrer ne doit jamais
# changer la ville visée par une zone de clic.
func simplifier(s: String) -> String:
	var resultat := s.to_lower().replace("œ","oe").replace("æ","ae")
	for lettre in ACCENTS:
		for accent in ACCENTS[lettre]:
			resultat = resultat.replace(accent,lettre)
	return resultat.replace("-"," ").replace("’"," ").replace("'"," ").strip_edges()

func jours_de_grains(ville: Dictionary) -> int:
	if ville.besoin[0]<=0:
		return -1
	return floori(30.0*ville.stock[0]/ville.besoin[0])

func correspond(ville: Dictionary, critere: String) -> bool:
	match critere:
		"reserve":
			return ville.stock[0]<ville.besoin[0]
		"ports":
			return ville.etat=="Port ouvert"
		"atelier":
			return ville.chantier=="" and ville.actes.slice(1).any(func(a): return a.numero>=0)
	return true

func resultats() -> Array[int]:
	var indices: Array[int] = []
	var liste: Array = etat[page]
	var cle := simplifier(recherche)
	for i in liste.size():
		var v: Dictionary = liste[i]
		if not cle.is_empty() and not simplifier(v.nom+" "+v.get("region","")).contains(cle):
			continue
		if page!="marches" or correspond(v,critere_marche):
			indices.append(i)
	if alphabetique:
		indices.sort_custom(func(a,b): return simplifier(liste[a].nom)<simplifier(liste[b].nom))
	return indices

func chercher(s: String):
	recherche = s.left(34)
	debut = 0
	saisie = true
	zones.clear()
	queue_redraw()

func touche_liste(event: InputEventKey) -> bool:
	if confirmation or attente or etat.is_empty() or page in ["finances","echanges","etats","journal","vivres"]:
		return false
	if event.keycode==KEY_F and event.ctrl_pressed:
		if etat[page].size()>1:
			if not catalogue:
				agir("catalogue")
			agir("chercher")
		return true
	if not catalogue or not saisie:
		return false
	match event.keycode:
		KEY_ESCAPE:
			if recherche.is_empty():
				agir("catalogue")
			else:
				chercher("")
		KEY_ENTER, KEY_KP_ENTER:
			var indices := resultats()
			if indices.size()==1:
				agir("lieu:"+str(indices[0]))
		KEY_BACKSPACE:
			chercher(recherche.left(maxi(0,recherche.length()-1)))
		_:
			if event.ctrl_pressed or event.alt_pressed or event.unicode<32 or event.unicode==127:
				return false
			chercher(recherche+String.chr(event.unicode))
	return true

# Conserver la suite des échéances contractuelles du royaume.
# Seul le différentiel mensuel connu se
# répète. Les coûts immédiats sont déduits une seule fois.
func estimation() -> Dictionary:
	if projet.is_empty():
		return {}
	var cout: int = int(projet.get("or",projet.cout))
	var calcul := {"cout":cout,"apres":int(etat.or-cout)}
	var terme: Dictionary
	if page=="finances":
		terme = projet
	elif page=="marches" and not prevision.is_empty() and prevision.ville.id==selection().id:
		terme = prevision
	else:
		return calcul
	var ecart: float = terme.solde-etat.solde
	var horizon: Array = etat.finances.horizon.duplicate()
	for i in horizon.size():
		horizon[i] = int(horizon[i]+i*ecart-cout)
	calcul.horizon = horizon
	calcul.solde = terme.solde
	calcul.ecart = ecart
	return calcul

func defiler(sens: int):
	if page=="vivres":
		debut = clampi(debut+sens*5,0,maxi(0,floori((etat.marches.size()-1.0)/5)*5))
	elif catalogue:
		debut = clampi(debut+sens*18,0,maxi(0,floori((resultats().size()-1.0)/18)*18))
	elif page in ["echanges","journal"]:
		var nombre: int = etat.journal.size() if page=="journal" else flux().size()
		debut = clampi(debut+sens*LONGUEUR,0,maxi(0,floori((nombre-1.0)/LONGUEUR)*LONGUEUR))
	elif page not in ["finances","etats"] and etat[page].size()>1:
		var i := posmod(indice(page)+sens,etat[page].size())
		selections[page] = etat[page][i].id
		indemnite = 0
		projet = {}
		messages = ""

func agir(cle: String):
	if confirmation and cle not in ["annuler","confirmer"]:
		return
	if cle=="fermer":
		fermer()
		return
	if attente or etat.is_empty():
		return
	if cle.begins_with("page:"):
		changer(cle.get_slice(":",1))
	elif page=="vivres" and cle.begins_with("train:"):
		mode_train = cle.get_slice(":",1).to_int()
	elif page=="vivres" and cle.begins_with("groupe:"):
		groupe = cle.get_slice(":",1).to_int()
	elif page=="vivres" and cle.begins_with("vivres:"):
		var id := cle.get_slice(":",1)
		var i: int = etat.armee.find_custom(func(a): return a.id==id)
		if i>=0:
			selections.armee = id
			changer("armee")
			if mode_train!=etat.intendance.mode:
				agir("acte:"+str(mode_train))
	elif cle in ["traites","puissances"]:
		puissances = cle=="puissances"
		changer("cours")
	elif cle.begins_with("duree:") and page=="cours":
		duree=cle.get_slice(":",1).to_int()
		projet={}
		messages=""
	elif cle.begins_with("indemnite:"):
		indemnite = cle.get_slice(":",1).to_int()
		projet = {}
		messages = ""
	elif cle.begins_with("acte:"):
		var a: Dictionary = liste_actes()[cle.get_slice(":",1).to_int()]
		if a.numero>=0:
			projet = {} if projet.get("numero")==a.numero else a
			prevision = {}
			messages = ""
			if page=="marches" and not projet.is_empty():
				jeu.pont.ajouter({"type":"conseil","serie":serie,"generation":int(etat.generation),"apercu":int(a.numero)})
	elif cle.begins_with("lieu:"):
		duree=12
		selections[page] = etat[page][cle.get_slice(":",1).to_int()].id
		indemnite = 0
		catalogue = false
		projet = {}
		messages = ""
	elif cle.begins_with("filtre:"):
		filtre = cle.get_slice(":",1)
		debut = 0
	elif cle.begins_with("marche:"):
		var id := cle.get_slice(":",1)
		if etat.marches.any(func(m): return m.id==id):
			selections.marches = id
			changer("marches")
	elif cle=="catalogue":
		catalogue = not catalogue
		recherche = ""
		saisie = false
		critere_marche = "tous"
		alphabetique = false
		projet = {}
		debut = int(indice(page)/18)*18 if catalogue else 0
	elif cle=="chercher":
		saisie = true
	elif cle=="effacer":
		chercher("")
	elif cle.begins_with("critere:"):
		critere_marche = cle.get_slice(":",1)
		debut = 0
	elif cle=="trier":
		alphabetique = not alphabetique
		debut = 0
	elif cle=="arrivages":
		arrivages = not arrivages
	elif cle=="dernier":
		derniere = not derniere
		debut = 0
	elif cle=="precedent":
		defiler(-1)
	elif cle=="suivant":
		defiler(1)
	elif cle=="annuler":
		confirmation = false
		projet = {}
	elif cle=="signer" and projet.has("confirmation"):
		confirmation = true
		survol = ""
	elif ((cle=="signer" and not projet.is_empty()) or (cle=="confirmer" and confirmation)):
		var commande := {"type":"conseil","serie":serie,"generation":int(etat.generation),"acte":int(projet.numero)}
		if confirmation:
			commande.confirmer = projet.confirmation.cle
		confirmation = false
		attente = true
		jeu.pont.ajouter(commande)
	zones.clear()
	queue_redraw()

func entree(event):
	if greniers.actif:
		greniers.entree(self,event)
		return
	if attente and not etat.is_empty():
		return
	if event is InputEventKey and event.pressed:
		if touche_liste(event) or event.echo:
			return
		# Ni Entrée, ni les raccourcis de navigation ne valident l’engagement.
		if confirmation and event.keycode!=KEY_ESCAPE:
			return
		match event.keycode:
			KEY_ESCAPE:
				if catalogue:
					agir("catalogue")
				elif not projet.is_empty() and not attente:
					agir("annuler")
				else:
					fermer()
			KEY_G: fermer()
			KEY_V: agir("page:vivres")
			KEY_ENTER, KEY_KP_ENTER: agir("signer")
			KEY_LEFT, KEY_PAGEUP:
				agir("precedent")
			KEY_RIGHT, KEY_PAGEDOWN:
				agir("suivant")
			KEY_TAB:
				if not catalogue:
					var options := PAGES.keys()
					if not etat.has("intendance"):
						options.erase("vivres")
					var i := posmod(options.find(page)+(-1 if event.shift_pressed else 1),options.size())
					agir("page:"+options[i])
	elif event is InputEventMouseMotion:
		var cle := cible(event.position)
		if cle!=survol:
			survol = cle
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var cle := cible(event.position)
			if page=="cours" and event.double_click and (confirmation or cle=="signer" or cle.begins_with("acte:")):
				return
			if cle!="":
				agir(cle)
			elif catalogue:
				agir("catalogue")
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			agir("precedent" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "suivant")

func surface(r: Rect2, fond: Color, bord:=FILET, rayon:=5):
	var cle := [fond,bord,rayon]
	if not styles.has(cle):
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(rayon)
		style.set_border_width_all(1)
		style.border_color = bord
		style.bg_color = fond
		styles[cle] = style
	draw_style_box(styles[cle],r)

func mot(x: float, y: float, nom: String, taille:=16, couleur:=IVOIRE, police: Font=texte, largeur:=0, alignement:=HORIZONTAL_ALIGNMENT_LEFT):
	var corps := taille
	while largeur>0 and corps>13 and police.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x>largeur:
		corps-=1
	draw_string(police,Vector2(roundf(x),roundf(y)),nom,alignement,largeur if largeur>0 else -1,corps,couleur)

func centre(x: float,y: float,nom: String,largeur: int,taille:=16,couleur:=IVOIRE,police: Font=gras):
	mot(x-largeur/2.0,y,nom,taille,couleur,police,largeur,HORIZONTAL_ALIGNMENT_CENTER)

func droite(x: float,y: float,nom: String,largeur: int,taille:=16,couleur:=IVOIRE,police: Font=gras):
	mot(x-largeur,y,nom,taille,couleur,police,largeur,HORIZONTAL_ALIGNMENT_RIGHT)

func paragraphe(x: int,y: int,largeur: int,s: String,limite: int,taille:=16,couleur:=PALE):
	var lignes: PackedStringArray
	for corps in range(taille,12,-1):
		lignes.clear()
		var ligne := ""
		for terme in s.split(" ",false):
			var candidat := terme if ligne=="" else ligne+" "+terme
			if ligne!="" and texte.get_string_size(candidat,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x>largeur:
				lignes.append(ligne)
				ligne = terme
			else:
				ligne = candidat
		lignes.append(ligne)
		if lignes.size()<=limite or corps==13:
			for i in mini(limite,lignes.size()):
				mot(x,y+i*(corps+4),lignes[i],corps,couleur,texte,largeur)
			return

func filet(x1: int, y: int, x2: int, teinte:=FILET):
	draw_line(Vector2(x1,y),Vector2(x2,y),teinte,1)

func bouton(rect: Rect2, cle: String, nom: String, actif:=false, taille:=16):
	zones[cle]=rect
	var fond := OR if actif else (SURVOL if cle==survol else CARTE)
	surface(rect,fond,OR if actif or cle==survol else FILET)
	var p := rect.get_center()
	centre(p.x,p.y+taille*.35,nom,int(rect.size.x)-10,taille,NUIT if actif else IVOIRE)

func nombre(n, signes:=false) -> String:
	var s := str(absi(roundi(n)))
	if s.length()>3:
		s = s.insert(s.length()-3," ")
	return ("−" if n<0 else ("+" if signes and n>0 else ""))+s

func lots(n) -> String:
	return ("%.1f"%(n/10.0)).replace(".",",").trim_suffix(",0")

func prix(n) -> String:
	return ("%.2f"%(n/100.0)).replace(".",",")

func ton(n) -> Color:
	return SAUMON if n<0 else VERT if n>0 else PALE

func losange(x: float,y: float,r: float,couleur: Color):
	draw_colored_polygon([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)],couleur)

func sceau():
	var p := Vector2(163,116)
	draw_circle(p,34,NUIT,true,-1,true)
	draw_arc(p,34,0,TAU,80,CUIVRE,1.4,true)
	draw_arc(p,30,0,TAU,80,FILET,1,true)
	draw_polyline([p+Vector2(-20,-8),p+Vector2(0,-19),p+Vector2(20,-8),p+Vector2(-20,-8)],OR,2,true)
	losange(163,104,2.8,OR)
	for i in [-15,-5,5,15]:
		draw_line(p+Vector2(i,-5),p+Vector2(i,11),OR,3,true)
	for j in [13,17]:
		draw_line(p+Vector2(-j-4,j),p+Vector2(j+4,j),OR,2,true)

func _draw():
	if not visible or greniers.actif:
		return
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("030e17a3"))
	surface(Rect2(96,63,1408,774),FOND,CUIVRE,10)
	surface(Rect2(101,68,1398,764),Color.TRANSPARENT,FILET,7)
	sceau()
	mot(218,108,"Conseil du royaume",31,IVOIRE,titre)
	if etat.is_empty():
		centre(800,445,"Ouverture des registres…",600,26,OR,titre)
		bouton(Rect2(692,485,216,44),"fermer","Fermer  ·  Échap")
		return
	mot(220,138,etat.pays.to_upper()+"    ·    "+etat.date,16,OR,gras)
	var valeurs := [["TRÉSOR",nombre(int(etat.or))+" or",OR],["SOLDE PRÉVU",nombre(etat.solde,true)+" or",ton(etat.solde)],
		["STABILITÉ",nombre(etat.paix)+" / 100",SAUMON if etat.paix<40 else IVOIRE],
		["AUTORITÉ",nombre(etat.pouvoir)+" / 100",SAUMON if etat.pouvoir<40 else IVOIRE]]
	for i in 4:
		var x := 634+i*172
		draw_line(Vector2(x-22,94),Vector2(x-22,140),FILET)
		mot(x,107,valeurs[i][0],13,PALE,gras)
		mot(x,138,valeurs[i][1],24,valeurs[i][2],titre,143)
	bouton(Rect2(1323,94,151,44),"fermer","Fermer  ·  Échap")
	filet(112,165,784,CUIVRE)
	losange(800,165,5,CUIVRE)
	filet(816,165,1488,CUIVRE)
	onglets()
	if catalogue:
		choix_lieu()
		return
	if page=="vivres":
		bilan_vivres()
	elif page in ["echanges","journal"]:
		registre()
	else:
		surface(Rect2(364,185,531,550),CARTE)
		surface(Rect2(912,185,563,550),CARTE)
		if page=="finances":
			finances()
		else:
			dossier()
	pied()
	if confirmation:
		engagement()

func onglets():
	var y := 185
	var i := 0
	for cle in PAGES:
		if i in SECTIONS:
			mot(134,y+19,SECTIONS[i],13,OR,gras)
			filet(146+ceili(gras.get_string_size(SECTIONS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13).x),y+14,339)
			y+=30
		if cle=="vivres" and not etat.has("intendance"):
			i+=1
			continue
		var clef: String = "page:"+cle
		var r := Rect2(122,y,222,36)
		if cle==page or survol==clef:
			surface(r,SURVOL if cle==page else CARTE,CUIVRE if cle==page else FILET)
			if cle==page:
				draw_rect(Rect2(124,y+4,3,28),OR)
		zones[clef]=r
		var alerte: bool = etat.alertes.get(cle,false)
		draw_set_transform(Vector2(136,y+8))
		for trace_signe in symboles[cle]:
			draw_polyline(trace_signe,OR if page==cle else PALE if survol==clef else CUIVRE,1.5,true)
		draw_set_transform(Vector2.ZERO)
		if alerte:
			losange(328,y+18,4,SAUMON)
		if cle=="vivres":
			droite(313,y+23,"V",19,13,OR)
		mot(169,y+24,PAGES[cle],17,OR if page==cle else IVOIRE,gras if page==cle else texte,144 if cle=="vivres" else 151)
		y+=38
		i+=1
	filet(132,754,339)
	mot(133,778,"PROCHAINE CLÔTURE",13,DOUX,gras)
	mot(132,807,etat.cloture,22,OR,titre,208)

func pied():
	surface(Rect2(364,751,1111,62),NUIT,OR if not projet.is_empty() else FILET)
	if attente:
		mot(388,789,"Décision en cours…",18,OR,titre)
	elif not projet.is_empty():
		var nom: String = projet.nom
		if page not in ["finances","etats"] and selection().get("nom","")!="":
			nom = selection().nom+"   ·   "+nom
		var calcul := estimation()
		var detail := ""
		if calcul.cout:
			var condition := "Si accord" if projet.get("k","")=="paix" else "Trésor"
			detail = condition+"   "+nombre(int(etat.or))+" → "+nombre(calcul.apres)+" or"
		if calcul.has("solde"):
			if not detail.is_empty():
				detail+="      ·      "
			detail+="Solde mensuel   "+nombre(etat.solde,true)+" → "+nombre(calcul.solde,true)+" or"
			if page=="marches":
				detail+="      ·      À 90 jours ≈ "+nombre(calcul.horizon[3])+" or hors convois"
		mot(386,789 if detail.is_empty() else 776,nom,19,OR,titre,691)
		if not detail.is_empty():
			mot(386,800,detail,15,PALE,gras,682)
		bouton(Rect2(1090,761,154,42),"annuler","Annuler  ·  Échap")
		var libelle := "Examiner  ·  Entrée" if projet.has("confirmation") else "Signer  ·  Entrée"
		bouton(Rect2(1256,761,206,42),"signer",libelle,true,17)
	elif page=="vivres":
		mot(388,789,"Sélectionnez une ville pour étudier une priorité, ou une armée pour examiner son ravitaillement.",16,PALE,texte,815)
		droite(1452,789,"Simulation sans dépense",232,15,VERT)
	elif messages!="":
		mot(388,789,messages,17,VERT if etat.ok and not etat.get("refuse",false) else SAUMON,gras,1060)
	else:
		var note := "Choisissez une décision pour en vérifier le coût avant de la signer."
		if page=="finances":
			note = "Comparez les édits à la prochaine clôture. Choisissez-en un pour le soumettre à signature."
		if page=="echanges":
			note = "Les négociants paient les cargaisons. Sélectionnez un trajet pour examiner le marché de votre ville."
		if page=="journal":
			note = "Le registre conserve les dix-huit dernières décisions et alertes du gouvernement."
		if page=="cours":
			note = "Choisissez une cour puis un acte. Examinez les conditions avant de confirmer d’un clic."
		var chercher_lieu: bool = page not in ["finances","echanges","etats","journal"] and etat[page].size()>1
		if page=="marches":
			note = "Ouvrez la liste des villes pour comparer leurs réserves et repérer les besoins en grains."
		mot(388,789,note,16,PALE,texte,844)
		droite(1452,789,"Ctrl + F  ·  Rechercher" if chercher_lieu else "Tab  ·  Rubrique",201,15,DOUX)

func trajectoire(f: Dictionary, calcul: Dictionary):
	var comparer := calcul.has("horizon")
	var livraisons: bool = f.probable!=f.horizon
	var avant: Array = f.probable if arrivages and livraisons else f.horizon
	var apres := avant.duplicate()
	if comparer:
		for i in 4:
			apres[i]+=calcul.horizon[i]-f.horizon[i]
	mot(387,224,"Trésor à 90 jours",24,IVOIRE,titre)
	if livraisons:
		bouton(Rect2(658,197,212,36),"arrivages","Convois inclus" if arrivages else "Hors convois",arrivages,15)
	else:
		droite(872,222,"Hors convois",205,15,PALE,texte)
	filet(387,241,870)
	var bas := minf(avant.min(),apres.min())
	var haut := maxf(maxf(avant.max(),apres.max()),bas+1)
	var points := PackedVector2Array()
	var projetes := PackedVector2Array()
	for i in 4:
		var x := 424+i*137
		points.append(Vector2(x,340-66*(avant[i]-bas)/(haut-bas)))
		projetes.append(Vector2(x,340-66*(apres[i]-bas)/(haut-bas)))
		draw_line(Vector2(x,261),Vector2(x,365),FILET)
	if bas<0 and haut>=0:
		var y := roundi(340+66*bas/(haut-bas))
		draw_dashed_line(Vector2(392,y),Vector2(868,y),SAUMON,1,5)
	var fond := points.duplicate()
	fond.append(Vector2(points[3].x,365))
	fond.append(Vector2(points[0].x,365))
	draw_colored_polygon(fond,Color("e9c18417"))
	draw_polyline(points,OR,2.2,true)
	if comparer:
		draw_polyline(projetes,VERT,2.4,true)
	for i in 4:
		var p := points[i]
		var q := projetes[i]
		var distinct: bool = comparer and apres[i]!=avant[i]
		var hausse: bool = distinct and apres[i]>avant[i]
		draw_circle(p,5,OR,true,-1,true)
		draw_circle(p,2,NUIT,true,-1,true)
		centre(p.x,p.y+(22 if hausse else -11),nombre(avant[i]),107,16,OR)
		if distinct:
			losange(q.x,q.y,5,VERT)
			centre(q.x,q.y+(-11 if hausse else 22),nombre(apres[i]),107,16,VERT)
		centre(p.x,388,"J + "+str(30*i) if i else "Actuel",113,15,PALE,texte)
	if comparer:
		draw_circle(Vector2(403,412),4,OR)
		mot(416,417,"En vigueur",15,OR,gras)
		losange(531,412,4,VERT)
		mot(545,417,"Projet",15,VERT,gras)
		droite(861,417,"Solde reconduit, traités inclus",248,15,PALE,texte)
	else:
		mot(389,416,"Solde reconduit, hors achats et événements.",15,DOUX,texte,477)
	filet(387,432,870)

func bilan_edit(f: Dictionary, calcul: Dictionary):
	var vigueur: Dictionary = f.edits[f.edits.find_custom(func(a): return a.actuel)]
	var solde: float = calcul.ecart
	var ecart: int = int(calcul.horizon[3]-f.horizon[3])
	var tresor: int = int(f.probable[3] if arrivages else f.horizon[3])
	var lignes := [
		["Solde mensuel",nombre(etat.solde,true),nombre(calcul.solde,true),nombre(solde,true)+" or",ton(solde)],
		["Or à 90 jours",nombre(tresor),nombre(tresor+ecart),nombre(ecart,true)+" or",ton(ecart)]
	]
	if vigueur.reserve!=null and projet.reserve!=null:
		var jours := roundi(vigueur.reserve*30)
		var estimation_jours := roundi(projet.reserve*30)
		var gain := estimation_jours-jours
		lignes.push_front(["Grains en réserve",str(jours)+" j",str(estimation_jours)+" j",nombre(gain,true)+" j",ton(gain)])
	mot(390,463,"Comparaison",18,IVOIRE,titre)
	for i in 3:
		droite(656+i*106,463,["En vigueur","Projet","Écart"][i],103,15,[OR,VERT,PALE][i])
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var y := 509+i*45
		filet(390,y-29,870)
		mot(390,y,ligne[0],16,PALE,texte,162)
		for n in 3:
			droite(656+n*106,y,ligne[n+1],102,17,ligne[4] if n==2 else IVOIRE)
	surface(Rect2(386,623,486,91),NUIT,FILET)
	mot(402,650,"Hypothèses",16,OR,gras)
	paragraphe(402,675,449,"Grains estimés à la prochaine clôture, en jours de besoins. Trésor hors nouveaux achats et événements.",2,15)

func comptes(f: Dictionary):
	var budget := [["Recettes",f.recettes],["Charges",-f.charges],["Traités",f.traites]]
	for i in 3:
		var x := 390+i*161
		mot(x,459,budget[i][0],15,PALE,gras)
		mot(x,489,nombre(budget[i][1],true)+" or",22,ton(budget[i][1]),titre)
	mot(389,519,"Dont douanes %s, aides %s, ateliers %s, gouvernement %s or."%[
		nombre(f.droits,true),nombre(-f.aides,true),nombre(f.ateliers,true),nombre(f.gouvernement,true)],15,PALE,texte,476)
	filet(387,538,870)
	mot(387,571,"Prévisions en lots",21,IVOIRE,titre)
	droite(871,571,"Prix en or par lot",205,15,PALE,texte)
	for i in 4:
		droite(563+102*i,601,["Prix","Production","Besoins","Réserve"][i],100,15,DOUX)
	for j in 3:
		var v: Dictionary = f.denrees[j]
		var y := 635+j*34
		mot(389,y,v.nom,17,IVOIRE,gras)
		for i in 4:
			var q: String = [prix(v.prix),lots(v.prod),lots(v.besoin),lots(v.stock)][i]
			droite(563+102*i,y,q,98,17,SAUMON if v.manque else VERT if i==3 else IVOIRE,texte)

func jauge_grains(origine: Vector2, largeur: int, jours: int, teinte: Color):
	draw_rect(Rect2(origine,Vector2(largeur,5)),Color("47626a"))
	draw_rect(Rect2(origine,Vector2(largeur*clampf(jours/60.0,0,1),5)),teinte)
	var seuil := origine+Vector2(roundf(largeur/2.0),0)
	draw_line(seuil-Vector2(0,2),seuil+Vector2(0,7),IVOIRE)

func bilan_vivres():
	var b: Dictionary = etat.intendance
	surface(Rect2(364,185,531,550),CARTE)
	surface(Rect2(912,185,563,550),CARTE)
	mot(387,224,"Réserves de grains",24,IVOIRE,titre)
	droite(872,222,etat.cloture,234,16,OR)
	filet(387,241,870)
	var n: int = etat.marches.size()
	if n==0:
		centre(629,430,"Aucun marché intérieur",467,22,OR,titre)
	else:
		var sous_seuil := "Aucune ville" if b.fragiles==0 else "1 ville" if b.fragiles==1 else "%d villes"%b.fragiles
		mot(390,272,sous_seuil+" sous 30 jours",17,SAUMON if b.disettes else OR if b.fragiles else VERT,gras,232)
		droite(870,271,"%d marchés  ·  %d en pénurie"%[n,b.disettes],239,15,PALE)
		histogramme(n)
		mot(392,396,"Marché",15,DOUX,gras)
		droite(656,396,"Réserve",137,15,DOUX)
		droite(739,396,"Jours",71,15,DOUX)
		droite(849,396,"Or / lot",96,15,DOUX)
		for i in range(debut,mini(debut+5,n)):
			var v: Dictionary = etat.marches[i]
			var j := jours_de_grains(v)
			var teinte := SAUMON if v.manque[0] else OR if j<30 else VERT
			var y := 431+48*(i-debut)
			var cle: String = "marche:"+v.id
			var rect := Rect2(385,y-25,488,46)
			zones[cle] = rect
			if survol==cle or survol==cle+":barre":
				surface(rect,SURVOL,CUIVRE)
			mot(393,y+4,v.nom,17,IVOIRE,gras,155)
			if v.priorite:
				losange(553,y-2,4,OR)
			jauge_grains(Vector2(565,y-4),92,j,teinte)
			droite(739,y+4,"%d j"%j,73,17,teinte)
			droite(849,y+4,prix(v.prix[0]),96,17,IVOIRE,texte)
			droite(866,y+4,"›",15,20,CUIVRE)
		filet(387,652,870)
		mot(390,680,"Une barre par marché.",15,PALE,gras)
		mot(390,706,"Le trait marque 30 jours de besoins.",15,DOUX)
		if n>5:
			if debut>0:
				bouton(Rect2(706,672,43,39),"precedent","‹",false,22)
			centre(788,697,"%d / %d"%[1+int(debut/5),ceili(n/5.0)],76,16,OR)
			if debut+5<n:
				bouton(Rect2(827,672,43,39),"suivant","›",false,22)
	bilan_armees(b)

func histogramme(n: int):
	var maximum := 60
	for v in etat.marches:
		maximum = maxi(maximum,jours_de_grains(v))
	var pas := 429.0/n
	var seuil := 354-roundi(30*61.0/maximum)
	var survole := ""
	for i in n:
		var v: Dictionary = etat.marches[i]
		var j := jours_de_grains(v)
		var cle: String = "marche:"+v.id
		var actif := survol==cle or survol==cle+":barre"
		var teinte := SAUMON if v.manque[0] else OR if j<30 else VERT
		var x := 438+i*pas
		zones[cle+":barre"] = Rect2(x,285,pas,73)
		var h := maxi(3,roundi(j*61.0/maximum))
		var largeur := minf(31,maxf(1,pas*0.72))
		var fond := teinte if i>=debut and i<debut+5 else teinte.darkened(0.32)
		draw_rect(Rect2(x+(pas-largeur)/2.0,354-h,largeur,h),IVOIRE if actif else fond)
		if actif:
			survole = "%s   ·   %d jours"%[v.nom,j]
	mot(390,seuil+5,"30 j",14,PALE,gras)
	draw_dashed_line(Vector2(437,seuil),Vector2(870,seuil),IVOIRE,1,4)
	filet(437,355,870)
	if survole:
		droite(869,375,survole,455,14,OR)

func bilan_armees(b: Dictionary):
	mot(936,224,"Train des armées",24,IVOIRE,titre)
	droite(1450,222,"Frais à la clôture",224,16,OR)
	filet(935,241,1452)
	var n: int = etat.armee.size()
	if n==0:
		centre(1193,430,"Aucune armée disponible",473,22,OR,titre)
		return
	var armee: Dictionary = etat.armee[0]
	var statut: String = armee.actes[mode_train].raison
	for i in Intendance.MODES.size():
		var x := 935+i*175
		var cle := "train:"+str(i)
		var rect := Rect2(x,257,166,69)
		var teinte := OR if i==b.mode else VERT
		zones[cle] = rect
		surface(rect,SURVOL if survol==cle else FEUILLE if i==mode_train else FOND,teinte if i==mode_train else FILET)
		if mode_train==i:
			draw_rect(Rect2(x+3,rect.end.y-4,160,3),teinte)
		centre(x+83,282,["Ordinaire","Allégé","Magasins mobiles"][i],155,16,teinte if mode_train==i else IVOIRE)
		centre(x+83,308,"%d or"%b.frais[i],154,18,IVOIRE,titre)
	mot(937,355,"%d régiments en campagne   ·   %d en hiver à la clôture"%[b.dehors,b.froid],16,PALE,texte,508)
	mot(938,396,"Armée",15,DOUX,gras)
	droite(1271,396,"Aujourd’hui",125,15,DOUX)
	droite(1436,396,"Au "+etat.cloture,161,15,DOUX)
	for i in range(groupe,mini(groupe+4,n)):
		var a: Dictionary = etat.armee[i]
		var y := 430+48*(i-groupe)
		var cle: String = "vivres:"+a.id
		var rect := Rect2(930,y-24,525,46)
		zones[cle] = rect
		if survol==cle:
			surface(rect,SURVOL,CUIVRE)
		mot(941,y+5,a.nom,17,IVOIRE,gras,149)
		for colonne in 2:
			var durees: Array = a.autonomie if colonne==0 else a.cloture
			var apres: int = durees[mode_train]
			var x := 1271+165*colonne
			var couleur := SAUMON if apres<10 else VERT if apres>=durees[b.mode] else OR
			var duree := "%d j"%apres
			if mode_train!=b.mode:
				duree = "%d → %d j"%[durees[b.mode],apres]
			droite(x,y+2,duree,144,17,couleur)
			draw_rect(Rect2(x-131,y+11,131,3),NUIT)
			draw_rect(Rect2(x-131,y+11,131*clampf(apres/50.0,0,1),3),couleur)
		droite(1450,y+4,"›",15,20,CUIVRE)
	if n>4:
		if groupe>0:
			bouton(Rect2(1281,604,43,35),"groupe:"+str(groupe-4),"‹",false,21)
		centre(1363,627,"%d / %d"%[1+int(groupe/4),ceili(n/4.0)],75,15,OR)
		if groupe+4<n:
			bouton(Rect2(1401,604,43,35),"groupe:"+str(groupe+4),"›",false,21)
	mot(936,627,"Autonomie en isolement, à stock constant.",15,DOUX,texte,337)
	filet(935,652,1452)
	var comparaison: bool = mode_train!=b.mode
	var contexte: String = b.modes[b.marche]+" en vigueur"
	if comparaison:
		contexte = "Projet   ·   "+armee.actes[mode_train].nom
	mot(936,680,contexte,17,VERT if comparaison else OR,gras,330)
	droite(1451,680,["Consommation normale","Consommation +25 %","Consommation −28 %"][mode_train],192,15,PALE)
	if not comparaison:
		mot(937,706,"Choisissez un autre train pour comparer sa consommation.",15,PALE,texte,514)
	elif statut:
		mot(937,706,statut,15,SAUMON,gras,510)
	else:
		mot(937,706,"Sélectionnez une armée pour soumettre le train à signature.",15,PALE,texte,514)

func finances():
	var f: Dictionary = etat.finances
	var calcul := estimation()
	trajectoire(f,calcul)
	if projet.is_empty():
		comptes(f)
	else:
		bilan_edit(f,calcul)
	mot(936,224,"Comparer les édits",24,IVOIRE,titre)
	droite(1451,222,etat.cloture,233,16,OR)
	filet(935,241,1452)
	for i in range(f.edits.size()):
		var a: Dictionary = f.edits[i]
		var y := 259+155*i
		var choisi := case_acte(i,a,Rect2(932,y,523,143))
		var accent := OR if a.actuel else VERT if choisi else IVOIRE
		mot(952,y+32,a.nom,22,accent,titre,320)
		droite(1436,y+30,"EN VIGUEUR" if a.actuel else "PROJET" if choisi else "COMPARER   ›",150,14,accent)
		if a.reserve!=null:
			var jours := roundi(a.reserve*30)
			mot(954,y+63,str(jours)+" j de grains",17,PALE,gras)
			jauge_grains(Vector2(1084,y+55),128,jours,SAUMON if jours<30 else VERT)
		droite(1436,y+63,nombre(a.solde,true)+" or / mois",205,17,ton(a.solde))
		paragraphe(954,y+91,479,a.effet,3,16)

func case_acte(i: int,a: Dictionary,r: Rect2) -> bool:
	var libre: bool = a.numero>=0
	var choisi: bool = libre and projet.get("numero")==a.numero
	var cle := "acte:"+str(i)
	if libre:
		zones[cle]=r
	var fond := SURVOL if choisi or libre and cle==survol else FEUILLE if libre else FOND
	surface(r,fond,OR if choisi else CUIVRE if cle==survol and libre or a.get("actuel",false) else FILET)
	if choisi or a.get("actuel",false):
		draw_rect(Rect2(r.position+Vector2(2,5),Vector2(3,r.size.y-10)),OR)
	return choisi

func selecteur(lieu: Dictionary):
	if page in ["etats"] or lieu.get("nom","")=="":
		return
	if etat[page].size()==1:
		mot(389,226,lieu.nom,24,OR,titre,474)
		filet(386,244,871)
		return
	bouton(Rect2(385,202,46,42),"precedent","‹",false,23)
	bouton(Rect2(439,202,380,42),"catalogue",lieu.nom+"     ▾",false,18)
	bouton(Rect2(826,202,46,42),"suivant","›",false,23)

func choix_lieu():
	var options: Array = etat[page]
	var indices := resultats()
	var marches := page=="marches"
	var total := indices.size()
	surface(Rect2(364,185,1111,628),CARTE)
	mot(389,231,PAGES[page],25,IVOIRE,titre,242)
	droite(695,229,str(total)+" / "+str(options.size()),75,17,OR)
	var champ := Rect2(716,200,492,44)
	zones.chercher = champ if recherche.is_empty() else Rect2(champ.position,Vector2(399,44))
	surface(champ,NUIT,OR if saisie or survol=="chercher" else FILET)
	draw_arc(Vector2(740,220),7,0,TAU,32,OR,1.7,true)
	draw_line(Vector2(745,225),Vector2(751,231),OR,1.7,true)
	if recherche.is_empty():
		var aide := "Nom ou région" if marches else "Nom"
		mot(766,228,("Saisir • " if saisie else "Rechercher • ")+aide,16,PALE,texte,305)
		droite(1191,228,"Ctrl + F",100,15,DOUX)
	else:
		mot(766,228,recherche+("│" if saisie else ""),17,IVOIRE,texte,341)
		bouton(Rect2(1115,205,87,34),"effacer","Effacer",false,14)
	bouton(Rect2(1230,200,218,44),"catalogue","Revenir  ·  Échap")
	if marches:
		var x := 388
		var index := 0
		for k in CRITERES:
			var n := options.filter(func(v): return correspond(v,k)).size()
			var largeur: int = [132,194,193,214][index]
			bouton(Rect2(x,260,largeur,36),"critere:"+k,CRITERES[k]+"   "+str(n),critere_marche==k,15)
			x+=largeur+9
			index+=1
		bouton(Rect2(1217,260,231,36),"trier","Ordre alphabétique" if alphabetique else "Ordre des priorités",alphabetique,15)
	else:
		filet(388,258,1451)
	var premiere := int(debut/18)*18
	if total==0:
		centre(917,478,"Aucun résultat",672,28,OR,titre)
		centre(917,519,"Effacez la recherche ou changez de filtre." if marches else "Essayez un autre nom.",696,18,PALE,texte)
	if page=="cours" and total>0:
		audiences(options,indices)
		return
	for position_liste in range(premiere,mini(premiere+18,total)):
		var i := indices[position_liste]
		var ligne: Dictionary = options[i]
		var rang := position_liste-premiere
		var haut := 311 if marches else 278
		var pas := 68 if marches else 73
		var r := Rect2(388+356*(rang%3),haut+pas*int(rang/3),344,pas-8)
		var cle := "lieu:"+str(i)
		var actif: bool = ligne.id==selections[page]
		zones[cle]=r
		surface(r,SURVOL if actif or survol==cle else FOND,OR if actif else CUIVRE if survol==cle else FILET)
		var x := int(r.position.x)+15
		var y := int(r.position.y)
		if actif:
			draw_rect(Rect2(x-13,y+6,3,r.size.y-12),OR)
		mot(x,y+(24 if marches else 39),ligne.nom,18,OR if actif else IVOIRE,gras,206 if marches else 287)
		if marches:
			var j := jours_de_grains(ligne)
			var teinte := SAUMON if ligne.manque[0] else OR if j<30 else VERT
			droite(x+312,y+24,str(j)+" jours" if j>=0 else "—",102,16,teinte)
			var lieu: String = ligne.region if ligne.region else ligne.etat
			if ligne.priorite:
				lieu = "Priorité royale"
			mot(x,y+46,lieu,14,PALE,texte,189)
			var origine := Vector2(x+205,y+39)
			jauge_grains(origine,107,j,teinte)
		elif ligne.get("alerte",false):
			losange(x+298,y+31,5,SAUMON)
	if marches:
		mot(390,757,"Grains à la clôture   ·   Le trait marque 30 jours de besoins.",16,PALE,texte,675)
		mot(390,784,"La jauge couvre 60 jours. Le chiffre indique la durée totale.",15,DOUX,texte,675)
	elif total==1 and saisie:
		mot(390,769,"Entrée pour ouvrir la fiche.",16,PALE)
	pagination(total,18,747)

func blason_cour(id: String) -> Texture2D:
	var g=jeu.vue.gravure
	if id not in ["sue","dan"]:
		return preload("res://depart.gd").blason(g,id)
	var cle := "cour109_"+id
	if g.images.has(cle):
		return g.images[cle]
	var fond := "#164b86" if id=="sue" else "#a6232c"
	var croix := "#f9d15f" if id=="sue" else "#fff1d3"
	return g.planche(cle,64,72,'<path fill="'+fond+'" stroke="#dda858" stroke-width="3" d="M6 10Q18 14 32 5Q46 14 58 10L54 44Q50 61 32 68Q14 61 10 44Z"/><path stroke="'+croix+'" stroke-width="9" d="M26 10V63M11 31H53"/>')

func cire(x: int,y: int):
	var p:=Vector2(x,y)
	for signe in [-1,1]:
		var pied:=p+Vector2(signe*13,34)
		draw_colored_polygon([p+Vector2(-6,4),p+Vector2(6,4),pied+Vector2(7,0),pied-Vector2(0,6),pied-Vector2(7,0)],Color("882f23"))
	for i in 16:
		draw_circle(p+Vector2.from_angle(i*TAU/16)*16,5,Color("9b3624"),true,-1,true)
	draw_circle(p,18,Color("b0442e"),true,-1,true)
	draw_arc(p,15,0,TAU,48,Color("702019"),1.6,true)
	draw_arc(p,14,0,TAU,48,Color("df7451"),1,true)
	draw_polyline([p+Vector2(-9,-5),p+Vector2(-4,0),p+Vector2(0,-8),p+Vector2(4,0),p+Vector2(9,-5),p+Vector2(6,5),p+Vector2(-6,5),p+Vector2(-9,-5)],Color("f39665"),1.7,true)
	filet(x-5,y+8,x+6,Color("f39665"))

func audiences(options: Array, indices: Array):
	for n in indices.size():
		var i: int=indices[n]
		var q: Dictionary=options[i]
		var x := 389+356*(n%3)
		var y := 277+222*int(n/3)
		var cle := "lieu:"+str(i)
		var choisi: bool=q.id==selections.cours
		var r := Rect2(x,y,344,205)
		zones[cle]=r
		surface(r,SURVOL if choisi or cle==survol else FOND,OR if choisi else CUIVRE if cle==survol else FILET,7)
		draw_texture_rect(blason_cour(q.id),Rect2(x+18,y+15,55,62),false)
		mot(x+86,y+38,q.nom,22,IVOIRE,titre,240)
		mot(x+87,y+65,q.puissances.titre,16,SAUMON if q.puissances.relation=="guerre" else OR,gras,237)
		filet(x+20,y+88,x+324)
		for k in 2:
			var l: Dictionary=q.lignes[k]
			mot(x+21,y+116+k*27,l.nom,16,PALE)
			droite(x+322,y+116+k*27,l.valeur,103,16,SAUMON if l.alerte else VERT)
		var statut: String=q.get("correspondance","")
		if statut=="":
			statut=q.get("delai","")
		if statut=="":
			statut=q.titre+"   ·   "+q.sous
		mot(x+21,y+181,statut,16,OR,gras,279)
		droite(x+324,y+183,"›",19,26,OR,titre)
	mot(392,765,"Choisissez une cour pour négocier un traité, proposer une alliance ou répondre à une demande.",17,PALE)

func correspondance(cour: Dictionary):
	var q: Dictionary=cour.puissances if puissances else cour
	var encre := Color("372b20")
	var brun := Color("784328")
	# Dépêche scellée, puis indicateurs et choix de durée issus du même relevé.
	surface(Rect2(384,258,490,141),Color("f0deb9"),CUIVRE,4)
	surface(Rect2(389,263,480,131),Color.TRANSPARENT,Color("b59463"),2)
	draw_texture_rect(blason_cour(cour.id),Rect2(402,275,62,70),false)
	mot(475,292,q.titre,24,encre,titre,310)
	mot(476,318,q.sous,15,brun,gras,313)
	cire(832,298)
	filet(406,346,852,Color("bd9a68"))
	var note: String=q.note
	if cour.get("delai","")!="" and not puissances:
		note=cour.delai+". "+note
	paragraphe(405,367,447,cour.note if puissances else note,2,15,encre)
	var y := 417
	for l in q.lignes:
		var teinte := SAUMON if l.alerte else VERT if l.jauge>=0 else IVOIRE
		mot(392,y+21,l.nom,16,PALE,texte,200)
		droite(864,y+21,l.valeur,267,16,teinte)
		if l.jauge>=0:
			draw_rect(Rect2(394,y+31,468,4),NUIT)
			draw_rect(Rect2(394,y+31,468*l.jauge/100.,4),teinte)
			y+=48
		else:
			filet(392,y+31,865)
			y+=35 if puissances else 38
	if puissances:
		var bas := maxi(615,y+10)
		paragraphe(394,bas+12,473,note,maxi(2,1+int((710-bas)/19)),15,OR)
	elif cour.get("durees",{}).size()>0:
		mot(393,617,"Durée du traité",20,OR,titre)
		droite(866,617,"Avant signature",192,15,DOUX)
		for i in 4:
			var m: int=[6,12,24,60][i]
			bouton(Rect2(391+121*i,632,112,41),"duree:"+str(m),str(m)+" mois",m==duree,16)
		var a: Dictionary=liste_actes()[2]
		mot(393,705,"Neutralité   ·   "+(a.raison if a.numero<0 else "Don demandé   "+nombre(a.cout)+" or" if a.cout else "Aucun don demandé"),15,SAUMON if a.numero<0 else PALE,gras,470)
	else:
		mot(392,692,cour.get("correspondance",""),17,OR,gras,473)

func dossier():
	var q := selection()
	if q.is_empty():
		centre(630,442,"Aucune cible disponible",446,22,OR,titre)
		centre(1193,442,"Aucun acte à signer",460,22,PALE,titre)
		return
	selecteur(q)
	if page=="cours":
		correspondance(q)
		decisions(q.puissances if puissances else q)
		return
	if page=="marches":
		marche(q)
	else:
		var y := 229 if page=="etats" or (page!="cours" and q.get("nom","")=="") else 288
		mot(388,y,q.titre,24,IVOIRE,titre,480)
		mot(389,y+33,q.sous,17,OR,gras,477)
		y+=56
		for l in q.lignes:
			filet(389,y,869)
			mot(391,y+30,l.nom,17,PALE,texte,222)
			droite(867,y+30,l.valeur,249,17,SAUMON if l.alerte else IVOIRE)
			if l.jauge>=0:
				draw_rect(Rect2(391,y+40,474,4),NUIT)
				draw_rect(Rect2(391,y+40,474*l.jauge/100.0,4),SAUMON if l.alerte else VERT)
				y+=56
			else:
				y+=45
		paragraphe(390,maxi(y+24,641),477,q.note,4,16)
	decisions(q)

func marche(q: Dictionary):
	mot(388,282,q.region,23,IVOIRE,titre,263)
	droite(871,281,q.etat,217,16,OR)
	mot(390,312,"Rendement agricole  %d %%"%q.rendement,16,PALE)
	droite(871,312,"Priorité royale" if q.priorite else "Prévision",191,16,OR if q.priorite else DOUX)
	var simulation: bool = not projet.is_empty() and not prevision.is_empty() and prevision.ville.id==q.id
	mot(390,354,"Lots avant → après" if simulation else "Volumes en lots",15,OR if simulation else DOUX,gras)
	for i in 3:
		droite(652+109*i,354,etat.finances.denrees[i].nom,103,16,OR)
	var lignes := {"En magasin":"depart","Production":"prod","Achats":"recu","Ventes":"vendu",
		"Besoins":"besoin","Non couverts":"manque","Excédent perdu":"perdu","Stock final":"stock","Prix en or":"prix"}
	var y := 387
	for label in lignes:
		var k: String = lignes[label]
		filet(389,y-23,870)
		mot(390,y,label,16,IVOIRE if k=="stock" else PALE,gras if k=="stock" else texte)
		for i in 3:
			var n: float = q[k][i]
			var couleur := SAUMON if k=="manque" and n>0 else VERT if k=="stock" else IVOIRE
			var valeur := prix(n) if k=="prix" else lots(n)
			if simulation and prevision.ville[k][i]!=n:
				var futur: float = prevision.ville[k][i]
				valeur+=" → "+(prix(futur) if k=="prix" else lots(futur))
				couleur = OR
			droite(652+109*i,y,valeur,102,16,couleur)
		y+=33
	var p: Dictionary = prevision.ville if simulation else q
	var bilan := "Aucune pénurie prévue à la clôture."
	if p.ordre or p.perte:
		bilan = "Pénuries prévues   ·   Revenus −%d %%   ·   Ordre public −%d"%[p.perte,p.ordre]
	mot(389,705,bilan,16,SAUMON if p.ordre or p.perte else VERT,gras,481)

# Le sceau d’engagement remplace toutes les zones de clic du Conseil.
# Le bouton décisif est à distance du bouton d’examen et des raccourcis.
func engagement():
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("030e17cf"))
	var mise: Dictionary = projet.confirmation
	var alerte: bool = mise.get("alerte",false)
	var teinte := SAUMON if alerte else OR
	var marge := 33*(4-mini(4,mise.details.size()))
	surface(Rect2(407,167+marge,786,566-2*marge),FOND,CUIVRE,10)
	surface(Rect2(413,173+marge,774,554-2*marge),Color.TRANSPARENT,FILET,7)
	cire(461,208+marge)
	mot(495,219+marge,"CHANCELLERIE    /    CONFIRMATION",14,teinte,gras)
	draw_texture_rect(blason_cour(selection().id),Rect2(1085,228+marge,52,58),false)
	droite(1147,219+marge,etat.date,264,16,PALE,texte)
	mot(446,266+marge,projet.nom,30,IVOIRE,titre,597)
	mot(449,301+marge,etat.pays+"    ›    "+selection().nom,19,OR,gras,436)
	droite(1148,300+marge,"Coût    "+nombre(projet.cout)+" or",248,18,teinte if projet.cout else PALE)
	filet(448,324+marge,1151,CUIVRE)
	var y := 363+marge
	for ligne in mise.details:
		losange(459,y-6,3,CUIVRE)
		paragraphe(478,y,658,ligne,3,17,IVOIRE)
		y+=66
	filet(448,613-marge,1151)
	bouton(Rect2(451,637-marge,242,53),"annuler","Annuler  ·  Échap",false,17)
	var r := Rect2(777,637-marge,371,53)
	zones["confirmer"]=r
	surface(r,IVOIRE if survol=="confirmer" else teinte,teinte)
	centre(r.get_center().x,670-marge,mise.get("libelle",projet.nom),350,18,NUIT)

func negociation(q: Dictionary,compact: bool):
	var offres: Array = q.paix
	var i := offres.find_custom(func(a): return a.or==indemnite)
	if i<0:
		return
	var p: Dictionary = offres[i]
	var y := 593 if compact else 430
	mot(940,y,"Indemnité de paix",21,IVOIRE,titre)
	droite(1448,y,"Par tranches de 100 or",242,15,DOUX)
	if i>0:
		bouton(Rect2(937,y+18,85,41),"indemnite:"+str(int(offres[i-1].or)),"−100")
	if i<offres.size()-1:
		bouton(Rect2(1364,y+18,85,41),"indemnite:"+str(int(offres[i+1].or)),"+100")
	centre(1192,y+46,p.montant,320,18,OR)
	if compact:
		centre(1194,y+96,"Le règlement a lieu uniquement si la cour accepte.",488,16,PALE,texte)
		return
	filet(939,508,1449)
	var teinte := VERT if p.acceptation else SAUMON
	mot(941,541,"Avis de la cour",19,IVOIRE,gras)
	droite(1447,541,("Favorable" if p.acceptation else "Défavorable")+"   ·   "+p.score,268,18,teinte)
	var pas := mini(31,int(162/maxi(1,p.arguments.size())))
	for n in p.arguments.size():
		var ligne: Array = p.arguments[n]
		mot(942,571+pas*n,ligne[0],16,PALE,texte,434)
		droite(1446,571+pas*n,ligne[1],63,16,SAUMON if ligne[1].begins_with("-") else VERT)

func decisions(q: Dictionary):
	var actes: Array = liste_actes() if page=="cours" else q.actes
	var nb := actes.size()
	var limite := "Un acte déjà signé"
	var engage := actes.any(func(a): return a.raison.begins_with(limite))
	var contexte: String = "Nouvel acte le "+etat.cloture if engage else "Un acte par mois"
	if page=="marches":
		contexte = "Un atelier par ville"
	var negocier: bool = page=="cours" and puissances and not q.paix.is_empty()
	if page=="cours":
		bouton(Rect2(931,198,236,44),"traites","Traités et commerce",not puissances,17)
		bouton(Rect2(1176,198,279,44),"puissances","Alliances et conflits",puissances,17)
		if not nb:
			centre(1193,407,"Audience indisponible",476,25,OR,titre)
			paragraphe(962,460,455,q.note,6,18)
			return
	else:
		mot(934,224,"Décisions",24,IVOIRE,titre)
		droite(1450,221,contexte,290,15,PALE)
		filet(935,241,1452)
	var h := 100 if negocier and nb>1 else mini(137,int(460/maxi(1,nb)))
	for i in nb:
		var a: Dictionary = actes[i]
		var y := 258+i*h
		var choisi := case_acte(i,a,Rect2(931,y,525,h-7))
		var libre: bool = a.numero>=0
		var statut := nombre(a.cout)+" or" if a.cout else "Sans frais" if page=="cours" else "0 or"
		if libre:
			statut+="    ✓" if choisi else "    ›"
		var grave: bool = a.get("confirmation",{}).get("alerte",false)
		mot(948,y+26,a.nom,18,OR if choisi else SAUMON if libre and grave else IVOIRE if libre else PALE,gras,370)
		droite(1440,y+26,statut,115,15,OR if libre else DOUX)
		var motif: bool = not libre and not a.raison.begins_with(limite)
		var lignes := 2 if h<110 or motif and h<120 else 3
		if motif:
			mot(948,y+h-14,a.raison,14,SAUMON,gras,488)
		var corps := 14 if motif and h<110 else 16
		paragraphe(948,y+(43 if motif else 49),490,a.effet,lignes,corps,PALE if libre else DOUX)
	if page=="marches" and q.chantier!="":
		mot(939,465,q.chantier,23,OR,titre,498)
		paragraphe(940,507,481,"Production de la denrée +55 %. L’atelier coûte 1 or par mois et rapporte 2 or si la ville est nourrie et libre de siège.",4)
	elif negocier:
		negociation(q,nb>1)
	elif page=="cours" and nb<3:
		if puissances:
			mot(940,568,"Avant de vous engager",20,OR,titre)
			paragraphe(940,604,484,"Examinez la décision pour connaître son coût, les renforts et les engagements rompus. Seul le clic de confirmation donne l’ordre.",4)
		else:
			paragraphe(940,574,481,"La cour tient compte des engagements passés et de ses intérêts commerciaux pour examiner une offre.",4)

func flux() -> Array:
	var lignes: Array = etat.dernier.echanges if derniere and etat.dernier else etat.echanges
	if filtre=="Tous":
		return lignes
	return lignes.filter(func(l): return l.sens==filtre)

func pagination(n: int,quantite: int,y: int):
	if n<=quantite:
		return
	if debut>0:
		bouton(Rect2(1100,y,107,40),"precedent","Précédent")
	centre(1270,y+26,"%d / %d"%[1+int(debut/quantite),ceili(float(n)/quantite)],113,16,OR)
	if debut+quantite<n:
		bouton(Rect2(1337,y,111,40),"suivant","Suivant")

func registre():
	var commerce := page=="echanges"
	var lignes: Array = flux() if commerce else etat.journal
	surface(Rect2(364,185,1111,550),CARTE)
	if commerce:
		var date: String = etat.dernier.date if derniere else etat.cloture
		mot(390,228,("Règlement du " if derniere else "Prévision du ")+date,23,IVOIRE,titre,360)
		for i in FILTRES.size():
			bouton(Rect2(769+i*112,201,106,39),"filtre:"+FILTRES[i],FILTRES[i],filtre==FILTRES[i],15)
		if etat.dernier:
			bouton(Rect2(1224,201,224,39),"dernier","Voir les prévisions" if derniere else "Dernier règlement")
		for c in [[404,"Trajet"],[744,"Voie"],[899,"Denrée"],[1040,"Sens"]]:
			mot(c[0],284,c[1],15,DOUX,gras)
		for i in 3:
			droite(1218+101*i,284,["Lots","Or / lot","Or total"][i],99,15,DOUX)
	else:
		mot(390,228,"Journal du gouvernement",25,IVOIRE,titre)
		mot(404,284,"Date",15,DOUX,gras)
		mot(636,284,"Décision ou alerte",15,DOUX,gras)
	filet(389,254,1450)
	if lignes.is_empty():
		centre(921,443,"Aucun échange" if commerce else "Le registre est encore vierge.",816,23,PALE,titre)
	for i in range(debut,mini(debut+LONGUEUR,lignes.size())):
		var l: Dictionary = lignes[i]
		var y := 324+42*(i-debut)
		filet(390,y-27,1450)
		if commerce:
			var cle: String = "marche:"+l.id
			var zone := Rect2(390,y-26,1060,41)
			if etat.marches.any(func(m): return m.id==l.id):
				# Plusieurs itinéraires peuvent pointer vers la même ville.
				cle+=":"+str(i)
				zones[cle]=zone
				if survol==cle:
					draw_rect(zone,SURVOL)
			mot(404,y,l.de+"   ›   "+l.vers,17,IVOIRE,gras,328)
			mot(744,y,l.voie,16,PALE,texte,143)
			mot(899,y,l.bien,16,IVOIRE,texte,129)
			mot(1040,y,l.sens,16,PALE,texte,96)
			droite(1218,y,lots(l.lots),80,16)
			droite(1319,y,prix(l.prix),95,16)
			droite(1420,y,("%.2f"%(l.prix*l.lots/1000.0)).replace(".",","),95,16,OR)
		else:
			mot(404,y,l.date,17,OR,gras,214)
			mot(636,y,l.texte,17,IVOIRE,texte,793)
	mot(394,705,"%d entrées"%lignes.size() if lignes.size()!=1 else "1 entrée",16,PALE,gras)
	pagination(lignes.size(),LONGUEUR,677)
