extends Node3D

var jeu = preload("res://rencontre.gd").new()
var sortie := ""
var capture := ""
var pause := true
var vue

func erreur(texte: String):
	printerr(texte)
	get_tree().quit(2)

func _ready():
	var entree := "res://exercice.json"
	var test := false
	var mesure := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--input="):
			entree = arg.trim_prefix("--input=")
		elif arg.begins_with("--output="):
			sortie = arg.trim_prefix("--output=")
		elif arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
		elif arg == "--benchmark":
			mesure = true
		elif arg == "--test":
			test = true
		else:
			erreur("Option inconnue")
			return
	for chemin in [sortie,capture]:
		if chemin != "" and (not chemin.is_absolute_path() or FileAccess.file_exists(chemin)):
			erreur("Choisir une destination absolue et inédite")
			return
	var fichier := FileAccess.open(entree,FileAccess.READ)
	if fichier == null or fichier.get_length() > 16777216 or not jeu.charger(JSON.parse_string(fichier.get_as_text())):
		erreur("Exercice invalide ou format non pris en charge")
		return
	if test:
		print("Formations : ",jeu.corps.size())
		for i in 5500:
			jeu.avancer(1.0/30)
			if jeu.fini:
				break
		if not jeu.fini:
			erreur("Simulation inachevée")
			return
		if enregistrer():
			print(JSON.stringify(jeu.retour().res))
			get_tree().quit()
		return
	if DisplayServer.get_name() == "headless":
		erreur("Utiliser --test en mode sans écran")
		return
	vue = load("res://vue.gd").new()
	add_child(vue)
	vue.initialiser(jeu)
	if mesure:
		pause = false
		for i in 10:
			await RenderingServer.frame_post_draw
		var precedent := Time.get_ticks_usec()
		var intervalles := []
		for i in 60:
			await RenderingServer.frame_post_draw
			var maintenant := Time.get_ticks_usec()
			intervalles.append((maintenant-precedent)/1000.0)
			precedent = maintenant
		intervalles.sort()
		print("Images 60 · ",get_viewport().size," · médiane ",intervalles[29]," ms · p95 ",intervalles[56]," ms · temps simulé ",jeu.duree)
		get_tree().quit()
	elif capture != "":
		for i in 4:
			await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(capture) != OK:
			erreur("Capture impossible")
		else:
			get_tree().quit()

func enregistrer() -> bool:
	if sortie == "":
		return true
	if FileAccess.file_exists(sortie):
		erreur("Destination déjà utilisée")
		return false
	var f := FileAccess.open(sortie,FileAccess.WRITE)
	if f == null:
		erreur("Écriture impossible")
		return false
	f.store_string(JSON.stringify(jeu.retour(),"",false,true))
	f.flush()
	if f.get_error() != OK:
		erreur("Sortie incomplète")
		return false
	return true

func _physics_process(dt: float):
	if vue != null and not pause and not jeu.fini:
		jeu.avancer(dt)
		if jeu.fini:
			enregistrer()

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_accept"):
		pause = not pause
