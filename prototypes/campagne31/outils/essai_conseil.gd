extends SceneTree

# --script res://outils/essai_conseil.gd, sur profil d'essai isolé uniquement.
# Ce contrôle emprunte les touches et les zones de clic de la scène du jeu.
var jeu
var conseil
var dossier := OS.get_environment("BNW_MESURES")
var depart := Time.get_ticks_msec()
var erreurs := []
var releves := []
var relations := []

func _initialize():
	if dossier.is_empty():
		push_error("BNW_MESURES doit désigner un dossier de test.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dossier)
	call_deferred("parcours")

func _process(_dt):
	if Time.get_ticks_msec()-depart>180000:
		push_error("Délai dépassé")
		quit(2)
	return false

func verifier(condition: bool, message: String):
	if not condition:
		erreurs.append(message)
		push_error(message)

func repos():
	while not jeu.pont.libre() and not jeu.pont.processus.is_empty():
		await process_frame
	await process_frame
	await process_frame

func photo(nom: String):
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	var code := im.save_png(dossier.path_join("conseil-"+nom+".png"))
	verifier(code==OK and im.get_size()==Vector2i(1600,900),"Capture "+nom)

func touche(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	jeu._input(event)
	event.pressed = false
	jeu._input(event)

func clic(p: Vector2, bouton: int):
	var event := InputEventMouseButton.new()
	event.button_index = bouton
	event.position = p
	event.pressed = true
	jeu._input(event)
	event.pressed = false
	jeu._input(event)

func bouton(cle: String):
	await process_frame
	await process_frame
	verifier(conseil.zones.has(cle),"Zone "+cle+" sur "+conseil.page)
	if conseil.zones.has(cle):
		clic(conseil.zones[cle].get_center(),MOUSE_BUTTON_LEFT)
	await process_frame

func relever():
	var d: Dictionary = conseil.etat
	verifier(d.or==jeu.campagne.or,"Même trésor sur la carte et au Conseil")
	releves.append([jeu.campagne.jour,d.or,d.solde,d.paix,d.pouvoir])

func signer(i: int,apercu:=""):
	var solde: float = jeu.campagne.or
	await bouton("acte:"+str(i))
	verifier(jeu.campagne.or==solde and not conseil.projet.is_empty(),"Prévisualisation sans dépense")
	if conseil.page=="marches":
		await repos()
		verifier(not conseil.prevision.is_empty(),"Aperçu du marché")
	if apercu!="":
		await photo(apercu)
	await bouton("signer")
	if conseil.confirmation:
		if apercu in ["traite-portugal","paix"]:
			await photo(apercu+"-signature")
		await bouton("confirmer")
	await repos()
	verifier(conseil.etat.ok and conseil.projet.is_empty(),"Signature "+str(i)+" sur "+conseil.page)
	relever()

# La crise est une situation provoquée sur copie par valider-conseil.cjs.
# Le pont lit cette copie dans le dossier de mesures, sans écrire de sauvegarde.
func crise(chemin: String):
	jeu.pont.fermer()
	jeu.pont.ouvrir(chemin)
	await repos()
	# Empreinte de la copie juste avant sa lecture par le nouveau moteur.
	var point: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	var empreinte: String = point.partie.sha256_text()
	point.erase("partie")
	jeu.pont.ajouter({"type":"charger","etape":point,"empreinte":empreinte})
	await repos()
	var chargee: bool = jeu.campagne.jour==60 and jeu.campagne.or==650
	verifier(chargee,"Copie de crise au 1er mai")
	if not chargee:
		return
	touche(KEY_G)
	await repos()
	verifier(conseil.etat.alertes.agents and conseil.etat.alertes.maison,"Guerre civile et régence")
	await bouton("page:agents")
	await photo("crise-test")
	await signer(3)
	verifier(jeu.campagne.or==570 and not conseil.etat.alertes.agents,"Retour à la paix")
	await bouton("page:maison")
	await photo("regence-test")
	await signer(conseil.liste_actes().size()-1)
	verifier(jeu.campagne.or==520 and not conseil.etat.alertes.maison,"Accord de régence")
	await bouton("page:journal")
	await photo("accord-test")
	await bouton("fermer")

func comparer_cours():
	var etat := {"jour":jeu.campagne.jour,"or":jeu.campagne.or,"solde":conseil.etat.solde,
		"reputation":conseil.selection().puissances.reputation,"relations":{}}
	for cour in conseil.etat.cours:
		etat.relations[cour.id] = cour.puissances.relation
	var chemin := dossier.path_join("diplomatie-web.json")
	if FileAccess.file_exists(chemin):
		var reference: Array = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		var temoin: Dictionary = reference[relations.size()]
		etat.etape=temoin.etape
		verifier(temoin.or.fra==etat.or and temoin.jour==etat.jour and temoin.solde==etat.solde,"Budget · "+temoin.etape)
		verifier(temoin.reputation==etat.reputation and temoin.relations==etat.relations,"Relations · "+temoin.etape)
	relations.append(etat)

func diplomatie():
	# Même départ que la série de référence sur le jeu web.
	await bouton("fermer")
	jeu.pont.ajouter({"type":"reprise"})
	await repos()
	verifier(jeu.campagne.jour==0 and jeu.campagne.or==700,"Nouvelle campagne diplomatique")
	touche(KEY_G)
	await repos()
	await bouton("page:cours")
	await bouton("catalogue")
	var i: int = conseil.etat.cours.find_custom(func(q): return q.id=="por")
	verifier(i>=0,"Cour du Portugal")
	if i<0:
		return
	await bouton("lieu:"+str(i))
	await signer(0,"traite-portugal")
	comparer_cours()
	await bouton("puissances")
	await bouton("catalogue")
	var angleterre: int = conseil.etat.cours.find_custom(func(q): return q.id=="ang")
	await bouton("lieu:"+str(angleterre))
	await signer(0)
	verifier(conseil.etat.get("refuse",false) and conseil.liste_actes()[0].numero<0,"Refus anglais et délai")
	comparer_cours()
	await photo("alliance")
	await bouton("catalogue")
	await bouton("lieu:"+str(i))
	await photo("puissances")
	var avant: Dictionary = conseil.selection().puissances
	var generation: int = int(conseil.etat.generation)
	var j: int = avant.actes.find_custom(func(a): return a.k=="guerre")
	verifier(j>=0,"Déclaration disponible")
	if j<0:
		return
	await bouton("acte:"+str(j))
	await bouton("signer")
	await photo("confirmation")
	verifier(conseil.confirmation and conseil.zones.size()==2,"Seuls les boutons de confirmation restent actifs")
	touche(KEY_ENTER)
	touche(KEY_G)
	touche(KEY_TAB)
	touche(KEY_RIGHT)
	clic(Vector2(1334,786),MOUSE_BUTTON_LEFT)
	clic(Vector2(558,337),MOUSE_BUTTON_WHEEL_DOWN)
	clic(Vector2(558,337),MOUSE_BUTTON_RIGHT)
	if conseil.zones.has("confirmer"):
		var e := InputEventMouseButton.new()
		e.pressed = true
		e.button_index = MOUSE_BUTTON_LEFT
		e.double_click = true
		e.position = conseil.zones.confirmer.get_center()
		jeu._input(e)
		e.pressed = false
		jeu._input(e)
	await repos()
	verifier(conseil.visible and conseil.confirmation and conseil.selection().id=="por","Écran modal imperméable")
	touche(KEY_ESCAPE)
	await repos()
	verifier(not conseil.confirmation and conseil.projet.is_empty() and conseil.etat.generation==generation,"Annulation de la déclaration")
	await signer(j)
	comparer_cours()
	var apres: Dictionary = conseil.selection().puissances
	var espagne: Dictionary = conseil.etat.cours.filter(func(q): return q.id=="esp")[0].puissances
	verifier(apres.relation=="guerre" and espagne.relation=="guerre","Déclaration et entrée des deux couronnes")
	verifier(apres.reputation<avant.reputation and jeu.campagne.jour==0 and jeu.vitesse==0,"Réputation et pause du Conseil")
	await photo("declaration")
	var choix: int = apres.paix.find_custom(func(a): return a.or>0 and a.acceptation and a.numero>=0)
	verifier(choix>=0,"Indemnité recevable par le Portugal")
	if choix<0:
		return
	var prix: int = int(apres.paix[choix].or)
	var tresor: float = jeu.campagne.or
	for n in range(100,prix+1,100):
		await bouton("indemnite:"+str(n))
	await signer(0,"paix")
	comparer_cours()
	verifier(jeu.campagne.or==tresor-prix and conseil.selection().puissances.relation=="paix","Versement et signature de la paix")
	verifier(conseil.etat.cours.filter(func(q): return q.id=="esp")[0].puissances.relation=="paix","Paix des deux couronnes")
	await photo("treve")
	await bouton("acte:"+str(j))
	touche(KEY_ENTER)
	await photo("rupture")
	verifier(conseil.confirmation,"Nouvel examen avant la rupture d’une trêve")
	await bouton("annuler")
	verifier(conseil.selection().puissances.relation=="paix","Annulation de la rupture")
	await signer(j)
	comparer_cours()
	verifier(conseil.selection().puissances.reputation==10 and conseil.liste_actes()[0].numero<0,"Rupture de la trêve et négociation différée")
	await photo("reprise-guerre")
	await bouton("traites")

func parcours():
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil = jeu.conseil
	await repos()
	if not jeu.pont.pret:
		push_error("Liaison indisponible")
		quit(2)
		return
	jeu.action("paris")
	await process_frame
	var zoom: float = jeu.terrain.zoom
	var position: Vector2 = jeu.terrain.centre
	var choix: int = jeu.choix
	touche(KEY_G)
	await repos()
	if not conseil.visible or conseil.etat.is_empty():
		push_error("Conseil indisponible")
		quit(2)
		return
	relever()
	await photo("finances")
	touche(KEY_SPACE)
	touche(KEY_R)
	clic(Vector2(1200,460),MOUSE_BUTTON_RIGHT)
	clic(Vector2(450,530),MOUSE_BUTTON_WHEEL_UP)
	await process_frame
	verifier(jeu.vitesse==0 and jeu.projet.is_empty() and jeu.terrain.centre==position and jeu.terrain.zoom==zoom and jeu.choix==choix,"Les ordres du Conseil ne traversent pas la carte")
	await bouton("acte:1")
	touche(KEY_ESCAPE)
	verifier(conseil.visible and conseil.projet.is_empty() and jeu.campagne.or==700,"Annulation")
	await signer(1,"reserve")
	verifier(conseil.etat.solde==92,"Solde des réserves")
	await bouton("page:marches")
	await bouton("catalogue")
	await bouton("suivant")
	await bouton("lieu:19")
	await bouton("catalogue")
	await bouton("precedent")
	await bouton("lieu:0")
	verifier(conseil.selection().id=="paris","Marché de Paris")
	await signer(0)
	await signer(1,"marches")
	verifier(jeu.campagne.or==640,"Coût des moulins")
	await bouton("page:etats")
	await photo("politique")
	await signer(1)
	await photo("etats")
	verifier(conseil.etat.pouvoir==54 and conseil.etat.paix==65,"Contreparties de la dîme")
	await bouton("page:province")
	verifier(conseil.selection().id=="paris","Province de Paris")
	await signer(1,"soupes")
	verifier(jeu.campagne.or==631,"Dîme réduisant le coût des soupes")
	await bouton("page:colonie")
	await signer(1,"colonie")
	await bouton("page:armee")
	await signer(2,"intendance")
	await bouton("page:maison")
	await signer(0,"succession")
	await bouton("page:agents")
	await signer(0)
	await photo("agents")
	await bouton("page:cours")
	await signer(0,"cours")
	verifier(jeu.campagne.or==572,"Budget du mois")
	await bouton("page:journal")
	await photo("journal")
	await bouton("page:echanges")
	await photo("echanges")
	await bouton("filtre:Sortie")
	await diplomatie()
	await bouton("fermer")
	verifier(not conseil.visible and jeu.campagne.jour==0 and jeu.vitesse==0,"Retour en pause au même jour")
	var chemin := dossier.path_join("conseil-crise-test.json")
	if FileAccess.file_exists(chemin):
		await crise(chemin)
	var f := FileAccess.open(dossier.path_join("conseil-godot.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"erreurs":erreurs,"releves":releves,"diplomatie":relations}))
	f.close()
	print("Conseil ",releves," ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
