extends Node

var jeu
var dossier := OS.get_environment("BNW_MESURES")
var debut := Time.get_ticks_msec()
var fini := false
var erreurs := []

func sauver(nom: String, donnees):
	var f := FileAccess.open(dossier.path_join(nom+".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(donnees,"",true,true))
	f.close()

func photo(nom: String):
	if DisplayServer.get_name()=="headless":
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	var code := im.save_png(dossier.path_join(nom+".png"))
	verifier(code==OK and im.get_size()==Vector2i(1600,900),nom)
	print(nom," ",im.get_size())

func verifier(ok: bool, message: String):
	if not ok:
		erreurs.append(message)
		push_error(message)

func repos():
	while not jeu.pont.libre() and not jeu.pont.processus.is_empty():
		await get_tree().process_frame

func clic(p: Vector2, b: int):
	var entree := InputEventMouseButton.new()
	entree.position = p
	entree.button_index = b
	entree.pressed = true
	jeu._input(entree)
	entree.pressed = false
	jeu._input(entree)

func commander(cmd: Dictionary):
	jeu.pont.ajouter(cmd)
	await repos()

func commencer(partie):
	jeu = partie
	DirAccess.make_dir_recursive_absolute(dossier)
	print("GPU ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_video_adapter_api_version())
	await repos()
	if not jeu.pont.pret:
		print("Échec liaison")
		await photo("incident")
		get_tree().quit(1)
		return
	print("Prêt à ",Time.get_ticks_msec()-debut," ms")
	if "--mesure" in OS.get_cmdline_user_args():
		for i in 3:
			await commander({"type":"reprise"})
			await mesurer(i+1)
	else:
		await controles()
	fini = true
	print("Fin du contrôle ",erreurs)
	get_tree().quit(0 if erreurs.is_empty() else 1)

func _process(_dt):
	if not fini and (Time.get_ticks_msec()-debut>360000 or jeu.pont.processus.is_empty()):
		push_error("Délai dépassé ou perte de la liaison")
		get_tree().quit(2)

func controles():
	var c = jeu.terrain
	var id := int(jeu.campagne.chefs[0])
	var second := int(jeu.campagne.chefs[1])
	var pivot := Vector2(695,417)
	var origine: Vector2 = c.carte(pivot)
	clic(pivot,MOUSE_BUTTON_WHEEL_UP)
	await get_tree().create_timer(0.55).timeout
	verifier(c.zoom>3 and c.carte(pivot).distance_to(origine)*c.zoom<1,"Point sous le curseur")
	var press := InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_MIDDLE
	press.position=Vector2(700,440)
	press.pressed=true
	jeu._input(press)
	var position: Vector2 = c.ecran(jeu.troupes[id].p)
	var glisse := InputEventMouseMotion.new()
	glisse.relative=Vector2(62.5,-48)
	glisse.position=press.position+glisse.relative
	jeu._input(glisse)
	press.pressed=false
	jeu._input(press)
	verifier((c.ecran(jeu.troupes[id].p)-position-glisse.relative).length()<1 and jeu.choix==id,"Glissement conservant la sélection")
	jeu.action("europe")
	await photo("godot-0.38")
	jeu.action("paris")
	await photo("godot-3")
	c.situer([0,0],64.0)
	await photo("godot-64")
	jeu.action("paris")
	clic(Vector2(167,817),MOUSE_BUTTON_LEFT)
	verifier(jeu.choix==second,"Choix de Lesdiguières")
	jeu.action("paris")
	await get_tree().process_frame
	clic(jeu.vue.fanion(jeu.troupes[id]),MOUSE_BUTTON_LEFT)
	verifier(jeu.choix==id,"Sélection de Sully")
	clic(c.ecran(jeu.villes.rouen.p),MOUSE_BUTTON_RIGHT)
	await repos()
	verifier(jeu.projet.get("vers","")=="rouen","Aperçu du trajet")
	await photo("ordre")
	clic(Vector2(610,830),MOUSE_BUTTON_LEFT)
	verifier(jeu.projet.is_empty() and jeu.troupes[id].route.is_empty(),"Annulation sans ordre")
	clic(c.ecran(jeu.villes.rouen.p),MOUSE_BUTTON_RIGHT)
	await repos()
	await get_tree().process_frame
	await get_tree().process_frame
	clic(Vector2(845,835),MOUSE_BUTTON_LEFT)
	await repos()
	verifier(jeu.troupes[id].vers=="rouen","Ordre de Sully")
	await commander({"type":"ordre","id":second,"vers":"paris"})
	verifier(jeu.troupes[second].vers=="paris","Deuxième ordre")
	await commander({"type":"pluie","active":true})
	verifier(jeu.campagne.meteo.size()>0,"Pluie")
	await commander({"type":"pas","n":12})
	c.situer([0,0],32.0)
	await photo("pluie")
	await commander({"type":"pluie","active":false})
	await commander({"type":"pas","n":52})
	c.situer([0,0],3.0)
	await photo("marche")
	jeu.action("suivre")
	while jeu.troupes[id].route.size() and jeu.campagne.jour<15 and not jeu.campagne.arret and jeu.pont.pret:
		await commander({"type":"pas","n":1})
	var a: Dictionary = jeu.troupes[id]
	verifier(a.lieu=="rouen" and a.km==jeu.villes.rouen.km and a.hommes==6548,"Arrivée, coordonnées et effectif")
	verifier(c.ecran(a.p).distance_to(Vector2(800,450))<1 and jeu.suivi,"Suivi de Sully")
	print("Arrivée ",jeu.campagne.jour," ",a)
	jeu.action("rouen")
	await photo("arrivee")
	sauver("ordre-godot",{"journal":jeu.journal,"troupes":jeu.troupes,"jours":jeu.campagne.jour,
		"erreurs":erreurs,"echanges":jeu.pont.mesures})
	jeu.action("reprise")
	await repos()
	verifier(jeu.campagne.jour==0 and jeu.troupes[id].lieu=="paris","Reprise")
	jeu.action("aide")
	clic(c.ecran(jeu.villes.rouen.p),MOUSE_BUTTON_RIGHT)
	verifier(jeu.pont.libre() and jeu.projet.is_empty(),"Aucun ordre sous une fenêtre")
	jeu.action("aide")
	jeu.action("compagnies")
	await repos()
	verifier(jeu.marche and jeu.campagne.offres.size()>0,"Offres de compagnies")
	await photo("compagnies")
	jeu.action("b:"+str(int(jeu.campagne.offres[0].id)))
	await repos()
	verifier(jeu.campagne.commission!=null and jeu.campagne.or<700,"Contrat de 30 jours")
	await photo("contrat")
	jeu.action("fermer")
	await commander({"type":"ordre","id":id,"vers":"rouen"})
	await commander({"type":"pas","n":24})
	var temoin: Dictionary = jeu.troupes[id].duplicate(true)
	var contrat: Dictionary = jeu.campagne.commission.duplicate(true)
	jeu.action("sauver")
	await repos()
	print("Point de reprise enregistré ",FileAccess.file_exists(jeu.POINT))
	jeu.action("reprise")
	await repos()
	jeu.action("charger")
	await repos()
	verifier(jeu.campagne.commission==contrat and jeu.troupes[id]==temoin,"Sauvegarde avec ordre et compagnie")
	print("Relecture du contrat ",jeu.campagne.commission)
	c.situer(jeu.villes.orleans.p,32)
	var debut_carte := Time.get_ticks_msec()
	while c.recents.is_empty() and Time.get_ticks_msec()-debut_carte<18000:
		await get_tree().process_frame
	verifier(not c.recents.is_empty() and c.precision>=30,"Secteur d’Orléans hors atlas")
	await get_tree().create_timer(.4).timeout
	await photo("orleans")
	print("Secteur calculé en ",Time.get_ticks_msec()-debut_carte)
	jeu.action("paris")
	c.situer(jeu.troupes[id].p,64)
	jeu.rythme(1)
	var distance := []
	var depart := Time.get_ticks_msec()
	var dernier: Vector2 = jeu.position_dessinee(jeu.troupes[id])
	while Time.get_ticks_msec()-depart<2500:
		await get_tree().process_frame
		var p: Vector2 = jeu.position_dessinee(jeu.troupes[id])
		distance.append(p.distance_to(dernier)*64.0)
		dernier=p
	jeu.rythme(0)
	var precis: bool = jeu.position_dessinee(jeu.troupes[id])==c.vec(jeu.troupes[id].p)
	var pas := distance.filter(func(v):return v>0.001).size()
	verifier(precis and pas>30,"Marche fluide et pause exacte")
	print("Déplacement ×64 : ",pas," intervalles mobiles, maximum ",distance.max()," px")
	sauver("verification",{"erreurs":erreurs,"contrat":contrat,"point":temoin,"secteurs":c.recents.size(),"distance64":distance,"pause_exacte":precis})

func mesurer(numero: int):
	var gestes = JSON.parse_string(FileAccess.get_file_as_string("res://parcours.json"))
	var c = jeu.terrain
	c.situer([0,0],.38)
	var index := 0
	var pivot := 0.0
	var dernier := Time.get_ticks_usec()
	var t0 := dernier
	var horloge := []
	var journal := []
	var geste := {}
	jeu.pont.mesures.clear()
	while true:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now-t0)*.001
		horloge.append((now-dernier)*.001)
		dernier=now
		pivot=maxf(pivot,c.ecran([0,0]).distance_to(Vector2(800,450)))
		if not geste.is_empty():
			geste.atteint = c.zoom
			if geste.origine!=c.zoom and not geste.has("premier"):
				geste.premier=ms-geste.t
			if c.zoom==geste.zoom and not geste.has("fin"):
				geste.fin=ms-geste.t
		if ms>=60000:
			break
		while index<gestes.size() and ms>=gestes[index][0]:
			var etape: Array = gestes[index]
			index+=1
			if etape[0]==31000:
				jeu.pont.ajouter({"type":"ordre","id":jeu.campagne.chefs[0],"vers":"rouen"})
				jeu.pont.ajouter({"type":"ordre","id":jeu.campagne.chefs[1],"vers":"paris"})
				jeu.pont.ajouter({"type":"pluie","active":true})
			jeu.rythme(int(etape[2]))
			geste={"t":ms,"ms":etape[0],"origine":c.zoom,"zoom":etape[1],"vitesse":etape[2],"jour":jeu.campagne.jour}
			journal.append(geste)
			c.ancre=Vector2(800,450)
			c.cible=etape[1]
	jeu.rythme(0)
	await repos()
	print("Mesure ",numero," ",horloge.size()," images, jour ",jeu.campagne.jour," dérive ",pivot)
	verifier(jeu.campagne.jour>0 and pivot<1 and jeu.journal.size()==2,"Trajet Godot")
	sauver("godot-"+str(numero),{"intervalles":horloge,"journal":journal,"pivot":pivot,"jour":jeu.campagne.jour,
		"echanges":jeu.pont.mesures,"ordres":jeu.journal,"troupes":jeu.troupes,"gpu":RenderingServer.get_video_adapter_name(),
		"version":Engine.get_version_info().string,"erreurs":erreurs})
