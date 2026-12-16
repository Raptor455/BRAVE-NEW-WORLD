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
	OS.set_environment("BNW_EXERCICE220","oui")
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret or not j.campagne.has("controle190"):
		print("Données de contrôle absentes")
		quit(1)
		return
	var p=j.vue.pilote
	var c: Dictionary=j.campagne.controle190
	verifier(c.lieux.size()==138+p.Royaume.LIEUX.size(),"Catalogue complet")
	await ouvrir("caen")
	await bouton("p180:vie")
	await create_timer(.7).timeout
	await capture("appui")
	await bouton("p180:fermer")
	await ouvrir("cherbourg")
	await bouton("p180:vie")
	await create_timer(.7).timeout
	await capture("paix")
	await demande({"type":"exercice220"})
	for i in 15:
		await demande({"type":"pas","n":64})
	var province: Dictionary=j.campagne.controle190.provinces.Cotentin
	print("Avant ",province)
	verifier(province.joursFront==15 and province.stabilite==85,"Quinze jours de front")
	await capture("occupation")
	var solde: float=j.campagne.or
	await bouton("p180:secours")
	await capture("choix")
	await bouton("p180:annuleraide")
	verifier(j.campagne.or==solde,"Annulation")
	await bouton("p180:secours")
	await bouton("p180:verser")
	province=j.campagne.controle190.provinces.Cotentin
	print("Après ",province)
	verifier(j.campagne.or==solde-15 and province.secours==30,"Aide française")
	await capture("aide")
	await bouton("p180:vie")
	await bouton("p180:fermer")
	await bouton("p180:fronts")
	await capture("front")
	var f:=FileAccess.open(sortie.path_join("bilan230.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs,"province":province},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
