extends "res://outils/essai_conseil.gd"

# Copier avec essai_conseil.gd sur une édition V100 jetable, dans un profil
# isolé. Ce témoin sert ensuite à essai_reprise104.gd dans le même profil.
func parcours():
	if OS.get_environment("BNW_TEST_REPRISE")!="104" or FileAccess.file_exists("user://essai-1607-v1.json"):
		quit(2)
		return
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil=jeu.conseil
	await repos()
	jeu.action("paris")
	await process_frame
	touche(KEY_F5)
	await repos()
	verifier(FileAccess.file_exists(jeu.POINT),"Point F5 V100")
	var v100 := FileAccess.get_file_as_string(jeu.POINT)
	var original := FileAccess.open("user://temoin-v100.json",FileAccess.WRITE)
	original.store_string(v100)
	original.close()
	touche(KEY_F2)
	await photo("avant-archives")
	touche(KEY_ESCAPE)
	touche(KEY_G)
	await repos()
	await bouton("page:cours")
	var i: int=conseil.etat.cours.find_custom(func(q):return q.id=="por")
	await bouton("catalogue")
	await photo("avant-catalogue")
	await bouton("lieu:"+str(i))
	await photo("avant-portugal")
	await bouton("puissances")
	await photo("avant-alliances")
	await bouton("acte:1")
	await bouton("signer")
	await photo("avant-sceau")
	print("Témoin V100 ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
