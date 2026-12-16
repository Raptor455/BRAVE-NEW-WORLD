extends "res://outils/essai_120.gd"

func signer150(k: String):
	await clic120("acte:"+k)
	await clic120("acte:"+k)

func point150(k: String) -> Vector2:
	for z in j.couronnes.zones:
		if z[1]==k:
			return z[0].get_center()
	verifier(false,"Zone absente "+k)
	return Vector2.ZERO

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(160).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	var v=j.couronnes
	appuyer(KEY_F8)
	await clic120("commandement")
	await capture("rangs131")
	await clic120("section:1")
	await signer150("second")
	await capture("second135")
	await clic120("section:0")
	await capture("corps133")
	var mouvement:=InputEventMouseButton.new()
	mouvement.button_index=MOUSE_BUTTON_LEFT
	mouvement.position=point150("ligne:0")
	mouvement.pressed=true
	j._input(mouvement)
	var dest:=0 if "corps" in v.dossier.lignes[0].texte else 1
	mouvement.position=point150("cible:"+str(dest))
	var souris150:=InputEventMouseMotion.new()
	souris150.position=mouvement.position
	j._input(souris150)
	mouvement.pressed=false
	j._input(mouvement)
	await attente()
	verifier(v.signature.begins_with("corps/"),"Préparation glissée")
	await capture("glisser133")
	await clic120("acte:corps/0/"+str(dest))
	verifier(("corps" in v.dossier.lignes[0].texte)==(dest==1),"Affectation")
	await signer150("garde")
	await capture("garde135")
	await clic120("section:1")
	await clic120("ligne:1")
	await signer150("det")
	verifier(j.troupes.size()==4,"Quatre chefs")
	await clic120("precedent")
	await clic120("section:2")
	await capture("mission134")
	await clic120("section:3")
	await capture("levees136")
	await clic120("section:4")
	await capture("reserve138")
	await clic120("section:5")
	await capture("ordres142")
	await clic120("ligne:marche")
	await capture("marche141")
	await clic120("ligne:travaux")
	await capture("genie144")
	await clic120("section:6")
	await capture("doctrine146")
	await clic120("cabinet")
	verifier(v.dossier.get("titre","")=="Livre des régiments","Retour aux registres")
	appuyer(KEY_ESCAPE)
	await capture("carte150")
	appuyer(KEY_F8)
	await clic120("commandement")
	await clic120("section:3")
	await clic120("atelier150")
	verifier(j.armees.mode=="atelier","Atelier")
	await capture("atelier137")
	appuyer(KEY_ESCAPE)
	j.selection(2,true)
	await demande({"type":"apercu","id":2,"vers":"chambery"})
	await demande({"type":"ordre","id":2,"vers":"chambery","jour":j.projet.get("jour",0),"autorisation":j.projet.get("autorisation","sav")})
	for i in range(10):
		await demande({"type":"pas","n":64})
		if j.troupes[2].lieu=="chambery":
			break
	verifier(j.troupes[2].lieu=="chambery","Chambéry")
	j.selection(2,true)
	appuyer(KEY_F8)
	await clic120("commandement")
	await clic120("section:5")
	await clic120("ligne:travaux")
	await signer150("ep")
	await signer150("mine")
	await capture("siege145")
	var fichier:=FileAccess.open(sortie.path_join("bilan150.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify({"vues":bilan,"erreurs":erreurs},"  "))
	fichier.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
