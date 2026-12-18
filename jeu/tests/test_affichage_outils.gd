extends "res://tests/cas.gd"

# Outils de carte (AF-7) : mode de carte, routes, mesure et échelle
# (calques/80_outils.gd), écran Vues.
# Rien de tout cela ne touche l'état du jeu.

const Outils = preload("res://affichage/calques/80_outils.gd")
const Carte = preload("res://terrain.gd")
const Pilote = preload("res://affichage/pilote.gd")

func test_echelle_nommee() -> void:
	egal(Outils.intervalle(73.0), 50.0, "Règle sous 73 km :")
	egal(Outils.intervalle(19.0), 10.0, "Règle sous 19 km :")
	egal(Outils.intervalle(260.0), 200.0, "Règle sous 260 km :")
	egal(Outils.nom_echelle(0.5), "Royaumes", "Échelle de l'Europe :")
	egal(Outils.nom_echelle(3.0), "Campagne", "Échelle de départ :")
	egal(Outils.nom_echelle(20.0), "Terrain", "Échelle du terrain :")
	egal(Outils.km_texte(121.14), "121,1 km", "Distance écrite à la française :")

func test_modes_routes_mesure_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	var t := Carte.new()
	var o = Outils.new()
	o.terrain = t
	o.pilote = p
	egal(o.mode(), "auto", "Mode au départ :")
	o.action("vue")
	egal(o.mode(), "pays", "M passe à Pays :")
	o.action("vue")
	egal(o.mode(), "relief", "puis à Relief :")
	o.action("vue")
	egal(o.mode(), "auto", "puis revient à Auto :")
	var r: bool = o.routes()
	o.action("routes")
	egal(o.routes(), not r, "Routes basculées :")
	o.action("mesurer")
	verifier(o.mesurer, "Mesure ouverte")
	verifier(not o.clic(Vector2(400, 300), true), "Le clic droit reste aux ordres pendant la mesure")
	verifier(o.clic(Vector2(400, 300), false) and o.clic(Vector2(700, 300), false), "Les deux bornes sont prises")
	egal(o.bornes.size(), 2, "Deux bornes :")
	# Paris (0, 0) à Amiens, à vol d'oiseau, même calcul que cartographe.gd (environ 115 km ici).
	var amiens := Vector2((2.30 - 2.35) * 90.0, (48.86 - 49.894) * 111.195)
	verifier(absf(o.distance(Vector2.ZERO, amiens) - 115.0) < 10.0, "Paris–Amiens à vol d'oiseau : %.1f km" % o.distance(Vector2.ZERO, amiens))
	o.action("mesurer")
	verifier(not o.mesurer and o.bornes.is_empty(), "Mesure refermée")
	verifier(not o.clic(Vector2(400, 300), false), "Hors mesure, le clic gauche passe aux armées")
	o.action("europe")
	egal([t.centre, t.zoom], [Outils.CADRAGES.europe[0], Outils.CADRAGES.europe[1]], "Cadrage Europe :")
	o.action("compagnie")
	verifier(t.zoom == 3.0 and t.centre.distance_to(Vector2(-4.5, -115)) < 20.0, "Cadrage sur la compagnie à Amiens : %s" % t.centre)
	egal(p.partie.vers_dict(), avant, "État après les outils :")
	o.free()
	t.fond.free()
	t.free()
