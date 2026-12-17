extends SceneTree
func _initialize():
	if OS.get_environment("BNW_MESURES").is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	call_deferred("essai")

func essai():
	var debut=Time.get_ticks_msec()
	var jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	var atlas=Time.get_ticks_msec()-debut
	var test=load("res://controle.gd").new()
	jeu.add_child(test)
	test.jeu=jeu
	jeu.essai=test
	await test.repos()
	var charge=Time.get_ticks_msec()-debut
	if not jeu.pont.pret:
		quit(2)
		return
	print("Atlas ",atlas," prêt ",charge)
	await create_timer(1.2).timeout
	var resultats={}
	for nom in ["pause","zoom","marche","quartier"]:
		if nom=="marche":
			jeu.proposer("rouen")
			await test.repos()
			await test.photo("ordre")
			jeu.confirmer()
			await test.repos()
			jeu.rythme(4)
		if nom=="quartier":
			jeu.terrain.situer(jeu.troupes[1].p,64)
			jeu.rythme(1)
		var horloge=[]
		var dernier=Time.get_ticks_usec()
		var t0=dernier
		var i=0
		var gestes=[[0,3.0],[1000,8.0],[2150,1.5],[3200,3.],[4450,13.],[6000,64.],[8000,1.],[9700,3.]]
		while dernier-t0<12000000:
			await RenderingServer.frame_post_draw
			var maintenant=Time.get_ticks_usec()
			horloge.append((maintenant-dernier)/1000.)
			dernier=maintenant
			if nom=="zoom" and i<gestes.size() and maintenant-t0>gestes[i][0]*1000:
				jeu.terrain.ancre=Vector2(800,450)
				jeu.terrain.cible=gestes[i][1]
				i+=1
		resultats[nom]=horloge
		print(nom," ",horloge.size()," images, temps ",horloge.reduce(func(a,b):return a+b))
		if nom=="pause":
			await test.photo("paris")
	jeu.rythme(0)
	await test.repos()
	var sortie={"atlas":atlas,"pret":charge,"jour":jeu.campagne.jour,"mesures":resultats}
	if jeu.terrain.get("rafraichissements")!=null:
		sortie.recalculs=jeu.terrain.rafraichissements
	test.sauver("comparaison",sortie)
	test.fini=true
	quit(0 if jeu.campagne.jour>0 and jeu.troupes[1].vers=="rouen" else 1)
