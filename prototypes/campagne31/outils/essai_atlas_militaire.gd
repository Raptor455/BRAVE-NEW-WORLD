extends "res://outils/essai_tactique91.gd"

# Même scène, mêmes centres et mêmes zooms sur les deux révisions.
func parcours():
	if not "--atlas" in OS.get_cmdline_user_args():
		await super.parcours()
		return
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
	for z in [.38,1.3,3.,16.]:
		jeu.terrain.situer(jeu.villes.paris.p,z)
		await create_timer(.65).timeout
		await repos()
		var f: Vector2 = jeu.vue.fanion(jeu.troupes[1])
		if z<1.6:
			jeu.selection(2,false)
			await repos()
			clic(f+Vector2(32,0))
		else:
			clic(f)
		await repos()
		verifier(jeu.choix==1,"Fanion de Sully")
		print("Paris ",jeu.campagne.date," ",jeu.terrain.zoom," ",jeu.terrain.centre)
		await photo("carte-"+str(z))
	verifier(jeu.troupes==initial,"Troupes inchangées")
	touche(KEY_B)
	await repos()
	bouton("terre")
	await repos()
	if bataille.etat.get("phase")!="jeu":
		quit(2)
		return
	touche(KEY_A)
	await repos()
	var soldats: Array = bataille.elus()
	var point: Vector2 = bataille.position_piece(soldats[soldats.size()/2])
	for z in [.66,1.26,2.5,7.]:
		bataille.centre = point
		bataille.zoom = z
		bataille.queue_redraw()
		await repos()
		verifier(bataille.elus().size()==soldats.size() and bataille.etat.temps==0,"Sélection en pause")
		print("Exercice ",bataille.zoom," ",bataille.centre)
		await photo("terre-"+str(z))
	arret=true
	print("Erreurs ",echecs)
	quit(0 if echecs.is_empty() else 1)
