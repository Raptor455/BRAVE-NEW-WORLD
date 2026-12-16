extends "res://outils/essai_armees.gd"

func ouvrir(id: String):
	j.action("chercher")
	for c in id:
		appuyer(0,c.unicode_at(0))
	await attente()
	appuyer(KEY_ENTER)
	await attente()
	verifier(j.vue.pilote.choix==id,"Recherche "+id)

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(380).timeout.connect(func():quit(2))
	OS.set_environment("BNW_EXERCICE220","oui")
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or not j.campagne.has("controle190"):
		print("Données de contrôle absentes")
		quit(1)
		return
	var p=j.vue.pilote
	var c: Dictionary=j.campagne.controle190
	verifier(c.lieux.size()==138+p.Royaume.LIEUX.size(),"Catalogue complet")
	await ouvrir("cherbourg")
	await create_timer(.8).timeout
	await capture("cherbourg")
	await bouton("p180:ligne")
	await create_timer(.6).timeout
	await capture("ligne")
	await bouton("p180:fermer")
	await ouvrir("valognes")
	await create_timer(.8).timeout
	await capture("valognes")
	verifier(c.lieux.valognes.get("impact")==3,"Valognes protège trois localités")
	await bouton("p180:fronts")
	await capture("prevoyance")
	await bouton("p180:frontsuite")
	await bouton("p180:fronts")
	await demande({"type":"exercice220"})
	await bouton("p180:fronts")
	await create_timer(.8).timeout
	await capture("front")
	verifier(p.fronts.isoles==3,"Trois sites isolés")
	await bouton("p180:voir/valognes")
	await create_timer(.75).timeout
	await capture("rupture")
	await bouton("p180:fermer")
	await ouvrir("cherbourg")
	await create_timer(.75).timeout
	await capture("isolement")
	c=j.campagne.controle190
	verifier(not c.lieux.cherbourg.relie and c.lieux.cherbourg.duree==6,"Isolement du port")
	await bouton("p180:fronts")
	await bouton("p180:secourir")
	verifier(p.missions.ouvert and p.missions.but=="rouvrir" and p.missions.region=="normandie","Préparation depuis le front")
	await capture("ordre")
	await bouton("m200:confirmer")
	verifier(p.missions.active(j).get("cible")=="valognes","Cible de Sully")
	await bouton("m200:cible")
	await capture("marche")
	for i in 90:
		if j.campagne.arret or not j.campagne.controle190.lieux.valognes.occupe:
			break
		await demande({"type":"pas","n":64})
		if i%10==0:
			print(j.campagne.date," ",p.missions.active(j))
		if j.campagne.controle190.lieux.valognes.attaque=="fra":
			await capture("reprise")
	c=j.campagne.controle190
	print(j.campagne.date," ",p.missions.active(j)," ",c.lieux.cherbourg)
	verifier(c.lieux.cherbourg.relie and c.lieux.cherbourg.duree==8,"Retour des vivres")
	await capture("veille")
	await bouton("m200:ouvrir")
	await ouvrir("cherbourg")
	await create_timer(.7).timeout
	await capture("retour")
	var f:=FileAccess.open(sortie.path_join("bilan220.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs,"mission":p.missions.active(j),"port":c.lieux.cherbourg},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
