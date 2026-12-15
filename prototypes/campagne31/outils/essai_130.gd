extends "res://outils/essai_120.gd"

func signer130(ordre: String):
	await clic120("acte:"+ordre)
	await clic120("acte:"+ordre)

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(300).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	var v=j.couronnes
	appuyer(KEY_F8)
	await attente()
	verifier(v.visible and v.dossier.get("parts",[]).size()>0,"Marchés")
	await capture("marches121")
	await clic120("niveau")
	await capture("flux130")
	await clic120("niveau")
	var or_initial: float=j.campagne.or
	await clic120("acte:charte")
	appuyer(KEY_ESCAPE)
	verifier(j.campagne.or==or_initial and v.visible,"Annulation")
	await signer130("charte")
	await signer130("flotte")
	verifier(j.campagne.or==or_initial-90,"Charte et flotte")
	await capture("flotte123")
	await clic120("onglet:113")
	await capture("intendance124")
	await signer130("gestion")
	verifier("Direct" in v.dossier.lignes[0].texte,"Gestion manuelle")
	await signer130("gestion")
	await clic120("niveau")
	await capture("depots125")
	await clic120("niveau")
	await clic120("onglet:112")
	await signer130("paix")
	await capture("conseil128")
	appuyer(KEY_ESCAPE)
	for i in 34:
		if j.campagne.jour>=30:
			break
		await demande({"type":"pas","n":64})
	await capture("alerte129")
	appuyer(KEY_F8)
	await attente()
	verifier(v.dossier.get("id","")=="crise","Dilemme")
	await capture("pain129")
	await signer130("aide")
	verifier(v.dossier.get("id","")=="fisc","Arbitrage")
	await capture("rapport130")
	var f:=FileAccess.open(sortie.path_join("bilan130.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
