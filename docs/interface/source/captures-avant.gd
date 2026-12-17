extends SceneTree
# Captures « avant » du Conseil (mode complet, BNW_NODE requis).
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path prototypes/campagne31 --resolution 1600x900 -s <ce fichier>
# Pour la Couronne : jeu.action("couronnes"), jeu.couronnes.ouvrir(117) (Diplomatie).
var jeu
var pas := 0
var t0 := 0
var plan := [] # [action, sortie]
var dossier := "/tmp/bnw/avant"

func _initialize() -> void:
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	t0 = Time.get_ticks_msec()
	plan = [
		["conseil", func(): jeu.action("conseil")],
		["conseil-etats", func(): jeu.conseil.agir("page:etats")],
		["conseil-cours", func(): jeu.conseil.agir("page:cours")],
		["conseil-cours-puissances", func(): jeu.conseil.agir("puissances")],
	]

var etape := -1
var attente := 25000
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - t0 < attente:
		return false
	if etape >= 0:
		var image := root.get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(dossier)
		image.save_png("%s/%s.png" % [dossier, plan[etape][0]])
		print("CAPTURE ", plan[etape][0])
	etape += 1
	if etape >= plan.size():
		quit(0)
		return false
	plan[etape][1].call()
	t0 = Time.get_ticks_msec()
	attente = 6000
	return false
