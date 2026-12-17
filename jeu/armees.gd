extends RefCounted

# Armées de campagne. Les actions s'exécutent dans le moteur 1607.
# Les textures, traces d'affichage et brouillons restent locaux à cette vue.
const FOND := Color("0a1b23")
const ENCRE := Color("132c34")
const PALE := Color("bdd0c9")
const IVOIRE := Color("fff0cd")
const OR := Color("e9c184")
const CUIVRE := Color("a58857")
const TRAIT := Color("9e895658")
const SAGE := Color("27494b")
const ROUILLE := Color("d87b65")
const SURFACE := Rect2(0,0,1600,900)
const FORMULE := "Le trésor réserve la somme à la signature. La part non acquise est restituée à la fin du contrat."
const NUANCIER := ["fff0cd","df962e","edac48","b23235","902840","67376a","212e44","38689c","126172","235a48","65703c","69442f","393c41"]
var planches := {}
var traces := {}
var visibles := []
var nouvelles := []
var mode := ""
var volet := ""
var dossier := {}
var tenue := {}
var figurines := {}
var defile: Texture2D
var saisie := ""
var fil_libre := ""
var code_rgb := ""
var remplacer := false
var modifie := false
var message := ""
var rupture := false
var duree := 30
var page := 0
var dernier := {}

func texture(s: String) -> Texture2D:
	if s.is_empty():
		return null
	var image := Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(s))!=OK:
		return null
	return ImageTexture.create_from_image(image)

func lire_planche(p: Dictionary) -> Dictionary:
	p.image = texture(p.png)
	p.drapeau = texture(p.drapeau)
	p.erase("png")
	return p

func recevoir(j,cmd: Dictionary,r: Dictionary):
	if r.has("lieux"):
		traces.clear()
		planches.clear()
		dernier.clear()
		fermer(j)
	if r.has("miniatures"):
		for cle in r.miniatures:
			planches[cle] = lire_planche(r.miniatures[cle])
		r.erase("miniatures")
	for u in r.get("unites",[]):
		if not u.has("rangs"):
			continue
		var id := int(u.id)
		var point := Vector2(u.p[0],u.p[1])
		if u.route.is_empty() or not traces.has(id):
			traces[id] = [point]
		var trace: Array = traces[id]
		if point.distance_to(trace.back())>.08:
			trace.append(point)
			if trace.size()>400:
				trace.pop_front()
	if r.has("levees"):
		var actuelles := {}
		for l in r.levees:
			actuelles[l.ville] = l.nom
		for ville in dernier:
			if not actuelles.has(ville) and j.villes.has(ville):
				j.annoncer("Fin de la levée à "+j.villes[ville].nom+"   ·   "+dernier[ville],6)
		dernier = actuelles
	if mode.is_empty():
		return
	if cmd.type in ["marche","signer","rompre","atelier","modele","lever"]:
		if r.has("refus"):
			message = r.refus
			return
		message = ""
		if r.has("atelier"):
			dossier = r.atelier
			r.erase("atelier")
			tenue = dossier.brouillon.duplicate()
			message = dossier.avis
			if dossier.has("figurines"):
				figurines = lire_planche(dossier.figurines)
			if dossier.has("defile"):
				defile = texture(dossier.defile)
			for patron in dossier.patrons:
				patron.drapeau = texture(patron.drapeau)
			modifie = not dossier.modeles.has(tenue)
			if cmd.type=="modele" and not modifie:
				volet = "Levée"
				page = 0
		if cmd.type=="rompre":
			message = "Commission rompue. Le solde est revenu au trésor."
		if cmd.type in ["marche","signer","rompre"]:
			rupture = false
			page = 0

func fermer(j):
	mode = ""
	j.marche = false
	dossier = {}
	figurines = {}
	tenue = {}
	defile = null
	saisie = ""
	fil_libre = ""
	message = ""

func transmettre(j,depart: Dictionary):
	if j.pont.libre():
		message = ""
		j.pont.ajouter(depart)

func consulter(j,extra: Dictionary={}):
	var req := {"type":"atelier","pays":dossier.pays,"brouillon":tenue,"memeTenue":true}
	req.merge(extra,true)
	transmettre(j,req)

func action(j,cle: String) -> bool:
	if cle in ["atelier","compagnies"] and mode.is_empty():
		if j.pont.pret and not j.campagne.arret and not j.aide:
			j.vitesse = 0
			j.glisse = false
			j.projet.clear()
			j.marche = true
			mode = cle
			duree = 30
			page = 0
			rupture = false
			volet = "Corps" if cle=="atelier" else "Offres"
			j.pont.ajouter({"type":"atelier" if cle=="atelier" else "marche","id":j.choix})
		return true
	if mode.is_empty():
		return false
	# Aucun ordre de carte ne passe à travers cette fenêtre, même si une
	# commande est en vol ou que le pointeur se trouve hors du cadre.
	if cle=="fermer":
		fermer(j)
	elif not j.pont.libre():
		return true
	elif fil_libre:
		if cle=="appliquer" and code_rgb.length()==6:
			tenue[fil_libre] = "#"+code_rgb.to_lower()
			fil_libre = ""
			consulter(j)
		elif cle=="ignorer":
			fil_libre = ""
	elif defile:
		if cle=="retour":
			defile = null
	elif cle=="avant":
		page = maxi(0,page-1)
	elif cle=="apres":
		page += 1
	elif cle.begins_with("vue:"):
		volet = cle.substr(4)
		page = 0
		message = ""
		rupture = false
	elif mode=="compagnies":
		var demande := {"id":j.choix}
		if cle.begins_with("b:"):
			demande.merge({"type":"signer","bande":cle.substr(2).to_int(),"duree":duree})
			transmettre(j,demande)
		elif cle.begins_with("duree:"):
			duree = cle.substr(6).to_int()
		elif cle=="rupture":
			rupture = not rupture
		elif cle=="rompre" and rupture:
			demande.merge({"type":"rompre","bande":j.campagne.commission.id})
			transmettre(j,demande)
		elif cle.begins_with("voir:"):
			var p = j.campagne.service.p if cle=="voir:service" else j.campagne.offres[cle.substr(5).to_int()].p
			fermer(j)
			j.suivi = false
			j.terrain.situer(p,5.0)
		elif cle=="general":
			fermer(j)
			j.selection(int(j.campagne.commission.general),true)
	elif not dossier.is_empty():
		var mots := cle.split(":")
		var k := mots[0]
		match k:
			"rgb":
				fil_libre = mots[1]
				code_rgb = tenue[fil_libre].right(6).to_upper()
				remplacer = true
			"mot":
				saisie = mots[1]
				remplacer = true
			"opt":
				if mots[1]=="pays":
					consulter(j,{"pays":mots[2]})
				else:
					tenue[mots[1]] = mots[2]
					consulter(j)
			"livree":
				tenue.merge(dossier.livrees[mots[1].to_int()].teintes,true)
				consulter(j)
			"patron","existant":
				tenue = (dossier.patrons[mots[1].to_int()].d if k=="patron" else dossier.modeles[mots[1].to_int()]).duplicate()
				volet = "Corps"
				page = 0
				consulter(j)
			"nouveau":
				volet = "Corps"
				page = 0
				consulter(j,{"brouillon":{"base":tenue.base}})
			"copier":
				tenue.id = null
				tenue.name = tenue.name.left(24)+" · copie"
				consulter(j)
			"supprimer":
				volet = "Retrait"
			"retirer","enregistrer":
				consulter(j,{"type":"modele","supprimer":k=="retirer"})
				if k=="retirer":
					volet = "Modèles"
					page = 0
			"lever":
				if not modifie and tenue.id!=null:
					consulter(j,{"type":"lever","modele":tenue.id,"ville":mots[1]})
			"defile":
				consulter(j,{"defile":true})
	return true

func saisir(j,e: InputEventKey):
	if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_TAB]:
		saisie = ""
		consulter(j)
		return
	var nom: String = "" if remplacer else tenue[saisie]
	if e.keycode in [KEY_DELETE,KEY_BACKSPACE]:
		nom = nom.left(maxi(0,nom.length()-1))
	elif e.unicode>=32 and e.unicode!=127:
		var lettre := String.chr(e.unicode)
		if saisie=="initiales":
			lettre = lettre.to_upper()
			if not lettre in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
				return
		elif lettre in "<>":
			return
		nom += lettre
	else:
		return
	remplacer = false
	tenue[saisie] = nom.left(3 if saisie=="initiales" else 32)
	modifie = true

func entree(j,event) -> bool:
	if mode.is_empty():
		if j.bataille.visible:
			return false
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_T:
			return action(j,"atelier")
		return false
	if event is InputEventKey and event.pressed:
		if fil_libre:
			if event.keycode==KEY_ESCAPE:
				fil_libre = ""
			elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
				action(j,"appliquer")
			elif event.keycode in [KEY_BACKSPACE,KEY_DELETE]:
				code_rgb = "" if remplacer else code_rgb.left(-1)
				remplacer = false
			elif event.unicode>=32 and String.chr(event.unicode).to_upper() in "0123456789ABCDEF":
				code_rgb = (("" if remplacer else code_rgb)+String.chr(event.unicode).to_upper()).left(6)
				remplacer = false
		elif saisie:
			saisir(j,event)
		elif event.keycode==KEY_ESCAPE:
			if defile:
				defile = null
			elif rupture:
				rupture = false
			else:
				fermer(j)
	if event is InputEventMouseMotion:
		j.survol = j.vue.cible(event.position)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var cle: String = j.vue.cible(event.position)
		if saisie:
			if saisie=="initiales" and cle!="enregistrer":
				consulter(j)
			saisie = ""
		action(j,cle)
	return true

# Les points sont les observations successives du moteur. L'interpolation
# ne doit jamais faire reculer un rang vers le prochain échantillon.
func cible(pos: Vector2) -> int:
	var id := 0
	var distance := INF
	for p in visibles:
		var d := pos.distance_squared_to(p[0])
		if d<distance and (p[3].has_point(pos) if p.size()>3 else d<=p[1]):
			distance = d
			id = p[2]
	return id

func colonne(v,u: Dictionary) -> bool:
	if not u.get("commandable",false) or not u.has("rangs"):
		return false
	var j = v.jeu
	var z: float = j.terrain.zoom
	if z<.7 or u.route.is_empty():
		return false
	var tete: Vector2 = j.terrain.ecran(j.position_dessinee(u))
	var echelle := clampf(.33+.017*z,.35,1.5)
	var maximum := mini(u.rangs.size(),3 if z<5 else (6 if z<14 else 40))
	if not SURFACE.grow(90+maximum*86*echelle).has_point(tete):
		return false
	var trace: Array = traces.get(int(u.id),[])
	var vers: Vector2 = j.terrain.ecran(u.route[0])
	var points := PackedVector2Array([tete])
	var longueur := 0.0
	for i in range(trace.size()-2,-1,-1):
		var q: Vector2 = j.terrain.ecran(trace[i])
		var ecart := q.distance_to(points[-1])
		if ecart>.05:
			longueur += ecart
			points.append(q)
		if longueur>maximum*86*echelle:
			break
	var rangs := []
	var segment := 0
	var avance := 0.0
	var direction := (vers-tete).normalized()
	var drapeau: Texture2D
	var actif: bool = int(u.id)==j.choix
	for i in maximum:
		var planche: Dictionary = planches.get(u.rangs[i],{})
		if planche.is_empty():
			continue
		if not drapeau and planche.drapeau:
			drapeau = planche.drapeau
		var p := tete
		while segment+1<points.size():
			var a := points[segment]
			var b := points[segment+1]
			var longueur_seg := a.distance_to(b)
			if avance<=longueur_seg:
				p = a.lerp(b,avance/longueur_seg)
				direction = (a-b).normalized()
				break
			segment+=1
			avance-=longueur_seg
		if i and segment+1>=points.size():
			break
		var face := -1 if direction.x<0 else 1
		var pied: bool = planche.k in ["inf","skirm"]
		var cheval: bool = planche.k in ["cav","lcav"]
		var n := 3 if pied else (2 if cheval and z>=5 else 1)
		for l in n:
			var decalage := (l-(n-1)*.5)*(20 if pied else 38)*echelle
			var pos := p+decalage*Vector2(-face*(.66+.38*absf(direction.y)),.72*absf(direction.x)+.12)
			var phase := int(j.temps*(18 if cheval else 12) if j.vitesse else 0)+i*3+l
			rangs.append([pos,planche,phase,face])
		avance += (67 if cheval else 48)*echelle
	rangs.sort_custom(func(a,b):return a[0].y<b[0].y)
	for rang in rangs:
		if SURFACE.grow(130).has_point(rang[0]):
			v.draw_set_transform(rang[0],0,Vector2(echelle,echelle*.32))
			v.draw_circle(Vector2(3,2),19,Color("26170990"),true,-1,true)
			if actif:
				v.draw_arc(Vector2.ZERO,18,0,PI,12,OR,2.,true)
			v.draw_set_transform(Vector2.ZERO)
			silhouette(v,rang[1],0,rang[2],rang[0],80*echelle,rang[3])
			var centre: Vector2 = rang[0]-Vector2(0,22*echelle)
			nouvelles.append([centre,maxf(10,22*echelle)**2,int(u.id)])
	if not drapeau:
		drapeau=v.gravure.enseigne(u.pays)
	if drapeau and z>=2.5:
		var haut := tete+Vector2(23,-72)*echelle
		v.draw_line(haut,tete+Vector2(23,-4)*echelle,OR,2,true)
		pavillon(v,drapeau,haut,50*echelle,j.temps if j.vitesse else 0)
	return false

func silhouette(v,p: Dictionary,ligne: int,phase: int,pos: Vector2,largeur: float,face:=1):
	var c := int(p.taille)
	v.draw_set_transform(pos,0,Vector2(face,1))
	v.draw_texture_rect_region(p.image,Rect2(-largeur*.5,-largeur*.90,largeur,largeur),
		Rect2((phase%int(p.poses))*c,ligne*c,c,c))
	v.draw_set_transform(Vector2.ZERO)

func pavillon(v,im: Texture2D,pos: Vector2,w: float,t: float):
	# Bandes à arêtes partagées pour conserver les lignes de l'enseigne.
	var n := 32 if w>100 else 12
	var a := pos
	var teinte := Color.WHITE
	var h := Vector2(0,w*.5)
	for i in n:
		var f := float(i+1)/n
		var phase := f*TAU-t*3
		var b := pos+Vector2(f*w,.5*w*f*(.09+.105*sin(phase)))
		var couleur := Color.WHITE.darkened(.1+.085*cos(phase))
		var u := float(i)/n
		v.draw_polygon(PackedVector2Array([a,b,b+h,a+h]),PackedColorArray([teinte,couleur,couleur,teinte]),
			PackedVector2Array([Vector2(u,0),Vector2(f,0),Vector2(f,1),Vector2(u,1)]),im)
		a = b
		teinte = couleur

func court(v,s: String,w: float,taille:=16,police: Font=null) -> String:
	var fonte: Font = police if police else v.texte
	if fonte.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x<=w:
		return s
	var partie := s
	while partie and fonte.get_string_size(partie+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x>w:
		partie = partie.left(-1)
	return partie+"…"

func pagination(v,x: int,y: int,n: int,par: int):
	if n<=par:
		return
	var total := ceili(float(n)/par)
	if page>0:
		v.bouton(Rect2(x,y,82,33),"avant","Retour",false,14)
	v.mot(Vector2(x+133,y+22),"%d  /  %d"%[page+1,total],15,PALE,v.gras,true)
	if page+1<total:
		v.bouton(Rect2(x+185,y,82,33),"apres","Suite",false,14)

func dessiner(v):
	visibles = nouvelles
	nouvelles = []
	if mode.is_empty():
		return
	v.zone(SURFACE,"fond")
	v.draw_rect(SURFACE,Color("030d14ad"))
	if defile:
		v.boite(Rect2(67,35,1466,830),FOND,CUIVRE,9,true)
		v.draw_texture_rect(defile,Rect2(89,53,1422,720),false)
		v.mot(Vector2(123,826),tenue.name+"    ·    %d hommes"%dossier.stats.men,24,IVOIRE,v.titre)
		v.bouton(Rect2(1229,791,264,49),"retour","Retour au modèle  ·  Échap",true)
		return
	var atelier := mode=="atelier"
	var j = v.jeu
	var cadre := Rect2(141,65,1318,770) if atelier else Rect2(230,89,1140,722)
	v.boite(cadre,FOND,CUIVRE,9,true)
	var p := cadre.position+Vector2(34,53)
	v.mot(p,"Atelier des régiments" if atelier else "Compagnies libres",33,IVOIRE,v.titre)
	var a := cadre.end.x-437
	v.mot(Vector2(a,p.y-19),"TRÉSOR   /   "+j.campagne.date.to_upper(),13,PALE,v.gras)
	v.mot(Vector2(a,p.y+8),v.entier(j.campagne.or)+" or",22,OR,v.titre)
	v.bouton(Rect2(cadre.end.x-210,p.y-31,175,44),"fermer","Fermer  ·  Échap")
	v.draw_line(Vector2(p.x,p.y+25),Vector2(cadre.end.x-34,p.y+25),TRAIT)
	if atelier and not dossier.is_empty():
		atelier_vue(v)
	elif not atelier and j.campagne.has("offres") and j.pont.libre():
		compagnies(v)
	else:
		v.mot(Vector2(800,456),"Lecture du registre…",23,PALE,v.titre,true)
	if message:
		v.mot(Vector2(800,728 if atelier else 781),court(v,message,1060,16,v.gras),16,OR,v.gras,true)
	if fil_libre:
		v.zone(SURFACE,"fond")
		v.draw_rect(SURFACE,Color("030d14bf"))
		v.boite(Rect2(540,306,520,288),FOND,CUIVRE,9,true)
		v.mot(Vector2(800,355),"Couleur personnalisée",25,OR,v.titre,true)
		v.mot(Vector2(800,391),"Saisissez les six chiffres du code hexadécimal.",17,PALE,v.texte,true)
		v.boite(Rect2(657,419,80,56),Color(code_rgb.rpad(6,"0")),TRAIT)
		v.boite(Rect2(751,419,191,56),SAGE,OR)
		v.mot(Vector2(846,456),"#"+code_rgb.rpad(6,"_"),23,IVOIRE,v.gras,true)
		v.bouton(Rect2(582,510,189,46),"ignorer","Annuler  ·  Échap")
		if code_rgb.length()==6:
			v.bouton(Rect2(785,510,233,46),"appliquer","Appliquer  ·  Entrée",true)

func atelier_vue(v):
	var cav: bool = figurines.k in ["cav","lcav"]
	var onglets := ["Corps","Livrées"]
	if figurines.k!="art":
		onglets.append_array(["Uniforme","Officier"])
	if cav:
		onglets.append("Chevaux")
	onglets.append_array(["Enseigne","Collection","Modèles","Levée"])
	if not volet in onglets and volet!="Retrait":
		volet = "Corps"
	var pas := 1256.0/onglets.size()
	for i in onglets.size():
		var nom: String = onglets[i]
		v.bouton(Rect2(175+pas*i,159,pas-6,38),"vue:"+nom,nom,volet==nom)
	revue(v)
	var st: Dictionary = dossier.stats
	var stats := [["EFFECTIF",v.entier(st.men)],["MORAL",str(int(st.mor))],["MARCHE","%d km/j"%st.km],["DÉLAI","%d j"%st.days],["COÛT","%d or"%st.cost]]
	for i in stats.size():
		var x := 225+109*i
		v.mot(Vector2(x,653),stats[i][0],12,PALE,v.gras,true)
		v.mot(Vector2(x,684),stats[i][1],22,OR,v.titre,true)
		if i>0:
			v.draw_line(Vector2(x-55,644),Vector2(x-55,686),TRAIT)
	var choix: Dictionary = dossier.choix
	v.mot(Vector2(176,580),"NOM",13,PALE,v.gras)
	champ(v,"name",Rect2(235,551,484,47),choix.base[tenue.base])
	v.mot(Vector2(175,621),choix.base[tenue.base]+"   ·   "+choix.train[tenue.train],17,IVOIRE,v.gras)
	v.mot(Vector2(716-v.texte.get_string_size(dossier.besoin,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,621),dossier.besoin,15,PALE)
	match volet:
		"Corps":
			rubrique(v,"Choisir un corps",254)
			options(v,"base",280,3,53)
			rubrique(v,"Instruction",497)
			options(v,"train",519,3,48)
			var effet: String = {"levee":"Levée rapide. Le moral de départ baisse de 10 points.",
				"reg":"Les réguliers ont le moral et le coût ordinaires.",
				"vet":"Les vétérans gagnent 10 points de moral. La formation dure plus longtemps."}[tenue.train]
			v.mot(Vector2(762,606),effet,16,IVOIRE)
			v.mot(Vector2(762,640),"Formation en ville uniquement." if tenue.train=="vet" or figurines.k=="cav" else "Formation en ville ou dans un bourg.",16,PALE)
			v.mot(Vector2(762,674),"Enregistrez le modèle avant de choisir le lieu de levée.",16,PALE)
		"Livrées":
			rubrique(v,"Étoffes et couleurs",248)
			for i in dossier.livrees.size():
				var l: Dictionary = dossier.livrees[i]
				var r := Rect2(762+i%2*333,270+floori(i/2.0)*68,323,59)
				var cle := "livree:"+str(i)
				var actif: bool = l.teintes.keys().all(func(k):return l.teintes[k]==tenue[k])
				v.boite(r,SAGE if v.jeu.survol==cle or actif else ENCRE,OR if actif else TRAIT)
				v.zone(r,cle)
				var couleurs := ["veste","bas","passement","habit"]
				for col in couleurs.size():
					v.draw_rect(Rect2(r.position+Vector2(14+col*18,12),Vector2(18,35)),Color(l.teintes[couleurs[col]]))
				v.mot(r.position+Vector2(105,36),l.nom,18,IVOIRE,v.titre)
		"Uniforme","Officier","Chevaux","Enseigne":
			aspect(v,cav)
		"Collection":
			collection(v)
		"Levée","Modèles","Retrait":
			registre(v)
	v.draw_line(Vector2(175,744),Vector2(1425,744),TRAIT)
	v.bouton(Rect2(175,764,265,46),"defile","Voir le régiment au complet")
	if tenue.id!=null:
		v.bouton(Rect2(458,764,133,46),"copier","Dupliquer")
		v.bouton(Rect2(600,764,119,46),"supprimer","Retirer")
		v.bouton(Rect2(728,764,148,46),"nouveau","Nouveau")
	if not v.jeu.pont.libre():
		v.mot(Vector2(1286,795),"Mise à jour…",18,PALE,v.titre,true)
	elif modifie:
		v.bouton(Rect2(1143,764,282,46),"enregistrer","Enregistrer le modèle",true,17)
	elif volet!="Levée":
		v.bouton(Rect2(1143,764,282,46),"vue:Levée","Choisir la ville de levée",true,17)
	else:
		v.mot(Vector2(1278,794),"Modèle enregistré",18,PALE,v.titre,true)

func rubrique(v,s: String,y: int):
	v.mot(Vector2(761,y),s,23,OR,v.titre)
	var largeur := int(v.titre.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)
	v.draw_line(Vector2(781+largeur,y-7),Vector2(1420,y-7),TRAIT)

func options(v,cle: String,y: int,colonnes: int,h: int):
	var liste: Dictionary = dossier.choix[cle]
	var w := 665.0/colonnes
	var i := 0
	for valeur in liste:
		var r := Rect2(762+i%colonnes*w,y+floori(float(i)/colonnes)*(h+7),w-7,h)
		var choisi: bool = valeur==(dossier.pays if cle=="pays" else tenue[cle])
		var corps := 14 if h<=40 else 16
		v.bouton(r,"opt:"+cle+":"+valeur,court(v,liste[valeur],w-15,corps,v.gras),choisi,corps)
		i+=1

func champ(v,cle: String,r: Rect2,vide: String):
	var actif := saisie==cle
	v.zone(r,"mot:"+cle)
	v.boite(r,SAGE if actif else ENCRE,OR if actif else TRAIT)
	var contenu: String = tenue[cle]
	if actif and int(v.jeu.temps*2)%2==0:
		contenu += "│"
	v.mot(r.position+Vector2(14,31),court(v,contenu if contenu else vide,r.size.x-27,21,v.titre),21,IVOIRE if contenu else PALE,v.titre)

func revue(v):
	var t: float = v.jeu.temps
	var r := Rect2(175,215,544,316)
	v.boite(r,ENCRE,TRAIT,6)
	for i in 21:
		var couleur := Color("526356",.052)
		v.draw_circle(Vector2(448,392),138-i*5,couleur,true,-1,true)
	for x in [198,696]:
		v.draw_line(Vector2(x,240),Vector2(x,503),TRAIT)
		for y in [240,503]:
			v.draw_circle(Vector2(x,y),2.7,CUIVRE,true,-1,true)
	v.draw_line(Vector2(199,503),Vector2(696,503),TRAIT)
	var n := int(figurines.nb)
	var largeur := 196 if n==5 else (196 if n==3 else 286)
	var pas := 431.0/n
	var y := 510 if n==5 else 497
	var hampe := Vector2(460 if n==5 else 363,239)
	v.draw_line(hampe,Vector2(hampe.x,398 if n==5 else 502),Color("b58346"),3.0,true)
	v.draw_circle(hampe,4.5,OR,true,-1,true)
	pavillon(v,figurines.drapeau,hampe+Vector2(1,7),177,t)
	for i in n:
		var x := 447+pas*(i-(n-1)*.5)
		v.draw_set_transform(Vector2(x,y),0,Vector2(1,.13))
		v.draw_circle(Vector2.ZERO,pas*.45,Color("050e1788"),true,-1,true)
		v.draw_set_transform(Vector2.ZERO)
		silhouette(v,figurines,i,int(t*[4,3,3,13,6][i]),Vector2(x,y),largeur)

func teinte(v,nom: String,cle: String,y: int):
	v.mot(Vector2(761,y+23),nom,15,PALE,v.gras)
	v.zone(Rect2(908,y,38,32),"rgb:"+cle)
	v.draw_circle(Vector2(926,y+16),14,Color(tenue[cle]),true,-1,true)
	v.draw_arc(Vector2(926,y+16),14,0,TAU,32,OR,1,true)
	v.mot(Vector2(926,y+22),"+",17,IVOIRE,v.gras,true,3)
	for i in NUANCIER.size():
		var c: String = "#"+NUANCIER[i]
		var r := Rect2(958+36*i,y,30,32)
		var bouton := "opt:"+cle+":"+c
		if c==tenue[cle] or v.jeu.survol==bouton:
			v.boite(r.grow(2),FOND,OR,4)
		v.boite(r,Color(c),TRAIT,3)
		v.zone(r,bouton)

func aspect(v,cav: bool):
	match volet:
		"Enseigne":
			rubrique(v,"Champ du drapeau",239)
			options(v,"pattern",255,6,34)
			rubrique(v,"Emblème",368)
			options(v,"embleme",383,6,34)
			if tenue.embleme!="aucun":
				options(v,"place",474,5,34)
			teinte(v,"Fond","fond",525)
			teinte(v,"Motif","motif",568)
			teinte(v,"Liseré","metal",611)
			if tenue.embleme=="lettres":
				v.mot(Vector2(761,687),"Monogramme",15,PALE,v.gras)
				champ(v,"initiales",Rect2(929,654,155,44),"BN")
		"Chevaux":
			rubrique(v,"Robe",253)
			options(v,"robe",275,5,46)
			rubrique(v,"Tapis de selle",384)
			options(v,"selle",404,3,46)
			teinte(v,"Tapis","tapis",502)
			teinte(v,"Bride","bride",560)
			teinte(v,"Galon","passement",618)
		_:
			var chef := volet=="Officier"
			rubrique(v,"Coiffure",240)
			options(v,"chef" if chef else "coiffe",255,7,37)
			options(v,"panache" if chef else "plume",302,3,37)
			rubrique(v,"Coupe et bottes" if not chef and not cav else "Bottes",393)
			if not chef and not cav:
				options(v,"coupe",410,6,36)
			options(v,"bottesChef" if chef else "bottes",457 if not chef and not cav else 410,3,36)
			teinte(v,"Habit" if chef else "Veste","habit" if chef else "veste",515)
			if not chef and not cav:
				teinte(v,"Haut-de-chausses","bas",560)
			teinte(v,"Écharpe" if chef else "Galon","echarpe" if chef else "passement",605)
			teinte(v,"Plumes","plumeChef" if chef else "plumage",650)

func collection(v):
	rubrique(v,"Collections du XVIIᵉ siècle",242)
	options(v,"pays",256,4,35)
	for i in dossier.patrons.size():
		var p: Dictionary = dossier.patrons[i]
		var r := Rect2(762+i%2*333,356+floori(i/2.0)*78,323,69)
		var cle := "patron:"+str(i)
		v.boite(r,SAGE if v.jeu.survol==cle else ENCRE,TRAIT)
		v.zone(r,cle)
		v.draw_texture_rect(p.drapeau,Rect2(r.position+Vector2(12,16),Vector2(74,37)),false)
		v.mot(r.position+Vector2(100,29),court(v,p.d.name,217,15,v.gras),15,IVOIRE,v.gras)
		v.mot(r.position+Vector2(100,51),("Adapter à " if p.adapter else "")+p.nom,13,OR)
	v.mot(Vector2(762,691),"Un patron remplace le brouillon et conserve les modèles enregistrés.",15,PALE)

func registre(v):
	if volet=="Retrait":
		rubrique(v,"Retirer le modèle du registre",259)
		v.mot(Vector2(762,331),"Les troupes déjà levées ou en formation conserveront ce modèle.",17,PALE)
		v.bouton(Rect2(762,404,242,44),"retirer","Confirmer le retrait")
		v.bouton(Rect2(1014,404,145,44),"vue:Modèles","Annuler",true)
		return
	var lever := volet=="Levée"
	var liste: Array = dossier.depots if lever else dossier.modeles
	rubrique(v,"Ville de recrutement" if lever else "Vos modèles",242)
	if liste.is_empty() or (lever and modifie):
		v.mot(Vector2(762,342),"Enregistrez un modèle pour le retrouver ici et lever un régiment.",17,PALE)
		return
	for i in range(page*5,mini(liste.size(),page*5+5)):
		var n: Dictionary = liste[i]
		var r := Rect2(762,263+i%5*73,657,65)
		v.boite(r,ENCRE,TRAIT)
		if lever:
			v.mot(r.position+Vector2(18,27),n.nom,19,IVOIRE,v.titre)
			if n.motif:
				var info: String = "Dépôt de ravitaillement hors de portée" if n.motif.contains("aucun hub") else n.motif
				v.mot(r.position+Vector2(18,50),court(v,info,612,15),15,ROUILLE)
			else:
				v.mot(r.position+Vector2(18,50),v.entier(n.reserve)+" hommes disponibles dans la région",15,PALE)
				v.bouton(Rect2(r.position+Vector2(422,12),Vector2(218,41)),"lever:"+n.id,"Lever pour %d or"%dossier.stats.cost)
		else:
			v.mot(r.position+Vector2(18,28),n.name,19,IVOIRE,v.titre)
			v.mot(r.position+Vector2(18,51),dossier.choix.base[n.base]+"  ·  "+dossier.choix.train[n.train],15,PALE)
			v.bouton(Rect2(r.position+Vector2(488,12),Vector2(154,41)),"existant:"+str(i),"Ouvrir",tenue.id==n.id)
	pagination(v,950,651,liste.size(),5)

func compagnies(v):
	var j = v.jeu
	var c: Dictionary = j.campagne
	var contrat = c.commission
	var service := contrat!=null and c.has("service")
	v.bouton(Rect2(267,185,213,42),"vue:Offres","Commission" if service else "Offres au général",volet=="Offres")
	v.bouton(Rect2(488,185,185,42),"vue:Bulletin","Mouvements",volet=="Bulletin")
	if volet=="Bulletin":
		if c.bulletin.is_empty():
			v.mot(Vector2(800,443),"Les couronnes n’ont signé aucun engagement.",21,PALE,v.titre,true)
		for i in c.bulletin.size():
			var ligne: Dictionary = c.bulletin[i]
			var y: int = 304+i*70
			v.mot(Vector2(283,y),ligne.date,17,OR,v.gras)
			v.mot(Vector2(436,y),court(v,ligne.msg,870,17),17,IVOIRE)
			v.draw_line(Vector2(267,y+26),Vector2(1331,y+26),TRAIT)
		return
	if service:
		suivre(v,contrat,c.service)
		return
	v.mot(Vector2(900,213),"Durée du service",16,PALE)
	for i in 2:
		var n := 30 if i==0 else 90
		v.bouton(Rect2(1047+i*146,185,139,42),"duree:"+str(n),"%d jours"%n,duree==n)
	var chef: String = j.troupes[j.choix].nom if j.troupes.has(j.choix) else ""
	v.mot(Vector2(267,272),"Auprès de "+chef+"   ·   Une commission à la fois. Maintenez la compagnie à 15 km ou moins pendant 10 jours sur 15.",16,PALE)
	var offres: Array = c.offres
	for i in range(page*5,mini(offres.size(),page*5+5)):
		var l: Dictionary = offres[i]
		var y := 290+(i%5)*73
		var cout := int(l.cout if duree==30 else l.cout90)
		var couleur := Color8(l.couleur[0],l.couleur[1],l.couleur[2])
		v.boite(Rect2(267,y,1066,65),ENCRE,TRAIT,4)
		var blason := Vector2(300,y+29)
		v.draw_colored_polygon([blason+Vector2(-16,-18),blason+Vector2(16,-18),blason+Vector2(16,9),blason+Vector2(0,22),blason+Vector2(-16,9)],couleur)
		v.mot(blason+Vector2(0,5),l.nom.get_slice(" ",1).left(1),18,IVOIRE,v.titre,true)
		v.mot(Vector2(341,y+28),l.nom,20,IVOIRE,v.titre)
		v.mot(Vector2(341,y+51),"%s   ·   %d km   ·   %d hommes"%[l.lieu,l.km,l.hommes],15,PALE)
		v.mot(Vector2(720,y+39),"%d or par quinzaine"%(cout*15.0/duree),16,OR)
		v.bouton(Rect2(898,y+12,132,41),"voir:"+str(i),"Localiser")
		if c.or>=cout:
			v.bouton(Rect2(1041,y+12,274,41),"b:"+str(int(l.id)),"Engager pour %d or"%cout,false,16)
		else:
			v.mot(Vector2(1178,y+39),"%d or  ·  Fonds insuffisants"%cout,16,PALE,v.texte,true)
	if offres.is_empty():
		v.mot(Vector2(800,460),"Aucune compagnie libre dans un rayon de 420 km.",19,PALE,v.texte,true)
	pagination(v,660,662,offres.size(),5)
	v.mot(Vector2(800,734),FORMULE,16,PALE,v.texte,true)

func suivre(v,c: Dictionary,s: Dictionary):
	var jour := floori(v.jeu.campagne.jour)
	var passes := int(jour-c.debut)%15
	v.mot(Vector2(800,292),c.nom,30,OR,v.titre,true)
	v.mot(Vector2(800,331),"%s   ·   %d jours restants sur %d   ·   %d hommes"%[c.titre,c.fin-jour,c.duree,s.hommes],18,IVOIRE,v.texte,true)
	v.boite(Rect2(344,365,912,212),ENCRE,TRAIT)
	v.mot(Vector2(800,401),"Présence auprès de "+s.chef+"   ·   %d jours sur 10 requis"%c.presence,19,IVOIRE,v.gras,true)
	for i in 15:
		var present: bool = c.get("jours",[])[i] if i<c.get("jours",[]).size() else i<c.presence
		v.boite(Rect2(406+53*i,428,47,21),FOND if i>=passes else (OR if present else ROUILLE),TRAIT,2)
	var etat := "Présence validée pour cette quinzaine."
	if c.presence<10:
		etat = "Service interrompu à la prochaine échéance." if passes-c.presence>5 else "%d jours de présence à assurer sur les %d restants."%[10-c.presence,15-passes]
	v.mot(Vector2(800,488),etat,18,OR,v.texte,true)
	v.mot(Vector2(800,523),"%d or versés sur %d   ·   Prochaine paie le %s   ·   %d or par quinzaine"%[c.verse,c.prime,s.paie,c.quinzaine],17,IVOIRE,v.texte,true)
	v.mot(Vector2(800,552),"Rations fournies à 15 km ou moins. Chaque quinzaine validée donne 3 points de moral au général.",15,PALE,v.texte,true)
	v.mot(Vector2(800,618),"%s   ·   %s km de %s"%[s.lieu,("%.1f"%s.km).replace(".",","),s.chef],20,IVOIRE,v.titre,true)
	if rupture:
		v.mot(Vector2(800,662),"%d or retourneront au trésor. La compagnie cessera son service."%(c.prime-c.verse),17,OR,v.texte,true)
		v.bouton(Rect2(603,692,221,47),"rompre","Confirmer la rupture")
		v.bouton(Rect2(838,692,159,47),"rupture","Annuler",true)
	else:
		v.bouton(Rect2(395,676,263,47),"voir:service","Voir la compagnie",true)
		v.bouton(Rect2(669,676,263,47),"general","Voir le général")
		v.bouton(Rect2(943,676,263,47),"rupture","Rompre le contrat…")
