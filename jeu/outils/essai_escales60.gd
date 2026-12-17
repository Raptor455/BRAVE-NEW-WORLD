extends "res://outils/essai_armees.gd"

# Parcours hors ligne. Aucune armée ni flotte n'est injectée par le contrôle.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("BNW_MESURES et BNW_PROFIL_ISOLE=oui requis.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(200).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var c = j.terrain
	var m = j.marine
	appuyer(KEY_N)
	await attente()
	var id := int(m.flotte)
	verifier(m.active and m.escadres[id].port=="brest" and m.escadres[id].nombre==5,"Escadre du Ponant à Brest")
	await capture("ponant")
	var centre_initial: Vector2=c.centre
	var origine: Dictionary=m.escadres[id].duplicate(true)
	var debut=Time.get_ticks_msec()
	appuyer(KEY_E)
	await attente()
	print("Escales en ",Time.get_ticks_msec()-debut," ms ",m.ports)
	if not m.escales or m.ports.is_empty():
		push_error("Aucune escale")
		quit(1)
		return
	await capture("escales")
	var vue := {}
	for p in m.ports:
		verifier(p.id!="brest" and not vue.has(p.id),"Autre port, destination unique")
		vue[p.id]=p
	if m.ports.size()>7:
		await bouton("mer:apres")
		await capture("autres")
		verifier(m.feuillet==1,"Page suivante")
		await bouton("mer:avant")
	appuyer(KEY_E)
	await attente()
	verifier(not m.escales and m.escadres[id]==origine,"Lecture seule")
	await bouton("etapes")
	for port in ["larochelle","stmalo"]:
		if not vue.has(port):
			push_error("Port absent "+port)
			quit(1)
			return
		var p: Dictionary=vue[port]
		for page in floori(m.ports.find(p)/7.):
			await bouton("mer:apres")
		await bouton("mer:port:"+port)
		verifier(m.offre and not m.escales and m.offre.nom==p.nom,"Aperçu depuis le livre des ports")
		if not m.offre:
			quit(1)
			return
		verifier(is_equal_approx(p.cote.km,m.offre.km) and is_equal_approx(p.cote.jours,m.offre.jours),"Même cap en cabotage")
		await create_timer(.65).timeout
		for point in m.offre.route:
			verifier(Rect2(465,120,880,555).has_point(c.ecran(point)),"Route visible à l’écran")
		await capture(port)
		await bouton("mer:large")
		verifier(m.escadres[id].mode=="large" and is_equal_approx(p.large.km,m.offre.km) and is_equal_approx(p.large.jours,m.offre.jours),"Même cap au large")
		await capture(port+"-large")
		await bouton("mer:cote")
		appuyer(KEY_ESCAPE)
		await attente()
		verifier(c.centre.distance_to(centre_initial)<.01 and c.zoom==3,"Retour au cadrage initial")
		verifier(m.offre.is_empty() and m.escadres[id]==origine,"Pas d’ordre sans validation")
		appuyer(KEY_E)
		await attente()
	verifier(j.campagne.or==700 and j.campagne.jour==0,"Pas de frais ni d’avance")
	await bouton("mer:port:larochelle")
	await bouton("mer:confirmer")
	verifier(m.escadres[id].destination=="larochelle" and not m.escadres[id].route.is_empty(),"Cap confirmé")
	await capture("cap")
	print("Fin des escales ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
