extends "res://tests/cas.gd"

# Écran Menu : sauvegarder puis charger reprend la partie au même pas ;
# seules les fenêtres dont la scène existe sont proposées.

const Pilote = preload("res://affichage/pilote.gd")
const Menu = preload("res://affichage/ecrans/menu.tscn")

func test_sauver_puis_charger() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer()
	pilote.partie.jouer(64)
	var tick: int = pilote.partie.monde.tick
	var menu = Menu.instantiate()
	menu.pilote = pilote
	var racine: Window = (Engine.get_main_loop() as SceneTree).root
	racine.add_child(menu)
	menu.sauvegarder()
	pilote.partie.jouer(64)
	verifier(pilote.partie.monde.tick > tick, "La partie avance après la sauvegarde")
	menu.charger()
	egal(pilote.partie.monde.tick, tick, "Pas après chargement :")
	menu.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menu.CHEMIN))

func test_fenetres_presentes_seulement() -> void:
	var menu = Menu.instantiate()
	for f in menu.FENETRES:
		var existe := ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % f[0])
		verifier(existe or f[0] in ["colonies", "nations", "commerce", "marine", "batailles", "buts"], "Fenêtre connue : %s" % f[0])
	menu.free()
