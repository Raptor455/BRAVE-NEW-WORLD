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
	for i in 5:
		t.touche(KEY_F1)
		await t.cliquer("livre:chapitre/"+str(i))
		await t.photo("livre"+str(i))
		if i==0:
			t.touche(KEY_TAB)
			await t.photo("touches")
			t.verifier(jeu.livre.touches,"Raccourcis")
			await t.cliquer("livre:touches")
		await t.cliquer("livre:ouvrir")
		await t.repos()
		match i:
			0:
				t.verifier(jeu.fiche,"Accès à la revue")
				t.touche(KEY_ESCAPE)
			1:
				t.verifier(jeu.conseil.greniers.actif,"Accès aux marchés")
				t.touche(KEY_X)
			2:
				t.verifier(jeu.marine.active and jeu.marine.escales,"Accès aux escales")
				t.touche(KEY_N)
			3:
				t.verifier(jeu.registre.ouvert and jeu.registre.depeches.actif,"Accès aux dépêches")
				t.touche(KEY_ESCAPE)
			4:
				t.verifier(jeu.session.ouverte,"Accès aux archives")
				t.touche(KEY_ESCAPE)
		await t.repos()
		t.verifier(not jeu.aide and jeu.campagne.or==700 and jeu.campagne.jour==0 and jeu.troupes[jeu.choix].route.is_empty(),"Sans ordre automatique")
	t.touche(KEY_F1)
	t.touche(KEY_RIGHT)
	t.verifier(jeu.livre.chapitre==0,"Navigation circulaire")
	t.touche(KEY_ESCAPE)
	t.fini=true
	print("Livre ",t.erreurs)
	quit(0 if t.erreurs.is_empty() else 1)
