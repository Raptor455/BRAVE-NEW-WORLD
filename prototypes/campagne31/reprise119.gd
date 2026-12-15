extends SceneTree

# Vérification locale de la copie lue par la passerelle avant toute invitation.
# F9 garantit le format et le sceau. Le journal et la caméra ne sont pas transmis.
func _initialize():
	var args := OS.get_cmdline_user_args()
	var lecture := preload("res://session.gd").new().lire_point("user://essai-1607-v1.json")
	if args.size()!=1 or lecture.is_empty():
		quit(1)
		return
	var p: Dictionary=lecture.point
	if p.get("revision")!=104 or p.partie.sha256_text()!=args[0]:
		quit(1)
		return
	quit(0)
