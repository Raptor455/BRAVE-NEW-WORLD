extends "res://outils/controle_batailles.gd"

func stabiliser(r):
	await repos()
	for i in 120:
		if r.fondu>=1.:
			break
		await process_frame
	verifier(r.fondu>=1. and is_equal_approx(r.echelle,r.zoom),"Transition terminée")
	await repos()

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
	await photo("exercices")
	bouton("revue04")
	await repos()
	var r = bataille.revue04
	if r==null:
		quit(1)
		return
	verifier(r.planches.size()==5 and r.POSES==16 and r.ombre!=null,"Ombre et seize poses de marche")
	verifier(r.pose(0)==r.REPOS,"Départ au repos")
	var phases := {}
	for j in r.POSES:
		r.temps = (j+.25)/r.POSES
		phases[r.pose(0)] = true
	verifier(phases.size()==16 and not phases.has(r.REPOS),"Cycle complet")
	r.temps = 12.
	verifier(r.pose(0)==r.REPOS,"Arrivée au repos")
	r.temps = 0.
	for nom in ["ligne","bloc"]:
		bouton(nom+"04")
		await repos()
		var uniques := {}
		for p in r.positions:
			uniques[p] = true
		verifier(uniques.size()==1000 and r.dessines==1000,"1 000 positions distinctes")
		verifier(r.modeles.count(Vector2i(4,0))==2 and r.modeles.count(Vector2i(1,4))==1 and r.modeles.count(Vector2i(3,4))==1,"Quatre officiers")
		verifier(r.modeles.size()==1000 and r.drapeaux.size()==4,"Effectif de la revue")
		var ecran := Rect2(0,76,1600,750)
		for p in r.positions:
			var q: Vector2 = r.MILIEU+p+r.avance()
			verifier(ecran.has_point(q) and ecran.has_point(q-Vector2(0,28)),nom+" sans rognage")
		print(nom," hommes ",r.dessines," positions ",uniques.size()," enseignes ",r.drapeaux.size())
		await photo(nom)
	bouton("ligne04")
	await repos()
	for i in [0,1,3]:
		bouton("cie04/"+str(i))
		await stabiliser(r)
		bouton("vue04/3")
		await stabiliser(r)
		await photo(r.PLANCHES[i])
	bouton("cie04/2")
	await stabiliser(r)
	await photo("compagnie")
	bouton("vue04/2")
	await stabiliser(r)
	await photo("rangs")
	bouton("vue04/3")
	await stabiliser(r)
	await photo("detail")
	var initiale: float = r.souffle(12)
	var fixe: Vector2 = r.positions[12]
	for pays in [1,2,3,0]:
		bouton("nation06/"+str(pays))
		await repos()
		verifier(r.nation==pays and r.positions[12]==fixe and r.temps==0.,"Changement de livrée seul")
		await photo("nation"+str(pays))
	verifier(initiale!=r.souffle(12),"Repos animé")
	bouton("vue04/0")
	await stabiliser(r)
	if "--film04" in OS.get_cmdline_user_args():
		for i in 144:
			if i in [16,42,70]:
				bouton("vue04/"+str([16,42,70].find(i)+1))
			await process_frame
			await RenderingServer.frame_post_draw
			var vue := root.get_texture().get_image()
			verifier(vue.save_jpg(dossier.path_join("image%03d.jpg"%i),.95)==OK,"Séquence de zoom")
		verifier(r.temps==0. and is_equal_approx(r.echelle,7.),"Repos pendant le zoom")
		quit(0 if echecs.is_empty() else 1)
		return
	bouton("pas04")
	await repos()
	var depart := Time.get_ticks_usec()
	for i in 120:
		await process_frame
	var ecoule := Time.get_ticks_usec()-depart
	print("120 images de marche, ms/image ",ecoule/120000.0)
	if r.marche:
		touche(KEY_SPACE)
	await repos()
	var arrete: float = r.temps
	await photo("marche")
	verifier(arrete>0 and arrete==r.temps and not r.marche,"Marche et pause")
	touche(KEY_ESCAPE)
	await repos()
	verifier(bataille.revue04==null,"Retour aux exercices")
	bouton("fermer")
	await repos()
	verifier(not bataille.visible and jeu.troupes==initial and jeu.campagne.jour==jour,"Campagne inchangée")
	print("Erreurs ",echecs)
	arret=true
	quit(0 if echecs.is_empty() else 1)
