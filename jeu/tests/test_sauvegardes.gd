extends "res://tests/cas.gd"

# Sauvegardes comme la V250 (session.gd) : écriture sûre par fichier provisoire,
# copie de secours « .bak » de l'avant-dernière, reprise sur le secours quand le
# point est illisible, archives datées résumées, départ de la session.

const Pilote = preload("res://affichage/pilote.gd")
const Archives = preload("res://affichage/archives.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func _pilote() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func _vider() -> void:
	for c in Archives.archives():
		Archives.supprimer(c)
	for c in [Archives.point(), Archives.automatique()]:
		Archives.supprimer(c)
	Archives.utiliser("user://sauvegardes")

func test_secours_et_reprise() -> void:
	Archives.utiliser("user://essai_sauvegardes")
	var p := _pilote()
	p.partie.jouer(64)
	var premier: int = p.partie.monde.tick
	egal(Archives.enregistrer(p), OK, "Premier enregistrement :")
	verifier(not FileAccess.file_exists(Archives.point() + ".tmp"), "Pas de fichier provisoire laissé")
	p.partie.jouer(64)
	egal(Archives.enregistrer(p), OK, "Second enregistrement :")
	egal(Archives.resume(Archives.secours(Archives.point())).pas, premier, "Le secours garde l'avant-dernier :")
	# Point abîmé : la reprise passe sur le secours.
	var f := FileAccess.open(Archives.point(), FileAccess.WRITE)
	f.store_string("{abîmé")
	f.close()
	var r := Archives.charger(p, Archives.point())
	egal([r.refus, r.secours, p.partie.monde.tick], ["", true, premier], "Reprise sur le secours :")
	# Un point abîmé ne remplace jamais un secours valide.
	f = FileAccess.open(Archives.point(), FileAccess.WRITE)
	f.store_string("{abîmé")
	f.close()
	Archives.enregistrer(p)
	egal(Archives.resume(Archives.secours(Archives.point())).pas, premier, "Le secours valide reste :")
	_vider()

func test_archives_et_depart() -> void:
	Archives.utiliser("user://essai_sauvegardes")
	var p := _pilote()
	Archives.noter_depart(p)
	var depart: int = p.partie.monde.tick
	p.partie.jouer(32)
	egal(Archives.archiver(p), OK, "Première archive :")
	egal(Archives.archiver(p), OK, "Seconde archive, même seconde :")
	egal(Archives.archives().size(), 2, "Deux archives distinctes :")
	var r := Archives.resume(Archives.archives()[0])
	egal([r.lisible, r.camp, r.pas], [true, "Compagnie de Picardie", depart + 32], "Résumé :")
	egal(Archives.reprendre_depart(p), "", "Retour au départ :")
	egal(p.partie.monde.tick, depart, "Pas du départ :")
	Archives.depart = ""
	_vider()

class FausseCarte:
	var centre := Vector2(120, -40)
	var zoom := 5.0
	func situer(p, niveau: float) -> void:
		centre = p
		zoom = niveau

func test_vue_gardee() -> void:
	Archives.utiliser("user://essai_sauvegardes")
	var p := _pilote()
	var carte := FausseCarte.new()
	egal(Archives.enregistrer(p, "", carte), OK, "Enregistrement avec la vue :")
	carte.situer(Vector2.ZERO, 1.0)
	Archives.charger(p, Archives.point(), true, carte)
	egal([carte.centre, carte.zoom], [Vector2(120, -40), 5.0], "La carte revient à la vue gardée :")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://essai_sauvegardes/vues.cfg"))
	_vider()
