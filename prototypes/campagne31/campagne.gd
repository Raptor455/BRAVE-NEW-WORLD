extends Node2D

const Calendrier = preload("res://calendrier.gd")
const Carte = preload("res://terrain.gd")
const Pont = preload("res://liaison.gd")
const Vue = preload("res://carte160.gd")
var terrain := Carte.new()
var session := preload("res://session.gd").new()
var cartes := preload("res://cartographe.gd").new()
var pont := Pont.new()
var vue := Vue.new()
var buts := preload("res://buts.gd").new()
var depart := preload("res://depart.gd").new()
var bureaux := preload("res://registres.gd").new()
var couronnes := preload("res://couronnes.gd").new()
var atlas := preload("res://atlas.gd").new()
var marine := preload("res://marine.gd").new()
var armees := preload("res://armees.gd").new()
var bataille := preload("res://bataille.gd").new()
var conseil := preload("res://conseil.gd").new()
var campagne := {}
var registre := preload("res://registre.gd").new()
var courbes := false
var villes := {}
var troupes := {}
var mouvements := {}
var choix := 0
var vitesse := 0
var reprise := 1
var compteur := 0.0
var temps := 0.0
var projet := {}
var numero := 0
var avertissement := false
var suivi := false
var survol := ""
var glisse := false
var livre := preload("res://livre.gd").new()
var aide := false
var fiche := false
var revue := preload("res://revue.gd").new()
var avis := ""
var fin_avis := 0.0
var journal := []
var essai
var marche := false
var coop := {}
var dernier_releve := 0.0
var partenaire := false
const POINT := "user://essai-1607-v1.json"

func _ready():
	# Pendant le décodage du relief, le processus de simulation prépare 1607.
	# La première lecture attend que l'atlas et les fenêtres soient prêts.
	pont.incident.connect(incident_simulation)
	pont.arrivee.connect(reception)
	pont.ouvrir(POINT)
	add_child(terrain)
	if not terrain.geo.disponibles:
		pont.fermer()
		set_process(false)
		set_process_input(false)
		var erreur := Label.new()
		erreur.text="La carte de 1607 manque à cette copie.\n\nExtrayez l’édition complète avec son dossier Campagne.\nDepuis les sources, préparez les données avec node outils/geographie.cjs."
		erreur.position=Vector2(175,320)
		erreur.add_theme_font_size_override("font_size",25)
		add_child(erreur)
		return
	cartes.init(terrain)
	add_child(vue)
	vue.jeu = self
	atlas.jeu=self
	add_child(atlas)
	conseil.jeu = self
	add_child(conseil)
	bataille.jeu = self
	add_child(bataille)
	for menu in [buts,depart,bureaux,couronnes]:
		menu.jeu=self
		add_child(menu)
	reception({"type":"atlas"},JSON.parse_string(FileAccess.get_file_as_string("res://atlas/depart.json")),0.0)
	if pont.processus.is_empty():
		incident_simulation("Simulation indisponible")
	var banc := ["--v55","--v50","--cadences","--complet","--duo","--geographie","--controle","--mesure","--saison","--annee","--couronnes"]
	if banc.any(func(k):return k in OS.get_cmdline_user_args()):
		essai = load("res://controle.gd").new()
		add_child(essai)
		essai.commencer(self)

func incident_simulation(msg: String):
	vitesse=0
	compteur=0
	registre.reinitialiser()
	annuler()
	annoncer(msg,3600)

func _exit_tree():
	pont.fermer()

func annoncer(msg: String, duree:=3.5):
	avis = msg
	fin_avis = temps+duree

func reception(cmd: Dictionary, r: Dictionary, ms: float):
	Calendrier.appliquer(r)
	if session.recevoir(self,cmd,r):
		return
	if cmd.type in ["depart","guide"]:
		depart.recevoir(cmd,r)
		if r.get("depart",{}).get("creation",false):
			depart.visible=false
			bureaux.ouvrir("creation")
			return
	if cmd.type=="couronnes120":
		couronnes.recevoir(r)
		if not r.has("unites"):
			return
	if cmd.type=="registres":
		bureaux.recevoir(r)
		if r.get("registres",{}).get("nouvelle",false):
			depart.fermer()
		if r.has("bataille"):
			bureaux.visible=false
		elif not r.has("unites"):
			return
	if r.has("identique"):
		return
	if r.has("coop"):
		coop=r.coop
		partenaire=coop.poste=="invite"
		if not projet.is_empty() and r.jour!=projet.jour:
			annuler()
			annoncer("L’horloge a avancé. Préparez le trajet en pause.")
	if bataille.recevoir(cmd,r):
		couronnes.fermer160()
		atlas.visible=false
		fiche=false
		return
	marine.recevoir(self,cmd,r)
	armees.recevoir(self,cmd,r)
	if r.has("pontsCoupes") and r.pontsCoupes!=terrain.paysage.coupes:
		terrain.paysage.coupes=r.pontsCoupes
		terrain.paysage.queue_redraw()
	if r.has("voile"):
		terrain.geo.decouvrir(r.voile)
		terrain.invalider_relief()
	if r.has("decouvertes"):
		campagne.lieux=r.decouvertes
		villes.clear()
		for n in r.decouvertes:
			villes[n.id]=n
	if r.has("proprietaires"):
		if terrain.geo.proprietaires!=r.proprietaires:
			terrain.invalider_relief()
		terrain.geo.frontieres(r.proprietaires)
		terrain.paysage.camera(true)
	if r.has("refus"):
		annoncer(r.refus)
		return
	if r.has("prevu"):
		if choix == int(r.prevu.id) and vitesse==0 and cmd.get("numero",numero)==numero and not (aide or marche or conseil.visible):
			projet = r.prevu
			vue.pilote.cible_route=projet.get("localite","")
		return
	if r.has("lieux"):
		fiche=false
		mouvements.clear()
		vue.page_arm=0
		terrain.cible=terrain.zoom
		vitesse=0
		survol=""
		campagne.clear()
		cartes.effacer()
		vue.bourgs.etapes=false
		villes.clear()
		for n in r.lieux:
			villes[n.id] = n
		choix = int(r.chefs[0]) if r.chefs.size() else 0
		marche = false
		if cmd.type!="importer":
			avis = ""
			fin_avis=0.0
		troupes.clear()
		compteur = 0
		annuler()
		suivi = false
		journal.clear()
		registre.reinitialiser()
		registre.depeches.restaurer(cmd.get("etape",{}))
		if cmd.type == "charger":
			terrain.situer(cmd.etape.centre,cmd.etape.zoom)
			choix=int(cmd.etape.choix)
			journal=cmd.etape.journal
			if not session.secours_utilise:
				annoncer("Point de reprise chargé   ·   "+r.date)
		if cmd.type in ["depart","reprise","importer","registres","init"]:
			var id_centre: String=r.get("depart",{}).get("centre","quebec" if r.get("quebec",false) else "")
			if id_centre.is_empty():
				for lieu in r.lieux:
					if lieu.capitale and lieu.pays==r.pays:
						id_centre=lieu.id
						break
			if id_centre=="quebec" and r.has("guide"):
				choix=int(r.guide.chef)
			if villes.has(id_centre):
				terrain.situer(villes[id_centre].p,3)
			else:
				for u in r.unites:
					if int(u.get("id",-1))==choix:
						terrain.situer(u.p,3)
			if cmd.type!="importer" and not (cmd.type=="init" and r.pays=="fra"):
				annoncer(r.get("nation","")+"   ·   "+r.date+("   ·   Guide F6" if r.get("quebec",false) else ""))
	var delta_jour: float = r.jour - campagne.get("jour",r.jour)
	if couronnes.visible and (r.has("ordre") or r.has("halte") or (cmd.type=="pas" and vitesse==0)):
		couronnes.lateral.actualiser=true
	if cmd.type=="pas" and delta_jour>0 and not r.has("lieux"):
		registre.depeches.relever(self,r)
	campagne.merge(r,true)
	vue.pilote.places.reception(self,r)
	vue.pilote.missions.reception(self,r)
	if cmd.type not in ["depart","guide"]:
		depart.recevoir(cmd,r)
	buts.recevoir(cmd,r)
	if r.has("proprietaires"):
		for n in villes.values():
			if n.has("i") and n.i<r.proprietaires.size():
				n.pays=r.proprietaires[int(n.i)]
	terrain.vision(r.vision)
	var nouvelles := {}
	for u in r.unites:
		if not u.get("commandable",false):
			continue
		var id := int(u.id)
		var ancien: Dictionary = troupes.get(id,{})
		if not ancien.is_empty() and u.route.is_empty() and ancien.route.size()>0 and not r.has("halte") and cmd.type!="mission200" and not campagne.get("missions200",{}).has(str(id)):
			var lieu: String = villes[u.lieu].nom if villes.has(u.lieu) else "en chemin"
			annoncer(u.nom + (" à " if u.lieu==ancien.vers else " arrêté · ")+lieu+"   ·   "+r.date,6)
			journal.append({"jour":r.jour,"arrivee":u.lieu,"id":id,"nom":u.nom,"position":u.p,
				"nature":"Arrivée" if u.lieu==ancien.vers else "Arrêt","km":u.km,"hommes":u.hommes})
			vitesse = 0
		if vitesse>0 and delta_jour>0 and u.route.size()>0 and not ancien.is_empty():
			mouvements[id] = {"de":position_dessinee(ancien),"instant":temps,
				"duree":minf(.30,delta_jour*campagne.secondesParJour/vitesse)}
		else:
			mouvements.erase(id)
		nouvelles[id] = u
	troupes = nouvelles
	if cmd.type=="guide" and cmd.get("action")=="choisir" and r.has("guide"):
		selection(int(r.guide.chef),true)
	if cmd.type=="registres" and r.has("registres"):
		var id_chef := int(r.registres.get("chef",0))
		if troupes.has(id_chef):
			selection(id_chef,r.registres.get("nouvelle",false))
		if r.registres.has("situer"):
			var position_cible: Vector2=terrain.geo.nord(Carte.vec(r.registres.situer))
			terrain.situer(position_cible,3)
	if not troupes.has(choix):
		fiche=false
		choix = int(troupes.keys()[0]) if not troupes.is_empty() else 0
		annuler()
		suivi = false
	if r.has("halte"):
		var halte: Dictionary=troupes.get(int(r.halte),{})
		if not halte.is_empty():
			journal.append({"jour":r.jour,"id":r.halte,"nom":halte.nom,"position":halte.p,"nature":"Halte","hommes":halte.hommes})
		vitesse=0
		annoncer("Halte ordonnée   ·   "+r.date)
	if r.has("ordre"):
		journal.append({"jour":r.jour,"nom":troupes[int(r.ordre.id)].nom,"ordre":r.ordre,"ms":ms})
		annoncer(troupes[int(r.ordre.id)].nom+"   ·   "+r.ordre.get("nom","En campagne")+("   ·   Horloge de l’hôte" if partenaire else "   ·   Espace pour démarrer"))
	if registre.ouvert and (r.has("ordre") or r.has("halte") or cmd.type=="pas"):
		registre.actualiser(self)
	if r.arret:
		vitesse=0
		if coop.get("fin",false):
			annoncer("Partenaire déconnecté"+("" if partenaire else "   ·   F5 pour conserver la partie"),3600)
		elif coop.get("occupe",false):
			annoncer("L’hôte conduit la bataille.",5)
		else:
			annoncer("Campagne suspendue",5)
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
	if not pont.pret or campagne.arret or aide or marche or conseil.visible or partenaire or bureaux.visible or depart.visible or buts.visible:
		return
	if vitesse>0 and n==0 and couronnes.visible:
		couronnes.lateral.actualiser=true
	if n > 0:
		annuler()
		reprise = n
	vitesse = n

func selection(id: int, recentrer: bool):
	if not troupes.has(id):
		return
	cartes.effacer()
	annuler()
	choix = id
	suivi = false
	if recentrer:
		terrain.situer(troupes[id].p,maxf(3.0,terrain.zoom))

func proposer(id: String, point=null, via:="", localite:=""):
	if not pont.pret or campagne.arret or not troupes.has(choix):
		return
	rythme(0)
	cartes.effacer()
	annuler()
	pont.ajouter({"type":"apercu","id":choix,"vers":id,"point":point,"zoom":terrain.zoom,"via":via,"numero":numero,"localite":localite})

func annuler():
	vue.pilote.cible_route=""
	numero+=1
	projet={}
	avertissement=false

func autre():
	if not projet.has("comparaison"):
		return
	var proposition: Dictionary = projet.comparaison
	projet.erase("comparaison")
	proposition.comparaison=projet
	projet=proposition
	avertissement=false

func changer_allure():
	if projet.get("inverse",{}).is_empty():
		return
	for plan in [projet,projet.get("comparaison",{})]:
		if plan.get("inverse",{}).is_empty():
			continue
		var autre_allure: Dictionary=plan.inverse
		var avant := {}
		for k in autre_allure:
			avant[k]=plan[k]
		plan.merge(autre_allure,true)
		plan.inverse=avant
	avertissement=false

func confirmer():
	if projet.is_empty() or not pont.pret:
		return
	if projet.get("autorisation")!=null and not avertissement:
		avertissement=true
		return
	var ordre := {"type":"ordre","id":choix,"vers":projet.vers}
	for cle in ["via","point","zoom","autorisation","jour","allure","localite"]:
		if projet.has(cle):
			ordre[cle]=projet[cle]
	pont.ajouter(ordre)
	annuler()

func action(cle: String):
	if cle.begins_with("m200:"):
		vue.pilote.missions.agir(self,vue.pilote,cle.substr(5))
		return
	if cle.begins_with("p180:"):
		vue.pilote.action(self,cle.substr(5))
		return
	if cle in ["couronnes","bureaux","major160","recruter160","chercher","mesurer","paris","rouen","lyon","europe","atlas","marine","etapes"]:
		vue.pilote.choix=""
		vue.pilote.missions.ouvert=false
	if cle=="depeches160":
		registre.ouvrir(self)
		registre.depeches.actif=true
		registre.depeches.page=0
		return
	if cle in ["major160","ville160","recruter160","tresor160","marches160"]:
		if pont.pret and coop.is_empty() and not campagne.arret and not campagne.get("capitaine",false) and not marine.active:
			var ville: String=cartes.examen.get("id","")
			if cle=="recruter160":
				couronnes.ouvrir(-3)
			elif cle=="ville160":
				couronnes.ouvrir(112,ville)
			else:
				couronnes.ouvrir({"major160":-1,"tresor160":111,"marches160":114}[cle])
		return
	if cle=="couronnes":
		if pont.pret and coop.is_empty() and not campagne.arret and not campagne.get("capitaine",false) and not marine.active:
			couronnes.ouvrir()
		return
	if cle in ["suivre_convoi","suivre_poste"] and coop.is_empty() and not marine.active:
		bureaux.ouvrir("atlantique" if cle=="suivre_convoi" else "lieux")
		return
	if cle in ["buts","depart","bureaux","guide"]:
		if not pont.pret or not coop.is_empty() or marche or marine.active:
			return
		vitesse=0
		glisse=false
		if cle=="buts" and not campagne.get("capitaine",false):
			buts.ouvrir()
		elif cle=="depart":
			depart.ouvrir()
		elif cle=="guide" and campagne.get("quebec",false):
			depart.suivre()
		elif cle=="bureaux" and not campagne.arret:
			bureaux.ouvrir()
		return
	if campagne.get("capitaine",false) and cle in ["grain","marchand","conseil","atelier","compagnies"]:
		bureaux.ouvrir("maison" if cle=="conseil" else "carriere" if cle=="atelier" else "camp" if cle in ["grain","marchand"] else "missions")
		return
	if cle=="relancer":
		if pont.processus.is_empty() and OS.get_environment("BNW_COOP").is_empty():
			annuler()
			avis=""
			fin_avis=0
			pont.ouvrir(POINT)
		return
	if not pont.pret and cle in ["charger","reprise","pluie","halte","batailles","gestion","compagnies","atelier","marine"]:
		return
	if not coop.is_empty():
		if cle in ["batailles","reprise","charger","marine"] or (partenaire and cle in ["sauver","compagnies","atelier","conseil","grain","marchand","pluie","pause"]):
			annoncer("Commande indisponible sur ce poste en coopération")
			return
	if cartes.action(self,cle) or armees.action(self,cle) or marine.action(self,cle):
		return
	match cle:
		"etapes":
			if not marine.active and troupes.has(choix):
				vue.bourgs.etapes=not vue.bourgs.etapes
				cartes.effacer()
			else:
				annoncer("Choisissez une armée terrestre pour comparer les étapes.")
		"journal": registre.ouvrir(self)
		"courbes":
			courbes=not courbes
			terrain.geo.mat.set_shader_parameter("courbes",courbes)
			terrain.invalider_relief()
		"atlas":
			if pont.pret and not campagne.arret:
				atlas.ouvrir()
		"fiche":
			if pont.pret and troupes.has(choix) and not campagne.arret and not marine.active:
				rythme(0)
				glisse=false
				annuler()
				cartes.effacer()
				revue.ouvrir()
				fiche=true
		"gestion": session.ouvrir(self)
		"batailles": bataille.ouvrir()
		"liste": vue.page_arm += 1
		"grain","marchand":
			if pont.pret and not campagne.arret and not marine.active:
				var lieu: String=cartes.examen.get("id","") if cle=="marchand" else "*"
				if lieu.is_empty():
					return
				vitesse=0
				glisse=false
				annuler()
				cartes.effacer()
				conseil.ouvrir(lieu)
		"conseil":
			if pont.pret and not campagne.arret:
				vitesse = 0
				glisse = false
				annuler()
				conseil.ouvrir()
		"sauver":
			if pont.pret and (not campagne.arret or coop.get("fin",false)):
				vitesse=0
				pont.ajouter({"type":"sauver"})
		"charger": session.charger(self)
		"aide":
			vitesse = 0
			aide = not aide
			livre.touches=false
			glisse=false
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
		"variante": autre()
		"allure_prevue": changer_allure()
		"halte":
			vitesse=0
			annuler()
			pont.ajouter({"type":"halte","id":choix})
		"valider":
			confirmer()
		"annuler":
			annuler()
		"marche":
			if troupes.has(choix):
				var unite: Dictionary = troupes[choix]
				proposer("paris" if choix!=int(campagne.chefs[0]) or unite.lieu=="rouen" else "rouen")
		_:
			if cle.begins_with("v"):
				rythme(cle.substr(1).to_int())
			if cle.begins_with("a:"):
				var deja: bool=choix==cle.substr(2).to_int()
				selection(cle.substr(2).to_int(),true)
				if deja and not couronnes.visible:
					action("major160")

func _input(event):
	if couronnes.visible and couronnes.intercepter(event):
		return
	if bureaux.visible:
		bureaux.entree(event)
		return
	if depart.visible:
		depart.entree(event)
		return
	if buts.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and not (registre.ouvert or atlas.visible or fiche or session.ouverte or conseil.visible or aide or marche or bataille.visible or marine.active):
		if event.keycode==KEY_F10:
			action("major160")
			return
		if event.keycode==KEY_F8:
			action("couronnes")
			return
		if event.keycode in [KEY_F3,KEY_F4,KEY_F6,KEY_F7]:
			action({KEY_F3:"buts",KEY_F4:"depart",KEY_F6:"guide",KEY_F7:"bureaux"}[event.keycode])
			return
		if event.keycode==KEY_T and campagne.get("capitaine",false):
			action("atelier")
			return
	if registre.ouvert and not bataille.visible:
		registre.entree(self,event)
		return
	if atlas.visible:
		atlas.entree(event)
		return
	if fiche:
		if revue.entree(self,event):
			return
		if event is InputEventKey and event.pressed and event.keycode in [KEY_I,KEY_ESCAPE,KEY_ENTER] and not event.echo:
			fiche=false
		if event is InputEventMouseMotion:
			survol=vue.cible(event.position)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var ordre_fiche: String=vue.cible(event.position)
			if ordre_fiche=="retour_carte":
				fiche=false
			elif ordre_fiche in ["norm","force","camp"] and troupes.has(choix) and not campagne.arret:
				var nature := "camp" if ordre_fiche=="camp" else "allure"
				pont.ajouter({"type":nature,"id":choix,"valeur":ordre_fiche,"jour":campagne.jour})
		return
	if session.ouverte:
		session.entree(self,event)
		return
	if conseil.visible:
		conseil.entree(event)
		return
	if marine.monde.actif and marine.entree(self,event):
		return
	if not aide and not marche and not bataille.visible and cartes.clavier(self,event):
		return
	if not coop.is_empty() and not (aide or marche or bataille.visible) and event is InputEventKey and event.pressed:
		if event.keycode in [KEY_N,KEY_B] or (partenaire and event.keycode==KEY_T):
			annoncer("Commande indisponible en coopération")
			return
	if not aide and not bataille.visible and armees.entree(self,event):
		return
	if not aide and not marche and bataille.gerer(event):
		return
	if coop.is_empty() and not aide and not marche and marine.entree(self,event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if aide:
			if event.keycode==KEY_F7 and livre.chapitre==5 and not livre.touches:
				livre.agir(self,"ouvrir")
			elif event.keycode==KEY_TAB:
				livre.agir(self,"touches")
			elif event.keycode in [KEY_LEFT,KEY_RIGHT]:
				var i := posmod(livre.chapitre+(1 if event.keycode==KEY_RIGHT else -1),livre.TITRES.size())
				livre.agir(self,"chapitre/"+str(i))
			elif event.keycode in [KEY_ESCAPE,KEY_F1,KEY_ENTER]:
				action("aide")
			return
		match event.keycode:
			KEY_ESCAPE:
				if projet.is_empty():
					if vue.pilote.missions.ouvert:
						vue.pilote.missions.ouvert=false
					elif vue.pilote.choix!="":
						vue.pilote.choix=""
					else:
						vue.pilote.administratif=false
				# Invalider aussi une réponse du moteur encore en transit.
				annuler()
				suivi=false
			KEY_W: action("m200:ouvrir")
			KEY_Z: action("p180:mode")
			KEY_ENTER,KEY_KP_ENTER: confirmer()
			KEY_TAB: autre()
			KEY_Q: changer_allure()
			KEY_E: action("etapes")
			KEY_J: action("atlas")
			KEY_U: action("journal")
			KEY_Y:
				action("journal")
				if registre.ouvert:
					registre.depeches.actif=true
					registre.depeches.page=0
			KEY_K: action("courbes")
			KEY_I: action("fiche")
			KEY_H:
				if troupes.has(choix) and not troupes[choix].route.is_empty():
					action("halte")
			KEY_SPACE: action("pause")
			KEY_A: action("europe")
			KEY_P: action("paris")
			KEY_L: action("lyon")
			KEY_O: action("rouen")
			KEY_F: action("suivre")
			KEY_R:
				if coop.is_empty() and pont.pret:
					session.ouvrir(self)
					session.action(self,"reprise")
			KEY_F2: action("gestion")
			KEY_F1: action("aide")
			KEY_F5: action("sauver")
			KEY_F9:
				if coop.is_empty() and pont.pret:
					session.ouvrir(self)
					session.action(self,"charger")
			KEY_C: action("compagnies")
			KEY_G: action("conseil")
			KEY_X: action("grain")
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
		if survol=="" and not glisse:
			var local: String=vue.pilote.cible(terrain,event.position)
			if local!="":
				survol="lieu180:"+local
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_MIDDLE:
				glisse = false
			return
		var pos: Vector2 = event.position
		var cle: String = vue.cible(pos)
		if aide:
			if cle.begins_with("livre:") and event.button_index==MOUSE_BUTTON_LEFT and not event.double_click:
				livre.agir(self,cle.trim_prefix("livre:"))
			elif cle == "aide" and event.button_index==MOUSE_BUTTON_LEFT:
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
				if cartes.mesurer:
					if event.button_index==MOUSE_BUTTON_LEFT:
						cartes.point(pos)
					else:
						cartes.effacer()
					return
				if event.button_index==MOUSE_BUTTON_LEFT:
					var figurine := armees.cible(pos)
					if figurine and troupes.has(figurine):
						selection(figurine,false)
						if not couronnes.visible or not couronnes.etat150.actif:
							action("major160")
						return
				# Au dézoom, une ville invisible peut être plus proche du nom
				# cliqué que la ville affichée. Priorité au symbole dessiné.
				var lieu: String=vue.bourgs.identifier(terrain,pos)
				if lieu.is_empty():
					for id in troupes:
						if event.button_index==MOUSE_BUTTON_LEFT and vue.fanion(troupes[id]).distance_to(pos)<30:
							selection(id,false)
							if not couronnes.visible or not couronnes.etat150.actif:
								action("major160")
							return
					var local: String=vue.pilote.cible(terrain,pos)
					if local!="" and vue.pilote.dispo(self):
						if event.button_index==MOUSE_BUTTON_RIGHT:
							vue.pilote.proposer(self,local)
						else:
							couronnes.fermer160()
							vue.pilote.montrer(self,local,event.double_click)
						return
					var distance := INF
					for n in villes.values():
						var d := terrain.ecran(n.p).distance_to(pos)
						if d < distance and d<maxf(21.0,terrain.zoom*(.55+n.taille*.55)):
							lieu = n.id
							distance = d
				vue.pilote.choix=""
				vue.pilote.missions.ouvert=false
				if lieu!="" and villes.has(lieu):
					if couronnes.visible and event.button_index==MOUSE_BUTTON_LEFT and not event.double_click and villes[lieu].get("pays","")==campagne.pays and not couronnes.attente:
						couronnes.ouvrir(112,lieu)
					elif event.double_click and event.button_index==MOUSE_BUTTON_LEFT:
						suivi=false
						terrain.situer(villes[lieu].p,maxf(3.0,terrain.zoom))
					elif event.button_index==MOUSE_BUTTON_RIGHT:
						proposer(lieu)
					else:
						couronnes.fermer160()
						cartes.examiner(villes[lieu].p,villes[lieu])
				else:
					if event.button_index==MOUSE_BUTTON_LEFT:
						if not couronnes.visible:
							cartes.examiner(terrain.carte(pos))
						annuler()
					else:
						var v := terrain.carte(pos)
						proposer("",[v.x,v.y])

func _process(dt):
	temps += dt
	terrain.avancer(dt)
	pont.lire()
	couronnes.suivre160()
	if buts.visible or depart.visible or bureaux.visible or (couronnes.visible and couronnes.lateral.grand):
		vitesse=0
		vue.queue_redraw()
		return
	if bataille.visible:
		registre.reinitialiser()
		return
	if registre.cible>=0 and campagne.jour>=registre.cible:
		vitesse=0
		if temps>=fin_avis:
			annoncer("Date atteinte   ·   "+campagne.date)
	if vitesse>0 and pont.pret:
		compteur += minf(dt,0.1)*vitesse*64.0/campagne.secondesParJour
		if compteur>=1 and pont.libre():
			var n := mini(4,int(compteur))
			if registre.depeches.pauses.has(true):
				n=mini(n,ceili((floorf(campagne.jour)+1.-campagne.jour)*Calendrier.PAS))
			if registre.cible>=0:
				n=mini(n,ceili((registre.cible-campagne.jour)*Calendrier.PAS))
			compteur -= n
			pont.ajouter({"type":"pas","n":n})
			pont.envoyer()
	if not coop.is_empty() and not coop.fin and pont.libre() and (partenaire or vitesse==0):
		if temps-dernier_releve>=(.2 if partenaire else .6):
			dernier_releve=temps
			pont.ajouter({"type":"actualiser"})
	if not vitesse:
		registre.cible=-1.
		compteur=0
		mouvements.clear()
	centrer_suivi()
	marine.avancer(self)
	vue.queue_redraw()
