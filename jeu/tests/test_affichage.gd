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
	var miens := pions.filter(func(x): return x.joueur == p.joueur)
	egal(miens.size(), 1, "Pions du joueur :")
	if miens.size() == 1:
		egal(miens[0].nom, "Compagnie de Picardie", "Nom du pion :")
		verifier(miens[0].p.distance_to(Lecture.vers_carte(2.3, 49.89)) < 1e-3, "Position du pion à Amiens")
	verifier(pions.size() > 10, "Les armées de 1607 manquent sur la carte : %d pions" % pions.size())
	for x in pions:
		verifier(x.genre != "armee" or not Lecture.Troupes.armee(p.partie.monde, x.id).get("place", false), "Garnison dessinée : %s" % x.id)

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

func test_habillage_et_vitesses() -> void:
	var H = Interface.H
	for cle in ["couronne", "batailles", "journal", "conseil", "gestion", "vue", "chercher", "pause", "plus", "moins"]:
		verifier(H.signe(cle) != null, "Signe manquant : %s" % cle)
	verifier(H.ecu(Color("203a8c"), Color("f2d16b")) != null, "Écu de la compagnie illisible")
	var ecran := Interface.new()
	ecran._ready()
	var etat := {"compagnie": {}, "date": "1er mars 1607", "pause": true, "vitesse": 1, "secondes_par_jour": 1.0}
	ecran.montrer(etat)
	egal(ecran.allure.text, Interface.T.en_pause, "Allure en pause :")
	egal(ecran.cases.size(), 3, "Vitesses visibles :")
	egal(ecran.pas_de_vitesse(2 * 59.0 + 5), 2, "De ×1 à ×10 :")
	egal(ecran.pas_de_vitesse(5.0), 0, "Clic sur la vitesse déjà choisie :")
	egal(ecran.pas_de_vitesse(-1.0), 1, "Sans case visée, la vitesse suivante :")
	etat.pause = false
	etat.vitesse = 3
	ecran.montrer(etat)
	egal(ecran.allure.text, Interface.T.en_marche, "Allure en marche :")
	egal(ecran.pas_de_vitesse(59.0 + 5), 2, "De ×10 à ×4 :")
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

func test_barre_et_ecrans_lisent_l_etat() -> void:
	var p := Pilote.new(9)
	p.demarrer()
	var m = p.partie.monde
	var camp := Lecture.camp_du_joueur(m, p.joueur)
	verifier(camp != "", "Camp du joueur introuvable")
	var avant: Dictionary = p.partie.vers_dict()
	var t := Lecture.tresor(m, camp)
	egal(t.get("or"), Lecture.Economie.caisse(m, camp), "Or de la barre :")
	var armees := Lecture.armees_du_camp(m, camp)
	egal(armees.size(), 1, "Armées de la compagnie :")
	if armees.size() == 1:
		egal(armees[0].ou, "Amiens", "Lieu de l'armée :")
	var n := Lecture.nouvelles(m, camp)
	verifier(not n.is_empty(), "Journal vide après la levée")
	for i in range(1, n.size()):
		verifier(n[i - 1].jour >= n[i].jour, "Journal pas dans l'ordre")
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	egal(Interface.nombre(1234567.4), "1\u202f234\u202f567", "Milliers :")
	egal(Interface.nombre(-85.0), "-85", "Négatif :")

func test_noms_de_lieux() -> void:
	var noms := Lecture.noms_de_lieux()
	verifier(noms.size() > 500, "Trop peu de noms : %d" % noms.size())
	for i in range(1, noms.size()):
		verifier(noms[i - 1].rang <= noms[i].rang, "Noms pas triés par rang")
		if noms[i - 1].rang > noms[i].rang:
			break
	var paris := noms.filter(func(x): return x.nom == "Paris")
	verifier(paris.size() == 1 and paris[0].rang == 0, "Paris doit être écrit à tout zoom")
