extends SceneTree
# Les captures sont celles de la scène réelle, dans un profil d’essai.
var jeu
var t
var faits := {}

func _initialize():
	if OS.get_environment("BNW_PROFIL_ISOLE")!="oui" or OS.get_environment("BNW_MESURES").is_empty():
		quit(2)
		return
	call_deferred("essai")

func photo(n: String):
	await t.repos()
	await create_timer(.35).timeout
	await t.photo(n)
	faits[n]=[jeu.campagne.date,jeu.campagne.pays,jeu.campagne.or,jeu.troupes.size()]

func valider(ok: bool, msg: String):
	t.verifier(ok,msg)
	if not ok:
		t.fini=true
		quit(1)

func ouvrir(cle: String):
	jeu.bureaux.ouvrir(cle)
	await t.repos()
	valider(jeu.bureaux.visible and jeu.bureaux.vignette!=null,"Registre "+cle)
	await photo(cle)

func fermer():
	t.touche(KEY_ESCAPE)
	await t.repos()
	valider(not jeu.bureaux.visible,"Retour à la carte")

func essai():
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	t=load("res://controle.gd").new()
	jeu.add_child(t)
	t.jeu=jeu
	jeu.essai=t
	create_timer(175).timeout.connect(func():print("Délai maximal V100");quit(3))
	await t.repos()
	valider(jeu.pont.pret and jeu.troupes.size()==3 and jeu.villes.has("portroyal"),"Trois chefs en France")
	await photo("paris")
	t.touche(KEY_F3)
	await t.repos()
	valider(jeu.buts.visible and jeu.campagne.suivi.score==3,"Buts à 3 points")
	await photo("buts")
	jeu.buts.agir("page/1")
	await photo("classement")
	jeu.buts.fermer()
	t.touche(KEY_F4)
	await photo("depart")
	valider(jeu.depart.visible,"Choix de la campagne")
	t.touche(KEY_ESCAPE)
	await t.repos()
	t.touche(KEY_F7)
	await t.repos()
	valider(jeu.bureaux.visible,"Raccourci des registres")
	await photo("armee")
	await ouvrir("villes")
	await ouvrir("atlantique")
	t.clic(Vector2(1007,294),MOUSE_BUTTON_LEFT)
	await t.repos()
	t.clic(Vector2(1200,415),MOUSE_BUTTON_LEFT)
	await t.repos()
	await photo("affrete")
	await fermer()
	valider(jeu.campagne.or==632 and jeu.campagne.affretements.size()==1,"68 or et un seul convoi escorté")
	t.touche(KEY_F5)
	await t.repos()
	valider(FileAccess.file_exists(jeu.POINT),"Point de reprise du convoi")
	var champlain=0
	for u in jeu.troupes.values():
		if u.nom=="Champlain":champlain=int(u.id)
	jeu.selection(champlain,true)
	await create_timer(1.2).timeout
	valider(jeu.terrain.centre.x< -5800 and jeu.terrain.geo.revele(jeu.terrain.geo.km(jeu.terrain.centre)),"Port-Royal découvert")
	await photo("port-royal")
	await ouvrir("site")
	await fermer()
	t.touche(KEY_J)
	jeu.atlas.viser(jeu.terrain.vec(jeu.villes.portroyal.km))
	valider(jeu.atlas.accessible(),"Accès au continent américain")
	await photo("atlas")
	t.touche(KEY_ENTER)
	await t.commander({"type":"depart","mode":"couronne","pays":"ang","difficulte":"normal"})
	valider(jeu.campagne.pays=="ang","Angleterre")
	await photo("angleterre")
	await t.commander({"type":"depart","mode":"quebec","pays":"fra","difficulte":"facile"})
	valider(jeu.campagne.quebec and jeu.troupes[jeu.choix].nom=="Champlain","Québec et Champlain")
	await photo("quebec")
	if not jeu.depart.visible:
		t.touche(KEY_F6)
	await photo("guide")
	if jeu.depart.visible:
		t.touche(KEY_ESCAPE)
	await t.commander({"type":"depart","mode":"capitaine","pays":"por","difficulte":"normal"})
	valider(jeu.bureaux.visible and jeu.bureaux.creation,"Création du capitaine")
	await photo("creation")
	t.clic(Vector2(276,626),MOUSE_BUTTON_WHEEL_DOWN)
	await t.repos()
	await photo("capitaine")
	t.clic(Vector2(422,786),MOUSE_BUTTON_LEFT)
	await t.repos()
	valider(jeu.campagne.get("capitaine",false) and not jeu.bureaux.visible and jeu.campagne.or==85,"Capitaine du Brabant")
	await photo("bruxelles")
	t.touche(KEY_F7)
	await photo("maison")
	await fermer()
	jeu.action("charger")
	await t.repos()
	valider(jeu.campagne.pays=="fra" and jeu.campagne.or==632 and jeu.campagne.affretements.size()==1,"Retour au convoi français")
	jeu.terrain.situer(jeu.campagne.affretements[0].p,4)
	await photo("convoi")
	t.fini=true
	t.sauver("monde100",faits)
	print("Campagne V100 ",t.erreurs)
	quit(0 if t.erreurs.is_empty() else 1)
