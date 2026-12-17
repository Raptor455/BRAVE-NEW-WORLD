extends "res://outils/essai_regiment04.gd"

func parcours():
	if dossier.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	bataille = jeu.bataille
	await repos()
	if not jeu.pont.pret or not profil_isole():
		quit(2)
		return
	var initial: Dictionary = jeu.troupes.duplicate(true)
	var jour: float = jeu.campagne.jour
	touche(KEY_B)
	await repos()
	bouton("champ07")
	await repos()
	var r = bataille.revue04
	if not r:
		quit(1)
		return
	var uniques := {}
	for p in r.positions:
		uniques[p] = true
	verifier(uniques.size()==6000 and r.dessines==6000 and r.drapeaux.size()==24 and r.carres.size()==8 and r.carres[0].surface_get_array_len(0)==6000 and r.carres[7].surface_get_array_len(0)==6000,"6 000 silhouettes et 24 enseignes")
	for profil in r.PROFILS:
		var total := 0
		for n in profil:
			total += n
		verifier(total==250,"Compagnie complète")
	await photo("ensemble")
	if "--film04" in OS.get_cmdline_user_args():
		bouton("pas04")
		for i in 192:
			if i in [54,110,151]:
				bouton("ciel08/"+str([1,2,0][[54,110,151].find(i)]))
			if i in [26,65,99,151]:
				bouton("zoom07/"+str([1,2,3,0][[26,65,99,151].find(i)]))
			await process_frame
			await RenderingServer.frame_post_draw
			var vue := root.get_texture().get_image()
			verifier(vue.save_jpg(dossier.path_join("image%03d.jpg"%i),.95)==OK,"Film")
		verifier(r.dessines==6000 and r.temps>7.,"Vue d'ensemble en marche")
		quit(0 if echecs.is_empty() else 1)
		return
	verifier(r.ville==null and r.fond11==null,"Chargement différé des sièges")
	for nombre in [6000,12000,24000]:
		if nombre!=6000:
			bouton("effectif12")
			await stabiliser(r)
		var points := {}
		for lot in r.lots12():
			for id in r.positions.size():
				points[r.positions[id]+r.extension(lot,floori(id/250.))] = true
		verifier(points.size()==nombre and r.dessines==nombre,"Effectif "+str(nombre))
		bouton("pas04")
		await repos()
		var chrono := Time.get_ticks_usec()
		for image in 120:
			await process_frame
		print("DA-M12 ",nombre," ms/image ",(Time.get_ticks_usec()-chrono)/120000.0)
		await photo("test"+str(nombre))
		bouton("ordre11")
		await repos()
	bouton("effectif12")
	await stabiliser(r)
	# Comparaisons paysagères reproductibles, à météo et caméra identiques.
	bouton("ciel08/1")
	await repos()
	verifier(not r.siege,"Ouverture en plaine")
	var avant: Array[Vector2] = r.positions.duplicate()
	bouton("carte09")
	await stabiliser(r)
	verifier(r.siege and r.dessines==6000 and r.positions!=avant,"Carte de siège")
	await photo("siege")
	r.aller(1.,-1)
	await stabiliser(r)
	touche(KEY_M)
	await repos()
	await photo("ancien_cadre")
	touche(KEY_M)
	r.lire_plan(r.PLAN11.get_center()+r.PLAN11.size*Vector2(.25,0))
	await stabiliser(r)
	verifier(r.vue.is_equal_approx(Vector2(1200,0)) and r.plan_visible,"Navigation sur le plan")
	bouton("zoom07/0")
	await stabiliser(r)
	for i in [1,2,0]:
		var ancienne: Texture2D = r.ville
		bouton("site10/"+str(i))
		await repos()
		verifier(r.variante10==i and r.ville!=ancienne and is_equal_approx(r.zoom,r.VUE11) and r.dessines==6000,"Décor de siège "+str(i))
		await photo(["medieval","renaissance","fort"][i])
	for site in ["cathedrale","palais","mairie","faubourg","ilot"]:
		bouton("visite12")
		await stabiliser(r)
		await photo(site)
	for paire in [["centre07","porte"],["bourg07","quartier"],["zoom07/2","siege_detail"]]:
		bouton(paire[0])
		await stabiliser(r)
		await photo(paire[1])
		if paire[1] in ["porte","quartier"]:
			var cadrage: Vector2 = r.centre
			for i in [1,2,0]:
				bouton("site10/"+str(i))
				await repos()
				verifier(r.centre==cadrage and r.variante10==i,"Cadrage conservé")
				await photo(paire[1]+str(i))
	for plan in [["ruelles",Vector2(1240,-115),3.],["remparts",Vector2(1480,845),1.6]]:
		r.aller(plan[2],-1)
		r.centre = plan[1]
		r.limiter()
		await stabiliser(r)
		await photo(plan[0])
	bouton("zoom07/0")
	await stabiliser(r)
	bouton("ordre11")
	bouton("pas04")
	await repos()
	r.actualiser(12.)
	verifier(r.progression(0)>12. and r.progression(9)==0. and r.progression(12)>12.,"Échelonnement français")
	r.actualiser(110.)
	bataille.queue_redraw()
	verifier(r.temps==120. and not r.marche and r.progression(9)==96.,"Arrivée du dernier groupe")
	await repos()
	await photo("arrivee")
	bouton("ordre11")
	bouton("ordre11")
	verifier(r.priorite==0 and r.temps==0.,"Retour au départ groupé")
	bouton("carte09")
	await stabiliser(r)
	verifier(not r.siege and not r.marche and r.temps==0. and r.positions==avant,"Retour en plaine")
	verifier(r.moulin.get_size()==Vector2(1980,1728),"Planche du moulin")
	for plan in [["plaine",Vector2(-140,-315),6.],["moulin",Vector2(162,-274),8.],["place",Vector2(83,-290),9.],["passage",Vector2(0,0),9.],["coteau",Vector2(-260,-130),4.],["chemin",Vector2(287,-25),7.],["lisiere",Vector2(-655,-99),6.],["berge",Vector2(8,-145),7.],["verger",Vector2(142,-300),7.]]:
		r.aller(plan[2],-1)
		r.centre = plan[1]
		r.limiter()
		await stabiliser(r)
		await photo(plan[0])
	bouton("ciel08/0")
	await repos()
	for paire in [["centre07","pont"],["bourg07","bourg"],["gauche07","france"],["zoom07/1","rangs"],["zoom07/2","figurines"],["zoom07/3","detail"],["droite07","angleterre"]]:
		bouton(paire[0])
		await stabiliser(r)
		await photo(paire[1])
		if paire[1]=="bourg":
			for i in [1,2,0]:
				bouton("ciel08/"+str(i))
				await repos()
				verifier(r.meteo==i and r.temps==0.,"Ambiance indépendante de la marche")
				await photo("ciel"+str(i))
	bouton("zoom07/0")
	await stabiliser(r)
	bouton("pas04")
	await repos()
	bouton("rythme11")
	verifier(r.rythme==2,"Vitesse double")
	bouton("rythme11")
	bouton("rythme11")
	verifier(r.rythme==1,"Vitesse normale")
	var debut := Time.get_ticks_usec()
	for i in 120:
		await process_frame
	print("Ensemble, ms/image ",(Time.get_ticks_usec()-debut)/120000.0)
	touche(KEY_SPACE)
	await repos()
	var t: float = r.temps
	await photo("marche")
	bouton("droite07")
	await stabiliser(r)
	bouton("zoom07/2")
	await stabiliser(r)
	await photo("marche_ang")
	verifier(not r.marche and r.temps==t and t>0.,"Pause")
	touche(KEY_SPACE)
	r.actualiser(97.)
	verifier(r.temps==96. and not r.marche and r.deplacement(0).x==960. and r.deplacement(12).x==-960.,"Marche complète en plaine")
	r.aller(1.,-1)
	await stabiliser(r)
	await photo("val")
	touche(KEY_ESCAPE)
	await repos()
	bouton("fermer")
	await repos()
	verifier(not bataille.visible and jeu.troupes==initial and jeu.campagne.jour==jour,"Campagne inchangée")
	print("Erreurs ",echecs)
	arret = true
	quit(0 if echecs.is_empty() else 1)
