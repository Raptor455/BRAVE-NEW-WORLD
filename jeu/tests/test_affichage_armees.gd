extends "res://tests/cas.gd"

# Calque des armées vivantes (affichage/calques/40_armees.gd) : la lecture ne
# change jamais l'état, la colonne se range cavalerie en tête, le dessin glisse
# d'un pas à l'autre sans arrêt, saut ni recul, et le lot Windows embarque ses planches.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const L = preload("res://affichage/lecture_armees.gd")
const Calque = preload("res://affichage/calques/40_armees.gd")

func _partie() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func _a_moi(p: Pilote) -> Dictionary:
	var camp := Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)
	return L.armees(p.partie.monde, camp).back()

func test_lecture_sans_ecriture() -> void:
	var p := _partie()
	var avant: Dictionary = p.partie.vers_dict()
	var camp := Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)
	var liste := L.armees(p.partie.monde, camp)
	L.flottes(p.partie.monde)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	verifier(liste.size() > 10, "Les armées d'Europe manquent à la liste")
	var a: Dictionary = liste.back()
	egal(a.camp, camp, "L'armée du joueur vient en dernier, dessinée par-dessus :")
	egal(a.nom, "Compagnie de Picardie", "Nom au cartouche :")
	egal(a.marche, false, "À l'arrêt au départ :")
	egal(a.lieu, "amiens", "Lieu de l'armée à l'arrêt :")
	verifier(not a.rangs.is_empty(), "Une armée a toujours au moins un rang à dessiner")
	egal(a.prefixe, "emp-", "Une compagnie porte la planche ivoire, teintée à sa couleur :")

func test_en_marche_vers_le_prochain_point() -> void:
	var p := _partie()
	var id: String = _a_moi(p).id
	egal(p.essayer("marcher", {"armee": id, "vers": "paris"}), "", "Refus de l'ordre :")
	p.basculer_pause()
	p.avancer(1.0)
	var a := _a_moi(p)
	egal(a.marche, true, "En marche après l'ordre :")
	egal(a.lieu, "", "En route, plus de lieu :")
	verifier(a.vers != a.p, "Le prochain point de route oriente la colonne")

func test_ordre_de_la_colonne() -> void:
	var r := L.rangs([{"type": "piquiers"}, {"type": "canleg"}, {"type": "mousquet"}, {"type": "cuirass"}, {"type": "dragons"}])
	egal(r, ["cuirassiers", "legers", "piquiers", "infanterie"], "Cavalerie en tête, artillerie sans figurine :")
	var beaucoup := []
	for i in 50:
		beaucoup.append({"type": "tercio"})
	egal(L.rangs(beaucoup).size(), L.RANGS_MAX, "Rangs dessinés au plus :")
	egal(L.rangs([]), ["infanterie"], "Armée sans régiment connu :")

func test_marche_sans_arret_ni_saut() -> void:
	# Pas toutes les 0,28 s (×1), une image toutes les 1/60 s : le dessin avance à
	# chaque image, sans saut, sans recul, et sans s'arrêter entre deux pas.
	var duree := 0.0
	var de := Vector2.ZERO
	var cible := Vector2.ZERO
	var vu := Vector2.ZERO
	var quand := 0.0
	var arrets := 0
	for i in 600:
		var t := i / 60.0
		var simulation := Vector2(floorf(t / 0.28) * 0.35, 0)
		if simulation != cible:
			duree = L.duree_suivante(duree, t - quand)
			de = vu
			cible = simulation
			quand = t
		var suivant := L.entre(de, cible, t - quand, duree)
		verifier(suivant.distance_to(vu) < 0.5, "Saut à l'image %d" % i)
		verifier(suivant.x >= vu.x, "Recul à l'image %d" % i)
		if i > 60 and suivant == vu:
			arrets += 1
		vu = suivant
	# Au plus une image immobile par pas (l’ancien glissement restait immobile la moitié du temps).
	verifier(arrets <= 540 / 16, "La colonne s'arrête entre deux pas (%d images immobiles)" % arrets)
	egal(L.entre(Vector2(1, 1), Vector2(3, 1), 5.0, 0.3), Vector2(3, 1), "Arrivée sur le point de la simulation :")
	egal(L.entre(Vector2.ZERO, Vector2(500, 0), 0.0, 0.3), Vector2(500, 0), "Embarquement ou repli : placement immédiat :")

func test_calque_suit_la_partie() -> void:
	var p := _partie()
	var c = Calque.new()
	var camp := Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)
	c.lire(p.partie.monde, camp)
	var id: String = _a_moi(p).id
	var depart: Vector2 = c.vus[id].p
	p.essayer("marcher", {"armee": id, "vers": "paris"})
	p.basculer_pause()
	p.avancer(2.0)
	c.lire(p.partie.monde, camp)
	egal(c.vus[id].p, depart, "Le dessin ne saute pas à la lecture :")
	verifier(c.vus[id].cible != depart, "La cible suit la simulation")
	verifier(c.vus[id].duree > 0.0, "L'intervalle observé règle le glissement")
	c.zones_clic = [[Rect2(0, 0, 50, 50), "x", "esp", "Autre", true], [Rect2(10, 10, 50, 50), id, camp, "Moi", true],
		[Rect2(100, 100, 20, 20), "c9", camp, "Compagnie sans armée", false]]
	egal(c.pion_sous(Vector2(105, 105)), "", "Une compagnie sans armée ne se choisit pas :")
	egal(c.pion_sous(Vector2(20, 20)), id, "La dernière dessinée est cliquée d'abord :")
	egal(c.pion_sous(Vector2(5, 5), camp), "", "Seulement les armées du camp demandé :")
	egal(c.clic(Vector2(20, 20), false), true, "Clic gauche sur son armée : pris par le calque :")
	egal(c.choisi, id, "Armée choisie :")
	egal(c.clic(Vector2(20, 20), true), false, "Clic droit laissé aux ordres :")
	egal(c.clic(Vector2(300, 300), false), false, "Clic dans le vide laissé à la scène :")
	egal(c.choisi, "", "Clic dans le vide : plus rien de choisi :")
	c.free()

func test_lot_windows_embarque_le_dessin() -> void:
	var portable := FileAccess.get_file_as_string("res://outils/portable.py")
	for nom in ["atlas_militaire.gd", "gravures.gd", "voiles.gd", "art_militaire"]:
		verifier(portable.contains('"%s"' % nom), "portable.py ne copie pas %s" % nom)
	for prefixe in ["", "esp-", "ang-", "emp-"]:
		for planche in L.PLANCHES.values() + ["piquiers"]:
			verifier(FileAccess.file_exists("res://art_militaire/%s%s.png" % [prefixe, planche]), "Planche absente : %s%s" % [prefixe, planche])

# Pions comme l'ancien jeu (parité V250, AR-09, 14).
func test_cartouche_et_compagnies_v250() -> void:
	egal(Calque._fanion(Vector2(100, 500), 1.0, false), Vector2(100, 456), "Hors d'un lieu : 44 px au-dessus :")
	verifier(Calque._fanion(Vector2(100, 500), 3.0, true).y < 430.0, "Sur une ville au zoom 3, le cartouche monte au-dessus de sa gravure")
	egal(Calque._fanion(Vector2(100, 500), 20.0, true), Vector2(100, 500 - (20.0 * 1.96 + 36.0)), "De très près, il suit le zoom :")
	var p := _partie()
	var compagnie: Dictionary = _a_moi(p)
	egal(compagnie.compagnie, false, "Sa propre compagnie n'est pas une pastille :")
	egal(compagnie.taille, 2, "Taille d'Amiens lue pour placer la garde :")
	var monde = p.partie.monde
	var vue: Dictionary = L.armees(monde, "fra").filter(func(a): return a.id == compagnie.id)[0]
	egal([vue.compagnie, vue.recrue], [true, false], "Vue d'une couronne : compagnie libre, sans contrat :")
	Lecture.compagnies(monde)[compagnie.camp]["contrat"] = {"pays": "fra"}
	vue = L.armees(monde, "fra").filter(func(a): return a.id == compagnie.id)[0]
	egal(vue.recrue, true, "Sous contrat avec la couronne : pastille dorée et nommée :")
