extends "res://outils/essai_armees.gd"

func ouvrir(id: String):
	j.action("chercher")
	for c in id:
		appuyer(0,c.unicode_at(0))
	await attente()
	appuyer(KEY_ENTER)
	await attente()
	verifier(j.vue.pilote.choix==id,"Recherche "+id)

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(380).timeout.connect(func():quit(2))
	OS.set_environment("BNW_EXERCICE240","oui")
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or not j.campagne.has("controle190"):
		print("Données de contrôle absentes")
		quit(1)
		return
	var p=j.vue.pilote
	await demande({"type":"depart","pays":"ang","mode":"couronne","difficulte":"normal"})
	await create_timer(.7).timeout
	verifier(j.campagne.pays=="ang","Couronne anglaise")
	appuyer(KEY_Z)
	await attente()
	await capture("royaume")
	await bouton("p180:europe")
	await create_timer(5.).timeout
	await capture("europe")
	var c: Dictionary=j.campagne.europe240
	print("Réseaux ",c.pays.size()," ",c.provinces.size()," ",c.lieux.size())
	verifier(c.pays.size()==13 and c.lieux.size()==414,"Catalogue continental")
	for pays in p.europe.groupes:
		await bouton("p180:pays/"+pays)
		verifier(p.europe.code==pays,"Secteur "+pays)
		if pays in ["esp","ang","emp","hol","vni","sue"]:
			await create_timer(.55).timeout
			await capture(pays)
		await bouton("p180:europe")
	await bouton("p180:pays/ang")
	await bouton("p180:province/londres")
	verifier(p.europe.province_active=="Tamise","Registre de Tamise")
	await capture("registre")
	await bouton("p180:voir/hertford250")
	verifier(p.choix=="hertford250","Fort du registre")
	await capture("hertford")
	await bouton("p180:province/hertford250")
	await bouton("p180:voir/windsor240")
	await create_timer(.65).timeout
	await capture("windsor")
	await bouton("p180:eutravaux")
	await bouton("p180:euannuler")
	await bouton("p180:eutravaux")
	var or_avant: float=j.campagne.or
	await bouton("p180:euconfirmer")
	verifier(j.campagne.or==or_avant-40 and j.campagne.europe240.lieux.windsor240.niveau==2,"Windsor II")
	await capture("travaux")
	await bouton("p180:ligne")
	await capture("ligne")
	await demande({"type":"exercice240"})
	await create_timer(.5).timeout
	await capture("coupure")
	verifier(j.campagne.europe240.provinces.Tamise.isoles==2,"Rupture")
	await bouton("p180:vie")
	for i in 15:
		await demande({"type":"pas","n":64})
	await capture("tamise")
	await bouton("p180:secours")
	await bouton("p180:verser")
	await capture("secours")
	verifier(j.campagne.europe240.provinces.Tamise.secours==30,"Aide en Tamise")
	await bouton("p180:vie")
	await bouton("p180:fermer")
	await ouvrir("kingston240")
	await capture("kingston")
	await bouton("p180:fronts")
	await capture("frontanglais")
	await bouton("p180:secourir")
	verifier(p.missions.but=="rouvrir" and p.missions.region=="Tamise","Préparation anglaise")
	await capture("ordres")
	await bouton("m200:confirmer")
	verifier(p.missions.active(j).get("cible")=="kingston240","Cible anglaise")
	await capture("secourir")
	for i in 24:
		if j.campagne.arret or not j.campagne.europe240.lieux.kingston240.occupe:
			break
		await demande({"type":"pas","n":64})
	print("Tamise ",j.campagne.date," ",j.campagne.europe240.provinces.Tamise," ",p.missions.active(j))
	verifier(j.campagne.europe240.lieux.windsor240.relie,"Retour des vivres")
	await capture("reouverture")
	var f:=FileAccess.open(sortie.path_join("bilan240.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs,"tam":j.campagne.europe240.provinces.Tamise},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
