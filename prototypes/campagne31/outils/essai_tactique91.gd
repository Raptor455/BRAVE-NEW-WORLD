extends "res://outils/controle_batailles.gd"

# Parcours d'exercice sur profil neuf, exclusivement par les touches et boutons.
func raccourci(code: int, ctrl:=false, maj:=false):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	e.shift_pressed = maj
	jeu._input(e)

func photo(nom: String):
	await super.photo(nom)
	if nom=="chambery-citadelle":
		var lieu: Dictionary = bataille.etat.place
		var acces: Array = lieu.postes + lieu.entrees
		verifier(not acces.is_empty(),"Postes et passages présents")
		for i in acces.size()+1:
			if acces.is_empty():
				break
			if i==0:
				bouton("portes")
			else:
				touche(KEY_P)
			await repos()
			var index := i%acces.size()
			verifier(bataille.repere==index and bataille.centre.distance_to(bataille.vec(acces[index]))<1,"Accès "+str(i))
			verifier(bataille.etat.temps==0,"Inspection en pause")
			if i==0:
				await super.photo("chambery-portes")
		bouton("citadelle")
		verifier(bataille.repere==-1,"Retour au centre")

func parcours():
	if dossier.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	if "--campagne" in OS.get_cmdline_user_args():
		await super.parcours()
		return
	DirAccess.make_dir_recursive_absolute(dossier)
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	bataille = jeu.bataille
	print("GPU ",RenderingServer.get_video_adapter_name())
	await repos()
	if not jeu.pont.pret or not profil_isole():
		quit(2)
		return
	var initial: Dictionary = jeu.troupes.duplicate(true)
	var jour: float = jeu.campagne.jour
	for mode in ["terre","mer"]:
		touche(KEY_B)
		await repos()
		bouton(mode)
		await repos()
		if bataille.etat.phase!="jeu":
			print("Indisponible ",bataille.etat)
			quit(2)
			return
		print(mode," ",bataille.etat.date," ",bataille.etat.titre," ",bataille.etat.pays," ",bataille.etat.depart)
		print(bataille.etat.groupes)
		touche(KEY_A)
		await photo(mode+"-ensemble")
		if not "--temoin" in OS.get_cmdline_user_args():
			await manoeuvres(mode)
		touche(KEY_ESCAPE)
		await repos()
		bouton("fermer")
		await repos()
		verifier(not bataille.visible and jeu.troupes==initial and jeu.campagne.jour==jour,"Conservation "+mode)
	print("Erreurs ",echecs)
	arret=true
	quit(0 if echecs.is_empty() else 1)

func compatibles(masque: int) -> Array:
	return bataille.elus().filter(func(p): return bataille.compatible(p,masque))

func manoeuvres(mode: String):
	verifier(bataille.raccourcis.is_empty(),"Groupes vierges "+mode)
	var toutes: Array = bataille.selection.duplicate()
	var liste: Array = bataille.groupes_amis()
	verifier(liste.size()>=2,"Au moins deux régiments ou escadres")
	if liste.size()<2:
		return
	bouton("g:"+str(liste[0]))
	await repos()
	var premier: Array = bataille.selection.duplicate()
	raccourci(KEY_1,true)
	bouton("g:"+str(liste[1]))
	await repos()
	var autre: Array = bataille.selection.duplicate()
	bouton("num:9")
	await repos()
	touche(KEY_1)
	verifier(bataille.selection==premier and bataille.cadence==0,"Rappel sans démarrer "+mode)
	raccourci(KEY_9,false,true)
	verifier(bataille.selection.size()==premier.size()+autre.size(),"Ajout par Maj "+mode)
	bouton("num:9")
	verifier(bataille.selection==autre,"Rappel par clic "+mode)
	touche(KEY_A)
	verifier(bataille.selection==toutes,"Toutes les unités "+mode)
	bouton("ensemble")
	await repos()
	if mode=="mer":
		touche(KEY_H)
		verifier(jeu.pont.libre(),"Aucun ordre terrestre envoyé en mer")
		bouton("o:colonne")
		await repos()
		verifier(bataille.elus().all(func(p): return p[10]=="colonne"),"Formation navale")
		await photo("mer-groupes")
		return
	for masque in [1,2,4,8]:
		verifier(not compatibles(masque).is_empty(),"Posture disponible "+str(masque))
	verifier(bataille.etat.pieces.all(func(p): return not p[2] or p[13]==null),"Ordres privés")
	touche(KEY_G)
	await repos()
	verifier(compatibles(1).all(func(p): return p[13][1]=="salve"),"Cycle G")
	bouton("ps:hold")
	await repos()
	verifier(compatibles(1).all(func(p): return p[13][1]=="hold" and p[11]!="hold"),"Mode retenu distinct de Tenir")
	touche(KEY_G)
	await repos()
	verifier(compatibles(1).all(func(p): return p[13][1]=="roul"),"Retour au mode initial")
	touche(KEY_H)
	touche(KEY_C)
	await repos()
	verifier(compatibles(2).all(func(p): return p[13][2]),"Hérisson")
	verifier(compatibles(8).all(func(p): return p[13][4]),"Caracole")
	await photo("terre-postures")
	bouton("ps:h")
	bouton("ps:carac")
	await repos()
	verifier(compatibles(2).all(func(p): return not p[13][2]) and compatibles(8).all(func(p): return not p[13][4]),"Postures réversibles")
	touche(KEY_1)
	await repos()
	var q: Array = bataille.elus()[0]
	clic(bataille.ecran(bataille.position_piece(q)),MOUSE_BUTTON_LEFT,true)
	raccourci(KEY_4,true)
	touche(KEY_A)
	touche(KEY_4)
	verifier(bataille.selection.size()==1 and bataille.par_carre,"Rappel du carré isolé")
	touche(KEY_G)
	await repos()
	touche(KEY_A)
	verifier(compatibles(1).filter(func(p): return p[13][1]=="salve").size()==1,"Un seul carré reçoit l'ordre")
	touche(KEY_B)
	await repos()
	verifier(compatibles(4).all(func(p): return p[13][3]),"Retranchement demandé")
	bataille.envoyer("pas",{"n":60})
	await repos()
	verifier(compatibles(4).any(func(p):return p[13][6]>0),"Avancement des travaux selon le moteur")
	await photo("terre-travaux")
