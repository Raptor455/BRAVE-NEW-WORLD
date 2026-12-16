extends "res://outils/essai_150.gd"

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(150).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or j.campagne.is_empty():
		quit(2)
		return
	var v=j.couronnes
	appuyer(KEY_F10)
	await attente()
	verifier(v.visible and v.etat150.actif,"Accès direct")
	await capture("rangs170")
	await clic120("section:7")
	verifier(v.dossier.get("onglet","")=="livret","Livret")
	await capture("livret170")
	await signer150("exercice")
	verifier(j.campagne.or==685,"Exercice payé une fois")
	await signer150("prioritaire")
	await capture("exercice170")
	await clic120("unite")
	verifier(v.dossier.unite==1,"Autre livret")
	await clic120("section:0")
	verifier(v.dossier.id=="1","Retour au régiment choisi")
	await clic120("section:1")
	await signer150("second")
	await clic120("ligne:1")
	await capture("officier170")
	await signer150("promesse")
	verifier("juin" in v.dossier.detail,"Échéance")
	await capture("engagement170")
	await signer150("promo")
	verifier(j.troupes.size()==4,"Promotion")
	await clic120("section:5")
	await signer150("initiative")
	await capture("autonomie170")
	await clic120("ligne:discipline")
	await capture("discipline170")
	await clic120("section:4")
	await signer150("renfort")
	await signer150("premiere")
	await capture("renfort170")
	await clic120("section:3")
	await capture("paris170")
	await clic120("ligne:bordeaux")
	await capture("bordeaux170")
	await clic120("retour")
	j.selection(2,true)
	await demande({"type":"apercu","id":2,"vers":"chambery"})
	await demande({"type":"ordre","id":2,"vers":"chambery","jour":j.projet.get("jour",0),"autorisation":j.projet.get("autorisation","sav")})
	for i in 10:
		await demande({"type":"pas","n":64})
		if j.troupes[2].lieu=="chambery":
			break
	verifier(j.troupes[2].lieu=="chambery","Arrivée de Lesdiguières")
	j.selection(2,true)
	await capture("chambery170")
	await demande({"type":"bataille","action":"choix","id":2})
	await demande({"type":"bataille","action":"siege","confirmer":true})
	await demande({"type":"bataille","action":"ouvrir","mode":"terre"})
	await capture("siege170")
	await demande({"type":"bataille","action":"auto"})
	for i in 365:
		if j.bataille.etat.get("rapport"):
			break
		await demande({"type":"bataille","action":"pas","n":100})
	verifier(bool(j.bataille.etat.get("rapport")!=null),"Résultat de l’assaut")
	await capture("rapport170")
	await demande({"type":"bataille","action":"retour"})
	if j.troupes.has(2):
		j.selection(2,true)
		appuyer(KEY_F10)
		await clic120("section:7")
		verifier("Chambéry" in str(v.dossier.lignes),"Souvenir du siège")
		for l in v.dossier.lignes:
			if "Chambéry" in l.texte:
				await clic120("ligne:"+str(l.id))
				break
		await capture("souvenir170")
	var fichier:=FileAccess.open(sortie.path_join("bilan170.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs},"  "))
	fichier.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
