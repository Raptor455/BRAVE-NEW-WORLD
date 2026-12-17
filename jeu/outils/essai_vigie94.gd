extends "res://outils/essai_armees.gd"

# Départ neuf, France 1607. La flottille est obtenue par le chantier normal.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(240).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(2)
		return
	var m = j.marine
	var c = j.terrain
	appuyer(KEY_N)
	await attente()
	var ancien := int(m.flotte)
	var origine: Dictionary = m.escadres[ancien]
	verifier(origine.port=="brest" and origine.rapides==0,"Départ à Brest sans sloop")
	c.situer(j.villes.dieppe.p,2.5)
	await attente()
	souris(c.ecran(j.villes.dieppe.p),MOUSE_BUTTON_LEFT)
	await attente()
	await bouton("mer:construire:sloop")
	for i in 10:
		await demande({"type":"pas","n":64})
	await bouton("mer:autre")
	var depart := int(m.flotte)
	var escadre: Dictionary = m.escadres[depart]
	print("Escadre avant ",escadre)
	verifier(escadre.port=="dieppe" and escadre.nombre==5 and escadre.rapides==3,"Cinq sloops réels à Dieppe")
	if escadre.rapides!=3:
		quit(1)
		return
	var or_initial: float = j.campagne.or
	await bouton("mer:vigie")
	await bouton("mer:quantite:2")
	await bouton("mer:annuler")
	verifier(m.escadres.size()==2 and m.detachement==0,"Annulation sans départ")
	await bouton("mer:vigie")
	await bouton("mer:quantite:2")
	await capture("dieppe-vigie")
	await bouton("mer:confirmer")
	var id := int(m.flotte)
	verifier(id!=depart and m.escadres[id].vigie and m.escadres[id].nombre==2 and m.escadres[depart].nombre==3,"Répartition et sélection")
	if id==depart:
		quit(1)
		return
	verifier(j.campagne.or==or_initial and m.escadres[id].mission=="vig","Aucun achat au détachement")
	# Point libre au large, relatif à l'origine sur l'atlas nord.
	var but: Vector2 = c.vec(m.escadres[id].p)+Vector2(-12,-39)
	souris(c.ecran(but),MOUSE_BUTTON_RIGHT)
	await attente()
	print("Offre ",m.offre)
	verifier(m.offre.get("ligne",false),"Patrouille disponible en mer")
	await capture("dieppe-cap")
	appuyer(KEY_ESCAPE)
	verifier(m.escadres[id].route.is_empty() and m.escadres[id].mission=="vig","Aperçu sans effet")
	souris(c.ecran(but),MOUSE_BUTTON_RIGHT)
	await attente()
	await bouton("mer:ligne")
	var ligne: Dictionary = m.escadres[id]
	print("Ligne ",ligne)
	verifier(ligne.mission=="vline" and ligne.ligne.size()==2 and not ligne.route.is_empty(),"Ligne active")
	if ligne.mission!="vline" or ligne.route.is_empty():
		quit(1)
		return
	await capture("dieppe-ligne")
	var retour := false
	for jour in 4:
		await demande({"type":"pas","n":64})
		var g: Dictionary = m.escadres[id]
		if g.route and c.vec(g.route.back()).distance_to(c.vec(ligne.ligne[0]))<1:
			retour=true
			break
	verifier(retour,"Départ automatique sur le trajet de retour")
	await capture("dieppe-retour")
	appuyer(KEY_F5)
	await attente()
	await bouton("mer:halte")
	verifier(m.escadres[id].mission=="vig" and m.escadres[id].route.is_empty(),"Arrêt de la ligne et de la route")
	await demande({"type":"pas","n":64})
	verifier(m.escadres[id].route.is_empty() and m.escadres[id].ligne.is_empty(),"Pas de départ différé après halte")
	appuyer(KEY_F9)
	await attente()
	j.session.action(j,"oui")
	await attente()
	verifier(m.escadres[id].mission=="vline" and m.escadres[id].ligne==ligne.ligne,"Reprise de la ligne par F5 et F9")
	await demande({"type":"marine","ordre":"vigie","id":ancien,"nombre":1})
	verifier(m.escadres.size()==3 and m.escadres[ancien].nombre==origine.nombre,"Sans sloop, aucune mutation")
	await demande({"type":"marine","ordre":"vigie","id":depart,"nombre":4})
	verifier(m.escadres[depart].nombre==3 and m.escadres.size()==3,"Quatre navires refusés sans effet")
	await demande({"type":"marine","ordre":"vigie","id":id,"nombre":1})
	verifier(m.escadres[id].nombre==2 and m.escadres.size()==3,"Une vigie ne se scinde pas elle-même")
	print("Fin de la mission ",erreurs)
	var journal:=FileAccess.open(sortie.path_join("vigie.json"),FileAccess.WRITE)
	journal.store_string(JSON.stringify({"etapes":bilan,"erreurs":erreurs},"  "))
	journal.close()
	quit(0 if erreurs.is_empty() else 1)
