extends "res://outils/essai_180.gd"

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(320).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or not j.campagne.has("controle190"):
		quit(1)
		return
	var a=j.vue.pilote
	var c: Dictionary=j.campagne.controle190
	print("Atlas ",a.lieux.size()," sites ",a.provinces.size()," provinces ",a.axes.size()," liaisons")
	verifier(c.lieux.size()==a.lieux.size() and a.REGIONS.size()==15,"Moteur et atlas")
	for id in a.lieux:
		if a.lieux[id].genre=="chef":
			verifier(j.villes.has(id),"Chef "+id)
	await serie("paris","paris",3.)
	await serie("rouen","rouen",6.)
	await serie("amiens","amiens",6.)
	await serie("seine","paris",10.)
	appuyer(KEY_Z)
	await attente()
	await create_timer(.6).timeout
	await capture("royaume")
	print("Calque µs ",a.calcul_us)
	for k in a.REGIONS:
		await bouton("p180:"+k)
		verifier(a.secteur==k,"Navigation "+k)
		if k in ["bretagne","provence","guyenne","bourgogne"]:
			await create_timer(.4).timeout
			await capture(k)
		await bouton("p180:royaume")
	appuyer(KEY_Z)
	await attente()
	j.action("chercher")
	for ch in "dinan":
		appuyer(0,ch.unicode_at(0))
	await attente()
	appuyer(KEY_ENTER)
	await attente()
	verifier(a.choix=="dinan","Recherche de Dinan")
	await create_timer(.45).timeout
	var solde: float=j.campagne.or
	await capture("dinan")
	await bouton("p180:profil")
	await capture("profil")
	await bouton("p180:profil")
	await bouton("p180:ameliorer")
	await capture("travaux")
	await bouton("p180:annuler")
	verifier(j.campagne.or==solde,"Annulation")
	for niveau in [2,3]:
		await bouton("p180:ameliorer")
		await bouton("p180:confirmer")
		verifier(j.campagne.controle190.lieux.dinan.niveau==niveau,"Niveau "+str(niveau))
	await capture("citadelle")
	verifier(j.campagne.or==solde-110,"Dépenses")
	await bouton("m200:ouvrir")
	await capture("missions")
	verifier(a.missions.region=="bretagne","Contexte régional")
	await bouton("m200:confirmer")
	print("Mission ",a.missions.active(j))
	verifier(a.missions.active(j).get("region")=="bretagne","Délégation bretonne")
	if a.missions.active(j).get("cible","")!="":
		await bouton("m200:cible")
	await capture("defense")
	await bouton("m200:annuler")
	var f:=FileAccess.open(sortie.path_join("bilan210.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"mesures":mesures,"erreurs":erreurs,"calque_us":a.calcul_us,"sites":a.lieux.size(),"provinces":a.provinces.size(),"liaisons":a.axes.size()},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
