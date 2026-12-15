extends SceneTree

func _initialize():
	call_deferred("essai")

func essai():
	if OS.get_environment("BNW_ARCHIVES_TEST")=="" or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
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
	var s=jeu.session
	t.touche(KEY_F2)
	await t.photo("partie")
	await t.cliquer("session:bibliotheque")
	await t.repos()
	t.verifier(s.rayon.get("total",-1)==0,"Dossier de test vide")
	await t.photo("vide")
	await t.cliquer("session:exporter")
	await t.repos()
	t.verifier(s.message.begins_with("Copie créée"),"Premier export")
	await t.cliquer("session:retour")
	for i in 4:
		await t.commander({"type":"pas","n":64})
		t.touche(KEY_F2)
		await t.cliquer("session:exporter")
		await t.repos()
		if i<3:
			await t.cliquer("session:retour")
	await t.cliquer("session:bibliotheque")
	await t.repos()
	if s.rayon.get("total")!=5:
		print("Menu ",s.message,s.rayon)
		quit(1)
		return
	await t.photo("rayon")
	t.verifier(s.rayon.volumes[0].jour==4 and s.rayon.volumes.size()==4,"Quatre derniers exports")
	await t.cliquer("session:suivante")
	await t.repos()
	t.verifier(s.rayon.page==1 and s.rayon.volumes[0].jour==0,"Le 1er mars en seconde page")
	await t.cliquer("session:choix/0")
	await t.repos()
	t.verifier(s.copie.get("jour")==0 and jeu.campagne.jour==4,"Vérifier sans remplacer")
	await t.photo("restaurer")
	await t.cliquer("session:non")
	await t.repos()
	t.verifier(s.rayon.page==1 and s.copie.is_empty(),"Annuler sans quitter la page")
	await t.cliquer("session:choix/0")
	await t.repos()
	await t.cliquer("session:importer")
	await t.repos()
	t.verifier(not s.ouverte and jeu.campagne.jour==0 and jeu.campagne.or==700,"Retour au 1er mars")
	t.touche(KEY_F2)
	await t.cliquer("session:bibliotheque")
	await t.repos()
	await t.photo("secours")
	if s.rayon.is_empty() or s.rayon.volumes.is_empty():
		quit(1)
		return
	t.verifier(s.rayon.total==6 and s.rayon.volumes[0].secours and s.rayon.volumes[0].jour==4,"Conservation du 5 mars")
	await t.cliquer("session:choix/0")
	await t.repos()
	await t.cliquer("session:importer")
	await t.repos()
	t.verifier(not s.ouverte and jeu.campagne.jour==4,"Rouvrir le 5 mars")
	await t.photo("retour")
	print("Bibliothèque ",jeu.campagne.date," ",t.erreurs)
	t.fini=true
	quit(0 if t.erreurs.is_empty() else 1)
