extends "res://tests/cas.gd"

# Outils de carte (AF-7) : noms des pays (calques/30_pays.gd), mode de carte,
# routes, mesure et échelle (calques/80_outils.gd), écrans Vues et Chercher.
# Rien de tout cela ne touche l'état du jeu.

const Outils = preload("res://affichage/calques/80_outils.gd")
const Pays = preload("res://affichage/calques/30_pays.gd")
const Chercher = preload("res://affichage/ecrans/chercher.gd")
const Carte = preload("res://terrain.gd")
const Pilote = preload("res://affichage/pilote.gd")

func test_recherche_sans_accents() -> void:
	egal(Chercher.simple("  Évreux "), "evreux", "Accents et casse :")
	egal(Chercher.simple("Saint-Malo"), "saint malo", "Tiret :")
	egal(Chercher.simple("Córdoba Logroño Cœur"), "cordoba logrono coeur", "Accents étrangers et ligature :")
	var liste := Chercher.entrees()
	verifier(liste.size() > 1000, "Lieux de 1607 et localités d'Europe attendus, %d trouvés" % liste.size())
	var r := Chercher.chercher("evreux", liste)
	egal(r.map(func(e): return e.nom).slice(0, 1), ["Évreux"], "Évreux trouvé par « evreux » :")
	r = Chercher.chercher("pari", liste)
	egal(r[0].nom if not r.is_empty() else "", "Paris", "Paris d'abord pour « pari » :")
	r = Chercher.chercher("quebec", liste)
	verifier(r.any(func(e): return e.nom == "Québec"), "Québec trouvé par « quebec »")
	verifier(r.size() <= Chercher.MAX, "Au plus %d réponses" % Chercher.MAX)
	egal(Chercher.chercher("   ", liste), [], "Rien sans texte :")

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
	verifier(o.clic(Vector2(400, 300), false), "Première borne")
	verifier(o.clic(Vector2(400, 300), true) and o.bornes.is_empty(), "Le clic droit efface la mesure (pas d'ordre de marche)")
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
	o.action("capitale")
	verifier(t.zoom == 3.0 and t.centre.distance_to(Vector2.ZERO) < 5.0, "Touche P : Paris, capitale de la couronne qui tient Amiens : %s" % t.centre)
	o.action("lyon")
	verifier(t.centre.distance_to(Vector2((4.84 - 2.35) * 90.0, (48.86 - 45.76) * 111.195)) < 30.0, "Cadrage Lyon : %s" % t.centre)
	o.action("region")
	egal(t.zoom, 6.0, "Région :")
	o.action("local")
	egal(t.zoom, 10.0, "Local :")
	o.action("local")
	egal(t.zoom, 18.0, "Local de plus près :")
	o.action("courbes")
	verifier(o.courbes and t.geo.mat.get_shader_parameter("courbes") == true, "Courbes de niveau allumées")
	o.action("courbes")
	verifier(not o.courbes, "Courbes éteintes")
	egal(p.partie.vers_dict(), avant, "État après les outils :")
	o.free()
	t.fond.free()
	t.free()

func test_noms_des_pays_ancres() -> void:
	verifier(Pays.ANCRES.has("fra") and Pays.TAILLES.fra >= 20, "France en grandes lettres")
	for id in Pays.ANCRES:
		verifier(Pays.TAILLES.has(id), "Corps manquant : %s" % id)

# Une ancre hors du pays (lac, côte, province voisine) se replace sur la terre
# la plus proche qu'il tient : Kalinagos, Tupis, Calusas et Apalaches ont leur nom.
func test_ancres_replacees_dans_le_pays() -> void:
	var t := Carte.new()
	t.geo._ready()     # la carte se lit sans entrer dans l'arbre
	if not t.geo.disponibles:
		t.fond.free()
		t.free()
		return
	var c = Pays.new()
	c.terrain = t
	c._ready()
	for l in c.cadrage:
		var a: Vector2 = c.ancre(l[0], l[1])
		verifier(a != Vector2.INF and c.tient(l[0], a), "Pas de place pour le nom de %s" % l[0])
		verifier(a == Vector2.INF or a.distance_to(l[1]) <= 600.0, "Nom de %s trop loin de son ancre" % l[0])
	verifier(c.cadrage.size() > 20, "Pays nommés : %d" % c.cadrage.size())
	c.free()
	t.fond.free()
	t.free()
