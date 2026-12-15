extends "res://outils/essai_armees.gd"

# Le voyage est préparé et confirmé avec l'Amirauté du scénario de référence.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(210).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var m=j.marine
	var w=m.monde
	appuyer(KEY_N)
	await attente()
	var id := int(m.flotte)
	verifier(m.escadres[id].port=="brest" and j.villes.has("portroyal"),"Les deux ports français sont visibles")
	var centre: Vector2=j.terrain.centre
	await bouton("mer:monde")
	verifier(w.actif and w.ports.size()>7,"Carte de l’Atlantique et liste des ports")
	if not w.actif or not w.ports.size():
		quit(1)
		return
	await capture("grand-large")
	await bouton("large/apres")
	verifier(w.page==1,"Page suivante")
	await bouton("large/filtre/1")
	verifier(w.page==0 and w.selection.any(func(p):return p.id=="portroyal"),"Rechercher la longue traversée")
	await bouton("large/cote")
	await bouton("large/port/portroyal")
	verifier(m.offre and m.intention.get("port","")=="portroyal","Prévision de cabotage")
	var cote: float=m.offre.jours
	await capture("port-royal-cabotage")
	await bouton("large/large")
	verifier(m.offre and m.offre.jours<cote and m.escadres[id].mode=="large","Comparer les deux modes")
	var voyage: Dictionary=m.offre
	verifier(voyage.get("saison",0)>0 and m.escadres[id].get("soute")==100,"Estimation hauturière et vivres de cale")
	verifier(w.trace.size()==voyage.route.size()+1 and voyage.km>5000,"Les segments proviennent du moteur")
	verifier(w.trace[-1].distance_to(j.terrain.vec(j.villes.portroyal.km))<4,"Projection de Port-Royal")
	var ancien: float=w.unite
	souris(w.LOUPE.get_center(),MOUSE_BUTTON_WHEEL_UP)
	verifier(w.unite<ancien,"Loupe indépendante")
	await bouton("large/centrer")
	await capture("port-royal-haute-mer")
	appuyer(KEY_ESCAPE)
	await attente()
	verifier(not w.actif and not m.offre and not m.escadres[id].route and j.terrain.centre==centre,"Retour sans donner d’ordre")
	await bouton("mer:monde")
	await bouton("large/port/portroyal")
	await bouton("large/cap")
	verifier(not w.actif and m.escadres[id].route==voyage.route and m.escadres[id].destination=="portroyal","Confirmer le cap sur Port-Royal")
	await demande({"type":"pas","n":64})
	verifier(m.escadres[id].destination=="portroyal" and m.escadres[id].route.size()<voyage.route.size(),"Premier jour de traversée")
	await bouton("mer:monde")
	verifier(w.trace.size()==m.escadres[id].route.size()+1,"Retrouver le trajet en cours")
	await capture("traversee")
	souris(w.TOTAL.get_center(),MOUSE_BUTTON_LEFT)
	verifier(w.unite==4.,"Choisir une autre région du monde")
	await bouton("large/fermer")
	verifier(not w.actif and m.escadres[id].destination=="portroyal","Ne pas effacer une route déjà confirmée")
	var fichier := FileAccess.open(sortie.path_join("parcours-haute-mer.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"scenario":1607,"pays":"fra","km":voyage.km,"cote":cote,"large":voyage.jours,
		"segments":voyage.route.size(),"saison":voyage.get("saison"),"soute":m.escadres[id].get("soute"),"etapes":bilan,"erreurs":erreurs},"  "))
	fichier.close()
	print("Grand large ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
