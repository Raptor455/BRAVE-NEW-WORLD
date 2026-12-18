extends "res://tests/cas.gd"

# Calques autonomes : la scène charge les scripts d'un dossier dans l'ordre
# alphabétique, leur donne terrain, pilote et scene, et leur propose les clics.

const Scene = preload("res://affichage/scene_partie.gd")
const DOSSIER := "user://calques_essai"

func _ecrire(nom: String, prend: bool) -> void:
	var f := FileAccess.open(DOSSIER.path_join(nom), FileAccess.WRITE)
	f.store_string("extends Node2D\nvar terrain\nvar pilote\nvar scene\nvar clics := []\nfunc clic(p: Vector2, droit: bool) -> bool:\n\tclics.append([p, droit])\n\treturn %s\n" % ("true" if prend else "false"))
	f.close()

func test_calques_charges_et_cliques() -> void:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	_ecrire("20_dessus.gd", true)
	_ecrire("10_dessous.gd", false)
	var s = Scene.new()
	s.charger_calques(DOSSIER)
	egal(s.calques.size(), 2, "Deux calques chargés :")
	egal(str(s.calques[0].name), "10_dessous", "Ordre alphabétique :")
	verifier(s.calques[1].terrain == s.terrain and s.calques[1].pilote == s.pilote and s.calques[1].scene == s, "Le calque reçoit terrain, pilote et scene")
	s.cliquer(Vector2(100, 200), true)
	egal(s.calques[1].clics, [[Vector2(100, 200), true]], "Le calque du dessus reçoit le clic :")
	egal(s.calques[0].clics, [], "Clic pris : le calque du dessous ne le voit pas :")
	for n in ["20_dessus.gd", "10_dessous.gd"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DOSSIER.path_join(n)))
	_liberer(s)

func test_dossier_du_jeu_lisible() -> void:
	var s = Scene.new()
	s.charger_calques(Scene.DOSSIER_CALQUES)
	verifier(s.calques.all(func(c): return c is Node), "Les calques livrés sont des nœuds")
	_liberer(s)

# La scène n'est jamais entrée dans l'arbre : ses nœuds membres se libèrent à la main.
func _liberer(s) -> void:
	for n in [s.terrain.fond, s.terrain, s.pions, s.noms, s.interface, s.calque]:
		if is_instance_valid(n):
			n.free()
	s.free()
