extends "res://tests/cas.gd"

# Aide des touches (calques/95_aide.gd) : « ? » l'ouvre, un clic la referme et
# n'atteint pas la carte ; fermée, elle laisse passer les clics.

const Aide = preload("res://affichage/calques/95_aide.gd")

func test_ouvrir_fermer() -> void:
	var a = Aide.new()
	verifier(not a.clic(Vector2(800, 400), false), "Fermée, l'aide laisse passer le clic")
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_F1
	a._unhandled_input(e)
	verifier(a.ouverte, "F1 ouvre l'aide")
	verifier(a.clic(Vector2(800, 400), false), "Ouverte, l'aide prend le clic")
	verifier(not a.ouverte, "Le clic la referme")
	a.free()
