extends SceneTree
# Provisoire (non livré) : capture après une suite de gestes.
# --gestes="t:A;w:2;rc:900,300;t:ENTER;z:+3;lc:x,y" 
var _sortie := ""
var _scene := "res://campagne.tscn"
var _gestes: Array = []
var _attente := 12.0
var _debut := 0
var _i := 0
var _prochain := 0.0
var _noeud: Node
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.substr(a.find("=") + 1)
		match a.get_slice("=", 0):
			"--sortie": _sortie = v
			"--scene": _scene = v
			"--attente": _attente = float(v)
			"--gestes": _gestes = Array(v.split(";", false))
	_noeud = load(_scene).instantiate()
	root.add_child(_noeud)
	_debut = Time.get_ticks_msec()
	_prochain = _attente
func _touche(code: int, ctrl := false) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = p
		e.ctrl_pressed = ctrl
		Input.parse_input_event(e)
func _clic(pos: Vector2, bouton: int, double := false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	Input.parse_input_event(m)
	for p in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = bouton
		e.pressed = p
		e.position = pos
		e.global_position = pos
		e.double_click = double and p
		Input.parse_input_event(e)
func _process(_dt: float) -> bool:
	var t := (Time.get_ticks_msec() - _debut) / 1000.0
	if t < _prochain:
		return false
	if _i >= _gestes.size():
		var image := root.get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
		image.save_png(_sortie)
		print("CAPTURE ", _sortie)
		quit(0)
		_prochain = 1e9
		return false
	var g: String = _gestes[_i]
	_i += 1
	var k := g.get_slice(":", 0)
	var v := g.get_slice(":", 1)
	_prochain = t + 0.6
	match k:
		"t": _touche(OS.find_keycode_from_string(v))
		"w": _prochain = t + float(v)
		"rc", "lc", "dc":
			var p := Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
			_clic(p, MOUSE_BUTTON_RIGHT if k == "rc" else MOUSE_BUTTON_LEFT, k == "dc")
		"mol":
			for n in abs(int(v)):
				_clic(Vector2(800, 450), MOUSE_BUTTON_WHEEL_UP if int(v) > 0 else MOUSE_BUTTON_WHEEL_DOWN)
		"outil": get_nodes_in_group("outils_carte")[0].action(v)
		"prendre": _noeud.pilote.partie.monde.etat["sieges"]["maitres"][v.get_slice(",", 0)] = v.get_slice(",", 1)
		"voir": _noeud.terrain.situer(Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1))), float(v.get_slice(",", 2)))
		"lever": _noeud.pilote.lever_compagnie(_noeud.pilote.COMPAGNIE_DE_DEPART); _noeud.fermer_ecran()
	return false
