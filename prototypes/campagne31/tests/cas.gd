extends RefCounted

# Base des tests : chaque fichier tests/test_*.gd étend ce script
# et déclare des fonctions test_* qui appellent verifier() ou egal().

var echecs: Array[String] = []

func verifier(condition: bool, message: String) -> void:
	if not condition:
		echecs.append(message)

func egal(obtenu, attendu, message := "") -> void:
	if typeof(obtenu) != typeof(attendu) or obtenu != attendu:
		echecs.append("%s attendu %s, obtenu %s" % [message, var_to_str(attendu), var_to_str(obtenu)])
