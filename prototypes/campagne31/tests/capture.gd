extends SceneTree

# Capture d'écran réelle du jeu, sans écran physique (sous Linux : xvfb-run).
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 \
#   --path prototypes/campagne31 --resolution 1600x900 -s res://tests/capture.gd -- \
#   --sortie=/chemin/capture.png [--scene=res://campagne.tscn] [--attente=8]
# Attend que la carte se charge, puis enregistre l'image en PNG.
# Code de sortie : 0 si l'image est écrite, 1 sinon.

var _sortie := ""
var _attente := 8.0
var _debut := 0
var _scene := "res://campagne.tscn"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.get_slice("=", 1)
		elif a.begins_with("--attente="):
			_attente = float(a.get_slice("=", 1))
		elif a.begins_with("--scene="):
			_scene = a.get_slice("=", 1)
	if _sortie == "":
		printerr("Préciser --sortie=fichier.png après --")
		quit(1)
		return
	root.add_child(load(_scene).instantiate())
	_debut = Time.get_ticks_msec()

func _process(_delta: float) -> bool:
	if _sortie == "" or Time.get_ticks_msec() - _debut < _attente * 1000.0:
		return false
	var image := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
	var erreur := image.save_png(_sortie)
	if erreur == OK:
		print("CAPTURE %s (%d × %d)" % [_sortie, image.get_width(), image.get_height()])
	else:
		printerr("ÉCHEC capture : erreur %d" % erreur)
	quit(0 if erreur == OK else 1)
	_sortie = ""
	return false
