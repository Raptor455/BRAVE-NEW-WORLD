extends "res://outils/essai_armees.gd"

# Rencontre de campagne, sans créer de contact ni déplacer d'unité par code.
# Le moment de l'interception dépend de la simulation.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("BNW_MESURES et BNW_PROFIL_ISOLE=oui requis.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(300).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(2)
		return
	var c = j.terrain
	var m = j.marine
	appuyer(KEY_N)
	await attente()
	c.situer(j.villes.larochelle.p,2.8)
	await attente()
	souris(c.ecran(j.villes.larochelle.p),MOUSE_BUTTON_LEFT)
	await attente()
	await bouton("mer:construire:sloop")
	for i in 10:
		await demande({"type":"pas","n":64})
	await bouton("mer:autre")
	var id := int(m.flotte)
	verifier(m.escadres[id].port=="larochelle","Mise à l’eau à La Rochelle")
	c.situer([-795,1470],2)
	await attente()
	souris(c.ecran([-795,1470]),MOUSE_BUTTON_RIGHT)
	await attente()
	verifier(m.offre.has("route"),"Route vers le détroit")
	if not erreurs.is_empty():
		quit(1)
		return
	await capture("gibraltar")
	await bouton("mer:confirmer")
	await bouton("mer:suivre")
	c.situer(m.escadres[id].p,3.4)
	var rencontre = j.bataille
	var vu := false
	for i in 45:
		await demande({"type":"pas","n":64})
		if rencontre.visible or j.campagne.arret or not m.escadres.has(id):
			break
		var f: Dictionary = m.escadres[id]
		var pirates: Array = m.contacts.filter(func(a): return a.get("pirate",false))
		if not pirates.is_empty():
			var p: Dictionary = pirates.front()
			if not vu:
				print(j.campagne.date,"    ",p.nom,"    ",f.mission)
				vu = true
				await capture("corsaires")
			if f.mission!="poursuite":
				souris(c.ecran(p.p),MOUSE_BUTTON_RIGHT)
				await attente()
				if m.offre.get("poursuite",false):
					await bouton("mer:confirmer")
		elif f.route.is_empty() and not f.mission:
			await bouton("mer:chasse")
	if not rencontre.visible or rencontre.etat.mode!="mer":
		push_error("Aucune rencontre navale durant cette sortie.")
		quit(1)
		return
	var date: String = rencontre.etat.date
	print(date,"    ",rencontre.etat.ennemi)
	await capture("rencontre")
	await demande({"type":"bataille","action":"ouvrir","mode":"mer"})
	if rencontre.etat.has("erreur"):
		push_error(rencontre.etat.erreur)
		quit(1)
		return
	verifier(not rencontre.etat.exercice and rencontre.naval,"Engagement réel de campagne")
	await capture("mer-tactique")
	await demande({"type":"bataille","action":"auto"})
	for i in 365:
		await demande({"type":"bataille","action":"pas","n":100})
		if rencontre.etat.has("rapport"):
			break
		if i==20:
			await capture("mer-contact")
	if not rencontre.etat.has("rapport"):
		push_error("Bilan naval absent")
		quit(1)
		return
	var bilan_mer: Dictionary = rencontre.etat.rapport.campagne
	print("Flottes avant et après ",bilan_mer)
	await capture("mer-rapport")
	await demande({"type":"bataille","action":"retour"})
	verifier(m.active and not rencontre.visible,"Retour à la navigation")
	verifier(m.escadres.get(id,{}).get("nombre",0)==bilan_mer.apres[0],"Nombre de navires après le combat")
	await capture("retour-campagne")
	var fichier := FileAccess.open(sortie.path_join("parcours-rencontre.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"scenario":1607,"pays":"fra","date_bataille":date,"etapes":bilan,
		"bilan_naval":bilan_mer,"erreurs":erreurs},"  "))
	fichier.close()
	print("Fin de la rencontre ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
