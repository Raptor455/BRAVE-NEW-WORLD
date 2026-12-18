extends "res://tests/cas.gd"

# Trésor à 90 jours (affichage/lecture_caisse.gd, ecrans/courbe_tresor.gd) :
# trajectoire reconduite, jour où la caisse se vide, lecture sans écriture.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const C = preload("res://affichage/lecture_caisse.gd")
const Courbe = preload("res://affichage/ecrans/courbe_tresor.gd")

func test_trajectoire() -> void:
	var t := C.trajectoire(100.0, -2.0)
	egal(t.points, [100.0, 40.0, -20.0, -80.0], "Or à J, J+30, J+60, J+90 :")
	egal(t.sous_zero, 50, "Caisse vide au jour :")
	egal(t.par_mois, -60.0, "Solde par mois :")
	egal(C.trajectoire(100.0, 1.0).sous_zero, -1, "Un trésor qui monte ne se vide pas :")
	egal(C.verdict(C.trajectoire(500.0, -1.0)), C.TC.tient, "Plus de 90 jours :")
	egal(C.trajectoire(-50.0, 2.0).sous_zero, 0, "Une caisse dans le rouge est à sec :")

func test_paies_de_la_compagnie() -> void:
	var t := C.paies(50.0, 100.0, 3)
	egal(t.points, [50.0, 50.0, 50.0, 50.0], "Une paie non couverte ne prend rien :")
	egal(t.sous_zero, 3, "Première paie manquée :")
	var u := C.paies(250.0, 100.0, 3)
	egal(u.points, [250.0, 50.0, 50.0, 50.0], "Deux paies couvertes, puis plus rien :")
	egal(u.sous_zero, 17, "Troisième paie manquée au jour 17 :")
	egal(C.verdict(C.paies(1000.0, 10.0, 7)), C.TC.tient, "Caisse qui tient :")

func test_compagnie_et_couronne_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	var id := str(Lecture.compagnie_du_joueur(p.partie.monde, p.joueur).id)
	var c := C.prevision(p.partie.monde, id, true)
	verifier(c.points[3] < c.points[0], "La solde fait baisser la caisse de la compagnie : %s" % [c.points])
	var f := C.prevision(p.partie.monde, "fra", false)
	egal(f.points.size(), 4, "La France a une courbe :")
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	var courbe = Courbe.new()
	courbe.valeurs = c
	verifier(courbe.custom_minimum_size.y > 100, "La courbe a sa hauteur")
	courbe.free()
