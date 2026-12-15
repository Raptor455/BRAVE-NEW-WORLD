extends SceneTree

# Lancer hors écran, APPDATA et LOCALAPPDATA propres au contrôle.
# --path prototypes/campagne31 --resolution 1600x900 --script res://outils/essai_armees.gd
var j
var bilan := []
var erreurs := []
var sortie := OS.get_environment("BNW_MESURES")

func _initialize():
	call_deferred("essai")

func verifier(ok: bool,nom: String):
	if not ok:
		erreurs.append(nom)
		push_error(nom)

func attente():
	while not j.pont.libre() and not j.pont.processus.is_empty():
		await process_frame
	await process_frame
	await process_frame

func capture(nom: String):
	print(nom,"  ",j.campagne.date,"  ",j.terrain.zoom)
	bilan.append({"nom":nom,"date":j.campagne.date,"jour":j.campagne.jour,"or":j.campagne.or,
		"chef":j.choix,"zoom":j.terrain.zoom,"centre":[j.terrain.centre.x,j.terrain.centre.y]})
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		var resultat := im.save_png(sortie.path_join(nom+".png"))
		verifier(resultat==OK and im.get_size()==Vector2i(1600,900),nom)

func appuyer(code: int,unicode:=0):
	var touche := InputEventKey.new()
	touche.keycode = code
	touche.unicode = unicode
	touche.pressed = true
	j._input(touche)

func souris(point: Vector2,b: int):
	var clic := InputEventMouseButton.new()
	clic.position = point
	clic.button_index = b
	clic.pressed = true
	j._input(clic)
	clic.pressed = false
	j._input(clic)

func bouton(cle: String):
	await attente()
	for zone in j.vue.zones:
		if zone[1]==cle:
			souris(zone[0].get_center(),MOUSE_BUTTON_LEFT)
			await attente()
			return
	verifier(false,"Bouton absent "+cle)

func demande(req: Dictionary):
	j.pont.ajouter(req)
	await attente()

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("Indiquer le répertoire BNW_MESURES et un profil de test isolé confirmé par BNW_PROFIL_ISOLE=oui")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(200).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		push_error("Liaison non disponible")
		quit(1)
		return
	verifier(j.troupes.size()==2,"Deux généraux initiaux")
	appuyer(KEY_T)
	await attente()
	verifier(j.marche and j.armees.mode=="atelier","Raccourci de l’atelier")
	souris(j.terrain.ecran(j.villes.rouen.p),MOUSE_BUTTON_RIGHT)
	souris(Vector2(108,230),MOUSE_BUTTON_WHEEL_UP)
	appuyer(KEY_SPACE)
	verifier(j.vitesse==0 and j.projet.is_empty() and j.terrain.cible==3,"Fenêtre modale")
	await capture("atelier")
	await bouton("vue:Collection")
	await capture("collection")
	await bouton("patron:1")
	await bouton("vue:Chevaux")
	await bouton("opt:robe:gris")
	await capture("cavaliers")
	await bouton("vue:Collection")
	await bouton("patron:0")
	await bouton("vue:Livrées")
	await bouton("livree:3")
	await capture("livrees")
	await bouton("vue:Uniforme")
	await bouton("opt:coiffe:haut")
	await bouton("rgb:veste")
	for lettre in "DA9535":
		appuyer(0,lettre.unicode_at(0))
	appuyer(KEY_ENTER)
	await attente()
	verifier(j.armees.tenue.veste=="#da9535","Couleur libre")
	await capture("uniforme")
	await bouton("vue:Enseigne")
	await bouton("opt:embleme:soleil")
	await bouton("opt:place:paire")
	await capture("enseigne")
	await bouton("vue:Corps")
	await bouton("opt:train:levee")
	await bouton("mot:name")
	for lettre in "Les Gardes de Seine":
		appuyer(0,lettre.unicode_at(0))
	appuyer(KEY_ENTER)
	await attente()
	verifier(j.armees.tenue.name=="Les Gardes de Seine","Saisie du nom")
	await capture("gardes")
	await bouton("defile")
	await capture("defile")
	await bouton("retour")
	await bouton("enregistrer")
	verifier(j.armees.volet=="Levée","Modèle enregistré")
	await bouton("lever:paris")
	await capture("levee")
	await bouton("apres")
	await bouton("apres")
	await bouton("lever:rouen")
	verifier(j.campagne.levees.size()==2 and j.campagne.or==612,"Deux régiments en formation")
	await bouton("fermer")
	for i in 15:
		await demande({"type":"pas","n":64})
	verifier(j.troupes[1].hommes==7748 and j.troupes.size()==3,"Effectifs après quinze jours")
	var id := int(j.campagne.chefs.back())
	verifier(j.troupes[id].lieu=="rouen","Nouveau commandement à Rouen")
	await demande({"type":"ordre","id":1,"vers":"amiens"})
	await demande({"type":"ordre","id":2,"vers":"orleans"})
	await demande({"type":"ordre","id":id,"vers":"paris"})
	for i in 32:
		await demande({"type":"pas","n":1})
	j.terrain.situer([28,121],1.30)
	await create_timer(maxf(.1,j.fin_avis-j.temps+.1)).timeout
	j.action("v1")
	await create_timer(.35).timeout
	await capture("trois-marches")
	j.action("v0")
	await attente()
	for cle in ["atelier","a:1","a:2","a:"+str(id)]:
		var trouve := false
		for zone in j.vue.zones:
			if zone[1]==cle and Rect2(0,0,1600,900).encloses(zone[0]):
				trouve = true
				if cle=="atelier":
					var largeur: float = j.vue.gras.get_string_size("Créer un régiment  ·  T",HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
					verifier(largeur<zone[0].size.x,"Libellé du bouton dans le cadre")
		verifier(trouve,"Zone de clic visible "+cle)
	await bouton("atelier")
	verifier(j.marche and j.armees.mode=="atelier","Créateur avec trois armées")
	await bouton("fermer")
	await bouton("a:2")
	verifier(j.choix==2,"Sélection par la liste")
	j.terrain.situer([62,134],1.46)
	await attente()
	souris(j.vue.fanion(j.troupes[id]),MOUSE_BUTTON_LEFT)
	verifier(j.choix==id,"Sélection du troisième général")
	j.action("suivre")
	j.terrain.situer(j.troupes[id].p,52)
	j.action("v1")
	await create_timer(.6).timeout
	await capture("gardes-en-marche")
	j.action("v0")
	await attente()
	souris(j.vue.fanion(j.troupes[id]),MOUSE_BUTTON_LEFT)
	j.selection(1,true)
	j.action("suivre")
	j.terrain.situer(j.troupes[1].p,52)
	j.action("v1")
	await create_timer(.6).timeout
	await capture("colonne")
	j.action("v0")
	await attente()
	var point: Vector2 = j.armees.visibles.back()[0]
	verifier(j.armees.cible(point)==1,"Position de la dernière figurine")
	j.selection(2,false)
	souris(point,MOUSE_BUTTON_LEFT)
	verifier(j.choix==1,"Sélection de Sully par une figurine en queue de colonne")
	j.action("reprise")
	await attente()
	appuyer(KEY_C)
	await attente()
	await bouton("duree:90")
	await capture("commissions")
	await bouton("b:"+str(int(j.campagne.offres[0].id)))
	verifier(j.campagne.commission!=null and j.campagne.or==472,"Commission de 90 jours")
	await capture("service")
	await bouton("rupture")
	await bouton("rompre")
	verifier(j.campagne.commission==null and j.campagne.or==700,"Rupture et restitution")
	await bouton("vue:Bulletin")
	await capture("bulletin")
	appuyer(KEY_ESCAPE)
	verifier(not j.marche,"Fermeture du panneau")
	var f := FileAccess.open(sortie.path_join("parcours-armees.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"scenario":1607,"pays":"fra","etapes":bilan,"erreurs":erreurs},"  "))
	f.close()
	print("Fin du parcours V35 ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
