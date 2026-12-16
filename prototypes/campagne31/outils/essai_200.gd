extends "res://outils/essai_armees.gd"

func mission() -> Dictionary:
	return j.vue.pilote.missions.active(j)

func jour():
	await demande({"type":"pas","n":64})

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(390).timeout.connect(func():quit(2))
	OS.set_environment("BNW_EXERCICE190","oui")
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or not j.campagne.has("missions200"):
		print("Données de mission absentes")
		quit(1)
		return
	var p=j.vue.pilote
	await create_timer(.45).timeout
	await capture("avant")
	appuyer(KEY_W)
	await attente()
	verifier(p.missions.ouvert,"Ouverture au clavier")
	await capture("ordres")
	await bouton("m200:picardie")
	await bouton("m200:confirmer")
	print("Défense ",mission()," ",j.avis)
	verifier(mission().get("region")=="picardie","Défense picarde")
	await capture("defense")
	await bouton("m200:modifier")
	await bouton("m200:seine")
	await bouton("m200:confirmer")
	verifier(mission().get("action")=="seine","Mission Seine")
	await bouton("m200:cible")
	await capture("seine")
	appuyer(KEY_ESCAPE)
	await attente()
	verifier(not p.missions.ouvert and not mission().is_empty(),"Fermer sans annuler")
	j.proposer("rouen")
	await attente()
	verifier(not j.projet.is_empty() and not mission().is_empty(),"Aperçu non destructif")
	await capture("manuel")
	await bouton("valider")
	verifier(mission().is_empty() and not j.troupes[1].route.is_empty(),"Priorité manuelle")
	await bouton("m200:ouvrir")
	await capture("halte")
	appuyer(KEY_H)
	await attente()
	verifier(j.troupes[1].route.is_empty(),"Halte")
	await bouton("m200:reprendre")
	await bouton("m200:normandie")
	await bouton("m200:confirmer")
	verifier(mission().get("cible","")=="" and not mission().is_empty(),"Veille en paix")
	await capture("veille")
	await bouton("m200:annuler")
	verifier(mission().is_empty(),"Fin du mandat")
	await demande({"type":"exercice190"})
	await jour()
	await bouton("m200:defendre")
	await bouton("m200:normandie")
	await bouton("m200:confirmer")
	print("Secours ",mission()," ",j.avis)
	verifier(mission().get("cible")=="caen","Secours au fort assiégé")
	await bouton("m200:cible")
	await capture("secours")
	await bouton("m200:annuler")
	for i in 7:
		await jour()
	verifier(j.campagne.controle190.lieux.caen.occupe,"Chute de Caen")
	await bouton("m200:reprendre")
	await bouton("m200:normandie")
	await capture("choix")
	await bouton("m200:confirmer")
	await capture("reconquete")
	var cibles:=[]
	var precedent:="?"
	for i in 100:
		var cible: String=mission().get("cible","")
		if cible!=precedent:
			print(j.campagne.date," ",mission()," ",j.campagne.controle190.provinces["Pays de Caen"])
			cibles.append(cible)
			precedent=cible
			if cible=="bretteville":
				await capture("bretteville")
		if j.campagne.arret or mission().is_empty() or cible=="":
			break
		await jour()
		if j.campagne.controle190.lieux.caen.attaque=="fra" and j.campagne.controle190.lieux.caen.jours==4:
			await capture("reprise")
	var province: Dictionary=j.campagne.controle190.provinces["Pays de Caen"]
	print("Objectifs ",cibles," ",province," ",mission())
	verifier(cibles.has("caen") and cibles.has("bretteville") and not province.conteste and province.perte==0,"Reconquête des deux lieux")
	verifier(not mission().is_empty() and mission().get("cible","")=="","Veille après reconquête")
	await capture("victoire")
	await bouton("m200:annuler")
	await bouton("p180:mode")
	await capture("regions")
	var f:=FileAccess.open(sortie.path_join("bilan200.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"cibles":cibles,"erreurs":erreurs,"province":province},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
