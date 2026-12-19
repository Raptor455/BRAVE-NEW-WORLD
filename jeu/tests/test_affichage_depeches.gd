extends "res://tests/cas.gd"

# Journal à dépêches (affichage/lecture_depeches.gd, calques/90_depeches.gd,
# ecrans/journal.gd) : la lecture range les avis par rubrique sans écrire l'état,
# l'historique du départ ne fait pas de billet, une nouvelle dépêche en fait un
# et suspend le temps si sa rubrique est cochée.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const D = preload("res://affichage/lecture_depeches.gd")
const Reglages = preload("res://affichage/reglages.gd")
const Calque = preload("res://affichage/calques/90_depeches.gd")
const Journal = preload("res://affichage/ecrans/journal.gd")

func _partie() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func _camp(p: Pilote) -> String:
	return Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)

func _depeche(p: Pilote, domaine: String, texte: String, jour := 3.0) -> void:
	p.partie.monde.etat[domaine]["avis"].append({"jour": jour, "camp": _camp(p), "texte": texte})

func test_rubriques_sans_ecriture() -> void:
	var p := _partie()
	_depeche(p, "economie", "Solde versée", 2.0)
	_depeche(p, "sieges", "Siège levé", 4.0)
	p.partie.monde.etat["troupes"]["avis"].append({"jour": 5.0, "camp": "autre", "texte": "Pas pour moi"})
	var avant: Dictionary = p.partie.vers_dict()
	var liste := D.depeches(p.partie.monde, _camp(p))
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	var miennes := liste.filter(func(d): return d.texte in ["Solde versée", "Siège levé", "Pas pour moi"])
	egal(miennes.map(func(d): return [d.texte, d.rubrique]), [["Siège levé", "guerre"], ["Solde versée", "tresor"]],
		"Dépêches du camp, plus récentes d'abord, rangées :")

func test_billet_et_pause() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://reglages_essai.cfg"))
	Reglages.oublier("user://reglages_essai.cfg")
	var p := _partie()
	p.horloge.en_pause = false
	var c = Calque.new()
	c.pilote = p
	c.recevoir(D.depeches(p.partie.monde, _camp(p)))
	egal(c.billets.size(), 0, "L'historique du départ ne fait pas de billet :")
	_depeche(p, "economie", "Mois clos", 6.0)
	c.recevoir(D.depeches(p.partie.monde, _camp(p)))
	egal(c.billets.size(), 1, "Une nouvelle dépêche fait un billet :")
	egal(p.horloge.en_pause, false, "Le trésor ne suspend pas le temps par défaut :")
	_depeche(p, "sieges", "Brèche à Arras", 7.0)
	c.recevoir(D.depeches(p.partie.monde, _camp(p)))
	egal(c.billets[0].depeche.texte, "Brèche à Arras", "Le plus récent en haut :")
	egal(p.horloge.en_pause, true, "La guerre suspend le temps par défaut :")
	verifier(c.billet_sous(c.cadre(1).get_center()) == 1, "Le second billet est sous la souris")
	verifier(c.clic(c.cadre(0).get_center(), true), "Le clic sur un billet est pris")
	egal(c.billets.size(), 1, "Clic droit : billet écarté :")
	verifier(not c.clic(Vector2(400, 400), false), "Un clic hors des billets passe à la carte")
	Reglages.basculer_pause("tresor")
	egal(Reglages.pause("tresor"), true, "Pause du trésor cochée :")
	Reglages.oublier("user://reglages_essai.cfg")
	egal(Reglages.pause("tresor"), true, "Le choix est gardé :")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://reglages_essai.cfg"))
	Reglages.oublier()
	c.free()

func test_journal_filtre() -> void:
	var p := _partie()
	_depeche(p, "economie", "Solde versée", 2.0)
	_depeche(p, "sieges", "Siège levé", 4.0)
	var j = Journal.new()
	j.pilote = p
	Engine.get_main_loop().root.add_child(j)
	j.choisir("tresor")
	var textes := []
	for n in j.liste.get_children():
		textes.append(n.text)
	verifier("Solde versée" in textes and not "Siège levé" in textes, "Le filtre Trésor ne montre que le trésor : %s" % [textes])
	verifier(j.compte_boutons() <= 8, "Peu de boutons (filtres, Pauses, Registres, ✕) : %d" % j.compte_boutons())
	j.free()

func test_journal_de_la_compagnie_range() -> void:
	egal(D.rubrique_compagnie("Solde versée : 6 or."), "tresor", "Solde :")
	egal(D.rubrique_compagnie("Amiens : 4 volontaires rejoignent vos rangs."), "troupes", "Recrues :")
	egal(D.rubrique_compagnie("Escorter un convoi : 40 or réservés."), "affaires", "Contrat :")

func test_chronique_cible_et_echeances() -> void:
	var p := _partie()
	var m = p.partie.monde
	var avant: Dictionary = p.partie.vers_dict()
	m.etat.diplomatie.traites.push_front([4.0, "Trêve entre l'Espagne et les Provinces-Unies."])
	var c := D.chronique(m)
	egal(c.size(), 1, "Un traité dans la chronique :")
	egal(D.cible(m, "", "Le siège de Rouen est levé.").get("lieu"), "rouen", "Le lieu nommé est trouvé :")
	egal(D.cible(m, "", "Rien de nommé ici."), {}, "Sans lieu, pas de cible :")
	var a: Array = Lecture.armees_du_camp(m, _camp(p))
	if not a.is_empty():
		egal(D.cible(m, _camp(p), "%s quitte la ville." % a[0].nom).get("armee"), str(a[0].id), "L'armée nommée est trouvée :")
	D.echeances(m, _camp(p))
	m.etat.diplomatie.traites.pop_front()
	egal(p.partie.vers_dict(), avant, "État après lecture :")

const Marche = preload("res://simulation/marche.gd")
const Monde = preload("res://simulation/monde.gd")

func test_journal_des_marches() -> void:
	var p := _partie()
	var m = p.partie.monde
	var a: Array = Lecture.armees_du_camp(m, _camp(p))
	verifier(not a.is_empty(), "Une armée au joueur")
	var id := str(a[0].id)
	egal(p.essayer("marcher", {"armee": id, "vers": "beauvais"}), "", "Ordre de marche :")
	var l := D.marches(m, _camp(p))
	egal(l.size(), 1, "Un départ noté :")
	verifier(l[0].texte.contains("Beauvais"), "Vers Beauvais : " + l[0].texte)
	p.horloge.en_pause = false
	for i in 40:
		p.partie.jouer(64)
		if not Marche.en_marche(m, id):
			break
	l = D.marches(m, _camp(p))
	egal(l[0].tete.contains("Arrivée"), true, "Arrivée notée : " + l[0].tete)
	var n := Monde.new(1607)
	egal(n.charger(m.vers_dict()), "", "Rechargement :")
	egal(Marche.journal(n, _camp(p)).size(), 2, "Journal gardé dans la sauvegarde :")
