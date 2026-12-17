extends "res://outils/essai_120.gd"

var mesures:=[]
func serie(nom: String,lieu: String,z: float):
	var pilote=j.vue.pilote
	j.terrain.situer(j.villes[lieu].p,z)
	await create_timer(.5).timeout
	for actif in [false,true]:
		pilote.actif=actif
		await attente()
		var temps:=[]
		var dessin:=[]
		for i in 38:
			var avant:=Time.get_ticks_usec()
			await process_frame
			if i>=8:
				temps.append(Time.get_ticks_usec()-avant)
				dessin.append(pilote.temps_us if actif else 0)
		temps.sort()
		dessin.sort()
		var v:={"lieu":lieu,"zoom":z,"pilote":actif,"mediane_us":temps[15],"p95_us":temps[28],"couche_us":dessin[15],"visibles":pilote.dessin.size()}
		mesures.append(v)
		print(v)
		await capture(nom+("180" if actif else "avant"))

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(190).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or j.campagne.is_empty():
		quit(2)
		return
	var p=j.vue.pilote
	verifier(p.lieux.size()==138+p.Royaume.LIEUX.size() and p.provinces.size()>23 and p.axes.size()>200,"Catalogue")
	var stock: int=j.campagne.lieux.size()
	var avant: float=j.campagne.or
	var ids: Array=["paris"]
	var k:=0
	while k<ids.size():
		for id in p.lieux[ids[k]].voisins:
			if id not in ids:
				ids.append(id)
		k+=1
	verifier(ids.size()==p.lieux.size(),"Continuité du graphe")
	await serie("paris","paris",3.)
	await serie("rouen","rouen",6.)
	await serie("amiens","amiens",6.)
	await serie("seine","paris",10.)
	await bouton("p180:mode")
	await capture("regions180")
	print("Calque initial µs ",p.calcul_us)
	await bouton("p180:picardie")
	await capture("picardie180")
	appuyer(KEY_Z)
	await attente()
	verifier(not p.administratif,"Retour à la carte")
	j.action("chercher")
	for c in "poissy":
		appuyer(0,c.unicode_at(0))
	await attente()
	await capture("recherche180")
	appuyer(KEY_ENTER)
	await attente()
	verifier(p.choix=="poissy","Recherche de Poissy")
	await capture("poissy180")
	await bouton("p180:fermer")
	souris(j.terrain.ecran(p.lieux.poissy.p),MOUSE_BUTTON_LEFT)
	await attente()
	verifier(p.choix=="poissy","Sélection à la souris")
	await bouton("p180:ordre")
	await attente()
	print("Aperçu ",j.projet.get("localite","")," ",j.projet.get("km",0)," ",j.avis)
	verifier(j.projet.get("localite","")=="poissy" and j.projet.km<70,"Ordre pour un lieu secondaire")
	await capture("ordre180")
	if not j.projet.is_empty():
		await bouton("valider")
		await attente()
		verifier(not j.troupes[1].route.is_empty(),"Marche confirmée")
		for i in 45:
			await demande({"type":"pas","n":64})
			if j.troupes[1].route.is_empty():
				break
		var erreur: float=j.terrain.vec(j.troupes[1].km).distance_to(p.lieux.poissy.km)
		print("Écart arrivée km ",erreur)
		verifier(j.troupes[1].route.is_empty() and erreur<2.0,"Destination réelle")
		await capture("arrivee180")
	verifier(stock==j.campagne.lieux.size(),"Sites du moteur inchangés")
	var fichier:=FileAccess.open(sortie.path_join("bilan180.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"vues":bilan,"mesures":mesures,"calque_us":p.calcul_us,"erreurs":erreurs,"or_depart":avant},"  "))
	fichier.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
