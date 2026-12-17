extends SceneTree

# Raccourci facultatif du portable. Le même exercice reste accessible par B.
func _initialize():
	ouvrir.call_deferred()

func ouvrir():
	var jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	current_scene = jeu
	var champ := "--champ07" in OS.get_cmdline_user_args()
	var test := "--verification04" in OS.get_cmdline_user_args() and OS.get_environment("BNW_PROFIL_ISOLE")=="oui"
	var limite := Time.get_ticks_msec()+120000
	await process_frame
	while (not jeu.pont.pret or not jeu.pont.libre()) and Time.get_ticks_msec()<limite:
		await process_frame
	if not jeu.pont.pret or not jeu.pont.libre():
		if test:
			quit(1)
		return
	jeu.bataille.ouvrir()
	while not jeu.bataille.attente.is_empty() and Time.get_ticks_msec()<limite:
		await process_frame
	if jeu.bataille.etat.get("phase")=="choix":
		jeu.bataille.action_tactique("champ07" if champ else "revue04")
	if test:
		await process_frame
		await RenderingServer.frame_post_draw
		var r = jeu.bataille.revue04
		if not r or r.dessines!=(6000 if champ else 1000):
			quit(1)
			return
		var chemin := OS.get_environment("BNW_MESURES").path_join("ouverture.png")
		quit(0 if root.get_texture().get_image().save_png(chemin)==OK else 1)
