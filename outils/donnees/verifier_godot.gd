extends SceneTree
# Vérifie que chaque fichier de jeu/donnees/1607 se charge dans Godot avec JSON.parse_string.
#   godot --headless -s outils/donnees/verifier_godot.gd

const FICHIERS := {
	"puissances.json": "puissances", "lieux.json": "lieux", "localites.json": "lieux", "nations.json": "nations",
	"cultures.json": "cultures", "marchandises.json": "marchandises", "effectifs.json": "unites"}

func _init():
	var dossier: String = (get_script() as Script).resource_path.get_base_dir().path_join("../../jeu/donnees/1607")
	var echecs := 0
	for nom in FICHIERS:
		var texte := FileAccess.get_file_as_string(dossier.path_join(nom))
		var d = JSON.parse_string(texte)
		var cle: String = FICHIERS[nom]
		if texte.is_empty() or not d is Dictionary or not d.has("version") or not d.has("sources") or not d.has(cle) or d[cle].is_empty():
			printerr("ÉCHEC  ", nom)
			echecs += 1
		else:
			print("OK  ", nom, " : ", d[cle].size(), " ", cle)
	quit(1 if echecs else 0)
