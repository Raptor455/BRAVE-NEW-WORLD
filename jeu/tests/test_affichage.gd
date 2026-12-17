extends "res://tests/cas.gd"

# Nouvelle scène de partie (affichage/) : l'horloge et la pause pilotent la partie,
# la compagnie naît d'une commande, la lecture de l'état ne le change jamais,
# l'écran de carte garde ses 11 boutons.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Horloge = preload("res://simulation/horloge.gd")

func test_compagnie_creee_par_une_commande() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	egal(p.partie.journal.size(), 1, "Ordres traités :")
	egal(p.partie.journal[0].commande.type, "creer_compagnie", "Ordre :")
	egal(p.refus_recent(), "", "Refus :")
	var c := Lecture.compagnie_du_joueur(p.partie.monde, p.joueur)
	egal(c.get("nom"), "Compagnie de Picardie", "Compagnie du joueur :")
	p.demarrer()
	egal(p.partie.journal.size(), 1, "Une seule compagnie au second lancement :")

func test_pause_et_vitesses() -> void:
	var p := Pilote.new(1)
	p.demarrer()
	var depart: int = p.partie.monde.tick
	egal(p.avancer(1.0), 0, "Pas joués en pause :")
	egal(p.partie.monde.tick, depart, "Le temps reste figé en pause :")
	p.basculer_pause()
	p.choisir_vitesse(1)
	var temoin := Horloge.new()
	temoin.en_pause = false
	temoin.choisir_vitesse(0)
	var attendu := temoin.ecouler(1.0)
	verifier(attendu > 0, "L'horloge témoin n'avance pas")
	egal(p.avancer(1.0), attendu, "Pas joués en une seconde à la vitesse 1 :")
	egal(p.partie.monde.tick, depart + attendu, "Pas avancés :")
	var vues := []
	for i in 5:
		p.vitesse_suivante()
		vues.append(p.vitesse())
	egal(vues, [2, 3, 1, 2, 3], "Cycle du bouton vitesse :")
	p.choisir_vitesse(3)
	egal(p.horloge.vitesse, Horloge.VITESSES.size() - 1, "Vitesse 3 = la plus rapide de l'horloge :")

func test_lecture_sans_ecriture() -> void:
	var p := Pilote.new(5)
	p.demarrer()
	p.basculer_pause()
	p.avancer(2.0)
	var avant: Dictionary = p.partie.vers_dict()
	var pions := Lecture.pions(p.partie.monde)
	Lecture.date(p.partie.monde)
	Lecture.compagnie_du_joueur(p.partie.monde, p.joueur)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	egal(pions.size(), 1, "Pions :")
	if pions.size() == 1:
		egal(pions[0].lieu, "Amiens", "Lieu du pion :")
		verifier(pions[0].p.distance_to(Lecture.vers_carte(2.3, 49.89)) < 1e-3, "Position du pion à Amiens")

func test_projection_comme_la_carte() -> void:
	# Madrid dans reperes.json (fabriqué par geographie.cjs) : [-544.5, 938.486].
	var m := Lecture.lieu("madrid")
	verifier(not m.is_empty(), "Madrid absent des lieux")
	if not m.is_empty():
		verifier(m.p.distance_to(Vector2(-544.5, 938.486)) < 0.05, "Madrid mal placé : %s" % str(m.p))
	egal(Lecture.vers_carte(2.35, 48.86), Vector2.ZERO, "Paris au centre :")

func test_date_de_depart() -> void:
	var p := Pilote.new(1)
	egal(Lecture.date(p.partie.monde), "1er mars 1607", "Date :")

func test_onze_boutons() -> void:
	var ecran := Interface.new()
	ecran._ready()
	egal(ecran.compte_boutons(), 11, "Boutons permanents :")
	var actifs := []
	for cle in ecran.boutons:
		if not ecran.boutons[cle].disabled:
			actifs.append(cle)
	actifs.sort()
	var attendus := ["moins", "pause", "plus", "vitesse"]
	for cle in ecran.boutons:
		if ResourceLoader.exists(Interface.chemin_ecran(cle, ecran.mode)) and not cle in attendus:
			attendus.append(cle)
	attendus.sort()
	egal(actifs, attendus, "Boutons branchés (les 4 de base et les écrans existants) :")
	ecran.free()

func test_scene_se_charge() -> void:
	var scene: PackedScene = load("res://affichage/partie.tscn")
	verifier(scene != null and scene.can_instantiate(), "partie.tscn ne se charge pas")
	verifier(scene != null and scene.get_state().get_node_count() == 1, "partie.tscn : un seul nœud attendu")

func test_ecran_compagnie_en_mode_compagnie() -> void:
	egal(Interface.chemin_ecran("gouvernement", "compagnie"), "res://affichage/ecrans/compagnie.tscn", "Blason en mode compagnie :")
	egal(Interface.chemin_ecran("gouvernement", "couronne"), "res://affichage/ecrans/gouvernement.tscn", "Blason en mode couronne :")
	egal(Interface.chemin_ecran("diplomatie", "compagnie"), "res://affichage/ecrans/diplomatie.tscn", "Autre écran :")

func test_levee_par_formulaire() -> void:
	var p := Pilote.new(3)
	p.demarrer(false)
	egal(Lecture.compagnie_du_joueur(p.partie.monde, p.joueur), {}, "Pas de compagnie d'office :")
	egal(p.lever_compagnie({"nom": "", "couleurs": ["#000000", "#ffffff"], "lieu": "paris"}) != "", true, "Nom vide refusé :")
	egal(p.lever_compagnie({"nom": "Bande du Vexin", "couleurs": ["#7a1f1f", "#f2d16b"], "lieu": "paris"}), "", "Levée :")
	egal(Lecture.compagnie_du_joueur(p.partie.monde, p.joueur).get("lieu"), "paris", "Compagnie appliquée en pause :")
