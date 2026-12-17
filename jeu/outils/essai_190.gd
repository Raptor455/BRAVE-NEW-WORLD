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
	OS.set_environment("BNW_EXERCICE190","oui")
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
	var or_avant: float=j.campagne.or
	await ouvrir("caen")
	await create_timer(.45).timeout
	await capture("caen-paix")
	await bouton("p180:voisins")
	await capture("liaisons")
	await bouton("p180:voisins")
	await bouton("p180:renforcer")
	verifier(j.campagne.controle190.lieux.caen.renfort and j.campagne.or==or_avant-10,"Renfort et prix")
	await capture("caen-renfort")
	await bouton("p180:retirer")
	verifier(not j.campagne.controle190.lieux.caen.renfort and j.campagne.or==or_avant-10,"Retrait sans remboursement")
	await bouton("p180:fermer")
	await ouvrir("falaise")
	await bouton("p180:renforcer")
	await capture("falaise")
	await bouton("p180:fermer")
	await ouvrir("caen")
	await demande({"type":"exercice190"})
	for i in 4:
		await demande({"type":"pas","n":64})
	c=j.campagne.controle190
	print("Siège ",c.lieux.caen," ",c.provinces["Pays de Caen"])
	verifier(c.lieux.caen.attaque!="" and not c.lieux.caen.occupe and c.provinces["Pays de Caen"].conteste,"Siège en cours")
	await capture("caen-siege")
	appuyer(KEY_Z)
	await attente()
	await capture("regions-siege")
	await bouton("p180:voir/caen")
	verifier(p.choix=="caen","Accès depuis alerte")
	await capture("alerte")
	appuyer(KEY_Z)
	await attente()
	await ouvrir("caen")
	for i in 4:
		await demande({"type":"pas","n":64})
	c=j.campagne.controle190
	print("Après huit jours ",c.lieux.caen," ",c.provinces["Pays de Caen"])
	verifier(c.lieux.caen.occupe and c.provinces["Pays de Caen"].conteste and c.lieux.falaise.pays=="fra","Occupation partielle")
	await capture("caen-occupe")
	await bouton("p180:ordre")
	verifier(j.projet.get("localite","")=="caen","Secours proposé")
	await capture("secours")
	await bouton("valider")
	verifier(not j.troupes[1].route.is_empty(),"Sully en route vers Caen")
	await ouvrir("caen")
	for i in 75:
		await demande({"type":"pas","n":64})
		var progression: Dictionary=j.campagne.controle190.lieux.caen
		if progression.attaque=="fra" and progression.jours==4:
			await capture("contre-siege")
		if j.campagne.arret or progression.pays=="fra":
			break
	c=j.campagne.controle190
	print("Secours ",j.campagne.date," ",c.lieux.caen," ",j.campagne.arret)
	verifier(c.lieux.caen.pays=="fra" and j.troupes[1].route.is_empty(),"Reprise par Sully après sa marche")
	await capture("caen-reprise")
	await bouton("p180:fermer")
	await ouvrir("poissy")
	await capture("poissy")
	var fichier:=FileAccess.open(sortie.path_join("bilan190.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs,"province":c.provinces["Pays de Caen"]},"  "))
	fichier.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
