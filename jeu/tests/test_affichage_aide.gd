extends "res://tests/cas.gd"

# Aide des touches (calques/95_aide.gd) : « ? » l'ouvre, un clic la referme et
# n'atteint pas la carte ; fermée, elle laisse passer les clics.

const Aide = preload("res://affichage/calques/95_aide.gd")

func test_ouvrir_fermer() -> void:
	var a = Aide.new()
	verifier(not a.clic(Vector2(800, 400), false), "Fermée, l'aide laisse passer le clic")
	var e := InputEventKey.new()
	e.pressed = true
	e.unicode = "?".unicode_at(0)
	a._unhandled_input(e)
	verifier(a.ouverte, "? ouvre l'aide")
	verifier(a.clic(Vector2(800, 400), false), "Ouverte, l'aide prend le clic")
	verifier(not a.ouverte, "Le clic la referme")
	a.free()

const Livre = preload("res://affichage/calques/94_livre.gd")

func test_livre_de_campagne() -> void:
	var l = Livre.new()
	verifier(not l.clic(Vector2(800, 400), false), "Fermé, le livre laisse passer le clic")
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_F1
	l._unhandled_input(e)
	verifier(l.ouvert, "F1 ouvre le livre")
	egal(l.T.chapitres.size(), 6, "Six chapitres :")
	l.clic(l.onglet(5).get_center(), false)
	egal(l.chapitre, 5, "Un onglet choisit son chapitre :")
	e.keycode = KEY_RIGHT
	l._unhandled_input(e)
	egal(l.chapitre, 0, "→ feuillette :")
	verifier(l.clic(Vector2(10, 10), false), "Hors du cadre, le clic est pris")
	verifier(not l.ouvert, "et ferme le livre")
	l.free()
