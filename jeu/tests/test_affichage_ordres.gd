extends "res://tests/cas.gd"

# Sélection et ordres : la liste des armées du joueur, le projet de trajet
# (lecture seule), la confirmation qui met en marche, la halte, et le panneau.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Ordres = preload("res://affichage/lecture_ordres.gd")
const Marche = preload("res://simulation/marche.gd")
const Calque = preload("res://affichage/calques/60_ordres.gd")
const Pions = preload("res://affichage/pions.gd")
const Panneau = preload("res://affichage/panneau_armees.gd")

# Ce que le calque attend de la carte et de la scène, sans écran.
class FauxTerrain extends RefCounted:
	var centre := Vector2.ZERO
	var zoom := 3.0
	func ecran(p) -> Vector2:
		return (p - centre) * zoom + Vector2(800, 450)
	func carte(p: Vector2) -> Vector2:
		return (p - Vector2(800, 450)) / zoom + centre
	func situer(p, niveau: float) -> void:
		centre = p
		zoom = niveau

class FausseScene extends RefCounted:
	var pions := Pions.new()
	var ecran = null
	var onglet := ""
	func etat_major(o: String) -> void:
		onglet = o
	var ouverts := []
	func ouvrir_ecran(nom: String) -> void:
		ouverts.append(nom)
	func agir(nom: String) -> void:
		ouverts.append(nom)

func _partie() -> Dictionary:
	var p := Pilote.new(1607)
	p.demarrer()
	var camp := Lecture.camp_du_joueur(p.partie.monde, p.joueur, p.mode)
	return {"p": p, "camp": camp, "liste": Ordres.liste(p.partie.monde, camp)}

func _calque(e: Dictionary) -> Calque:
	var c := Calque.new()
	c.pilote = e.p
	c.terrain = FauxTerrain.new()
	c.scene = FausseScene.new()
	c.scene.pions.terrain = c.terrain
	c.scene.pions.camp = e.camp
	c.scene.pions.montrer(Lecture.pions(e.p.partie.monde))
	c.terrain.situer(Lecture.lieu("amiens").p, 3.0)
	return c

func test_liste_du_joueur() -> void:
	var e := _partie()
	egal(e.liste.size(), 1, "Armées du joueur :")
	if e.liste.size() == 1:
		egal(e.liste[0].nom, "Compagnie de Picardie", "Nom :")
		egal(e.liste[0].ou, "Amiens", "Lieu :")
		verifier(e.liste[0].hommes > 0 and e.liste[0].vivres >= 0, "Effectif et jours de vivres lus")

func test_projet_sans_ecriture_puis_confirmation() -> void:
	var e := _partie()
	var monde = e.p.partie.monde
	var id: String = e.liste[0].id
	var avant: Dictionary = e.p.partie.vers_dict()
	# Un clic à côté de Paris (pas dessus) vise Paris.
	var pr := Ordres.projet(monde, e.p.joueur, id, Lecture.lieu("paris").p + Vector2(8, 5), 30.0, false)
	egal(e.p.partie.vers_dict(), avant, "État après l'aperçu :")
	egal(pr.get("nom"), "Paris", "Destination :")
	verifier(pr.km > 100.0 and pr.km < 200.0, "Distance Amiens-Paris plausible : %s" % pr.km)
	egal(pr.jalons.size(), floori(pr.jours), "Un jalon par jour entier :")
	verifier(pr.points.size() >= 2 and pr.points.back().distance_to(Lecture.lieu("paris").p) < 1e-3, "Le tracé finit à Paris")
	verifier(pr.fatigue > 0 and pr.vivres < e.liste[0].vivres, "Fatigue et vivres projetés")
	var vite := Ordres.projet(monde, e.p.joueur, id, Lecture.lieu("paris").p, 30.0, true)
	verifier(vite.jours < pr.jours and vite.fatigue > pr.fatigue, "La marche forcée arrive plus tôt, plus fatiguée")
	verifier(Ordres.projet(monde, e.p.joueur, id, Vector2(-3000, 0), 30.0, false).has("refus"), "Refus en plein océan")

func test_clics_du_calque() -> void:
	var e := _partie()
	var monde = e.p.partie.monde
	var id: String = e.liste[0].id
	var c := _calque(e)
	var ici: Vector2 = c.terrain.ecran(Lecture.lieu("amiens").p)
	verifier(not c.clic(ici + Vector2(300, 0), false), "Clic gauche dans le vide laissé aux autres calques")
	verifier(c.clic(ici, false), "Clic gauche sur l'armée pris")
	egal(c.choisi(), id, "Armée choisie :")
	c.choisir(id)
	egal(c.scene.onglet, "regiments", "Second clic : l'État-major de l'armée (V250, major160) :")
	verifier(c.clic(c.terrain.ecran(Lecture.lieu("paris").p), true), "Clic droit pris")
	egal(c.projet.get("nom"), "Paris", "Projet :")
	verifier(not Marche.en_marche(monde, id), "Rien n'est ordonné avant la confirmation")
	c.agir("forcee")
	verifier(c.projet.forcee, "Q bascule l'allure du projet")
	c.agir("annuler")
	verifier(c.projet.is_empty() and not Marche.en_marche(monde, id), "Échap annule sans ordre")
	c.clic(c.terrain.ecran(Lecture.lieu("paris").p), true)
	c.agir("confirmer")
	verifier(Marche.en_marche(monde, id), "Entrée met l'armée en marche (ordre appliqué en pause)")
	egal(Marche.destination(monde, id), "paris", "Destination :")
	verifier(Ordres.route(monde, id).size() >= 2, "Route en cours tracée")
	c.agir("halte")
	verifier(not Marche.en_marche(monde, id), "H arrête l'armée")
	c.scene.pions.free()
	c.panneau.free()
	c.free()

func test_panneau() -> void:
	var e := _partie()
	var p := Panneau.new()
	var recu := []
	p.choisir.connect(func(id): recu.append(id))
	p.action.connect(func(nom): recu.append(nom))
	p.montrer(e.liste, "", {}, {})
	verifier(p.zones.has("a:" + e.liste[0].id), "Une ligne par armée")
	var r: Rect2 = p.zones["a:" + e.liste[0].id]
	egal(p.cle_sous(r.get_center()), "a:" + e.liste[0].id, "Zone sous la souris :")
	verifier(not p._has_point(Vector2(800, 300)), "Le panneau laisse passer les clics sur la carte")
	p.cliquer(p.cle_sous(r.get_center()))
	p.cliquer("confirmer")
	egal(recu, [e.liste[0].id, "confirmer"], "Signaux :")
	verifier(not p.zones.has("atelier"), "Pas d'atelier sans la couronne")
	p.montrer(e.liste, "", {}, {"atelier": true})
	p.cliquer(p.cle_sous(p.zones["atelier"].get_center()))
	egal(recu.back(), "atelier", "« + Régiment · T » ouvre l'atelier :")
	p.free()

func test_point_libre() -> void:
	var e := _partie()
	var monde = e.p.partie.monde
	var id: String = e.liste[0].id
	var champ: Vector2 = Lecture.lieu("amiens").p.lerp(Lecture.lieu("paris").p, 0.5) + Vector2(25, 0)
	var pr := Ordres.projet(monde, e.p.joueur, id, champ, 30.0, false, 2.0)
	verifier(not pr.has("refus"), "Point libre accepté : %s" % pr.get("refus", ""))
	if pr.has("refus"):
		return
	verifier(pr.donnees.has("x") and not pr.donnees.has("vers"), "Ordre vers un point : %s" % pr.donnees)
	verifier(pr.points.back().distance_to(champ) < 1.0, "Le tracé finit au point cliqué")
	verifier(pr.nom.begins_with("les environs de"), "Nom du but : %s" % pr.nom)
	egal(e.p.essayer(pr.ordre, pr.donnees), "", "Refus :")
	verifier(Marche.en_marche(monde, id), "En marche vers le point")
	egal(Ordres.liste(monde, e.camp)[0].vers, "la campagne", "Destination affichée :")

# Liste, médaillon et bandeau comme l'ancien jeu (parité V250, AR-37, 43, 46, 47).
func test_liste_et_bandeau_v250() -> void:
	var e := _partie()
	var a: Dictionary = e.liste[0]
	verifier(str(a.planche).begins_with("emp-"), "Le médaillon porte la figurine du premier rang : %s" % a.planche)
	egal(a.marche, false, "À l'arrêt au départ :")
	verifier(str(a.chef) != "" and str(a.chef) != a.nom, "Le bandeau montre le portrait du capitaine : %s" % a.chef)
	var c := _calque(e)
	c.terrain.situer(Vector2.ZERO, 1.0)
	c.choisir_dans_liste(a.id)
	egal(c.choisi(), a.id, "Premier clic sur la ligne : armée choisie :")
	egal(c.terrain.zoom, 3.0, "Premier clic : carte centrée au zoom 3 au moins :")
	verifier(c.terrain.centre.distance_to(Ordres.position(e.p.partie.monde, a.id)) < 1e-3, "Premier clic : carte centrée sur l'armée")
	c.choisir_dans_liste(a.id)
	egal(c.scene.onglet, "regiments", "Second clic : l'État-major de l'armée s'ouvre (campagne.gd:524-527) :")
	var p := Panneau.new()
	egal(p.consigne(a), "Compagnie de Picardie   ·   Clic droit sur la carte pour préparer un trajet", "Consigne à l'arrêt :")
	egal(p.ordres_directs(a).map(func(b): return b[0]), ["suivre", "revue"], "À l'arrêt : Suivre et État :")
	var marche := a.merged({"marche": true, "vers": "Paris"}, true)
	egal(p.consigne(marche), "Vers Paris   ·   Clic droit pour changer de cap", "Consigne en marche :")
	egal(p.ordres_directs(marche).map(func(b): return b[0]), ["suivre", "revue", "halte", "forcee", "pause"], "En marche : Halte, allure et Pause :")
	p.etat = {"pause": true, "forcee": true}
	var b: Array = p.ordres_directs(marche)
	egal([b[1][2], b[4][1]], [true, "Reprendre  ·  Espace"], "État allumé en marche forcée, Reprendre en pause :")
	p.free()
	c.scene.pions.free()
	c.panneau.free()
	c.free()

# Bandeau V250 (O1) : pause à la préparation, second itinéraire par une ville du pays
# (Tab permute), frontière confirmée deux fois.
func test_variante_et_frontiere() -> void:
	var e := _partie()
	var p: Pilote = e.p
	p.partie.monde.etat.diplomatie.maitres["fra"] = p.joueur
	e.camp = "fra"
	var c := _calque(e)
	c._liste = Ordres.liste(p.partie.monde, "fra")
	var sully: String = Lecture.armees_du_camp(p.partie.monde, "fra").filter(func(a): return not a.place)[0].id
	c.scene.pions.choisir(sully)
	if not p.horloge.en_pause:
		p.basculer_pause()
	p.basculer_pause()
	c.proposer(sully, Lecture.lieu("lyon").p)
	verifier(p.horloge.en_pause, "Préparer un trajet met le jeu en pause")
	verifier(c.projet.has("comparaison"), "Second itinéraire proposé")
	verifier(c.projet.ligne > 0 and c.projet.ligne < c.projet.km, "Distance à vol d'oiseau plus courte que la route")
	var via: String = c.projet.comparaison.via
	verifier(via != "", "La variante passe par une ville")
	c.agir("variante")
	egal(c.projet.via, via, "Tab : la variante devient le trajet :")
	egal(c.projet.comparaison.via, "", "et le trajet direct la comparaison :")
	c.agir("confirmer")
	egal(Marche.armee(p.partie.monde, sully).etapes.is_empty(), false, "En marche par l'étape")
	c.agir("annuler")
	c.proposer(sully, Lecture.lieu("lille").p)
	verifier(c.projet.get("etranger", false), "Lille est hors du royaume")
	c.agir("confirmer")
	verifier(c.avertissement and not c.projet.is_empty(), "Première Entrée : avertissement")
	c.proposer(sully, Lecture.lieu("lille").p)
	verifier(not c.avertissement, "Nouvelle cible : l'avertissement repart de zéro")
	c.agir("confirmer")
	c.agir("confirmer")
	egal(Marche.destination(p.partie.monde, sully), "lille", "Seconde Entrée : en marche vers Lille :")
	c.scene.pions.free()
	c.panneau.free()
	c.free()
