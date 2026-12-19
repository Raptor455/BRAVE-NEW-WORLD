extends "res://tests/cas.gd"

# Fiche de position (calques/15_position.gd) : clic dans le vide sur la carte.

const Position = preload("res://affichage/calques/15_position.gd")
const Etapes = preload("res://affichage/calques/70_etapes.gd")
const Carte = preload("res://terrain.gd")
const Pilote = preload("res://affichage/pilote.gd")

func test_coordonnees_a_la_francaise() -> void:
	egal(Position.coordonnees(Vector2.ZERO), "48,86° N   2,35° E", "Paris :")
	egal(Position.coordonnees(Vector2(-7300, 1350)), "36,72° N   78,76° O", "Amériques :")

func test_fiche_sans_ecriture() -> void:
	var t := Carte.new()
	t.geo._ready()
	if not t.geo.disponibles:
		t.fond.free()
		t.free()
		return
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	var c = Position.new()
	c.terrain = t
	c.pilote = p
	# La Beauce, entre Chartres et Orléans.
	var beauce := Vector2((1.6 - 2.35) * 90.0, (48.86 - 48.2) * 111.195)
	c.examiner(beauce)
	egal(c.examen.get("genre"), "POSITION", "Sur terre :")
	egal(c.examen.get("pays"), "France", "En France :")
	verifier(str(c.examen.get("altitude", "")).begins_with("Altitude") or c.examen.get("altitude") == "Relief régional", "Altitude : %s" % c.examen.get("altitude"))
	# Golfe de Gascogne.
	c.examiner(Vector2((-4.0 - 2.35) * 90.0, (48.86 - 45.5) * 111.195))
	egal([c.examen.get("genre"), c.examen.get("nom")], ["EN MER", "Au large"], "En mer :")
	egal(p.partie.vers_dict(), avant, "État inchangé :")
	c.fermer()
	verifier(c.examen.is_empty(), "Fiche fermée")
	c.free()
	t.fond.free()
	t.free()

func test_etapes_cercles() -> void:
	egal(Etapes.intervalle(57.3), 50.0, "Cercles sous 57 km :")
	egal(Etapes.intervalle(172.0 / 3.0), 50.0, "Zoom ×3 :")
	egal(Etapes.intervalle(172.0 / 0.5), 200.0, "Zoom ×0,5 :")
	var t := Carte.new()
	var p := Pilote.new(1607)
	p.demarrer()
	var c = Etapes.new()
	c.terrain = t
	c.pilote = p
	egal(c.basculer(), Etapes.T.etapes_sans_armee, "Sans armée choisie :")
	verifier(not c.actif, "Étapes éteintes")
	c.free()
	t.fond.free()
	t.free()

func test_atlas_loupe() -> void:
	var a = preload("res://affichage/ecrans/atlas.gd").new()
	a.viser(Vector2(-50, 20000))
	egal(a.ici, Vector2(0, 14699), "Point visé ramené dans le monde :")
	for i in 6:
		a.echelle(1)
	egal(a.niveau, 3, "Quatre grossissements au plus :")
	a.echelle(-9)
	egal(a.niveau, 0, "Et au moins :")
	verifier(not a.accessible(), "Sans carte, rien n'est accessible")
	a.free()
