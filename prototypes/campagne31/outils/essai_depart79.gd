extends "res://outils/essai_conseil.gd"

# Parcours réel F4, F2 et F6 sur une campagne et des archives isolées.
var depart_natif

func choisir(cle: String):
	await process_frame
	await process_frame
	if not depart_natif.zones.has(cle):
		verifier(false,"Zone absente "+cle+" dans "+depart_natif.mode+" "+depart_natif.message)
		quit(1)
		return
	clic(depart_natif.zones[cle].get_center(),MOUSE_BUTTON_LEFT)
	await repos()

func capture(nom: String):
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	var code := im.save_png(dossier.path_join("depart-79-"+nom+".png"))
	verifier(code==OK and im.get_size()==Vector2i(1600,900),"Capture "+nom)

func parcours():
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	depart_natif = jeu.depart
	await repos()
	if not jeu.pont.pret:
		push_error("Liaison indisponible")
		quit(2)
		return
	touche(KEY_F4)
	await choisir("pays:ang")
	await choisir("dif:difficile")
	await capture("puissances")
	touche(KEY_ENTER)
	touche(KEY_ENTER)
	verifier(depart_natif.visible and jeu.campagne.pays=="fra","Entrée ne remplace jamais la campagne")
	await choisir("retour")
	verifier(depart_natif.visible and depart_natif.confirmer=="","Annulation de la confirmation")
	await choisir("commencer")
	await choisir("valider")
	verifier(not depart_natif.visible and jeu.campagne.pays=="ang" and jeu.campagne.or==600 and jeu.campagne.difficulte=="difficile","Angleterre difficile")
	await capture("londres")
	touche(KEY_F2)
	await repos()
	verifier(jeu.session.ouverte,"Archives accessibles")
	jeu.session.action(jeu,"exporter")
	await repos()
	verifier(jeu.session.message.contains("Angleterre-1607"),"Archive anglaise")
	jeu.session.action(jeu,"bibliotheque")
	await repos()
	await capture("archives")
	touche(KEY_ESCAPE)
	touche(KEY_F4)
	await choisir("mode:capitaine")
	await capture("capitaine")
	await choisir("mode:quebec")
	await capture("quebec")
	await choisir("commencer")
	await choisir("valider")
	verifier(jeu.campagne.quebec and jeu.campagne.jour==482 and jeu.campagne.difficulte=="facile","Départ guidé et difficulté de Québec")
	verifier(depart_natif.visible and depart_natif.mode=="suivi","Journal ouvert")
	await capture("champlain")
	await choisir("guide:0")
	verifier(depart_natif.guide.etape==1 and jeu.choix==depart_natif.guide.chef,"Sélection de Champlain")
	await choisir("guide:0")
	verifier(depart_natif.guide.attente!="","Marche demandée")
	touche(KEY_ESCAPE)
	for i in 9:
		jeu.pont.ajouter({"type":"pas","n":64})
		await repos()
		if not depart_natif.guide.attente:
			break
	touche(KEY_F6)
	await repos()
	verifier(depart_natif.guide.actions.size()==1 and depart_natif.guide.actions[0].id=="fonder","Arrivée à Beaupré")
	await choisir("guide:0")
	await capture("beaupre")
	await choisir("valider")
	verifier(jeu.campagne.or==580 and depart_natif.guide.habitants==60,"Poste fondé")
	await choisir("guide:0")
	await capture("convoi")
	await choisir("valider")
	verifier(jeu.campagne.or==530 and depart_natif.guide.etape==3,"Convoi des Greniers")
	await choisir("guide:0")
	await choisir("valider")
	await capture("ambassade")
	var guide: Dictionary = depart_natif.guide
	verifier(guide.attente=="Ambassade en cours","Ambassade envoyée")
	touche(KEY_ESCAPE)
	touche(KEY_F4)
	await choisir("pays:por")
	await choisir("commencer")
	await choisir("valider")
	verifier(jeu.campagne.pays=="por" and jeu.campagne.or==450 and depart_natif.guide.is_empty(),"Portugal après la partie guidée")
	touche(KEY_F4)
	await choisir("mode:capitaine")
	await choisir("commencer")
	await choisir("valider")
	await repos()
	verifier(not depart_natif.visible and jeu.bureaux.visible,"Relais au panneau de création")
	await capture("creation")
	var resultat := {"erreurs":erreurs,"guide":guide,"pays":jeu.campagne.pays}
	var rapport := FileAccess.open(dossier.path_join("depart-79-godot.json"),FileAccess.WRITE)
	rapport.store_string(JSON.stringify(resultat))
	rapport.close()
	print("Départ V79 ",resultat)
	quit(0 if erreurs.is_empty() else 1)
