extends Node2D

const Carte = preload("res://terrain.gd")
const Pont = preload("res://liaison.gd")
const Vue = preload("res://etat_major.gd")
var terrain := Carte.new()
var pont := Pont.new()
var vue := Vue.new()
var campagne := {}
var villes := {}
var troupes := {}
var mouvements := {}
var choix := 0
var vitesse := 0
var reprise := 1
var compteur := 0.0
var temps := 0.0
var projet := {}
var suivi := false
var survol := ""
var glisse := false
var aide := false
var avis := ""
var fin_avis := 0.0
var journal := []
var essai
var marche := false
var page := 0
const POINT := "user://essai-1607-v1.json"

func _ready():
	add_child(terrain)
	add_child(vue)
	vue.jeu = self
	reception({"type":"atlas"},JSON.parse_string(FileAccess.get_file_as_string("res://atlas/depart.json")),0.0)
	pont.incident.connect(func(msg): vitesse=0; annoncer(msg,3600))
	pont.arrivee.connect(reception)
	pont.ouvrir(POINT)
	if "--controle" in OS.get_cmdline_user_args() or "--mesure" in OS.get_cmdline_user_args():
		essai = load("res://controle.gd").new()
		add_child(essai)
		essai.commencer(self)

func _exit_tree():
	pont.fermer()

func annoncer(msg: String, duree:=3.5):
	avis = msg
	fin_avis = temps+duree

func reception(cmd: Dictionary, r: Dictionary, ms: float):
	if cmd.type in ["secteur","sonde"]:
		terrain.recevoir(r)
		return
	if r.has("partie"):
		var etape := {"schema":1,"partie":r.partie,"centre":[terrain.centre.x,terrain.centre.y],
			"zoom":terrain.zoom,"choix":choix,"journal":journal}
		var f := FileAccess.open(POINT+".tmp",FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(etape,"",true,true))
			f.close()
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(POINT+".tmp"),ProjectSettings.globalize_path(POINT))==OK:
				annoncer("Point de reprise enregistré   ·   "+campagne.date)
				return
		annoncer("Écriture du point de reprise impossible")
		return
	if r.has("refus"):
		annoncer(r.refus)
		return
	if r.has("prevu"):
		if choix == int(r.prevu.id) and vitesse==0:
			projet = r.prevu
		return
	if r.has("lieux"):
		villes.clear()
		for n in r.lieux:
			villes[n.id] = n
		choix = int(r.chefs[0])
		marche = false
		terrain.calcul = false
		terrain.delai = 0.0
		avis = ""
		troupes.clear()
		compteur = 0
		projet.clear()
		suivi = false
		journal.clear()
		if cmd.type == "charger":
			terrain.situer(cmd.etape.centre,cmd.etape.zoom)
			choix=int(cmd.etape.choix)
			journal=cmd.etape.journal
			annoncer("Point de reprise chargé   ·   "+r.date)
		if cmd.type == "reprise":
			terrain.situer([0,0],3)
			annoncer("Retour au 1er mars 1607")
	var delta_jour: float = r.jour - campagne.get("jour",r.jour)
	campagne.merge(r,true)
	terrain.vision(r.vision)
	var nouvelles := {}
	for u in r.unites:
		if not u.get("commandable",false):
			continue
		var id := int(u.id)
		var ancien: Dictionary = troupes.get(id,{})
		if not ancien.is_empty() and ancien.vers!="" and u.route.is_empty() and ancien.route.size()>0:
			var lieu: String = villes[u.lieu].nom if villes.has(u.lieu) else "en chemin"
			annoncer(u.nom + (" à " if u.lieu==ancien.vers else " arrêté · ")+lieu+"   ·   "+r.date,6)
			journal.append({"jour":r.jour,"arrivee":u.lieu,"id":id,"km":u.km,"hommes":u.hommes})
			vitesse = 0
		if vitesse>0 and delta_jour>0 and u.route.size()>0 and not ancien.is_empty():
			mouvements[id] = {"de":position_dessinee(ancien),"instant":temps,
				"duree":minf(.30,delta_jour*campagne.secondesParJour/vitesse)}
		else:
			mouvements.erase(id)
		nouvelles[id] = u
	troupes = nouvelles
	if cmd.type=="marche" or cmd.type=="signer":
		marche = true
		page = 0
	if r.has("ordre"):
		journal.append({"jour":r.jour,"ordre":r.ordre,"ms":ms})
		annoncer(troupes[int(r.ordre.id)].nom+" vers "+villes[r.ordre.vers].nom+"   ·   Espace pour démarrer")
	if r.arret:
		vitesse=0
		annoncer("Fin de l’essai   ·   R pour reprendre au 1er mars",3600)
	centrer_suivi()

# Interpoler les deux derniers relevés connus, sans jamais dépasser le dernier.
# Le voile, les sauvegardes et les ordres utilisent la position de simulation.
func position_dessinee(u: Dictionary) -> Vector2:
	var position_reelle := Carte.vec(u.p)
	var m: Dictionary = mouvements.get(int(u.get("id",-1)),{})
	if not vitesse or m.is_empty():
		return position_reelle
	var t := clampf((temps-m.instant)/m.duree,0.0,1.0)
	return Vector2(m.de).lerp(position_reelle,t)

func centrer_suivi():
	if suivi and troupes.has(choix):
		var position_voulue := position_dessinee(troupes[choix])
		if terrain.centre!=position_voulue:
			terrain.centre = position_voulue
			terrain.ajuster()

func rythme(n: int):
	if not pont.pret or campagne.arret or aide or marche:
		return
	if n > 0:
		projet.clear()
		reprise = n
	vitesse = n

func selection(id: int, recentrer: bool):
	if not troupes.has(id):
		return
	projet.clear()
	choix = id
	suivi = false
	if recentrer:
		terrain.situer(troupes[id].p,maxf(3.0,terrain.zoom))

func proposer(id: String):
	if not pont.pret or campagne.arret or not troupes.has(choix):
		return
	rythme(0)
	projet.clear()
	pont.ajouter({"type":"apercu","id":choix,"vers":id})

func confirmer():
	if projet.is_empty() or not pont.pret:
		return
	pont.ajouter({"type":"ordre","id":choix,"vers":projet.vers})
	projet = {}

func action(cle: String):
	match cle:
		"sauver":
			if pont.pret and not campagne.arret:
				vitesse=0
				pont.ajouter({"type":"sauver"})
		"charger":
			vitesse = 0
			if not FileAccess.file_exists(POINT):
				annoncer("Aucun point de reprise   ·   F5 pour en créer un")
				return
			var etape = JSON.parse_string(FileAccess.get_file_as_string(POINT))
			if (etape is Dictionary and etape.get("schema")==1 and etape.get("partie") is String
				and etape.get("centre") is Array and etape.centre.size()==2 and etape.get("journal") is Array
				and etape.get("choix") in campagne.chefs and etape.get("zoom",0)>=.38 and etape.zoom<=64):
				var empreinte: String = etape.partie.sha256_text()
				etape.erase("partie")
				pont.ajouter({"type":"charger","empreinte":empreinte,"etape":etape})
			else:
				annoncer("Point de reprise invalide")
		"compagnies":
			if pont.pret and not campagne.arret:
				vitesse = 0
				projet.clear()
				pont.ajouter({"type":"marche","id":choix})
		"fermer": marche=false
		"avant": page-=1
		"apres": page+=1
		"aide":
			vitesse = 0
			aide = not aide
		"reprise":
			vitesse = 0
			aide = false
			pont.ajouter({"type":"reprise"})
		"europe":
			suivi = false
			terrain.situer([0,0],0.38)
		"paris","rouen","lyon":
			suivi = false
			terrain.situer(villes[cle].p,3.0)
		"suivre":
			suivi = not suivi
			if suivi and troupes.has(choix):
				terrain.situer(troupes[choix].p,maxf(3,terrain.zoom))
		"plus","moins":
			terrain.pointer(Carte.MILIEU,1.45 if cle=="plus" else 1.0/1.45)
		"pluie":
			pont.ajouter({"type":"pluie","active":campagne.meteo.is_empty()})
		"pause":
			rythme(reprise if vitesse==0 else 0)
		"valider":
			confirmer()
		"annuler":
			projet.clear()
		"marche":
			if troupes.has(choix):
				var unite: Dictionary = troupes[choix]
				proposer("paris" if choix==int(campagne.chefs[1]) or unite.lieu=="rouen" else "rouen")
		_:
			if cle.begins_with("b:") and pont.libre():
				pont.ajouter({"type":"signer","id":choix,"bande":cle.substr(2).to_int()})
			if cle.begins_with("v"):
				rythme(cle.substr(1).to_int())
			if cle.begins_with("a:"):
				selection(cle.substr(2).to_int(),true)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if marche:
			if event.keycode==KEY_ESCAPE:
				action("fermer")
			return
		if aide:
			if event.keycode in [KEY_ESCAPE,KEY_F1,KEY_ENTER]:
				action("aide")
			return
		match event.keycode:
			KEY_ESCAPE: projet.clear(); suivi=false
			KEY_ENTER,KEY_KP_ENTER: confirmer()
			KEY_SPACE: action("pause")
			KEY_A: action("europe")
			KEY_P: action("paris")
			KEY_L: action("lyon")
			KEY_O: action("rouen")
			KEY_F: action("suivre")
			KEY_R: action("reprise")
			KEY_F1: action("aide")
			KEY_F5: action("sauver")
			KEY_F9: action("charger")
			KEY_C: action("compagnies")
			KEY_1: rythme(1)
			KEY_2: rythme(4)
			KEY_3: rythme(10)
			KEY_PLUS,KEY_KP_ADD: action("plus")
			KEY_MINUS,KEY_KP_SUBTRACT: action("moins")
	if event is InputEventMouseMotion:
		if glisse:
			suivi = false
			terrain.centre -= event.relative/terrain.zoom
			terrain.ajuster()
		survol = vue.cible(event.position)
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_MIDDLE:
				glisse = false
			return
		var pos: Vector2 = event.position
		var cle: String = vue.cible(pos)
		if marche:
			if (cle in ["fermer","avant","apres"] or cle.begins_with("b:")) and event.button_index==MOUSE_BUTTON_LEFT:
				action(cle)
			return
		if aide:
			if cle == "aide" and event.button_index==MOUSE_BUTTON_LEFT:
				action("aide")
			return
		if cle!="":
			if event.button_index==MOUSE_BUTTON_LEFT:
				action(cle)
			return
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				glisse = true
				terrain.cible = terrain.zoom
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				suivi = false
				terrain.pointer(pos,pow(1.25,event.factor*(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)))
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:
				for id in troupes:
					if event.button_index==MOUSE_BUTTON_LEFT and vue.fanion(troupes[id]).distance_to(pos)<30:
						selection(id,false)
						return
				var lieu := ""
				var distance := 33.0
				for n in villes.values():
					var d := terrain.ecran(n.p).distance_to(pos)
					if d < distance:
						lieu = n.id
						distance = d
				if lieu!="":
					if event.double_click and event.button_index==MOUSE_BUTTON_LEFT:
						suivi=false
						terrain.situer(villes[lieu].p,maxf(3.0,terrain.zoom))
					elif event.button_index==MOUSE_BUTTON_RIGHT:
						proposer(lieu)
					else:
						annoncer(villes[lieu].nom+"   ·   Clic droit pour préparer une marche")
				else:
					projet.clear()

func _process(dt):
	temps += dt
	terrain.avancer(dt)
	pont.lire()
	if vitesse>0 and pont.pret:
		compteur += minf(dt,0.1)*vitesse*64.0/campagne.secondesParJour
		if compteur>=1 and pont.libre():
			var n := mini(4,int(compteur))
			compteur -= n
			pont.ajouter({"type":"pas","n":n})
	if not vitesse:
		mouvements.clear()
	centrer_suivi()
	terrain.requetes(pont,dt,suivi)
	vue.queue_redraw()
