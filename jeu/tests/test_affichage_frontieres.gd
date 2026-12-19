extends "res://tests/cas.gd"

# Carte politique vivante (calques/25_frontieres.gd, lecture_frontieres.gd) :
# une place prise change de couleur, la terra incognita n'a pas de maître.

const L = preload("res://affichage/lecture_frontieres.gd")
const Frontieres = preload("res://affichage/calques/25_frontieres.gd")
const Carte = preload("res://terrain.gd")
const Pilote = preload("res://affichage/pilote.gd")

const BASE := ["fra", "fra", "esp", "ang"]
const CITES := [
	{"i": 0, "id": "paris", "km": [100.0, 100.0]},
	{"i": 1, "id": "amiens", "km": [200.0, 100.0]},
	{"i": 2, "id": "madrid", "km": [300.0, 900.0]},
	{"i": 3, "id": "londres", "km": [5000.0, 100.0]},
]

func test_prise_et_inconnu() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	egal(L.liste(m, BASE, CITES, Callable()), BASE, "Rien n'a changé en 1607 :")
	var avant := L.revision(m)
	m.etat["sieges"]["maitres"]["amiens"] = "esp"
	verifier(L.revision(m) != avant, "La prise change la révision")
	egal(L.liste(m, BASE, CITES, Callable()), ["fra", "esp", "esp", "ang"], "Amiens prise par l'Espagne :")
	var connu := func(km: Vector2) -> bool: return km.x < 1000.0
	egal(L.liste(m, BASE, CITES, connu), ["fra", "esp", "esp", null], "Province inconnue sans maître :")
	egal(L.liste(null, BASE, CITES, Callable()), BASE, "Sans partie :")

func test_calque_sur_la_vraie_carte() -> void:
	var t := Carte.new()
	t.geo._ready()
	if not t.geo.disponibles:
		t.fond.free()
		t.free()
		return
	var cites: Array = t.geo.references.cites
	var p := Pilote.new(1607)
	p.demarrer()
	var c = Frontieres.new()
	c.terrain = t
	c.pilote = p
	c.appliquer()
	var amiens := cites.filter(func(n): return n.id == "amiens")
	verifier(not amiens.is_empty(), "Amiens dans les repères de la carte")
	if amiens.is_empty():
		return
	var i := int(amiens[0].i)
	egal(t.geo.proprietaires[i], "fra", "Amiens française en 1607 :")
	p.partie.monde.etat["sieges"]["maitres"]["amiens"] = "esp"
	verifier(c.appliquer(), "La prise redessine la carte")
	egal(t.geo.proprietaires[i], "esp", "Amiens espagnole sur la carte :")
	verifier(not c.appliquer(), "Rien à refaire sans changement")
	# Les lieux de la carte sont ceux de la simulation (mêmes identifiants).
	var inconnus := cites.filter(func(n): return preload("res://simulation/carte.gd").lieu(n.id).is_empty())
	verifier(inconnus.size() * 20 < cites.size(), "Lieux de la carte absents de la simulation : %d" % inconnus.size())
	c.free()
	t.fond.free()
	t.free()
