extends SceneTree

func _initialize():
	call_deferred("essai")

func essai():
	var jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	var t=load("res://controle.gd").new()
	jeu.add_child(t)
	t.jeu=jeu
	jeu.essai=t
	await t.repos()
	if not jeu.pont.pret:
		quit(2)
		return
	var b=jeu.vue.bourgs
	var c=jeu.terrain
	t.touche(KEY_I)
	await t.photo("revue")
	var r=jeu.revue
	var u: Dictionary=jeu.troupes[jeu.choix]
	var somme=0
	for n in u.effectifs:
		somme+=n
	t.verifier(r.groupes[0].size()==8 and u.hommes==somme,"Régiments et total")
	t.verifier(r.vitesse>0 and r.vitesse<99,"Allure de la colonne")
	print("Revue ",r.groupes," ",r.vitesse," ",somme)
	await t.cliquer("corps:1")
	await t.photo("pied")
	t.verifier(r.filtre==1 and r.index in r.groupes[1],"Filtre à pied")
	t.touche(KEY_TAB)
	await process_frame
	await process_frame
	t.verifier(r.filtre==2,"Filtre monté")
	t.touche(KEY_DOWN)
	await t.photo("cavalerie")
	t.verifier(r.index in r.groupes[2],"Changement du rang")
	await t.cliquer("force")
	await t.repos()
	t.verifier(jeu.troupes[jeu.choix].allure=="force","Allure modifiée")
	await t.cliquer("norm")
	await t.repos()
	t.verifier(jeu.troupes[jeu.choix].allure=="norm","Retour à la normale")
	await t.cliquer("voir_levee")
	await t.repos()
	t.verifier(not jeu.fiche and jeu.armees.mode=="atelier","Atelier")
	t.touche(KEY_ESCAPE)
	await t.repos()
	t.sauver("suivi60",{"erreurs":t.erreurs,"jour":jeu.campagne.jour})
	print("Fin du contrôle ",t.erreurs)
	t.fini=true
	quit(0 if t.erreurs.is_empty() else 1)
