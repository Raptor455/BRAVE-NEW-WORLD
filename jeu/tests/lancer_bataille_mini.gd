extends SceneTree

# Les trois mini-batailles de référence sur 20 graines (quelques minutes) :
# godot --headless --path jeu -s res://tests/lancer_bataille_mini.gd
# Option après « -- » : --graines=5. Code de sortie 0 si tout est dans les fourchettes.

const Mini = preload("res://tests/bataille_mini.gd")

func _init() -> void:
	var n := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graines="):
			n = a.get_slice("=", 1).to_int()
	var ref = JSON.parse_string(FileAccess.open("res://tests/references/bataille-mini.json", FileAccess.READ).get_as_text())
	var ok := true
	for def in ref.batailles:
		var r := Mini.comparer(def, n)
		print(r.texte)
		ok = ok and r.ok
	print("MINI-BATAILLES OK" if ok else "MINI-BATAILLES HORS FOURCHETTE")
	quit(0 if ok else 1)
