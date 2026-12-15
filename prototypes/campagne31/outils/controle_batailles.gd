extends SceneTree

# Contrôle dédié sur le projet complet avec le contrôleur de campagne normal.
# Lancer hors écran avec BNW_MESURES et un APPDATA réservés à l'essai.
var jeu
var bataille
var dossier := OS.get_environment("BNW_MESURES")
var echecs := []
var debut := Time.get_ticks_msec()
var arret := false
var chiffres := []

func _initialize():
	parcours.call_deferred()

func _process(_dt: float) -> bool:
	if not arret and Time.get_ticks_msec()-debut>240000:
		push_error("Délai du parcours tactique dépassé")
		arret = true
		quit(2)
	return false

func verifier(ok: bool, label: String):
	if not ok:
		push_error(label)
		echecs.append(label)

func repos():
	while not jeu.pont.libre() and not jeu.pont.processus.is_empty():
		await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func photo(nom: String):
	await process_frame
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name()!="headless":
		var image := root.get_texture().get_image()
		verifier(image.save_png(dossier.path_join(nom+".png"))==OK and image.get_size()==Vector2i(1600,900),nom)
	print(nom,"   ",Time.get_ticks_msec()-debut," ms")

func clic(p: Vector2, bouton:=MOUSE_BUTTON_LEFT, alt:=false):
	var event := InputEventMouseButton.new()
	event.position = p
	event.button_index = bouton
	event.alt_pressed = alt
	event.pressed = true
	jeu._input(event)
	event.pressed = false
	jeu._input(event)

func bouton(cle: String):
	for z in bataille.zones:
		if z[1]==cle:
			clic(z[0].get_center())
			return
	verifier(false,"Bouton absent "+cle)

func touche(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	jeu._input(event)

func profil_isole() -> bool:
	var profil := OS.get_environment("BNW_PROFIL_BATAILLES").replace("\\","/").simplify_path()
	var point := ProjectSettings.globalize_path(jeu.POINT).simplify_path()
	if profil.is_empty() or profil!=OS.get_environment("APPDATA").replace("\\","/").simplify_path() or not point.begins_with(profil+"/") or FileAccess.file_exists(point):
		verifier(false,"Un profil de contrôle neuf est requis.")
		return false
	return true

# Départ vierge, sans injecter de partie, de combat ou de changement diplomatique.
# Toutes les actions, y compris le déroulement du combat, passent par les
# contrôles du joueur dans la scène. Le résultat n'est pas prédéterminé.
func siege():
	if not profil_isole():
		return
	touche(KEY_L)
	await repos()
	clic(jeu.vue.fanion(jeu.troupes[2]))
	await repos()
	verifier(jeu.choix==2 and jeu.troupes[2].lieu=="lyon","Sélection de Lesdiguières")
	clic(jeu.terrain.ecran(jeu.villes.chambery.p),MOUSE_BUTTON_RIGHT)
	await repos()
	if jeu.projet.get("vers")!="chambery":
		verifier(false,"Destination Chambéry")
		return
	var trajet: Dictionary = jeu.projet.duplicate(true)
	touche(KEY_ENTER)
	await repos()
	verifier(jeu.avertissement and jeu.troupes[2].route.is_empty(),"Confirmation de frontière")
	await photo("chambery-trajet")
	touche(KEY_ENTER)
	await repos()
	verifier(jeu.troupes[2].vers=="chambery","Ordre confirmé")
	touche(KEY_3)
	while jeu.vitesse>0 and jeu.pont.pret and jeu.campagne.jour<10:
		await process_frame
	await repos()
	var jour: float = jeu.campagne.jour
	verifier(jeu.vitesse==0 and jeu.campagne.date==trajet.arrivee and jeu.troupes[2].lieu=="chambery","Arrivée sans assistance")
	verifier(jeu.villes.chambery.pays=="sav","Ville savoyarde avant le siège")
	await photo("chambery-avant")
	touche(KEY_B)
	await repos()
	if bataille.etat.get("siege")==null:
		verifier(false,"La garnison de Chambéry doit tenir la ville")
		return
	var etape: Dictionary = bataille.etat.siege
	verifier(etape.forces==[4700.0,720.0] and not etape.sortie and etape.ville=="Chambéry","Forces en présence")
	await photo("chambery-siege")
	if "--attendre" in OS.get_cmdline_user_args():
		await attendre_reddition(etape)
		return
	bouton("exercices")
	await repos()
	bouton("exercices")
	await repos()
	bouton("siege")
	await repos()
	touche(KEY_ESCAPE)
	await repos()
	verifier(not bataille.confirmation and jeu.campagne.jour==jour,"Annulation sans assaut")
	bouton("siege")
	await repos()
	bouton("siege")
	await repos()
	if bataille.etat.get("mode")!="terre":
		verifier(false,"La commande de siège doit appeler la bataille terrestre")
		return
	await photo("chambery-rencontre")
	bouton("terre")
	await repos()
	if not bataille.etat.has("place"):
		verifier(false,"La bataille doit inclure l’objectif de la place")
		return
	verifier(bataille.etat.depart==etape.forces and not bataille.etat.exercice,"Effectifs de campagne")
	await photo("chambery-depart")
	bouton("citadelle")
	await photo("chambery-citadelle")
	bouton("ensemble")
	bouton("auto")
	touche(KEY_3)
	var mouvement := false
	while not bataille.etat.has("rapport") and bataille.visible and jeu.pont.pret and bataille.etat.get("temps",3601)<3600:
		if not mouvement and bataille.etat.temps>=95:
			mouvement = true
			bouton("ensemble")
			await photo("chambery-mouvement")
		await process_frame
	if not bataille.etat.has("rapport"):
		verifier(false,"La bataille doit se conclure")
		return
	var bilan: Dictionary = bataille.etat.rapport
	await photo("chambery-rapport")
	verifier(bilan.campagne.avant==etape.forces and bilan.campagne.apres!=etape.forces,"Conséquences du siège")
	var temps: float = bataille.etat.temps
	bouton("fermer")
	await repos()
	var pays: String = "fra" if bilan.win==0 else "sav"
	var hommes: int = bilan.campagne.apres[0]
	verifier(not bataille.visible and not jeu.campagne.combat and jeu.campagne.jour==jour,"Retour immédiat en pause")
	verifier(jeu.villes.chambery.pays==pays and jeu.troupes.get(2,{}).get("hommes",0)==hommes,"Propriétaire et effectifs sur la carte")
	await photo("chambery-apres")
	touche(KEY_F5)
	await repos()
	touche(KEY_3)
	while jeu.campagne.jour<jour+.25 and jeu.vitesse>0 and jeu.pont.pret:
		await process_frame
	if jeu.vitesse>0:
		touche(KEY_SPACE)
	await repos()
	verifier(jeu.campagne.jour>jour,"Reprise du temps après l’assaut")
	touche(KEY_F9)
	await repos()
	for z in jeu.vue.zones:
		if z[1]=="session:oui":
			clic(z[0].get_center())
			break
	await repos()
	verifier(jeu.campagne.jour==jour and not jeu.campagne.combat and jeu.villes.chambery.pays==pays and jeu.troupes.get(2,{}).get("hommes",0)==hommes,"Relecture du résultat sauvegardé")
	await photo("chambery-reprise")
	chiffres.append({"date":jeu.campagne.date,"jour":jour,"km":trajet.km,"siege":etape,"temps":temps,"rapport":bilan,"pays":jeu.villes.chambery.pays})

# Seconde voie du même départ. Le joueur laisse le siège suivre son cours
# et vérifie le délai actualisé lorsque la garnison décide de rationner.
func attendre_reddition(etape: Dictionary):
	bouton("fermer")
	await repos()
	touche(KEY_3)
	while jeu.campagne.jour<15 and jeu.vitesse and jeu.pont.pret and not bataille.visible:
		await process_frame
	if jeu.vitesse:
		touche(KEY_SPACE)
	await repos()
	touche(KEY_B)
	await repos()
	if bataille.etat.get("siege")==null:
		verifier(false,"Point intermédiaire du siège")
		return
	var situation: Dictionary = bataille.etat.siege
	verifier(situation.ration and situation.duree==10,"Rationnement de Chambéry")
	await photo("chambery-ration")
	bouton("fermer")
	await repos()
	touche(KEY_3)
	while jeu.campagne.jour<30 and jeu.villes.chambery.pays=="sav" and jeu.vitesse and jeu.pont.pret and not bataille.visible:
		await process_frame
	if jeu.vitesse:
		touche(KEY_SPACE)
	await repos()
	var fin: Dictionary = jeu.troupes[2]
	verifier(not bataille.visible and jeu.villes.chambery.pays=="fra" and jeu.campagne.date=="26 mars 1607","Reddition de la ville")
	verifier(fin.hommes<etape.forces[0] and fin.hommes>4600 and fin.vivres>0,"Usure et ravitaillement")
	await photo("chambery-reddition")
	chiffres.append({"siege":etape,"ration":situation,"fin":jeu.campagne.date,"jour":jeu.campagne.jour,
		"pays":jeu.villes.chambery.pays,"hommes":fin.hommes,"vivres":fin.vivres,"or":jeu.campagne.or})

func rencontres():
	# Avec --rencontres, créer des positions de contact au moyen d'un point
	# initial neuf, exclusivement sous l'APPDATA jetable nommé par l'essai.
	if not profil_isole():
		return
	var point := ProjectSettings.globalize_path(jeu.POINT).simplify_path()
	touche(KEY_F5)
	await repos()
	var copie: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(point))
	var depart: String = copie.partie
	for mode in ["terre","mer"]:
		var partie: Dictionary = JSON.parse_string(depart)
		if mode=="terre":
			var a: Dictionary = partie.armies.filter(func(x): return x.id==1)[0]
			var e: Dictionary = partie.armies.filter(func(x): return x.id==8)[0]
			partie.rel["esp|fra"] = "guerre"
			a.x += 12
			a.y -= 15
			e.x = a.x
			e.y = a.y-1
			for force in [a,e]:
				force.inG = false
				force.at = null
		else:
			var a: Dictionary = partie.fleets.filter(func(x): return x.side=="fra")[0]
			var e: Dictionary = partie.fleets.filter(func(x): return x.side=="ang")[0]
			partie.rel["ang|fra"] = "guerre"
			e.x = a.x
			e.y = a.y-1
			for flotte in [a,e]:
				flotte.inG = false
				flotte.at = null
		copie.partie = JSON.stringify(partie,"",true,true)
		var f := FileAccess.open(point,FileAccess.WRITE)
		f.store_string(JSON.stringify(copie,"",true,true))
		f.close()
		touche(KEY_F9)
		jeu.session.action(jeu,"oui")
		await repos()
		jeu.pont.ajouter({"type":"pas","n":1})
		await repos()
		if not bataille.visible or bataille.etat.mode!=mode:
			verifier(false,"Rencontre absente "+mode+" "+jeu.avis)
			return
		await photo("rencontre-"+mode)
		bouton(mode)
		await repos()
		if bataille.etat.phase!="jeu":
			verifier(false,"Bataille inaccessible "+mode)
			return
		await photo("campagne-"+mode+"-depart")
		bouton("auto")
		touche(KEY_SPACE)
		await repos()
		var n := 0
		while not bataille.etat.has("rapport") and n<365:
			bataille.envoyer("pas",{"n":100})
			await repos()
			n += 1
			if n==30:
				bouton("ensemble")
				await photo("campagne-"+mode+"-marche")
		var bilan: Dictionary = bataille.etat.get("rapport",{})
		verifier(bilan.has("campagne"),"Conséquences dans le moteur "+mode)
		await photo("campagne-"+mode+"-rapport")
		chiffres.append({"mode":mode,"date":bataille.etat.date,"lieu":bataille.etat.titre,"rapport":bilan})
		bouton("fermer")
		await repos()
		verifier(not bataille.visible and not jeu.campagne.combat,"Retour "+mode)
		touche(KEY_F5)
		await repos()
		touche(KEY_F9)
		jeu.session.action(jeu,"oui")
		await repos()
		if mode=="terre":
			verifier(jeu.troupes.get(1,{}).get("hommes",0)==bilan.campagne.apres[0],"Pertes après reprise")
		await photo("campagne-"+mode+"-retour")
		jeu.pont.ajouter({"type":"pas","n":1})
		await repos()
		verifier(jeu.campagne.jour>1.0/64.0,"Temps de campagne après "+mode)

func parcours():
	if dossier.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dossier)
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	bataille = jeu.bataille
	print("GPU ",RenderingServer.get_video_adapter_name())
	await repos()
	if not jeu.pont.pret:
		quit(2)
		return
	var naturel := "--campagne" in OS.get_cmdline_user_args()
	if naturel or "--rencontres" in OS.get_cmdline_user_args():
		if naturel:
			await siege()
		else:
			await rencontres()
		var nom := "chambery.json" if naturel else "rencontres-batailles.json"
		var bilan := FileAccess.open(dossier.path_join(nom),FileAccess.WRITE)
		bilan.store_string(JSON.stringify({"rencontres":chiffres,"erreurs":echecs},"  "))
		bilan.close()
		arret = true
		print("Résultats ",chiffres," erreurs ",echecs)
		quit(0 if echecs.is_empty() else 1)
		return
	var initial: Dictionary = jeu.troupes.duplicate(true)
	var jour: float = jeu.campagne.jour
	for mode in ["terre","mer"]:
		touche(KEY_B)
		await repos()
		verifier(bataille.visible and bataille.etat.phase=="choix","Choix "+mode)
		if mode=="terre":
			await photo("exercices")
		bouton(mode)
		await repos()
		if bataille.etat.phase!="jeu":
			print(bataille.etat.get("erreur","Jeu inaccessible"))
			quit(3)
			return
		await photo(mode+"-depart")
		var q: Array = bataille.elus()[0]
		var p: Vector2 = bataille.ecran(bataille.position_piece(q))
		var ancre: Vector2 = bataille.monde(p)
		for i in 3:
			clic(p,MOUSE_BUTTON_WHEEL_DOWN)
		await photo(mode+"-loin")
		for i in 3:
			clic(p,MOUSE_BUTTON_WHEEL_UP)
		verifier(ancre.distance_to(bataille.monde(p))<.05,"Ancrage du zoom "+mode)
		if mode=="terre":
			clic(p,MOUSE_BUTTON_LEFT,true)
			verifier(bataille.elus().size()==1,"Alt sélectionne un carré")
		clic(p)
		verifier(bataille.elus().size()>1,"Sélection du groupe "+mode)
		bouton("o:ligne")
		await repos()
		verifier(bataille.elus()[0][10]=="ligne","Formation "+mode)
		clic(p+Vector2(120,-40),MOUSE_BUTTON_RIGHT)
		await repos()
		await photo(mode+"-ligne")
		touche(KEY_F)
		await photo(mode+"-suivi")
		for i in 6:
			clic(bataille.MILIEU,MOUSE_BUTTON_WHEEL_UP)
		await photo(mode+"-detail")
		bouton("ensemble")
		await photo(mode+"-ensemble")
		bouton("auto")
		touche(KEY_SPACE)
		await repos()
		verifier(bataille.cadence==0,"Pause "+mode)
		var n := 0
		while not bataille.etat.has("rapport") and n<365:
			bataille.envoyer("pas",{"n":100})
			await repos()
			n+=1
			if n==15:
				bouton("ensemble")
				await photo(mode+"-marche")
			if n==30:
				bouton("ensemble")
				await photo(mode+"-contact")
				for piece in bataille.etat.pieces:
					if piece[2] or piece[8]==1:
						continue
					bataille.choisir(piece,false,false)
					bouton("suivre")
					await photo(mode+"-avant-garde")
					bouton("ensemble")
					break
		verifier(bataille.etat.has("rapport"),"Résultat "+mode)
		await photo(mode+"-rapport")
		chiffres.append({"mode":mode,"date":bataille.etat.date,"lieu":bataille.etat.titre,"depart":bataille.etat.depart,
			"temps":bataille.etat.temps,"rapport":bataille.etat.get("rapport",{})})
		print(chiffres.back())
		bouton("fermer")
		await repos()
		verifier(not bataille.visible and jeu.troupes==initial and jeu.campagne.jour==jour,"Conservation "+mode)
	await photo("retour-campagne")
	var f := FileAccess.open(dossier.path_join("parcours-batailles.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"exercices":chiffres,"erreurs":echecs},"  "))
	f.close()
	arret = true
	print("Erreurs ",echecs)
	quit(0 if echecs.is_empty() else 1)
