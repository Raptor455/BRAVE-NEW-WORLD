extends "res://tests/cas.gd"

# Fiche de lieu (chantier AF-5) : la lecture ne change pas l'état et donne des
# chiffres de la simulation pour Amiens, Paris et Québec ; un clic sur une ville
# ouvre la fiche, un double-clic centre la carte ; « Y marcher » donne l'ordre.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const LL = preload("res://affichage/lecture_lieu.gd")
const Fiche = preload("res://affichage/ecrans/lieu.gd")
const Scene = preload("res://affichage/scene_partie.gd")
const Sieges = preload("res://simulation/sieges.gd")

func _partie() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func _fiche(p: Pilote, id: String) -> Dictionary:
	var camp := Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)
	return LL.fiche(p.partie.monde, p.joueur, camp, id)

func test_amiens_paris_quebec() -> void:
	var p := _partie()
	var avant: Dictionary = p.partie.vers_dict()
	var a := _fiche(p, "amiens")
	var pa := _fiche(p, "paris")
	var q := _fiche(p, "quebec")
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	egal(a.nom, "Amiens", "Nom :")
	egal(a.province, "Amiénois", "Province :")
	egal(a.maitre, "fra", "Maître d'Amiens :")
	egal(a.garnison, int(Sieges.garnison(p.partie.monde, "amiens")), "Garnison lue dans les sièges :")
	verifier(a.garnison > 0, "Amiens a une garnison")
	egal(a.get("ici", false), true, "La compagnie est à Amiens :")
	egal(a.actions.map(func(x): return x.cle), ["recruter", "contrats"], "Actions sur place :")
	egal(pa.genre, "capitale", "Paris est une capitale :")
	verifier(pa.garnison > a.garnison, "Garnison de capitale plus forte qu'une ville")
	verifier(pa.km > 100 and pa.km < 160, "Amiens–Paris par la route : %d km" % pa.km)
	verifier(pa.jours >= 3, "Plusieurs jours de marche : %d" % pa.jours)
	egal(pa.actions[0].cle, "marcher", "Paris : y marcher :")
	egal(pa.actions[0].refus, "", "Ordre de marche accepté :")
	egal(q.maitre, "", "Québec n'est pas fondée en 1607 :")
	egal(q.annee, 1608, "Année de fondation :")
	verifier(Fiche.texte(q).contains("1608"), "La fiche dit « À fonder (1608) »")
	verifier(Fiche.texte(pa).contains("Paris"), "Le texte de la fiche nomme le lieu")

func test_y_marcher() -> void:
	var p := _partie()
	var f := Fiche.new()
	f.pilote = p
	f.lieu = "paris"
	f.rafraichir()
	var marcher: Dictionary = f.fiche.actions[0]
	egal(f.agir(marcher), "", "Refus :")
	egal(Lecture.Marche.destination(p.partie.monde, f.fiche.armee), "paris", "En route vers Paris :")
	f.free()

func test_clic_ouvre_double_clic_centre() -> void:
	var s = Scene.new()
	s.pilote.demarrer()
	s.charger_calques(Scene.DOSSIER_CALQUES)
	var c = s.calques.filter(func(x): return str(x.name) == "50_lieu")[0]
	var villes = s.calques.filter(func(x): return str(x.name) == "20_villes")[0]
	s.terrain.situer(Lecture.lieu("paris").p + Vector2(50, 50), 3.0)
	villes.poses = villes.disposer()   # sans écran, _draw ne passe pas
	var ecran_paris: Vector2 = s.terrain.ecran(Lecture.lieu("paris").p)
	egal(c.clic(ecran_paris, true), false, "Le clic droit reste aux ordres :")
	egal(c.clic(ecran_paris, false), true, "Clic sur Paris pris :")
	verifier(is_instance_valid(s.ecran) and s.ecran.lieu == "paris", "La fiche de Paris est ouverte")
	c.clic(ecran_paris, false)
	villes.poses = villes.disposer()
	verifier(s.terrain.centre.distance_to(Lecture.lieu("paris").p) < 1.0, "Le double-clic centre Paris")
	villes.poses = villes.disposer()
	egal(c.clic(Vector2(5, 890), false), false, "Clic loin de toute ville laissé aux autres :")
	if is_instance_valid(s.ecran):
		s.ecran.free()
	for x in s.calques:
		x.free()
	for n in [s.terrain.fond, s.terrain, s.pions, s.noms, s.interface, s.calque]:
		if is_instance_valid(n):
			n.free()
	s.free()

func test_genres_et_etablissement() -> void:
	var p := _partie()
	egal(_fiche(p, "madrid").genre, "capitale", "Madrid, capitale de taille 3 :")
	egal(_fiche(p, "londres").genre, "capitale", "Londres : capitale avant port :")
	egal(_fiche(p, "ostende").genre, "fort", "Ostende, place forte (genre f) :")
	var monde = p.partie.monde
	var cv: String = load("res://simulation/colonisation.gd").fonder(monde, "fra", "quebec")
	for id in ["quebec", cv]:
		var f := _fiche(p, id)
		egal(f.id, "quebec", "Site de l'établissement %s :" % id)
		egal(f.maitre, "fra", "Fondé par la France (%s) :" % id)
		egal(f.genre, "etablissement", "Genre (%s) :" % id)
