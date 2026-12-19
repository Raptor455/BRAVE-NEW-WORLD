extends "res://tests/cas.gd"

# Calque des buts (calques/92_buts.gd) : F3 ouvre l'écran ; la fin de la partie et
# l'offre de triomphe arrêtent le temps et l'ouvrent une seule fois ; le dernier mois
# avant Utrecht s'annonce et arrête le temps.

const Calque = preload("res://affichage/calques/92_buts.gd")
const Pilote = preload("res://affichage/pilote.gd")
const Buts = preload("res://simulation/buts.gd")

class FausseScene extends Node:
	var ouverts := []
	var ecran = null
	var annonces := []
	var interface = self
	func ouvrir_ecran(nom: String) -> void:
		ouverts.append(nom)
	func annoncer(t: String, _s := 4.0) -> void:
		annonces.append(t)

func _calque() -> Array:
	var p := Pilote.new(1607)
	p.demarrer()
	var s := FausseScene.new()
	var c = Calque.new()
	c.pilote = p
	c.scene = s
	return [p, s, c]

func test_f3_et_fin_ouverte_une_fois() -> void:
	var x := _calque()
	var p = x[0]
	var s = x[1]
	var c = x[2]
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_F3
	Engine.get_main_loop().root.add_child(c)
	c._unhandled_input(e)
	egal(s.ouverts, ["buts"], "F3 ouvre les buts :")
	p.horloge.en_pause = false
	c._process(1.0)
	egal(s.ouverts.size(), 1, "Rien d'autre en 1607 :")
	Buts.finir(p.partie.monde, 38200, "1713")
	c._process(1.0)
	egal(s.ouverts.size(), 2, "La fin ouvre l'écran d'office :")
	verifier(p.horloge.en_pause, "La fin arrête le temps")
	p.horloge.en_pause = false
	c._process(1.0)
	egal(s.ouverts.size(), 2, "Une seule fois :")
	c.free()
	s.free()

func test_dernier_mois_avant_utrecht() -> void:
	var x := _calque()
	var p = x[0]
	var s = x[1]
	var c = x[2]
	p.partie.monde.etat.temps.jour = float(Buts.FIN - 20)
	p.horloge.en_pause = false
	c._process(1.0)
	egal(s.annonces.size(), 1, "Dernier mois annoncé :")
	verifier(p.horloge.en_pause, "Le temps s'arrête")
	c._process(1.0)
	egal(s.annonces.size(), 1, "Une seule annonce :")
	c.free()
	s.free()

func test_offre_et_capitale() -> void:
	var x := _calque()
	var p = x[0]
	var s = x[1]
	var c = x[2]
	var m = p.partie.monde
	p.mode = "couronne"
	m.etat.diplomatie.maitres["fra"] = p.joueur
	m.etat.buts.cap["fra"] = 10
	p.horloge.en_pause = false
	c._process(1.0)
	egal(s.annonces.size(), 1, "Capitale occupée annoncée :")
	verifier(p.horloge.en_pause, "et le temps s'arrête")
	m.etat.buts.off["fra"] = 30
	c._process(1.0)
	egal(s.ouverts, ["buts"], "L'offre ouvre l'écran d'office :")
	c.free()
	s.free()
