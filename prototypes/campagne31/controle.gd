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
	if "--cadences" in OS.get_cmdline_user_args():
		var essais: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://parcours-cadences.json"))
		var passage := OS.get_environment("BNW_PASSAGE").to_int()
		for nom in ["pause","brusque","marche","temps"]:
			await commander({"type":"reprise"})
			jeu.terrain.situer([0,0],.38)
			await get_tree().create_timer(1.5).timeout
			await mesurer(passage,nom,essais[nom])
	elif "--complet" in OS.get_cmdline_user_args():
		await complet()
	elif "--duo" in OS.get_cmdline_user_args():
		await duo()
	elif "--geographie" in OS.get_cmdline_user_args():
		await geographie()
	elif "--mesure" in OS.get_cmdline_user_args():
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
	while (not c.geo.point(c.centre).get("fin",false) or c.geo.finesse<.95) and Time.get_ticks_msec()-debut_carte<18000:
		await get_tree().process_frame
	verifier(c.geo.point(c.centre).get("fin",false) and c.geo.finesse>.9,"Secteur d’Orléans hors atlas")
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
	sauver("verification",{"erreurs":erreurs,"contrat":contrat,"point":temoin,"secteurs":c.geo.charge,"distance64":distance,"pause_exacte":precis})

func mesurer(numero: int,scenario:="",gestes:=[]):
	if gestes.is_empty():
		gestes=JSON.parse_string(FileAccess.get_file_as_string("res://parcours.json"))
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
			if (scenario=="" and etape[0]==31000) or (etape.size()>3 and etape[3]=="ordre"):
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
	var immobile := scenario in ["pause","brusque"]
	verifier(pivot<1 and (jeu.campagne.jour==0 if immobile else jeu.campagne.jour>0 and jeu.journal.size()==2),"Trajet Godot "+scenario)
	var suffixe := "" if not scenario else scenario+"-"
	sauver("godot-"+suffixe+str(numero),{"intervalles":horloge,"journal":journal,"pivot":pivot,"jour":jeu.campagne.jour,
		"echanges":jeu.pont.mesures,"ordres":jeu.journal,"troupes":jeu.troupes,"gpu":RenderingServer.get_video_adapter_name(),
		"version":Engine.get_version_info().string,"erreurs":erreurs})

func geographie():
	var c = jeu.terrain
	var q = c.geo
	var ecart := 0.0
	var pire := ""
	for n in jeu.villes.values():
		var km: Vector2 = q.km(c.vec(n.p))
		var d: float = km.distance_to(c.vec(n.km))
		if d>ecart:
			ecart=d
			pire=n.nom
	verifier(ecart<.003,"Coordonnées LAEA")
	var pts := []
	for e in [[[0,0],.38,"politique"],[[0,0],1.0,"france"],[[0,0],3.0,"paris"],[[0,0],64.0,"cite"],[jeu.villes.rouen.p,7.0,"rouen"],[jeu.villes.lyon.p,2.4,"lyon"],[jeu.villes.orleans.p,32,"orleans"]]:
		c.situer(e[0],e[1])
		await get_tree().create_timer(.55).timeout
		await photo("carte-"+e[2])
		var p: Dictionary = q.point(c.centre)
		print(e[2]," ",p, " chargées ",q.charge)
		verifier(p.get("terre",false),"Ville sur terre "+e[2])
		pts.append([e[2],p])
	var pivot := Vector2(427,392)
	c.situer([0,0],.38)
	var position: Vector2 = c.carte(pivot)
	var maximum := 0.0
	for but in [64.,.38,55.,1.4,24.,.4]:
		c.pointer(pivot,but/c.cible)
		for k in 45:
			c.avancer(1./60)
			maximum=maxf(maximum,c.ecran(position).distance_to(pivot))
	print("Dérive ",maximum," px. Écart km ",ecart," ",pire)
	verifier(maximum<1,"Inversions du zoom")
	sauver("geographie",{"mesures":pts,"villes":jeu.villes.size(),"ecart_km":ecart,"derive_px":maximum,"erreurs":erreurs})

func duo():
	var invite: bool=jeu.partenaire
	var poste: String="invite" if invite else "hote"
	var id: int = int(jeu.campagne.chefs[1 if invite else 0])
	var autre: int = int(jeu.campagne.chefs[0 if invite else 1])
	verifier(jeu.troupes.size()==1 and jeu.troupes.has(id) and jeu.choix==id,poste+" affectation des généraux")
	jeu.selection(autre,true)
	verifier(jeu.choix==id,poste+" contrôle privé")
	var but := "paris" if invite else "rouen"
	jeu.proposer(but)
	await repos()
	verifier(jeu.projet.get("vers")==but,poste+" aperçu")
	jeu.confirmer()
	await repos()
	verifier(jeu.troupes[id].vers==but,poste+" ordre accepté")
	var t := Time.get_ticks_msec()
	while not jeu.coop.fin and Time.get_ticks_msec()-t<18000:
		var autre_unite: Array=jeu.campagne.unites.filter(func(u):return u.get("id")==autre)
		if autre_unite and autre_unite[0].get("vers")==("rouen" if invite else "paris"):
			break
		await get_tree().process_frame
	verifier(Time.get_ticks_msec()-t<18000 and not jeu.coop.fin,poste+" voit l’autre itinéraire")
	if invite:
		jeu.rythme(10)
		verifier(jeu.vitesse==0,"Horloge réservée à l’hôte")
	else:
		await get_tree().create_timer(.8).timeout
		for j in 4:
			await commander({"type":"pas","n":32})
	t = Time.get_ticks_msec()
	while jeu.campagne.jour<2 and Time.get_ticks_msec()-t<18000:
		await get_tree().process_frame
	verifier(jeu.campagne.jour==2,poste+" horloge commune")
	jeu.terrain.situer([110,195],1.32)
	await get_tree().create_timer(.4).timeout
	await photo("duo-"+poste)
	var etat := []
	for u in jeu.campagne.unites:
		if int(u.get("id",-1)) in [id,autre]:
			etat.append([u.id,u.km,u.hommes,u.vers])
	verifier(etat.size()==2,poste+" voit les deux marches")
	if not invite:
		t=Time.get_ticks_msec()
		while not jeu.coop.fin and Time.get_ticks_msec()-t<16000:
			await get_tree().process_frame
		verifier(jeu.coop.fin and jeu.vitesse==0,"Hôte suspendu après déconnexion")
		jeu.action("sauver")
		await repos()
		verifier(FileAccess.file_exists(jeu.POINT),"Conservation de la partie après déconnexion")
	sauver("duo-"+poste,{"troupes":etat,"or":jeu.campagne.or,"jour":jeu.campagne.jour,"erreurs":erreurs})

func touche(code: int,ctrl:=false,caractere:=0):
	var e := InputEventKey.new()
	e.keycode=code
	e.ctrl_pressed=ctrl
	e.pressed=true
	e.unicode=caractere
	jeu._input(e)

func cliquer(cle: String):
	await get_tree().process_frame
	await get_tree().process_frame
	for i in range(jeu.vue.zones.size()-1,-1,-1):
		var z: Array=jeu.vue.zones[i]
		if z[1]==cle:
			clic(z[0].get_center(),MOUSE_BUTTON_LEFT)
			return
	verifier(false,"Bouton absent "+cle)

func complet():
	var c=jeu.terrain
	var id: int=jeu.choix
	var rouen: Dictionary=jeu.villes.rouen
	var paris: Dictionary=jeu.villes.paris
	var g=c.geo
	verifier(g.disponibles and g.references.cites.size()==jeu.villes.size(),"Référentiel géographique")
	var distances := {}
	touche(KEY_D)
	clic(c.ecran(paris.p),MOUSE_BUTTON_LEFT)
	clic(c.ecran(rouen.p),MOUSE_BUTTON_LEFT)
	verifier(jeu.cartes.bornes.size()==2,"Mesure en kilomètres")
	var km: float=g.km(jeu.cartes.bornes[0]).distance_to(g.km(jeu.cartes.bornes[1]))
	verifier(absf(km-116.62794787)<.002,"Distance projetée")
	dernier_silence()
	await photo("distance")
	touche(KEY_ESCAPE)
	touche(KEY_A)
	await get_tree().create_timer(.38).timeout
	verifier(jeu.cartes.zones_pays.has("fra") and jeu.cartes.zones_pays.has("ang"),"Noms des royaumes")
	clic(c.ecran(paris.p),MOUSE_BUTTON_LEFT)
	verifier(jeu.cartes.examen.get("id")=="paris","Sélection d'une capitale depuis le continent")
	await photo("province")
	await cliquer("approcher")
	verifier(c.centre.length()<.001 and c.zoom==32,"Capitale vers ville")
	touche(KEY_ESCAPE)
	touche(KEY_F,true)
	for ch in "orlea":
		touche(0,false,ch.unicode_at(0))
	verifier(jeu.cartes.reponses.size()>0 and jeu.cartes.reponses[0].id=="orleans","Recherche de ville sans accent")
	await photo("trouver")
	touche(KEY_ENTER)
	verifier(jeu.cartes.examen.get("id")=="orleans","Sélection dans la recherche")
	touche(KEY_ESCAPE)
	touche(KEY_P)
	touche(KEY_M)
	await photo("politique-proche")
	touche(KEY_M)
	touche(KEY_M)
	for z in [6,12,24,48,64]:
		c.situer(paris.p,z)
		await get_tree().process_frame
		var largeur: float=g.lieux.paris.rayon*166./50.*c.paysage.niveau
		distances[z]=largeur/c.paysage.niveau
		verifier(absf(distances[z]-7.304)<.001,"Échelle des quartiers")
	c.situer(paris.p,3)
	clic(c.ecran(rouen.p),MOUSE_BUTTON_RIGHT)
	touche(KEY_ESCAPE)
	await repos()
	verifier(jeu.projet.is_empty() and jeu.troupes[id].route.is_empty(),"Aperçu annulé avant le retour du moteur")
	clic(c.ecran(rouen.p),MOUSE_BUTTON_RIGHT)
	await repos()
	var projet: Dictionary=jeu.projet.duplicate(true)
	verifier(projet.has("comparaison") and projet.km>km and projet.comparaison.km>projet.km,"Trajet alternatif")
	touche(KEY_TAB)
	verifier(jeu.projet.via=="amiens","Variante par Amiens")
	dernier_silence()
	await photo("detour")
	touche(KEY_ENTER)
	await repos()
	verifier(jeu.troupes[id].vers=="rouen" and jeu.troupes[id].route.any(func(p):return c.vec(p).distance_to(c.vec(jeu.villes.amiens.p))<.01),"Ordre par la véritable étape")
	touche(KEY_F2)
	clic(c.ecran(rouen.p),MOUSE_BUTTON_RIGHT)
	verifier(jeu.session.ouverte and jeu.pont.libre() and jeu.projet.is_empty(),"Clic sous le menu Partie")
	await photo("partie")
	await cliquer("session:sauver")
	await repos()
	for i in 22:
		if jeu.troupes[id].route.is_empty():
			break
		await commander({"type":"pas","n":64})
	verifier(jeu.troupes[id].lieu=="rouen" and jeu.campagne.jour==18.984375 and jeu.campagne.date==projet.comparaison.arrivee,"Arrivée via Amiens")
	var date_arrivee: String=jeu.campagne.date
	var arrivee_reelle: float=jeu.campagne.jour
	await photo("detour-arrivee")
	touche(KEY_F9)
	await cliquer("session:oui")
	await repos()
	verifier(jeu.campagne.jour==0 and jeu.troupes[id].vers=="rouen","Restauration de l'étape")
	touche(KEY_H)
	await repos()
	verifier(jeu.troupes[id].route.is_empty(),"Halte")
	clic(Vector2(704,414),MOUSE_BUTTON_RIGHT)
	await repos()
	verifier(jeu.projet.get("vers","?")=="" and jeu.projet.has("point"),"Destination en pleine campagne")
	touche(KEY_ESCAPE)
	jeu.proposer("bruxelles")
	await repos()
	touche(KEY_ENTER)
	verifier(jeu.avertissement and jeu.pont.libre() and jeu.troupes[id].route.is_empty(),"Confirmation d’une frontière")
	await photo("frontiere")
	touche(KEY_ESCAPE)
	touche(KEY_F1)
	await photo("guide")
	touche(KEY_ESCAPE)
	await verifier_archives()
	sauver("transversal",{"vol":km,"plan":projet,"arrivee":date_arrivee,"jour_reel":arrivee_reelle,"largeurs":distances,"erreurs":erreurs})

func dernier_silence():
	jeu.fin_avis=0

func verifier_archives():
	var destination := OS.get_environment("BNW_ARCHIVES_TEST")
	if destination=="":
		return
	var copie := destination.path_join("Importer.json")
	if FileAccess.file_exists(copie):
		verifier(false,"Dossier de test non vide")
		return
	touche(KEY_F2)
	await cliquer("session:exporter")
	await repos()
	verifier(jeu.session.message.begins_with("Copie créée"),"Export indépendant")
	var source: String=jeu.session.message.get_slice("Archives/",1)
	verifier(DirAccess.copy_absolute(destination.path_join(source),copie)==OK,"Préparation de la copie sur profil d’essai")
	await cliquer("session:inspecter")
	await repos()
	verifier(not jeu.session.copie.is_empty(),"Relecture avant import")
	await photo("archive")
	var f := FileAccess.open(copie,FileAccess.READ_WRITE)
	f.seek_end()
	f.store_string(" ")
	f.close()
	await cliquer("session:importer")
	await repos()
	verifier(jeu.session.message.contains("changé") and jeu.session.ouverte,"Refus de la copie altérée")
	await cliquer("session:inspecter")
	await repos()
	await cliquer("session:importer")
	await repos()
	verifier(not jeu.session.ouverte and jeu.campagne.jour==0 and jeu.campagne.or==700,"Import sur copie et conservation de la session")
	verifier(DirAccess.get_files_at(destination).size()==3,"Export, copie et sauvegarde préventive")
	await photo("archive-chargee")
