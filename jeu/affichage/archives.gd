extends RefCounted

# Les emplacements de sauvegarde du joueur, comme le menu Partie de la V250
# (session.gd) : le point de reprise rapide (F5, F9) et sa copie de secours,
# la sauvegarde automatique du début de mois, les archives datées, et la copie
# de la partie au départ de la session. Le format des fichiers est celui de
# simulation/sauvegarde.gd ; ce script ne fait que choisir où écrire et lire,
# et résumer chaque copie (camp, date, or) pour la liste du Menu.

const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Partie = preload("res://simulation/partie.gd")
const Lecture = preload("res://affichage/lecture.gd")
const CouronnesLecture = preload("res://affichage/ecrans/couronnes_lecture.gd")

static var dossier := "user://sauvegardes"
const PAR_PAGE := 4

# Partie au lancement, pour « Revenir au départ de la session » (en mémoire).
static var depart := ""

static func point() -> String:
	return dossier.path_join("partie.json")

static func automatique() -> String:
	return dossier.path_join("automatique.json")

static func secours(chemin: String) -> String:
	return chemin + Sauvegarde.SECOURS

static func dossier_archives() -> String:
	return dossier.path_join("archives")

# Pour les tests : écrire ailleurs.
static func utiliser(autre: String) -> void:
	dossier = autre
	_resumes.clear()

# « terrain » (la carte) : sa vue est gardée à côté, pour y revenir au
# chargement comme la V250. Elle n'entre pas dans l'état de la partie.
static func enregistrer(pilote, chemin := "", terrain = null) -> Error:
	chemin = chemin if chemin != "" else point()
	var e := Sauvegarde.ecrire(pilote.partie, chemin)
	if e == OK and terrain != null:
		var c := _vues()
		c.set_value("vues", chemin.get_file(), [terrain.centre.x, terrain.centre.y, terrain.zoom])
		c.save(dossier.path_join("vues.cfg"))
	return e

static func _vues() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(dossier.path_join("vues.cfg"))
	return c

# Remet la carte sur la vue gardée avec cette copie, s'il y en a une.
static func remettre_vue(chemin: String, terrain) -> void:
	var v = _vues().get_value("vues", chemin.get_file().trim_suffix(Sauvegarde.SECOURS), null)
	if terrain != null and v is Array and v.size() == 3:
		terrain.situer(Vector2(v[0], v[1]), float(v[2]))

# Archive datée par l'heure réelle : les plus récentes se trient d'abord.
static func archiver(pilote, terrain = null) -> Error:
	var nom := Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	var chemin := dossier_archives().path_join(nom + ".json")
	var n := 2
	while FileAccess.file_exists(chemin):
		chemin = dossier_archives().path_join("%s_%d.json" % [nom, n])
		n += 1
	return enregistrer(pilote, chemin, terrain)

# Charge la copie dans le pilote et met le temps en pause.
# Retourne "" ou le refus ; « secours » dit si la copie de secours a servi.
static func charger(pilote, chemin: String, avec_secours := true, terrain = null) -> Dictionary:
	var r := Sauvegarde.lire_avec_secours(chemin) if avec_secours else Sauvegarde.lire(chemin)
	if not r.has("partie"):
		return {"refus": str(r.refus)}
	_installer(pilote, r.partie)
	remettre_vue(chemin, terrain)
	return {"refus": "", "secours": r.get("secours", false)}

# Le mode (compagnie ou couronne) reste celui de la session : la barre de la
# scène est réglée au lancement (scène tenue par le fil du Départ).
static func _installer(pilote, partie) -> void:
	pilote.partie = partie
	pilote.horloge.en_pause = true

static func noter_depart(pilote) -> void:
	depart = Sauvegarde.en_texte(pilote.partie)

static func reprendre_depart(pilote) -> String:
	if depart == "":
		return "?"
	var r := Sauvegarde.depuis_texte(depart)
	if not r.has("partie"):
		return str(r.refus)
	_installer(pilote, r.partie)
	return ""

# Archives, les plus récentes d'abord.
static func archives() -> Array:
	var liste := []
	if not DirAccess.dir_exists_absolute(dossier_archives()):
		return liste
	for f in DirAccess.get_files_at(dossier_archives()):
		if f.ends_with(".json"):
			liste.append(dossier_archives().path_join(f))
	liste.sort()
	liste.reverse()
	return liste

# Un point de reprise (ou son secours) existe-t-il ?
static func point_present() -> bool:
	return FileAccess.file_exists(point()) or FileAccess.file_exists(secours(point()))

static func supprimer(chemin: String) -> void:
	for c in [chemin, secours(chemin)]:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(c))
	_resumes.erase(chemin)

# Résumé d'une copie : {lisible, camp, date, or, pas, ecrite}. Gardé en mémoire
# tant que le fichier ne change pas (le Menu se relit deux fois par seconde).
static var _resumes := {}

static func resume(chemin: String, joueur := "j1") -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {}
	var quand := FileAccess.get_modified_time(chemin)
	# Date et taille : deux écritures dans la même seconde changent la taille.
	var cle := "%d|%d|%s" % [quand, FileAccess.get_size(chemin), joueur]
	var c: Array = _resumes.get(chemin, [])
	if not c.is_empty() and c[0] == cle:
		return c[1]
	var r := Sauvegarde.lire(chemin)
	var d := {"lisible": false, "ecrite": Time.get_datetime_string_from_unix_time(quand, true)}
	if r.has("partie"):
		d.merge(resume_partie(r.partie, joueur), true)
	_resumes[chemin] = [cle, d]
	return d

static func resume_partie(partie, joueur: String) -> Dictionary:
	var m = partie.monde
	var camp := str(Lecture.compagnie_du_joueur(m, joueur).get("id", ""))
	if camp == "":
		camp = CouronnesLecture.couronne_du_joueur(m, joueur)
	return {"lisible": true, "camp": Lecture.nom_du_camp(m, camp) if camp != "" else "",
		"date": Lecture.date(m), "or": int(Lecture.tresor(m, camp).get("or", 0)), "pas": m.tick}
