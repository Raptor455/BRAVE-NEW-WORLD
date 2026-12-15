extends "res://outils/essai_conseil.gd"

func parcours():
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil=jeu.conseil
	await repos()
	jeu.action("paris")
	await process_frame
	touche(KEY_G)
	await repos()
	await bouton("page:cours")
	var i: int=conseil.etat.cours.find_custom(func(q):return q.id=="por")
	await bouton("catalogue")
	await photo("apres-catalogue")
	await bouton("lieu:"+str(i))
	await photo("apres-portugal")
	await bouton("puissances")
	await photo("apres-alliances")
	await bouton("acte:1")
	await bouton("signer")
	await photo("apres-sceau")
	await bouton("annuler")
	await bouton("traites")
	var couts := []
	for duree in [12,6,60,24]:
		await bouton("duree:"+str(duree))
		var acte: Dictionary=conseil.liste_actes()[2]
		verifier(acte.effet.contains(str(duree)+" mois"),"Durée choisie "+str(duree))
		couts.append([duree,acte.cout])
		if duree==60:
			await photo("apres-60")
	await photo("apres-24")
	await signer(2)
	var traite: Dictionary=conseil.selection()
	verifier(traite.lignes.size()==6 and traite.lignes[4].valeur.contains("1609"),"Contrat de 24 mois")
	await photo("apres-signature")
	await diplomatie()
	var resultat := FileAccess.open(dossier.path_join("diplomatie-109.json"),FileAccess.WRITE)
	resultat.store_string(JSON.stringify({"erreurs":erreurs,"couts":couts,"relations":relations}))
	resultat.close()
	print("Diplomatie 109 ",couts," ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
