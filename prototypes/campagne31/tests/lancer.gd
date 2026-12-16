extends SceneTree

# Lanceur des tests rapides, sans écran ni Node ni Chromium.
# godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd
# Options après « -- » : --seulement=calendrier (un fichier test_calendrier.gd).
# 1. Charge chaque script du projet pour détecter les erreurs de syntaxe.
# 2. Lance chaque fonction test_* des fichiers tests/test_*.gd.
# Code de sortie : 0 si tout passe, 1 sinon.

const IGNORER := ["res://.godot", "res://art_militaire", "res://donnees"]

const LIMITE_S := 120.0
var _lance := false
var _debut := 0

func _initialize() -> void:
	_debut = Time.get_ticks_msec()

# Les tests partent à la première image, quand le moteur est prêt.
# Une limite de temps évite qu'un script bloqué fige la session.
func _process(_delta: float) -> bool:
	if not _lance:
		_lance = true
		_executer()
	elif Time.get_ticks_msec() - _debut > LIMITE_S * 1000.0:
		printerr("ÉCHEC Limite de %d s dépassée" % LIMITE_S)
		quit(2)
	return false

func _executer() -> void:
	var seulement := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seulement="):
			seulement = a.get_slice("=", 1)
	var debut := Time.get_ticks_msec()
	var echecs: Array[String] = []
	var scripts := 0
	if seulement == "":
		for chemin in _fichiers("res://", ".gd"):
			scripts += 1
			var s = load(chemin)
			if s == null or not (s is GDScript) or not s.can_instantiate():
				echecs.append("Syntaxe : %s ne se charge pas" % chemin)
	var cas := 0
	for chemin in _fichiers("res://tests/", ".gd"):
		var nom := chemin.get_file().get_basename()
		if not nom.begins_with("test_"):
			continue
		if seulement != "" and nom != "test_" + seulement:
			continue
		var script = load(chemin)
		if script == null or not script.can_instantiate():
			echecs.append("Test illisible : %s" % chemin)
			continue
		var objet = script.new()
		for m in objet.get_method_list():
			var methode: String = m["name"]
			if not methode.begins_with("test_"):
				continue
			cas += 1
			objet.echecs.clear()
			objet.call(methode)
			for e in objet.echecs:
				echecs.append("%s › %s : %s" % [nom, methode, e])
	var duree := (Time.get_ticks_msec() - debut) / 1000.0
	if echecs.is_empty():
		print("TESTS OK : %d scripts chargés, %d cas, %.1f s" % [scripts, cas, duree])
		quit(0)
	else:
		for e in echecs:
			printerr("ÉCHEC ", e)
		print("TESTS EN ÉCHEC : %d échec(s) sur %d cas, %d scripts, %.1f s" % [echecs.size(), cas, scripts, duree])
		quit(1)

func _fichiers(dossier: String, extension: String) -> Array[String]:
	var trouves: Array[String] = []
	var d := DirAccess.open(dossier)
	if d == null:
		return trouves
	for sous in d.get_directories():
		var chemin := dossier.path_join(sous)
		if not chemin in IGNORER and not sous.begins_with("."):
			trouves.append_array(_fichiers(chemin, extension))
	for f in d.get_files():
		if f.ends_with(extension):
			trouves.append(dossier.path_join(f))
	trouves.sort()
	return trouves
