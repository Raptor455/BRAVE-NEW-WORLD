extends "res://outils/essai_armees.gd"

# Même parcours de campagne pour la référence et l'amirauté V44.
# Aucune flotte n’est injectée. Le profil et la copie du projet sont isolés.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("BNW_MESURES et BNW_PROFIL_ISOLE=oui requis.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(360).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var m = j.marine
	appuyer(KEY_N)
	await attente()
	var amiral := int(m.flotte)
	verifier(m.escadres[amiral].port=="brest","Escadre du Ponant à Brest")
	await capture("brest")
	await bouton("mer:escadres")
	await capture("ponant")
	var reference := OS.get_environment("BNW_REFERENCE")=="oui"
	if not reference:
		await bouton("mer:filtre:guides")
		verifier(m.liste().is_empty(),"Aucune flotte à suivre")
		await capture("sans-voisine")
		await bouton("mer:filtre:toutes")
	await bouton("mer:annuler")
	for port in ["dieppe","marseille","bayonne","calais"]:
		var type := "sloop" if port in ["dieppe","marseille"] else "flute"
		await demande({"type":"marine","ordre":"construire","port":port,"navire":type})
	for i in 12:
		await demande({"type":"pas","n":64})
	verifier(m.escadres.size()==5 and j.campagne.or==650,"Cinq escadres en douze jours pour 50 or")
	await bouton("mer:escadres")
	await capture("registre")
	if not reference:
		var avant := JSON.stringify(m.escadres)
		var requetes: int = j.pont.mesures.size()
		await bouton("mer:filtre:transports")
		verifier(m.liste().size()==3,"Trois escadres avec places libres")
		await bouton("mer:tri:places")
		verifier(m.escadres[m.liste().front()].capacite==5,"Plus grande capacité en premier")
		await capture("transports")
		await bouton("mer:tri:places")
		verifier(m.escadres[m.liste().front()].capacite==3,"Tri inverse des places")
		await bouton("mer:filtre:escortes")
		verifier(m.liste().size()==3,"Trois escortes armées")
		await bouton("mer:tri:vitesse")
		for i in range(1,m.liste().size()):
			verifier(m.escadres[m.liste()[i-1]].vitesse>=m.escadres[m.liste()[i]].vitesse,"Tri par allure")
		await capture("escortes")
		await bouton("mer:filtre:toutes")
		await bouton("mer:tri:distance")
		verifier(m.page==0 and m.liste().front()==amiral,"Distances mesurées depuis l’escadre active")
		for i in range(1,m.liste().size()):
			verifier(m.km_entre(m.escadres[amiral],m.escadres[m.liste()[i-1]])<=m.km_entre(m.escadres[amiral],m.escadres[m.liste()[i]]),"Ordre par distance")
		await capture("distance")
		await bouton("mer:page:1")
		verifier(m.page==1,"Deuxième page du registre trié")
		verifier(avant==JSON.stringify(m.escadres) and j.pont.mesures.size()==requetes,"Consultation locale sans ordre ni modification de la flotte")
		var autre := int(m.liste().back())
		await bouton("mer:choisir:"+str(autre))
		verifier(m.flotte==autre and m.liste().front()==autre and m.page==0,"Recalcul des distances après sélection")
		await bouton("mer:carte")
		verifier(not m.groupe and j.terrain.ecran(m.escadres[autre].p).distance_to(Vector2(800,450))<1,"Retour sur la carte")
		await bouton("mer:escadres")
		if m.page:
			await bouton("mer:page:0")
		await bouton("mer:choisir:"+str(amiral))
		await bouton("mer:preparer:separer")
		await bouton("mer:appliquer")
		var convoi := int(m.flotte)
		verifier(m.escadres[convoi].sillage==amiral,"Convoi détaché")
		await bouton("mer:detacher")
		await bouton("mer:filtre:guides")
		verifier(m.liste()==[amiral],"Seule escorte à portée")
		await capture("suivre")
		await bouton("mer:rallier:"+str(amiral))
		verifier(m.escadres[convoi].sillage==amiral,"Ordre de suivi depuis le registre filtré")
		await bouton("mer:filtre:escortes")
		await bouton("mer:choisir:"+str(amiral))
		if m.flotte!=amiral:
			push_error("L’escadre de tête doit être sélectionnée.")
			quit(1)
			return
		await bouton("mer:preparer:reunir")
		verifier(m.liste().has(convoi),"La confirmation montre les flûtes même si le filtre les masquait")
		await capture("reunion")
		await bouton("mer:appliquer")
		verifier(m.escadres.size()==5 and m.escadres[amiral].nombre==5 and j.campagne.or==650,"Aucun navire ni or perdu")
	var fichier := FileAccess.open(sortie.path_join("parcours-v44.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"scenario":1607,"pays":"fra","etapes":bilan,"erreurs":erreurs},"  "))
	fichier.close()
	print("Fin du registre des escadres ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
