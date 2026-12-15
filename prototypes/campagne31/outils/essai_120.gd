extends "res://outils/essai_armees.gd"

func clic120(k: String):
	await attente()
	for z in j.couronnes.zones:
		if z[1]==k:
			souris(z[0].get_center(),MOUSE_BUTTON_LEFT)
			await attente()
			return
	verifier(false,"Bouton absent "+k)

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(280).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var v=j.couronnes
	v.volet=111
	v.strategie=false
	verifier(j.terrain.centre.distance_to(j.terrain.vec(j.villes["paris"].p))<.01,"Centrage initial à Paris")
	await create_timer(.55).timeout
	await capture("carte120")
	appuyer(KEY_F8)
	await attente()
	for n in range(v.volet,119):
		if v.volet!=n:
			await clic120("onglet:"+str(n))
		verifier(v.visible and v.volet==n and not v.dossier.is_empty(),"Ouverture "+str(n))
		print(n,"  ",v.dossier.get("titre",""),"  ",v.dossier.get("lignes",[]).size())
		await capture("conseil"+str(n))
		if v.dossier.get("points",[]).size()+v.dossier.get("routes",[]).size()>0:
			await clic120("carte")
			await capture("carte"+str(n))
			await clic120("carte")
		if n==117:
			for l in v.dossier.lignes:
				if l.id=="por":
					await clic120("ligne:por")
					var avant: float=j.campagne.or
					await clic120("acte:mission")
					verifier(j.campagne.or==avant,"Aperçu gratuit")
					await clic120("acte:mission")
					verifier(j.campagne.or==avant-60,"Ambassade payée")
					await capture("lisbonne")
					break
	appuyer(KEY_ESCAPE)
	verifier(not v.visible,"Retour à la carte")
	j.terrain.situer(j.villes["paris"].p,5.0)
	await create_timer(.75).timeout
	await capture("paris112")
	appuyer(KEY_F8)
	await attente()
	await clic120("onglet:112")
	await clic120("ligne:paris")
	await clic120("acte:commerce")
	await clic120("acte:commerce")
	appuyer(KEY_ESCAPE)
	await create_timer(.75).timeout
	await capture("comptoir112")
	await demande({"type":"depart","mode":"quebec","pays":"fra","difficulte":"facile"})
	for geste in ["choisir","marcher","fonder"]:
		for i in 10:
			var g: Dictionary=j.depart.guide
			var trouve:=false
			for a in g.actions:
				if a.id==geste:
					await demande({"type":"guide","action":a.id,"phase":g.etape,"jour":g.jour,"cout":a.cout})
					trouve=true
					break
			if trouve:
				break
			await demande({"type":"pas","n":64})
	j.depart.fermer()
	v.volet=118
	appuyer(KEY_F8)
	await attente()
	verifier(v.visible and v.dossier.get("lignes",[]).size()>0,"Fondation au Québec")
	if v.visible and v.dossier.get("lignes",[]).size()>0:
		await clic120("acte:secours")
		await clic120("acte:secours")
		await capture("quebec118")
	var f:=FileAccess.open(sortie.path_join("bilan120.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
