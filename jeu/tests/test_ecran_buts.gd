extends "res://tests/cas.gd"

# Écran Buts (affichage/ecrans/buts.gd) : il lit les buts sans écrire l'état,
# montre cinq buts et le classement des cinq puissances, avec peu de boutons.

const Pilote = preload("res://affichage/pilote.gd")
const Ecran = preload("res://affichage/ecrans/buts.gd")
const LB = preload("res://affichage/lecture_buts.gd")

func test_ecran_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	var e = Ecran.new()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	var v := LB.vue(p.partie.monde, "fra")
	egal(v.buts.size(), 5, "Cinq buts :")
	verifier(v.titre != "", "Un verdict si la paix se signait")
	e.choisir("classement")
	var dessins: Array = e.liste.get_children().filter(func(n): return "valeurs" in n)
	egal(dessins[0].valeurs.lignes.size(), 5, "Classement des cinq puissances :")
	verifier(e.compte_boutons() <= 3, "Peu de boutons : %d" % e.compte_boutons())
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	e.free()
