extends SceneTree

# Contrôle supplémentaire sur copie extraite, en profil isolé.
var j
var sorties := OS.get_environment("BNW_MESURES")
var rapport := {"mois":[],"erreurs":[],"reprises":[]}
var debut := Time.get_ticks_msec()

func _initialize():
	if sorties.is_empty() or not OS.get_environment("BNW_ANNEE_CONTROLE")=="oui":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sorties)
	call_deferred("tester")

func _process(_dt):
	if Time.get_ticks_msec()-debut>420000:
		rapport.erreurs.append("Délai")
		terminer()
	return false

func terminer():
	var fd := FileAccess.open(sorties.path_join("annee.json"),FileAccess.WRITE)
	fd.store_string(JSON.stringify(rapport,"  "))
	fd.close()
	print("Exercice complet ",rapport.mois.size()," mois ",rapport.erreurs)
	quit(0 if rapport.erreurs.is_empty() and rapport.mois.size()==13 and rapport.reprises.size()==4 else 1)

func touche(k: Key):
	var e := InputEventKey.new()
	e.keycode=k
	e.pressed=true
	j._input(e)
	e.pressed=false
	j._input(e)

func clic(p: Vector2,b: int):
	var e := InputEventMouseButton.new()
	e.position=p
	e.button_index=b
	e.pressed=true
	j._input(e)
	e.pressed=false
	j._input(e)

func attendre():
	while not j.pont.libre() and not j.pont.processus.is_empty():
		await process_frame
	await process_frame
	await process_frame

func photo(nom: String):
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im.save_png(sorties.path_join(nom+".png"))!=OK or im.get_size()!=Vector2i(1600,900):
		rapport.erreurs.append(nom)

func releve() -> Dictionary:
	var troupes := []
	for id in j.troupes:
		var a: Dictionary=j.troupes[id]
		troupes.append([id,a.nom,a.km,a.hommes,a.lieu,a.vers,a.fatigue,a.regiments,a.vivres,a.allure,a.route])
	return {"tresor":j.campagne.or,"jour":j.campagne.jour,"date":j.campagne.date,"troupes":troupes,"commandes":j.journal.size()}

func essai_reprise():
	var avant := releve()
	touche(KEY_F5)
	await attendre()
	j.pont.ajouter({"type":"pas","n":64})
	await attendre()
	if j.campagne.jour<=avant.jour:
		rapport.erreurs.append("Temps non avancé avant reprise")
	touche(KEY_F9)
	await attendre()
	var trouve := false
	for z in j.vue.zones:
		if z[1]=="session:oui":
			clic(z[0].get_center(),MOUSE_BUTTON_LEFT)
			trouve=true
			break
	await attendre()
	var apres := releve()
	if not trouve or apres!=avant:
		rapport.erreurs.append(["Reprise",avant,apres])
	else:
		rapport.reprises.append(avant.date)

func tester():
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attendre()
	if not j.pont.pret:
		rapport.erreurs.append("Moteur indisponible")
		terminer()
		return
	j.proposer("rouen")
	await attendre()
	touche(KEY_ENTER)
	await attendre()
	j.selection(2,false)
	j.proposer("paris")
	await attendre()
	touche(KEY_ENTER)
	await attendre()
	if j.journal.size()!=2:
		rapport.erreurs.append("Les deux départs ne sont pas validés")
		terminer()
		return
	j.selection(1,false)
	for m in range(13):
		while j.campagne.jour<m*30.:
			if j.campagne.arret or j.bataille.visible or not j.pont.pret:
				rapport.erreurs.append(["Interruption",j.campagne.date])
				await photo("interruption")
				terminer()
				return
			j.pont.ajouter({"type":"pas","n":mini(64,roundi((m*30.-j.campagne.jour)*64))})
			await attendre()
		if j.bataille.visible or j.campagne.arret:
			rapport.erreurs.append("Campagne arrêtée dans le mois")
			terminer()
			return
		touche(KEY_G)
		await attendre()
		if not j.conseil.visible or j.conseil.etat.get("or")!=j.campagne.or:
			rapport.erreurs.append("Finances "+j.campagne.date)
		if int(j.campagne.or)!=j.conseil.etat.finances.horizon[0]:
			rapport.erreurs.append("Trésor et graphique "+j.campagne.date)
		var a := releve()
		a["solde"]=j.conseil.etat.get("solde")
		rapport.mois.append(a)
		print(j.campagne.date," · ",j.campagne.jour," · ",j.campagne.or)
		if m in [0,10,12]:
			await photo("conseil-"+str(m))
		touche(KEY_ESCAPE)
		await attendre()
		if m in [3,6,10,12]:
			await essai_reprise()
		if not rapport.erreurs.is_empty():
			break
	if j.campagne.date!="1er mars 1608":
		rapport.erreurs.append("Fin d’année")
	touche(KEY_O)
	j.fin_avis=0
	await photo("campagne-finale")
	terminer()
