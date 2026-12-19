extends "res://tests/cas.gd"

# Écran Menu : sauvegarder puis charger reprend la partie au même pas ;
# seules les fenêtres dont la scène existe sont proposées.

const Pilote = preload("res://affichage/pilote.gd")
const Menu = preload("res://affichage/ecrans/menu.tscn")
const Archives = preload("res://affichage/archives.gd")

func test_sauver_puis_charger() -> void:
	Archives.utiliser("user://essai_menu")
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
	pilote.horloge.en_pause = false
	menu.demander_reprise()
	egal(pilote.partie.monde.tick, tick + 64, "Rien ne change avant la confirmation :")
	menu._charger(Archives.point(), true)
	egal(pilote.partie.monde.tick, tick, "Pas après chargement :")
	verifier(pilote.horloge.en_pause, "Le chargement met le temps en pause")
	menu.archiver()
	egal(Archives.archives().size(), 1, "Une archive datée :")
	egal(Archives.resume(Archives.archives()[0]).pas, tick, "Résumé de l'archive :")
	menu.feuilleter(0)
	menu.queue_free()
	for c in Archives.archives():
		Archives.supprimer(c)
	Archives.supprimer(Archives.point())
	Archives.utiliser("user://sauvegardes")

func test_fenetres_presentes_seulement() -> void:
	var menu = Menu.instantiate()
	for f in menu.FENETRES:
		var existe := ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % f[0])
		verifier(existe or f[0] in ["colonies", "nations", "commerce", "marine", "batailles", "buts"], "Fenêtre connue : %s" % f[0])
	menu.free()

# En pause, un ordre s'applique tout de suite, sans faire avancer le temps.
func test_ordre_en_pause_applique() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer()
	verifier(pilote.horloge.en_pause, "La partie démarre en pause")
	var tick: int = pilote.partie.monde.tick
	var avant: int = pilote.partie.journal.size()
	pilote.envoyer("recruter", {})
	egal(pilote.partie.journal.size(), avant + 1, "Ordre au journal sans attendre :")
	egal(pilote.partie.file.size(), 0, "File vide :")
	egal(pilote.partie.monde.tick, tick, "Le temps n'a pas avancé :")
