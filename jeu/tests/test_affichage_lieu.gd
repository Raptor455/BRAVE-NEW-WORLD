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

# Mode pays (chantier O1) : la couronne lève un régiment et tient un dépôt depuis la fiche.
func test_couronne_leve_et_tient_un_depot() -> void:
	var p := _partie()
	var monde = p.partie.monde
	monde.etat.diplomatie.maitres["fra"] = p.joueur
	verifier(not LL.Troupes.ordinateur(monde, "fra"), "La France tenue par le joueur n'est plus à l'ordinateur")
	verifier(LL.Troupes.commande_par(monde, p.joueur, "fra"), "Le joueur commande la France")
	var f := Fiche.new()
	f.pilote = p
	f.lieu = "paris"
	f.rafraichir()
	var cles: Array = f.actions().map(func(x): return x.cle)
	verifier("lever_regiment" in cles and "depot" in cles, "Paris : lever et dépôt proposés (%s)" % [cles])
	var lever: Dictionary = f.actions()[cles.find("lever_regiment")]
	egal(f.agir(lever), "", "Ouvrir la liste des régiments :")
	var types: Array = f.actions()
	egal(types.size(), LL.types_levables("fra").size() + 1, "Un bouton par type, plus Retour :")
	egal(types[0].refus, "", "Levée acceptée :")
	egal(f.agir(types[0]), "", "Lever :")
	p.partie.jouer(1)
	egal(str(LL.Troupes.levee(monde, "paris").get("type", "")), types[0].donnees.type, "Levée en cours à Paris :")
	egal(f.menu, "", "La liste se referme après l'ordre :")
	f.rafraichir()
	verifier(not f.actions().any(func(x): return x.cle == "lever_regiment"), "Une levée à la fois par ville")
	var depot: Dictionary = f.actions().filter(func(x): return x.cle == "depot")[0]
	egal(f.agir(depot), "", "Établir un dépôt :")
	p.partie.jouer(1)
	f.rafraichir()
	verifier(not LL.Lignes.depot(monde, "paris").is_empty(), "Dépôt établi à Paris")
	verifier(f.actions().any(func(x): return x.cle == "acheter"), "Acheter des rations proposé")
	verifier(Fiche.texte(f.fiche).contains("rations"), "La fiche montre le dépôt")
	f.free()

# Un siège à soi : assaut, reddition, travaux (liste), sort (liste), lever.
func test_conduite_du_siege() -> void:
	var p := _partie()
	var monde = p.partie.monde
	var camp := Lecture.camp_du_joueur(monde, p.joueur, p.mode)
	Sieges._e(monde).places["reims"] = {"camp": camp, "jours": 2.0, "besoin": 15, "travaux": {},
		"breche": false, "bombardement": 0.0, "negocie": -10, "sort": "epargner"}
	var f := _fiche(p, "reims")
	var cles: Array = f.actions.map(func(x): return x.cle)
	for k in ["assaut", "negocier", "travaux", "sort_piller", "lever"]:
		verifier(k in cles, "Action %s proposée (%s)" % [k, cles])
	var travaux: Dictionary = f.actions[cles.find("travaux")]
	egal(travaux.choix.size(), Sieges.CHANTIERS.size(), "Un choix par chantier :")
	egal(f.actions[cles.find("sort_piller")].donnees.sort, "piller", "Basculer vers le pillage :")
	verifier(Fiche.texte(f).contains("clémence"), "La fiche dit le sort de la place")

# AR-116 et AR-117 : réserve de garnison et amélioration du fort d'une place secondaire.
func test_place_forte_reserve_et_travaux() -> void:
	var p := _partie()
	var monde = p.partie.monde
	monde.etat.diplomatie.maitres["fra"] = p.joueur
	var f := Fiche.new()
	f.pilote = p
	f.lieu = "vernon"
	f.rafraichir()
	verifier(f.fiche.has("place"), "Vernon est une place forte")
	var avant := int(f.fiche.garnison)
	var cles: Array = f.actions().map(func(x): return x.cle)
	verifier("reserve" in cles and "ameliorer" in cles, "Réserve et travaux proposés (%s)" % [cles])
	var caisse := float(LL.Economie.caisse(monde, "fra"))
	egal(f.agir(f.actions()[cles.find("reserve")]), "", "Poser la réserve :")
	p.partie.jouer(1)
	f.rafraichir()
	verifier(f.fiche.place.reserve, "Réserve posée")
	egal(int(f.fiche.garnison), avant + 100, "La réserve renforce la garnison :")
	verifier(Fiche.texte(f.fiche).contains("Réserve"), "La fiche montre la réserve")
	verifier(f.actions().any(func(x): return x.cle == "retirer_reserve"), "Retirer la réserve proposé")
	# Les travaux demandent une confirmation : le premier clic n'ordonne rien.
	var ameliorer: Dictionary = f.actions().filter(func(x): return x.cle == "ameliorer")[0]
	egal(f.agir(ameliorer), "", "Ouvrir la confirmation :")
	egal(int(LL.Controle.site(monde, "vernon").niveau), 1, "Rien n'est fait avant de confirmer :")
	var oui: Dictionary = f.actions()[0]
	egal(oui.cle, "ameliorer_oui", "Confirmer, puis Retour :")
	verifier(f._bouton(oui).text.contains("+100 h, +4 j"), "Effet des travaux lu dans la règle : %s" % f._bouton(oui).text)
	egal(f.agir(oui), "", "Confirmer les travaux :")
	p.partie.jouer(1)
	f.rafraichir()
	egal(int(f.fiche.place.niveau), 2, "Fort au niveau II :")
	verifier(float(LL.Economie.caisse(monde, "fra")) < caisse, "Réserve et travaux payés")
	# Le fort d'un autre pays ne propose rien.
	f.lieu = "cherbourg"
	monde.etat.diplomatie.maitres.erase("fra")
	f.rafraichir()
	verifier(not f.actions().any(func(x): return x.cle in ["reserve", "ameliorer"]), "Sans la couronne, pas d'ordre de place")

# Le fort d'un autre pays ne dit ni sa réserve ni ses jours de résistance.
func test_fort_etranger_discret() -> void:
	var p := _partie()
	var monde = p.partie.monde
	monde.etat.diplomatie.maitres["fra"] = p.joueur
	var esp := ""
	for id in LL.Controle._sites:
		var s: Dictionary = LL.Controle._sites[id]
		if s.fort and s.pays != "fra":
			esp = id
			break
	verifier(esp != "", "Un fort étranger existe")
	var f := Fiche.new()
	f.pilote = p
	f.lieu = esp
	f.rafraichir()
	if f.fiche.is_empty():
		return
	verifier(not f.fiche.has("place"), "Rien sur la réserve d'un fort étranger (%s)" % esp)
	verifier(not Fiche.texte(f.fiche).contains("Tient"), "Pas de jours de résistance chez l'adversaire")
