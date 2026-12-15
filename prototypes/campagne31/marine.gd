extends RefCounted

# Le même repère et la même horloge servent aux marches et à la navigation.
# Les commandes envoyées au moteur ne contiennent jamais de coordonnées écran.
const FOND := Color("0b2029f7")
const ENCRE := Color("081821")
const SABLE := Color("e9c184")
const IVOIRE := Color("fff0cd")
const PALE := Color("bed4d0")
const TURQUOISE := Color("91e8d6")
const TRAIT := Color("a3936a70")
const BLEU := Color("314e80")
const ROUGE := Color("95453b")
const CADRE := Rect2(-105,-55,1810,1010)

var voiles := preload("res://voiles.gd").new()
var monde := preload("res://haute_mer.gd").new()
var escales := false
var ports := []
var feuillet := 0
var vue_depart := {}
var active := false
var suivi := false
var flotte := 0
var escadres := {}
var contacts := []
var mouvements := {}
var offre := {}
var intention := {}
var arsenal := {}
var groupe := {}
var page := 0
var filtre := "toutes"
var tri := ""
var ascendant := true
var operation := ""
var detachement := 0
var generation := 0
var numero_bord := 0
var marques := []
var message := ""
var fin := 0.0

func annuler():
	monde.actif = false
	generation += 1
	detachement = 0
	vue_depart = {}
	escales = false
	ports = []
	feuillet = 0
	offre = {}
	intention = {}
	arsenal = {}
	groupe = {}
	operation = ""

func signaler(j,texte: String):
	message = texte
	fin = j.temps+4

func recevoir(j,cmd: Dictionary,r: Dictionary):
	if r.has("lieux"):
		annuler()
		suivi = false
		active = false
		flotte = 0
		escadres.clear()
		mouvements.clear()
		message = ""
	if cmd.type=="marine" and r.has("refus"):
		if int(cmd.get("generation",-1))==generation:
			annuler()
			signaler(j,r.refus)
		return
	if not r.has("flottes"):
		return
	var nouvelles := {}
	contacts = []
	var ecart := float(r.jour)-float(j.campagne.get("jour",r.jour))
	for f in r.flottes:
		if not f.moi:
			contacts.append(f)
			continue
		var id := int(f.id)
		var ancienne: Dictionary = escadres.get(id,{})
		if ancienne and ecart>0 and j.vitesse and not f.route.is_empty():
			mouvements[id] = {"de":position(j,ancienne),"t":j.temps,
				"duree":minf(.3,ecart*j.campagne.secondesParJour/j.vitesse)}
		else:
			mouvements.erase(id)
		if active and id==flotte and cmd.type=="pas" and ancienne:
			if f.mission=="poursuite" and ancienne.mission!="poursuite":
				signaler(j,f.nom+"   ·   Poursuite en cours")
			elif not ancienne.route.is_empty() and f.route.is_empty() and not f.mission and (not f.sillage or f.port):
				j.vitesse = 0
				signaler(j,f.nom+"   ·   "+("Arrivée à "+j.villes[f.port].nom if j.villes.has(f.port) else "Au mouillage"))
		nouvelles[id] = f
	escadres = nouvelles
	if active and r.has("vigie") and int(cmd.get("generation",-1))==generation and escadres.has(int(r.vigie)):
		flotte = int(r.vigie)
		suivi = false
		numero_bord = 0
		centrer(j)
	if not escadres.has(flotte) and (flotte or not escadres.is_empty()):
		flotte = int(escadres.keys().front()) if not escadres.is_empty() else 0
		suivi = false
		annuler()
	if r.get("combat",false):
		annuler()
		suivi = false
	if active and cmd.type=="marine" and int(cmd.get("generation",-1))==generation:
		if r.has("voyage") and int(r.voyage.id)==flotte and j.vitesse==0:
			offre = r.voyage
			if monde.actif:
				monde.tracer(j,self)
			if vue_depart:
				cadrer_route(j)
		if r.has("escales") and int(r.escales.id)==flotte and not j.vitesse:
			escales=true
			ports=r.escales.ports
			if monde.actif:
				monde.escales(j,self)
		if r.has("arsenal"):
			arsenal = r.arsenal
		if r.has("groupe") and escadres.has(int(r.groupe.id)) and not j.vitesse and not cmd.get("rapide",false):
			groupe = r.groupe
			for cle in ["guides","reunion"]:
				groupe[cle] = groupe[cle].map(func(x): return int(x))
			operation = ""
			flotte = int(groupe.id)
			if cmd.ordre!="escadres" or filtre=="guides":
				filtre = "toutes"
			page = page_active()
			numero_bord = 0
		if r.has("avisMer"):
			signaler(j,r.avisMer)

func position(j,f: Dictionary) -> Vector2:
	var p := Vector2(f.p[0],f.p[1])
	var m: Dictionary = mouvements.get(int(f.id),{})
	if not j.vitesse or m.is_empty():
		return p
	return Vector2(m.de).lerp(p,clampf((j.temps-m.t)/m.duree,0,1))

func avancer(j):
	if not active:
		return
	if j.vitesse and (offre or arsenal or intention or groupe or escales or detachement):
		annuler()
	if suivi and escadres.has(flotte) and not j.bataille.visible:
		var p := position(j,escadres[flotte])
		if j.terrain.centre!=p:
			j.terrain.centre = p
			j.terrain.ajuster()

func centrer(j):
	if escadres.has(flotte):
		j.terrain.situer(escadres[flotte].p,clampf(j.terrain.zoom,1.8,5))

func selection(j,id: int,centre: bool):
	if not escadres.has(id):
		return
	annuler()
	suivi = false
	flotte = id
	numero_bord = 0
	message = ""
	if centre:
		centrer(j)

func envoyer(j,ordre: String,complement: Dictionary={}):
	if not j.pont.pret or j.campagne.arret:
		return
	j.vitesse = 0
	message = ""
	var cmd := {"type":"marine","ordre":ordre,"id":flotte,"generation":generation}
	cmd.merge(complement)
	j.pont.ajouter(cmd)

func tracer(j,but: Dictionary):
	if not flotte:
		signaler(j,"Aucune flotte disponible dans ce secteur.")
		return
	annuler()
	intention = but
	envoyer(j,"apercu",but)

func cadrer_route(j):
	var c=j.terrain
	var r := Rect2(position(j,escadres[flotte]),Vector2.ZERO)
	for p in offre.route:
		r=r.expand(c.vec(p))
	var z := clampf(minf(767./maxf(r.size.x,1),411./maxf(r.size.y,1)),.38,4.)
	suivi=false
	c.situer(r.get_center()+(c.MILIEU-Vector2(930,410))/z,z)

# Une place libre ne garantit pas un embarquement immédiat.
func places_libres(f: Dictionary) -> int:
	return maxi(0,int(f.capacite)-int(f.charge))

func admissible(f: Dictionary,critere: String) -> bool:
	match critere:
		"transports": return places_libres(f)>0
		"escortes": return f.patrouille
		"guides": return groupe.get("guides",[]).has(int(f.id))
	return true

func valeur_tri(id: int):
	var f: Dictionary = escadres[id]
	match tri:
		"distance": return km_entre(escadres[flotte],f)
		"places": return places_libres(f)
		"vitesse": return f.vitesse
		"nom": return f.nom.to_lower()
	return id

func liste() -> Array:
	if operation=="reunir":
		return [flotte]+groupe.reunion
	if operation=="separer":
		return [flotte]
	var ids := escadres.keys().filter(func(id): return admissible(escadres[id],filtre))
	if tri:
		ids.sort_custom(func(a,b):
			var va = valeur_tri(a)
			var vb = valeur_tri(b)
			if va==vb:
				return a<b
			return va<vb if ascendant else va>vb)
	return ids

func page_active() -> int:
	return floori(maxi(0,liste().find(flotte))/4.0)

func action(j,cle: String) -> bool:
	if cle=="marine":
		if j.pont.pret and not j.campagne.arret:
			j.vitesse = 0
			j.glisse = false
			j.suivi = false
			j.cartes.effacer()
			j.annuler()
			active = not active
			suivi = false
			message = ""
			annuler()
			if active:
				centrer(j)
		return true
	if not active:
		return false
	if cle in ["paris","rouen","lyon","europe"] or cle.begins_with("lieu:"):
		suivi = false
	if cle=="etapes":
		var fermer := escales
		annuler()
		if not fermer and flotte:
			envoyer(j,"ports")
		elif not flotte:
			signaler(j,"Aucune flotte pour préparer une escale.")
		return true
	if not cle.begins_with("mer:"):
		return false
	var k := cle.get_slice(":",1)
	var f: Dictionary = escadres.get(flotte,{})
	match k:
		"monde":
			monde.ouvrir(j,self)
		"avant","apres":
			if escales and ports.size()>7:
				feuillet=posmod(feuillet+(-1 if k=="avant" else 1),ceili(ports.size()/7.))
		"port":
			if escales and f:
				var id := cle.get_slice(":",2)
				for p in ports:
					if p.id==id and p[f.mode]!=null:
						tracer(j,{"port":id})
						vue_depart={"centre":j.terrain.centre,"zoom":j.terrain.zoom,"suivi":suivi}
						break
		"annuler":
			if vue_depart:
				j.terrain.situer(vue_depart.centre,vue_depart.zoom)
				suivi=vue_depart.suivi
			annuler()
		"vigie":
			if f and f.get("rapides",0)>0:
				j.vitesse = 0
				message = ""
				annuler()
				detachement = 1
		"quantite":
			if detachement and f:
				detachement = clampi(cle.get_slice(":",2).to_int(),1,int(f.rapides))
		"confirmer","ligne":
			if detachement and j.pont.libre() and k=="confirmer":
				var n := detachement
				annuler()
				envoyer(j,"vigie",{"nombre":n})
			elif offre and (k=="confirmer" or offre.get("ligne",false)):
				var but := intention.duplicate()
				if k=="ligne":
					but.ligne = true
				annuler()
				envoyer(j,"cap",but)
		"suivre":
			suivi = not suivi
			if suivi:
				centrer(j)
		"autre":
			var ids := escadres.keys()
			if ids:
				selection(j,ids[(ids.find(flotte)+1)%ids.size()],true)
		"escadres","choisir":
			if f:
				if k=="choisir":
					selection(j,int(cle.get_slice(":",2)),true)
				else:
					annuler()
					filtre = "toutes"
					tri = ""
				envoyer(j,"escadres")
		"carte":
			selection(j,flotte,true)
		"filtre":
			if groupe and not operation:
				filtre = cle.get_slice(":",2)
				page = 0
		"tri":
			if groupe and not operation:
				var prochain := cle.get_slice(":",2)
				ascendant = not ascendant if prochain==tri else prochain in ["nom","distance"]
				tri = prochain
				page = 0
		"page":
			page = int(cle.get_slice(":",2))
		"preparer":
			if groupe:
				operation = cle.get_slice(":",2)
				page = 0
		"retour":
			operation = ""
			page = page_active()
		"rallier","detacher","appliquer":
			if k=="detacher" and not groupe and f and f.sillage:
				envoyer(j,k,{"rapide":true})
			elif groupe and j.pont.libre():
				if k=="appliquer":
					if operation=="separer":
						envoyer(j,operation,{"nombre":int(groupe.transports)})
					elif operation=="reunir":
						envoyer(j,operation,{"voisines":groupe.reunion})
				elif k=="rallier":
					envoyer(j,k,{"guide":int(cle.get_slice(":",2))})
				else:
					envoyer(j,k)
		"chantier":
			annuler()
			envoyer(j,"chantier",{"port":cle.get_slice(":",2)})
		"construire":
			if arsenal:
				var port: String = arsenal.port
				annuler()
				envoyer(j,k,{"port":port,"navire":cle.get_slice(":",2)})
		"general":
			numero_bord += 1
		"embarquer":
			if f and not f.disponibles.is_empty():
				var a: Dictionary = f.disponibles[numero_bord%f.disponibles.size()]
				annuler()
				envoyer(j,k,{"general":int(a.id)})
				numero_bord = 0
		"large","cote":
			var but := intention if offre else {}
			var depart := vue_depart
			annuler()
			envoyer(j,k)
			if but:
				tracer(j,but)
				vue_depart=depart
		"halte","patrouille","chasse","abri","debarquer":
			annuler()
			envoyer(j,k)
	return true

func entree(j,e) -> bool:
	if j.aide or j.marche or j.bataille.visible or j.conseil.visible:
		return false
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_N:
		return action(j,"marine")
	if not active:
		return false
	if monde.actif and monde.entree(j,self,e):
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ENTER,KEY_KP_ENTER: return action(j,"mer:confirmer")
			KEY_ESCAPE:
				if operation:
					return action(j,"mer:retour")
				return action(j,"mer:annuler" if offre or arsenal or intention or groupe or escales or detachement else "marine")
			KEY_F: return action(j,"mer:suivre")
	if not e is InputEventMouseButton or not e.pressed:
		return false
	var p: Vector2 = e.position
	if j.vue.cible(p)!="" or j.cartes.mesurer:
		return false
	if e.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		suivi = false
		return false
	if not e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return false
	var droite: bool = e.button_index==MOUSE_BUTTON_RIGHT
	for m in marques:
		if not m.rect.has_point(p):
			continue
		var f: Dictionary = m.f
		if f.moi and not droite:
			selection(j,int(f.id),e.double_click)
			return true
		if not f.moi:
			if droite and f.hostile:
				tracer(j,{"pirate":f.id} if f.get("pirate",false) else {"cible":f.id})
			else:
				signaler(j,f.nom+("   ·   %d navires"%f.nombre if f.nombre!=null else ""))
			return true
	var port := ""
	var distance := INF
	for n in j.villes.values():
		if not n.port:
			continue
		var d: float = j.terrain.ecran(n.p).distance_to(p)
		if d<distance and d<maxf(21,j.terrain.zoom*(.55+n.taille*.55)):
			distance = d
			port = n.id
	if droite:
		var point: Vector2 = j.terrain.carte(p)
		tracer(j,{"port":port} if port else {"p":[point.x,point.y]})
	elif port:
		action(j,"mer:chantier:"+port)
	else:
		annuler()
	return true

func navire(v,p: Vector2,taille: float,sens: int,couleur: Color,t: float,charge:=false):
	v.draw_set_transform(p,0,Vector2(taille,taille*.19))
	v.draw_circle(Vector2.ZERO,29,Color("061b2488"),true,-1,true)
	v.draw_set_transform(p,sin(t*1.64)*.022,Vector2(sens*taille,taille))
	v.draw_texture_rect(voiles.batiment(v.gravure,couleur,charge),Rect2(-32,-46,64,48),false)
	v.draw_set_transform(Vector2.ZERO)

func trace(v,f: Dictionary,cote: Color,chemin: Array):
	if chemin.is_empty():
		return
	var p: Vector2 = v.jeu.terrain.ecran(position(v.jeu,f))
	for point in chemin:
		var q: Vector2 = v.jeu.terrain.ecran(point)
		if Rect2(p,q-p).abs().grow(4).intersects(CADRE):
			v.draw_line(p,q,Color("081a27d6"),5,true)
			v.draw_dashed_line(p,q,cote,2.4,8,true,true)
		p=q
	if CADRE.has_point(p):
		v.draw_arc(p,12,0,TAU,42,cote,2.5,true)
		v.draw_arc(p,17,0,TAU,42,Color(cote,.6),1,true)

func flottes(v):
	marques.clear()
	if not active:
		return
	var j = v.jeu
	for f in escadres.values():
		var guide := int(f.sillage)
		if escadres.has(guide) and (int(f.id)==flotte or guide==flotte):
			var p: Vector2 = j.terrain.ecran(position(j,f))
			var q: Vector2 = j.terrain.ecran(position(j,escadres[guide]))
			if p.distance_to(q)>30 and Rect2(p,q-p).abs().intersects(CADRE):
				v.draw_dashed_line(p,q,TURQUOISE,1.7,5,true,true)
		if offre and int(f.id)==flotte:
			trace(v,f,TURQUOISE,offre.route)
		else:
			trace(v,f,SABLE,f.route)
			if int(f.id)==flotte and f.get("ligne",[]).size()==2:
				for point in f.ligne:
					var pt: Vector2 = j.terrain.ecran(point)
					if CADRE.has_point(pt):
						v.draw_circle(pt,8,ENCRE)
						v.draw_arc(pt,6,0,TAU,24,TURQUOISE,2,true)
	var reserves := []
	var etiquettes := []
	for u in j.troupes.values():
		reserves.append(Rect2(v.fanion(u)-Vector2(90,18),Vector2(180,36)))
	for f in contacts+escadres.values():
		var p: Vector2 = j.terrain.ecran(position(j,f) if f.moi else f.p)
		if not CADRE.has_point(p):
			continue
		var choisie: bool = f.moi and int(f.id)==flotte
		var mobile: bool = f.moi and not f.route.is_empty()
		var echelle := clampf(.55+j.terrain.zoom*.069,.54,1.6) if f.moi else .55
		if choisie:
			echelle*=1.23
		var sens := -1 if mobile and j.terrain.ecran(f.route[0]).x<p.x else 1
		var couleur := BLEU if f.moi else (ROUGE if f.hostile else SABLE)
		if choisie:
			v.draw_arc(p,26*echelle,0,TAU,52,SABLE,1.6,true)
		if mobile:
			var dir: Vector2 = (p-j.terrain.ecran(f.route[0])).normalized()
			for i in [-1,1]:
				var normal: Vector2 = dir.orthogonal()*i
				v.draw_line(p,p+echelle*(dir*65+normal*15),Color("ddf3d696"),2.2*echelle,true)
		navire(v,p,echelle,sens,couleur,j.temps if j.vitesse else 0,f.moi and f.get("flutes",0)==f.nombre)
		var r := Rect2(p-Vector2(32,46)*echelle,Vector2(64,49)*echelle)
		reserves.append(r)
		marques.push_front({"f":f,"rect":r})
		var ancre := Vector2(p.x,r.position.y)
		if choisie:
			etiquettes.push_front([f,ancre])
		elif j.terrain.zoom>=2.4:
			etiquettes.append([f,ancre])
	for paire in etiquettes:
		etiquette(v,paire[0],paire[1],reserves)

func etiquette(v,f: Dictionary,p: Vector2,reserves: Array):
	# Seul le libellé se décale. La coque conserve sa position géographique exacte.
	var choisie: bool = f.moi and int(f.id)==flotte
	var texte: String = f.nom+("  ·  %d"%f.nombre if f.nombre!=null else "")
	var w: float = v.gras.get_string_size(texte,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+25
	var rect := Rect2(p.x-w/2,p.y-34,w,28)
	for i in 5:
		var libre := true
		for r in reserves:
			if rect.grow(3).intersects(r):
				libre = false
				break
		if libre:
			break
		if i==4 and not choisie:
			return
		rect.position.y -= 34
	if rect.end.y<p.y-10:
		v.draw_line(p,Vector2(p.x,rect.end.y),TRAIT,1.1,true)
	v.boite(rect,ENCRE,SABLE if choisie else TRAIT,3,true)
	v.mot(rect.get_center()+Vector2(0,5),texte,14,IVOIRE,v.gras,true)
	reserves.append(rect)
	marques.push_front({"f":f,"rect":rect})

func cadre(v,r: Rect2,opaque:=false):
	v.boite(r,Color(FOND,1.0) if opaque else FOND,SABLE,7,true)
	v.zone(r,"fond")

func court(v,s: String,largeur: float) -> String:
	return v.jeu.armees.court(v,s,largeur,15)

func panneau(v):
	if not active:
		return
	var j = v.jeu
	var f: Dictionary = escadres.get(flotte,{})
	if monde.actif:
		monde.dessiner(v,self)
		return
	if f:
		fiche(v,f)
	if escales and f:
		page_escales(v,f)
	elif groupe and f:
		registre(v,f)
	elif arsenal:
		chantier(v)
	elif detachement and f:
		v.ecrin(Rect2(475,615,646,260))
		v.mot(Vector2(498,655),"Détacher une vigie",26,IVOIRE,v.titre)
		v.mot(Vector2(498,686),"Portée de veille   ·   %d km     /     De 1 à 3 sloops par vigie"%f.portee,16,TURQUOISE,v.gras)
		for n in range(1,int(f.rapides)+1):
			v.bouton(Rect2(496+(n-1)*203,707,194,39),"mer:quantite:"+str(n),"%d sloops"%n if n>1 else "1 sloop",detachement==n)
		var reste := int(f.nombre)-detachement
		var note := "La vigie remplace cette escadre."
		if reste>0:
			note = "L’escadre d’origine conserve "+("%d navires."%reste if reste>1 else "un navire.")
		v.mot(Vector2(497,780),note,17,PALE,v.texte)
		v.bouton(Rect2(494,811,196,45),"mer:annuler","Annuler  ·  Échap")
		v.bouton(Rect2(703,811,396,45),"mer:confirmer","Détacher la vigie  ·  Entrée",true,17)
	elif offre:
		v.ecrin(Rect2(475,674,646,201))
		var restes := "Hors cale et escales   ·   Eau  %+.1f j   ·   Vivres  %+.1f j"%[f.eau-offre.jours,f.vivres-offre.jours]
		if f.get("soute")!=null:
			restes += "   ·   Cale  %d j"%f.soute
		var risque: bool=minf(f.eau,f.vivres)<offre.jours
		v.mot(Vector2(798,708),restes.replace(".",","),16,Color("ff9777") if risque else PALE,v.gras,true)
		v.draw_line(Vector2(502,722),Vector2(1093,722),TRAIT)
		if f.sillage:
			v.mot(Vector2(798,802),"Confirmer ce cap interrompra le suivi de la flotte de tête.",15,SABLE,v.gras,true)
		v.mot(Vector2(798,753 if f.sillage else 760),("Poursuivre  ·  " if offre.poursuite else "Cap sur  ·  ")+offre.nom,24,IVOIRE,v.titre,true)
		var duree := "%.1f jours estimés"%offre.jours if offre.jours>=2 else "%.1f jour estimé"%offre.jours
		if offre.jours<1:
			duree = "%.1f h de navigation"%(offre.jours*24)
		var phrase := "%.0f km   ·   "%offre.km+duree
		phrase += "   ·   "+("Cabotage" if f.mode=="cote" else "Haute mer")
		if f.heures>0:
			phrase += "   ·   + %d h au port"%f.heures
		v.mot(Vector2(798,779 if f.sillage else 793),phrase.replace(".",","),17,TURQUOISE,v.gras,true)
		v.bouton(Rect2(494,811,196,45),"mer:annuler","Annuler  ·  Échap")
		if offre.get("ligne",false):
			v.bouton(Rect2(699,811,190,45),"mer:confirmer","Aller simple  ·  Entrée",true,15)
			v.bouton(Rect2(898,811,201,45),"mer:ligne","Patrouille aller-retour",false,15)
		else:
			v.bouton(Rect2(703,811,396,45),"mer:confirmer","Confirmer le cap  ·  Entrée",true,17)
	else:
		cadre(v,Rect2(475,774,646,101))
		if f:
			var consigne := "Clic droit pour naviguer   ·   Clic gauche sur un port pour son chantier"
			if f.get("vigie",false):
				consigne = "Vigie    ·    Clic droit en mer pour choisir un cap ou une patrouille"
				if f.mission=="vline":
					consigne = "Ligne de vigie    ·    Départ au prochain jour après chaque arrivée"
			v.mot(Vector2(798,806),consigne,16,IVOIRE,v.texte,true)
			v.bouton(Rect2(490,821,94,36),"mer:suivre","Caméra  ·  F",suivi,14)
			v.bouton(Rect2(590,821,90,36),"mer:escadres","Escadres",false,14)
			v.bouton(Rect2(686,821,111,36),"mer:monde","Grand large",false,14)
			if f.mission=="vline":
				v.bouton(Rect2(803,821,137,36),"mer:halte","Arrêter la ligne",false,14)
			elif f.mission=="poursuite":
				v.bouton(Rect2(803,821,137,36),"mer:halte","Fin de poursuite",false,14)
			elif f.sillage:
				v.bouton(Rect2(803,821,137,36),"mer:detacher","Rompre le suivi",false,14)
			elif not f.route.is_empty():
				v.bouton(Rect2(803,821,137,36),"mer:halte","Faire halte",false,14)
			elif f.port and j.villes.has(f.port) and j.villes[f.port].pays==j.campagne.pays:
				v.bouton(Rect2(803,821,137,36),"mer:chantier:"+f.port,"Chantier",false,14)
			v.bouton(Rect2(946,821,160,36),"pause","Reprendre  ·  Espace" if j.vitesse==0 else "Pause  ·  Espace",true,14)
		else:
			v.mot(Vector2(798,807),"Aucune flotte. Cliquez sur un port du royaume pour ouvrir son chantier.",16,IVOIRE,v.texte,true)
			v.bouton(Rect2(664,820,268,37),"marine","Retour aux armées  ·  N",true)
	var avis: String = message if j.temps<fin else ""
	if j.temps<j.fin_avis and not avis:
		avis = j.avis
	if avis:
		var s := court(v,avis,852)
		var w: float = v.texte.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+52
		v.boite(Rect2(800-w/2,103,w,44),FOND,SABLE,20,true)
		v.mot(Vector2(800,131),s,15,IVOIRE,v.texte,true)

func reserve(v,x: int,y: int,nom: String,jours: float,plein: int,couleur: Color):
	var n := maxi(0,floori(jours))
	v.mot(Vector2(x,y),nom,12,PALE,v.gras)
	v.mot(Vector2(x,y+25),"%d j"%n,19,IVOIRE if n>0 else Color("ffa68f"),v.gras)
	var w := 105.0/plein
	for i in plein:
		v.draw_rect(Rect2(x+i*w,y+33,w-1,5),couleur if i<n else Color("38505a"))

func insigne(v,p: Vector2):
	v.draw_circle(p,33,ENCRE,true,-1,true)
	v.draw_arc(p,33,0,TAU,72,TRAIT,1.3,true)
	v.draw_arc(p,28,0,TAU,72,Color("32606c"),1,true)
	for i in 16:
		var axe := Vector2.from_angle(TAU*i/16.0)
		v.draw_line(p+axe*28,p+axe*(36 if i%4==0 else 32),SABLE if i%4==0 else TRAIT,1.5,true)
	navire(v,p+Vector2(0,15),.84,1,BLEU,0)

func fiche(v,f: Dictionary):
	var j = v.jeu
	v.ecrin(Rect2(24,288,432,587))
	voiles.panorama(v,f)
	v.mot(Vector2(46,467),"AMIRAUTÉ",16,SABLE,v.titre)
	if escadres.size()>1:
		v.bouton(Rect2(213,444,124,31),"mer:autre","Autre flotte  ›",false,14)
	v.bouton(Rect2(345,444,96,31),"marine","Fermer  ·  N",false,13)
	v.draw_line(Vector2(43,486),Vector2(438,486),TRAIT)
	insigne(v,Vector2(82,537))
	v.mot(Vector2(136,518),j.armees.court(v,f.nom,299,23,v.titre),23,IVOIRE,v.titre)
	var ou: String = f.zone
	if j.villes.has(f.port):
		ou = ("À l’abri à " if f.abri else "Au port de ")+j.villes[f.port].nom
	elif escadres.has(int(f.sillage)):
		ou = ("Convoi  ·  %.1f km de la flotte de tête"%km_entre(f,escadres[int(f.sillage)])).replace(".",",")
	elif f.route:
		var destination: String = j.villes[f.destination].nom if j.villes.has(f.destination) else "le point choisi"
		ou = "Vers "+destination+("  ·  %.1f j"%f.jours).replace(".",",")
	if f.mission:
		ou += "  ·  "+str({"patrol":"Patrouille","hunt":"Chasse","poursuite":"Poursuite","vig":"Vigie","vline":"Ligne de vigie"}.get(f.mission,"En mission"))
	v.mot(Vector2(136,543),court(v,ou,300),15,TURQUOISE)
	v.mot(Vector2(136,566),court(v,f.composition,300),15,PALE)
	v.boite(Rect2(42,585,396,84),ENCRE,TRAIT,4)
	for x in [172,304]:
		v.draw_line(Vector2(x,598),Vector2(x,656),TRAIT)
	v.mot(Vector2(56,609),"ALLURE",12,PALE,v.gras)
	v.mot(Vector2(56,638),"%.0f km/j"%f.vitesse,19,IVOIRE,v.gras)
	reserve(v,186,609,"EAU",f.eau,8,TURQUOISE)
	reserve(v,318,609,"VIVRES",f.vivres,20,SABLE)
	v.bouton(Rect2(43,684,123,37),"mer:cote","Cabotage",f.mode=="cote",14)
	v.bouton(Rect2(173,684,123,37),"mer:large","Haute mer",f.mode=="large",14)
	if f.refuge and f.bord.is_empty() and f.heures==0:
		v.bouton(Rect2(303,684,135,37),"mer:abri","Réarmer" if f.abri else "Mettre à l’abri",false,14)
	elif f.patrouille and f.route.is_empty() and (f.debarquer or f.disponibles):
		v.bouton(Rect2(303,684,135,37),"mer:patrouille","Patrouiller",f.mission=="patrol",14)
	var effet := "Longer la côte facilite le renouvellement de l’eau."
	if f.mode=="large":
		effet = "Au large, surveillez l’eau et les tempêtes."
	if escadres.has(int(f.sillage)):
		effet = "Flotte de tête  ·  "+escadres[int(f.sillage)].nom
	if f.get("vigie",false):
		effet = "Vigie   ·   Portée de veille de %d km"%f.portee
	if f.get("rapides",0)>0:
		v.bouton(Rect2(303,727,135,33),"mer:vigie","Détacher une vigie",detachement!=0,14)
		effet = "Jusqu’à %d sloops par vigie"%f.rapides if f.rapides>1 else "Un sloop disponible"
	v.mot(Vector2(45,750),court(v,effet,250 if f.get("rapides",0)>0 else 385),15,TURQUOISE if f.sillage or f.get("vigie",false) else PALE)
	v.draw_line(Vector2(43,767),Vector2(438,767),TRAIT)
	var bord: String = "%d / %d places libres"%[places_libres(f),f.capacite] if f.capacite else "Aucune place de transport"
	if f.bord:
		bord += "   ·   "+", ".join(f.bord)
	if f.get("vigie",false) and not f.bord:
		bord = "Ligne de vigie en service" if f.mission=="vline" else "Veille des navires de passage"
	v.mot(Vector2(45,796),court(v,bord,387),15,IVOIRE)
	if f.heures>0:
		v.mot(Vector2(45,840),"Manœuvre en cours   ·   Encore %d h"%f.heures,16,SABLE,v.gras)
	elif f.disponibles:
		var a: Dictionary = f.disponibles[numero_bord%f.disponibles.size()]
		v.bouton(Rect2(43,816,245,39),"mer:embarquer",v.jeu.armees.court(v,"Embarquer "+a.nom,230,15,v.gras),false,15)
		if f.disponibles.size()>1:
			v.bouton(Rect2(297,816,141,39),"mer:general","Autre armée  ›",false,14)
		elif f.debarquer:
			v.bouton(Rect2(297,816,141,39),"mer:debarquer","Débarquer",false,14)
	elif f.debarquer:
		v.bouton(Rect2(43,816,395,39),"mer:debarquer","Débarquer les troupes",true)
	elif f.mission=="vline":
		v.mot(Vector2(45,841),"La vigie fait la navette entre les deux points.",15,PALE)
	elif f.patrouille and not f.abri and f.route.is_empty():
		v.bouton(Rect2(43,816,166,39),"mer:patrouille","Patrouiller",f.mission=="patrol")
		v.bouton(Rect2(216,816,222,39),"mer:chasse","Chasser les pirates",f.mission=="hunt")
	else:
		var consigne := "Amenez une armée au même port pour embarquer."
		if not f.capacite:
			consigne = "Les flûtes permettent d’embarquer des troupes."
			if f.get("vigie",false):
				consigne = "La vigie signale les voiles ennemies à proximité."
		elif f.abri:
			consigne = "Réarmez la flotte pour embarquer une armée."
		elif f.bord:
			consigne = "Approchez de la côte pour débarquer."
		elif not f.patrouille and escadres.has(int(f.sillage)):
			consigne = "À portée pour ravitailler la flotte de tête."
			if km_entre(f,escadres[int(f.sillage)])>=12:
				consigne = "Pour ravitailler l’escorte, restez à moins de 12 km."
		v.mot(Vector2(45,841),consigne,15,PALE)

func manoeuvre(v,x: int,cle: String,label: String,disponible: bool):
	var r := Rect2(x,314,207,39)
	if disponible:
		v.bouton(r,cle,label,false,15)
	else:
		v.boite(r,ENCRE,TRAIT,4)
		v.mot(r.get_center()+Vector2(0,5),label,15,Color("8da6a7"),v.gras,true)

func km_entre(f: Dictionary,g: Dictionary) -> float:
	return Vector2(f.km[0],f.km[1]).distance_to(Vector2(g.km[0],g.km[1]))

func onglet(v,x: int,w: int,cle: String,texte: String):
	var n := 0
	for f in escadres.values():
		if admissible(f,cle):
			n += 1
	v.bouton(Rect2(x,402,w,35),"mer:filtre:"+cle,texte+" ("+str(n)+")",filtre==cle,14)

func colonne(v,x: int,w: int,cle: String,texte: String):
	var zone := Rect2(x,451,w,34)
	var lien := "mer:tri:"+cle
	var actif := tri==cle and not operation
	if not operation:
		v.zone(zone,lien)
		if v.jeu.survol==lien:
			v.draw_rect(zone,Color("224650"))
	var milieu := zone.get_center()+Vector2(-5,5)
	if cle=="nom":
		milieu.x = x+34
	v.mot(milieu,texte,14,SABLE if actif else PALE,v.gras,true)
	if not operation:
		var pointe := Vector2(milieu.x+v.gras.get_string_size(texte,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x/2+10,zone.get_center().y)
		var vers := -1 if actif and ascendant else 1
		v.draw_polyline(PackedVector2Array([pointe+Vector2(-3,-2*vers),pointe+Vector2(0,2*vers),
			pointe+Vector2(3,-2*vers)]),SABLE if actif else Color("729396"),1.8,true)
	if actif:
		v.draw_line(Vector2(x+4,484),Vector2(x+w-4,484),SABLE,2,true)

func ligne(v,origine: Dictionary,id: int,y: int):
	var j = v.jeu
	var f: Dictionary = escadres[id]
	var libre := places_libres(f)
	var choix := id==flotte
	var cible: bool = operation=="reunir" and groupe.reunion.has(id)
	var zone := Rect2(492,y,642,66)
	if choix or cible:
		v.boite(zone,Color("183746"),SABLE if choix else TURQUOISE,3)
	else:
		v.draw_line(Vector2(495,y+67),Vector2(1132,y+67),TRAIT)
	var p := Vector2(518,y+33)
	if choix:
		v.draw_circle(p,16,BLEU,true,-1,true)
		v.draw_arc(p,16,0,TAU,36,SABLE,1.4,true)
		v.fleur(p,.92)
	else:
		navire(v,p+Vector2(0,12),.59,1,BLEU,0)
	v.mot(Vector2(544,y+26),j.armees.court(v,f.nom,193,16,v.gras),16,IVOIRE,v.gras)
	var ou: String = j.villes[f.port].nom if j.villes.has(f.port) else f.zone
	if f.route:
		ou = "En mer"
	var infos := ou+("  ·  %d navires"%f.nombre if f.nombre>1 else "  ·  1 navire")
	v.mot(Vector2(544,y+49),court(v,infos,194),15,PALE)
	v.mot(Vector2(782,y+39),"%d / %d"%[libre,f.capacite] if f.capacite else "—",16,TURQUOISE if libre else PALE,v.gras,true)
	v.mot(Vector2(862,y+39),"%.0f"%f.vitesse,16,IVOIRE,v.gras,true)
	var distance := "0 km" if choix else ("%.1f km"%km_entre(origine,f)).replace(".",",")
	v.mot(Vector2(951,y+38),distance,15,SABLE if choix else PALE,v.texte,true)
	if operation:
		if cible:
			v.mot(Vector2(1066,y+38),"À réunir",15,TURQUOISE,v.gras,true)
	elif choix:
		v.bouton(Rect2(1007,y+15,116,36),"mer:carte","Sur la carte",false,14)
	elif groupe.guides.has(id):
		v.bouton(Rect2(1007,y+3,116,28),"mer:choisir:"+str(id),"Choisir",false,14)
		v.bouton(Rect2(1007,y+35,116,28),"mer:rallier:"+str(id),"Suivre",true,14)
	else:
		v.bouton(Rect2(1007,y+15,116,36),"mer:choisir:"+str(id),"Choisir",false,14)

func registre(v,f: Dictionary):
	var j = v.jeu
	var ids := liste()
	var pages := maxi(1,ceili(ids.size()/4.0))
	var debut := clampi(page,0,pages-1)*4
	var visibles := ids.slice(debut,debut+4)
	var retrait := 69*maxi(0,4-maxi(1,visibles.size()))
	cadre(v,Rect2(471,164,684,702-retrait),true)
	var total := 0
	var escorte := 0
	for autre in escadres.values():
		total += int(autre.nombre)
		if int(autre.sillage)==flotte:
			escorte += int(autre.nombre)
	var titre := "%d escadres"%escadres.size() if escadres.size()>1 else "1 escadre"
	v.mot(Vector2(495,205),"Escadres du royaume",27,IVOIRE,v.titre)
	v.mot(Vector2(495,230),titre+("   ·   %d navires"%total if total>1 else "   ·   1 navire"),15,SABLE,v.gras)
	v.bouton(Rect2(994,185,139,40),"mer:annuler","Fermer  ·  Échap",false,14)
	v.draw_line(Vector2(493,244),Vector2(1133,244),TRAIT)
	v.mot(Vector2(495,270),j.armees.court(v,f.nom,330,19,v.titre),19,IVOIRE,v.titre)
	var comp: String = j.armees.court(v,f.composition,291,15,v.gras)
	var largeur: float = v.gras.get_string_size(comp,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	v.mot(Vector2(1132-largeur,270),comp,15,SABLE,v.gras)
	var lien := "Navigation indépendante"
	if escadres.has(int(f.sillage)):
		lien = "Flotte de tête  ·  "+escadres[int(f.sillage)].nom
	elif escorte:
		lien = "%d navires dans son sillage"%escorte if escorte>1 else "1 navire dans son sillage"
	if groupe.stock!=null and groupe.stock>0:
		lien += "  ·  %d rations"%groupe.stock
	elif groupe.source:
		lien += "  ·  Ravitaillement disponible"
	v.mot(Vector2(495,295),court(v,lien,632),15,TURQUOISE)
	var n := int(f.nombre)
	for id in groupe.reunion:
		n += int(escadres[id].nombre)
	var aide := "Les escadres à l’arrêt peuvent se réunir à moins de 6 km."
	if operation:
		var label := "Réunir %d navires"%n
		aide = "Les escadres indiquées rejoindront la flotte sélectionnée."
		if operation=="separer":
			label = "Détacher %d flûtes"%groupe.transports if groupe.transports>1 else "Détacher la flûte"
			aide = "Les troupes restent à bord. Le convoi suivra son escorte." if f.bord else "Le convoi suivra son escorte et pourra la ravitailler."
		v.bouton(Rect2(493,314,207,39),"mer:retour","Annuler  ·  Échap")
		v.bouton(Rect2(709,314,423,39),"mer:appliquer",label,true)
		v.mot(Vector2(495,425),"Escadres concernées",19,IVOIRE,v.titre)
	else:
		var scission := "Détacher la flûte" if groupe.transports==1 else "Détacher les flûtes"
		manoeuvre(v,493,"mer:preparer:separer",scission,not groupe.motif)
		manoeuvre(v,709,"mer:preparer:reunir","Réunir",not groupe.reunion.is_empty())
		manoeuvre(v,925,"mer:detacher","Rompre le suivi",f.sillage!=0)
		if not groupe.reunion.is_empty():
			aide = "Réunion possible  ·  %d escadres, %d navires au total."%[groupe.reunion.size()+1,n]
		elif groupe.motif and (f.heures or f.route or groupe.transports):
			aide = groupe.motif
		onglet(v,493,100,"toutes","Toutes")
		onglet(v,600,132,"transports","Places libres")
		onglet(v,739,121,"escortes","Escortes")
		onglet(v,867,111,"guides","À suivre")
	v.mot(Vector2(814,378),court(v,aide,628),15,PALE,v.texte,true)
	v.draw_line(Vector2(493,390),Vector2(1133,390),TRAIT)
	if pages>1:
		v.bouton(Rect2(995,402,36,35),"mer:page:"+str(posmod(page-1,pages)),"‹",false,22)
		v.mot(Vector2(1064,424),"%d / %d"%[page+1,pages],14,PALE,v.gras,true)
		v.bouton(Rect2(1096,402,36,35),"mer:page:"+str((page+1)%pages),"›",false,22)
	v.draw_rect(Rect2(492,451,642,34),ENCRE)
	colonne(v,499,239,"nom","Escadre")
	colonne(v,738,88,"places","Libres")
	colonne(v,826,72,"vitesse","km/j")
	colonne(v,898,106,"distance","Distance")
	v.mot(Vector2(1065,473),"Ordres",14,PALE,v.gras,true)
	var y := 490
	for id in visibles:
		ligne(v,f,id,y)
		y += 69
	if visibles.is_empty():
		var vide := "Aucune escadre ne dispose de place libre."
		if filtre=="escortes":
			vide = "Aucune escadre ne peut patrouiller."
		elif filtre=="guides":
			vide = "Aucune flotte à suivre pour cette escadre."
		v.mot(Vector2(814,529),vide,16,IVOIRE,v.texte,true)
	v.draw_line(Vector2(493,779-retrait),Vector2(1133,779-retrait),TRAIT)
	var note := "Cliquez sur un titre de colonne pour trier, puis pour inverser le tri."
	if operation=="reunir":
		note = "La flotte sélectionnée conserve son nom et son commandement."
	elif operation=="separer":
		note = "Le convoi suivra les caps donnés à cette escadre."
	elif filtre=="guides":
		note = "Le suivi concerne les flottes voisines à moins de 40 km."
		if f.sillage:
			note = "Rompez le suivi actuel avant de choisir une autre flotte."
	elif filtre=="transports":
		note = "L’embarquement exige une armée à proximité et une flotte à l’arrêt."
	elif filtre=="escortes":
		note = "Ces escadres ont des navires capables de patrouiller."
	v.mot(Vector2(814,807-retrait),note,15,IVOIRE,v.gras,true)
	var precision := "Places libres sur le total   ·   Distances depuis l’escadre sélectionnée."
	if operation:
		precision = "Les flûtes sans troupes peuvent ravitailler leur escorte à moins de 12 km."
	elif f.sillage:
		precision = "Un nouvel ordre de cap rompt le suivi."
	v.mot(Vector2(814,834-retrait),precision,15,PALE,v.texte,true)

func chantier(v):
	var j = v.jeu
	cadre(v,Rect2(475,438,646,437))
	v.mot(Vector2(503,481),"Chantier de "+j.villes[arsenal.port].nom,25,IVOIRE,v.titre)
	v.bouton(Rect2(967,453,134,38),"mer:annuler","Fermer  ·  Échap",false,14)
	v.mot(Vector2(504,517),"Trésor   ·   "+v.entier(j.campagne.or)+" or",16,SABLE,v.gras)
	for q in j.campagne.chantiers:
		if q.ville==arsenal.port:
			v.mot(Vector2(798,672),"%s en construction  ·  %d j restants"%[q.nom,q.jours],21,PALE,v.titre,true)
			return
	if arsenal.tarifs.is_empty():
		v.mot(Vector2(798,672),"Le chantier est indisponible.",20,PALE,v.titre,true)
		return
	var y := 539
	for s in arsenal.tarifs:
		v.boite(Rect2(498,y,600,57),ENCRE,TRAIT)
		v.mot(Vector2(514,y+24),s.nom,17,IVOIRE,v.gras)
		if s.refus:
			var motif: String = "Dépôt hors de portée" if s.refus.contains("aucun hub") else s.refus
			v.mot(Vector2(514,y+45),court(v,motif,555),15,PALE)
		else:
			v.mot(Vector2(514,y+45),"%d jours   ·   %s"%[s.jours,s.besoin],15,PALE)
			v.bouton(Rect2(884,y+8,201,41),"mer:construire:"+s.id,"Commander  ·  %d or"%s.cout)
		y+=63

# Registre en lecture seule. Un clic transmet une demande d’aperçu,
# jamais une commande de navigation ni un changement de mode.
func page_escales(v,f: Dictionary):
	var r := Rect2(475,166,672,709)
	v.ecrin(r)
	v.icone("marine",Vector2(519,202),32)
	v.mot(Vector2(551,211),"Escales du royaume",26,IVOIRE,v.titre)
	v.bouton(Rect2(988,186,136,37),"mer:annuler","Fermer  ·  E",false,15)
	var mode := "Cabotage" if f.mode=="cote" else "Haute mer"
	v.mot(Vector2(499,251),"%s   ·   %s   ·   %d ports possibles"%[court(v,f.nom,246),mode,ports.size()],16,TURQUOISE,v.gras)
	v.draw_line(Vector2(499,268),Vector2(1123,268),TRAIT)
	v.mot(Vector2(503,296),"PORT",13,SABLE,v.gras)
	for o in [["cote","CABOTAGE",732],["large","HAUTE MER",864]]:
		v.mot(Vector2(o[2],296),o[1],13,TURQUOISE if f.mode==o[0] else PALE,v.gras,true)
	v.mot(Vector2(1028,296),"MARGE D’EAU",13,SABLE,v.gras,true)
	for index in range(feuillet*7,mini(ports.size(),(feuillet+1)*7)):
		var p: Dictionary=ports[index]
		var y := 307+59*(index%7)
		var ligne_port := Rect2(495,y,632,54)
		var cle: String="mer:port:"+p.id
		var dispo: bool=p[f.mode]!=null
		if dispo and v.jeu.survol==cle:
			v.boite(ligne_port,Color("2c4950"),SABLE,4)
		elif index%2==feuillet%2:
			v.boite(ligne_port,Color("16313b"),Color.TRANSPARENT,3)
		v.mot(Vector2(505,y+33),v.jeu.armees.court(v,p.nom,153,17,v.titre),17,IVOIRE,v.titre)
		for m in ["cote","large"]:
			var x := 732 if m=="cote" else 864
			var a=p[m]
			if a==null:
				v.mot(Vector2(x,y+32),"—",15,PALE,v.texte,true)
				continue
			v.mot(Vector2(x,y+23),("%.1f j"%a.jours).replace(".",","),17,TURQUOISE if f.mode==m else IVOIRE,v.gras,true)
			v.mot(Vector2(x,y+43),"%.0f km"%a.km,14,PALE,v.texte,true)
		if dispo:
			var marge: float=f.eau-p[f.mode].jours
			v.mot(Vector2(1028,y+33),("%+.1f j"%marge).replace(".",","),16,Color("ff9777") if marge<0 else TURQUOISE,v.gras,true)
			v.mot(Vector2(1112,y+34),"›",24,SABLE,v.titre,true)
			v.zone(ligne_port,cle)
		else:
			v.mot(Vector2(1028,y+33),"Indisponible",14,PALE,v.texte,true)
	if not ports:
		v.mot(Vector2(811,503),"Aucun autre port de la Couronne en vue.",18,PALE,v.titre,true)
	v.draw_line(Vector2(499,724),Vector2(1123,724),TRAIT)
	v.mot(Vector2(503,753),"Durées estimées à l’allure actuelle, hors manœuvres au port.",15,PALE)
	v.mot(Vector2(503,779),"Marge d’eau du mode actif sans ravitaillement. La côte peut la renouveler.",15,PALE)
	v.mot(Vector2(503,830),"Choisir un port prépare le cap.",16,SABLE,v.gras)
	if ports.size()>7:
		v.mot(Vector2(1020,831),"%d / %d"%[feuillet+1,ceili(ports.size()/7.)],16,IVOIRE,v.gras,true)
		v.bouton(Rect2(914,805,60,40),"mer:avant","‹",false,21)
		v.bouton(Rect2(1065,805,60,40),"mer:apres","›",false,21)
