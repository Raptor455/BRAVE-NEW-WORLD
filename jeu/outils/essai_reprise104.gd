extends "res://outils/essai_conseil.gd"

# Le test abîme uniquement un profil jetable et exige un point témoin V100.
func parcours():
	if OS.get_environment("BNW_TEST_REPRISE")!="104" or not FileAccess.file_exists("user://temoin-v100.json"):
		quit(2)
		return
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil=jeu.conseil
	await repos()
	var s=jeu.session
	var cle: String=jeu.POINT
	var temoin := FileAccess.get_file_as_string("user://temoin-v100.json")
	verifier(s.publier(cle,temoin),"Point témoin")
	verifier(not s.lire_point(cle).is_empty(),"Lecture du point V100")
	jeu.pont.ajouter({"type":"pas","n":64})
	await repos()
	jeu.action("charger")
	await repos()
	verifier(jeu.campagne.jour==0,"Reprise V100 en jeu")
	for i in 2:
		jeu.pont.ajouter({"type":"pas","n":64})
		await repos()
		touche(KEY_F5)
		await repos()
		verifier(not s.lire_point(cle).is_empty() and not s.lire_point(cle+".bak").is_empty(),"Sauvegarde et secours "+str(i))
	touche(KEY_F2)
	await photo("apres-archives")
	touche(KEY_ESCAPE)
	var etape: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cle))
	verifier(etape.get("revision")==104,"Format de reprise")
	etape.zoom=11.4
	s.publier(cle,JSON.stringify(etape))
	verifier(s.lire_point(cle).is_empty(),"Altération du cadrage identifiée")
	s.publier(cle,"{")
	s.publier(cle+".tmp","{")
	touche(KEY_F9)
	await photo("secours")
	verifier(s.confirmer=="secours","F9 propose la copie lisible")
	s.action(jeu,"oui")
	await repos()
	verifier(s.secours_utilise and jeu.campagne.jour==1,"Récupération du jour précédent")
	touche(KEY_F5)
	await repos()
	verifier(not s.lire_point(cle).is_empty() and not s.lire_point(cle+".bak").is_empty(),"Réparation du principal")
	jeu.pont.ajouter({"type":"pas","n":64})
	await repos()
	jeu.action("charger")
	await repos()
	verifier(jeu.campagne.jour==1,"Reprise de la copie réparée")
	var rapport := FileAccess.open(dossier.path_join("reprise-104.json"),FileAccess.WRITE)
	rapport.store_string(JSON.stringify({"erreurs":erreurs,"pays":jeu.campagne.pays,"date":jeu.campagne.date}))
	rapport.close()
	print("Reprise V104 ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
