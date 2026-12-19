extends "res://tests/cas.gd"

# Écran de départ : jouer une puissance (mode pays) ou un capitaine, avec la
# difficulté ; une nouvelle partie remplace celle en cours ; le mode suit l'état.

const Pilote = preload("res://affichage/pilote.gd")
const Depart = preload("res://affichage/ecrans/depart.tscn")
const ReglesDepart = preload("res://simulation/depart.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func _ecran(pilote):
	var e = Depart.instantiate()
	e.pilote = pilote
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	return e

func test_jouer_une_puissance() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer(false)
	egal(pilote.mode, "compagnie", "Mode avant le choix :")
	var e = _ecran(pilote)
	e.agir("pays:esp")
	e.agir("dif:difficile")
	e.agir("commencer")
	egal(pilote.mode, "couronne", "Mode après le départ :")
	egal(pilote.Couronne.puissance_du_joueur(pilote.partie.monde, pilote.joueur), "esp", "Couronne prise :")
	egal(ReglesDepart.difficulte(pilote.partie.monde), "difficile", "Difficulté :")
	verifier(pilote.horloge.en_pause, "La partie part en pause")

func test_capitaine_ouvre_le_formulaire() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer(false)
	var e = _ecran(pilote)
	var ouverts := []
	e.ouvrir.connect(func(n): ouverts.append(n))
	e.agir("mode:capitaine")
	e.agir("commencer")
	egal(pilote.mode, "compagnie", "Mode capitaine :")
	egal(ouverts, ["gouvernement"], "Écran ouvert ensuite :")

func test_quebec_guide() -> void:
	var pilote := Pilote.new(1607)
	pilote.horloge.en_pause = true
	var e = _ecran(pilote)
	e.agir("mode:quebec")
	egal(e.mode, "quebec", "Québec guidé s'ouvre :")
	e.agir("commencer")
	egal(pilote.mode, "couronne", "Le joueur tient la France :")
	verifier(pilote.partie.monde.etat.quebec.get("actif", false), "Partie guidée en cours")
	verifier(pilote.partie.monde.tick > 0, "Un pas joué : Champlain a sa place")

func test_nouvelle_partie_apres_confirmation() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer()
	pilote.partie.jouer(64)
	var ancienne = pilote.partie
	var e = _ecran(pilote)
	egal(e.mode, "capitaine", "Une partie de capitaine rouvre sur Capitaine :")
	e.agir("mode:couronne")
	e.agir("pays:ang")
	e.agir("commencer")
	verifier(e.confirmer, "Confirmation demandée quand une partie est en cours")
	verifier(pilote.partie == ancienne, "Rien ne change avant la confirmation")
	e.agir("valider")
	verifier(pilote.partie != ancienne, "Partie remplacée")
	egal(pilote.partie.monde.tick, 0, "Nouvelle partie au premier pas :")
	egal(pilote.mode, "couronne", "Angleterre jouée :")

func test_mode_suit_la_sauvegarde() -> void:
	var pilote := Pilote.new(1607)
	pilote.demarrer(false)
	pilote.commencer("couronne", "fra", "facile")
	var texte := Sauvegarde.en_texte(pilote.partie)
	pilote.nouvelle_partie()
	egal(pilote.mode, "compagnie", "Partie neuve :")
	var r := Sauvegarde.depuis_texte(texte)
	pilote.partie = r.partie
	egal(pilote.mode, "couronne", "Mode relu de la sauvegarde :")
	egal(ReglesDepart.difficulte(pilote.partie.monde), "facile", "Difficulté relue :")

func test_ancienne_sauvegarde_en_normal() -> void:
	var pilote := Pilote.new(1607)
	pilote.partie.monde.etat.erase("depart")
	egal(ReglesDepart.difficulte(pilote.partie.monde), "normal", "Sans domaine départ :")
	egal(pilote.envoyer("choisir_difficulte", {"niveau": "facile"}), "", "Choix accepté :")
	egal(ReglesDepart.difficulte(pilote.partie.monde), "facile", "Difficulté posée :")
	verifier(pilote.envoyer("choisir_difficulte", {"niveau": "extreme"}) != "", "Niveau inconnu refusé")

# Difficulté (V250, DIFF.ai) : l'ordinateur perçoit −20 % en facile, +25 % en
# difficile ; la couronne du joueur garde ses recettes.
func test_difficulte_et_recettes() -> void:
	const Economie = preload("res://simulation/economie.gd")
	var pilote := Pilote.new(1607)
	pilote.commencer("couronne", "fra", "normal")
	var esp: int = Economie.budget(pilote.partie.monde, "esp").recettes
	var fra: int = Economie.budget(pilote.partie.monde, "fra").recettes
	verifier(esp > 0, "L'Espagne a des recettes")
	pilote.envoyer("choisir_difficulte", {"niveau": "difficile"})
	var esp_d: int = Economie.budget(pilote.partie.monde, "esp").recettes
	verifier(absi(esp_d - roundi(esp * 1.25)) <= 1, "Difficile : %d contre %d" % [esp_d, esp])
	egal(Economie.budget(pilote.partie.monde, "fra").recettes, fra, "France du joueur inchangée :")
	pilote.envoyer("choisir_difficulte", {"niveau": "facile"})
	var esp_f: int = Economie.budget(pilote.partie.monde, "esp").recettes
	verifier(absi(esp_f - roundi(esp * 0.8)) <= 1, "Facile : %d contre %d" % [esp_f, esp])

# Compagnie dispersée : le temps s'arrête (V250).
func test_pause_a_la_dispersion() -> void:
	var scene = load("res://affichage/scene_partie.gd").new()
	scene.interface._ready()
	scene.pilote.demarrer()
	scene._veiller_dispersion()
	scene.pilote.horloge.en_pause = false
	var c: Dictionary = scene.Lecture.compagnie_du_joueur(scene.pilote.partie.monde, scene.pilote.joueur)
	scene.pilote.partie.monde.etat["compagnie"]["compagnies"][c.id]["armee"] = ""
	scene._veiller_dispersion()
	verifier(scene.pilote.horloge.en_pause, "Pause quand la compagnie se disperse")
	scene.interface.free()
	scene.free()
