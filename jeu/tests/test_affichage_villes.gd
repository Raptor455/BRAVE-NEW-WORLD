extends "res://tests/cas.gd"

# Calque des villes : la lecture des lieux ne change pas le monde, les seuils de zoom
# gardent la carte lisible, et aucune plaque n'en recouvre une autre.

const Pilote = preload("res://affichage/pilote.gd")
const Lieux = preload("res://affichage/lecture_lieux.gd")
const Noms = preload("res://affichage/noms.gd")
const Calque = preload("res://affichage/calques/20_villes.gd")

# Caméra de remplacement : même calcul que terrain.gd, sans la carte.
class Camera:
	var centre := Vector2.ZERO
	var zoom := 3.0
	func ecran(p) -> Vector2:
		return Vector2(800, 450) + (Vector2(p[0], p[1]) - centre) * zoom

func _lieu(id: String) -> Dictionary:
	for n in Lieux.lieux_fixes():
		if n.id == id:
			return n
	return {}

func _poses(zoom: float, centre := Vector2.ZERO, pilote = null) -> Array:
	var c: Node2D = Calque.new()
	c.pilote = pilote
	c.terrain = Camera.new()
	c.terrain.zoom = zoom
	c.terrain.centre = centre
	var poses: Array = c.disposer()
	c.free()
	return poses

func test_lieux_de_1607() -> void:
	var lieux := Lieux.lieux_fixes()
	verifier(lieux.size() > 1200, "Trop peu de lieux : %d" % lieux.size())
	for i in range(1, lieux.size()):
		if lieux[i].rang < lieux[i - 1].rang:
			verifier(false, "Lieux mal triés à %s" % lieux[i].id)
			break
	var paris := _lieu("paris")
	egal(paris.get("forme"), "gravure", "Paris :")
	egal(paris.get("capitale"), true, "Paris capitale :")
	egal(_lieu("lehavre").get("port", _lieu("havre").get("port")), true, "Le Havre port :")
	egal(_lieu("quebec"), {}, "Québec n'existe pas avant sa fondation :")
	verifier(lieux.any(func(n): return n.forme == "nation"), "Aucun village amérindien")
	verifier(lieux.any(func(n): return n.fort and not n.majeur), "Aucune place forte parmi les bourgs")

func test_lecture_sans_ecriture_et_place_prise() -> void:
	var p := Pilote.new(3)
	p.demarrer()
	var monde = p.partie.monde
	var avant: Dictionary = p.partie.vers_dict()
	var rouen := _lieu("rouen")
	egal(Lieux.etat(monde, rouen), {"pays": "fra", "siege": false, "occupe": false, "avance": 0.0}, "Rouen en 1607 :")
	Lieux.tous(monde)
	var revision := Lieux.revision(monde)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	monde.etat["sieges"]["maitres"]["rouen"] = "esp"
	egal(Lieux.etat(monde, rouen), {"pays": "esp", "siege": false, "occupe": true, "avance": 0.0}, "Rouen prise :")
	verifier(Lieux.revision(monde) != revision, "La prise de Rouen ne redessine pas la carte")

func test_etablissement_fonde() -> void:
	var p := Pilote.new(3)
	p.demarrer()
	var monde = p.partie.monde
	monde.etat["colonisation"]["etablissements"]["cv1"] = {"nom": "Québec", "x": 10.0, "y": 20.0, "camp": "fra",
		"port": true, "palier": "village", "pop": 84}
	var q: Array = Lieux.tous(monde).filter(func(n): return n.id == "cv1")
	egal(q.size(), 1, "Établissement fondé sur la carte :")
	egal(q[0].nom, "Québec · 84 hab.", "Population sur la plaque, comme les postes de l'ancien jeu :")
	var avant := Lieux.revision(monde)
	monde.etat["colonisation"]["etablissements"]["cv1"]["pop"] = 90
	verifier(Lieux.revision(monde) != avant, "La plaque suit la population")
	egal(Noms.seuil(q[0]), Noms.SEUIL_FONDE, "Seuil d'un village fondé :")
	verifier(Noms.sur_plaque(q[0]), "Un village fondé a sa plaque")

func test_europe_entiere_capitales_seules() -> void:
	var poses := _poses(0.5)
	verifier(poses.size() >= 5, "Capitales visibles : %d" % poses.size())
	for pose in poses:
		verifier(pose.n.capitale, "%s visible à l'échelle de l'Europe" % pose.n.nom)

func test_plaques_sans_chevauchement() -> void:
	var poses := _poses(3.0)
	var noms := poses.filter(func(x): return x.plaque.has_area()).map(func(x): return x.n.nom)
	for attendu in ["Paris", "Rouen", "Meaux", "Mantes"]:
		verifier(attendu in noms, "%s n'a pas de plaque autour de Paris" % attendu)
	var paris: Dictionary = poses.filter(func(x): return x.n.id == "paris")[0]
	egal(paris.genre, "gravure", "Paris au zoom de départ :")
	for i in poses.size():
		for j in range(i + 1, poses.size()):
			var a: Rect2 = poses[i].plaque
			var b: Rect2 = poses[j].plaque
			if a.has_area() and b.has_area() and a.intersects(b):
				verifier(false, "Plaques superposées : %s et %s" % [poses[i].n.nom, poses[j].n.nom])
		verifier(not poses[i].plaque.has_area() or Noms.CADRE.encloses(poses[i].plaque), "Plaque hors cadre : %s" % poses[i].n.nom)

# De près, la gravure cède la place au plan de la ville (paysage.gd) : plus de gravure ni
# de point, la plaque seule reste.
func test_gravure_effacee_de_pres() -> void:
	var paris := _lieu("paris")
	for zoom in [12.0, 20.0]:
		var poses := _poses(zoom, paris.p)
		verifier(poses.any(func(x): return x.n.id == "paris" and x.genre == "plan" and x.plaque.has_area()),
			"Paris sans sa plaque au zoom %s" % zoom)
		for pose in poses:
			if pose.n.get("forme") == "gravure":
				egal(pose.genre, "plan", "%s au zoom %s :" % [pose.n.nom, zoom])
	var proche: Array = _poses(5.0, paris.p).filter(func(x): return x.n.id == "paris")
	verifier(proche.size() == 1 and proche[0].genre == "gravure", "Paris encore gravée au zoom 5")

func test_amerique() -> void:
	var mexico := _lieu("mexico")
	verifier(not mexico.is_empty(), "Mexico absent des lieux")
	if mexico.is_empty():
		return
	var poses := _poses(3.0, mexico.p)
	verifier(poses.any(func(x): return x.n.id == "mexico" and x.plaque.has_area()), "Mexico sans plaque")

func test_siege_sur_une_ville_gravee() -> void:
	var p := Pilote.new(3)
	p.demarrer()
	p.partie.monde.etat["sieges"]["places"]["rouen"] = {"camp": "esp"}
	var rouen: Array = _poses(3.0, Vector2.ZERO, p).filter(func(x): return x.n.id == "rouen")
	egal(rouen.size(), 1, "Rouen dessinée :")
	if rouen.size() == 1:
		egal(rouen[0].genre, "gravure", "Rouen gravée :")
		egal(rouen[0].etat.siege, true, "Siège de Rouen lu :")

# Calque d'armées factice : un cartouche posé à l'endroit de la plaque de Paris.
class Armees:
	extends Node2D
	var boite := Rect2()
	func zones() -> Array:
		return [boite]

class Scene:
	var calques := []

func test_plaques_evitent_les_cartouches() -> void:
	var libre: Array = _poses(3.0).filter(func(x): return x.n.id == "paris")
	verifier(libre.size() == 1 and libre[0].plaque.has_area(), "Paris sans plaque")
	if libre.is_empty():
		return
	var a := Armees.new()
	a.boite = libre[0].plaque.grow(2)
	var s := Scene.new()
	s.calques = [a]
	var c: Node2D = Calque.new()
	c.terrain = Camera.new()
	c.scene = s
	for pose in c.disposer():
		if pose.plaque.has_area():
			verifier(not pose.plaque.intersects(a.boite), "%s sous le cartouche d'une armée" % pose.n.nom)
	c.free()
	a.free()

func test_places_fortes_du_nord() -> void:
	for id in ["caen", "evreux", "mantes", "peronne"]:
		egal(_lieu(id).get("fort"), true, "%s place forte :" % id)
	egal(_lieu("lisieux").get("fort"), false, "Lisieux place forte :")

# Ancien jeu (villes.gd) : villes du joueur en parchemin et point bleu, ordre de placement,
# mode Pays en points, fenêtre glissante.
class Geo:
	var poids := 0.0
	var couleurs := {"esp": Color("c8a040")}
	var disponibles := false

class CameraGeo:
	extends Camera
	var geo := Geo.new()

func _calque(zoom: float, centre: Vector2, poids := 0.0) -> Node2D:
	var c: Node2D = Calque.new()
	c.terrain = CameraGeo.new()
	c.terrain.zoom = zoom
	c.terrain.centre = centre
	c.terrain.geo.poids = poids
	return c

func test_pays_du_joueur() -> void:
	var p := Pilote.new(3)
	p.demarrer()
	var pays := Lieux.pays_du_joueur(p.partie.monde, p.joueur, p.mode)
	verifier(pays in ["fra", "esp", "ang", "hol"], "Pays du joueur inattendu : %s" % pays)
	p.lever_compagnie(p.COMPAGNIE_DE_DEPART)
	var toutes: Dictionary = p.partie.monde.etat["compagnie"]["compagnies"]
	for id in toutes:
		if toutes[id].joueur == p.joueur:
			egal(Lieux.pays_du_joueur(p.partie.monde, p.joueur, p.mode), "fra", "Compagnie levée à Amiens :")
			toutes[id].contrat = {"pays": "esp"}
			egal(Lieux.pays_du_joueur(p.partie.monde, p.joueur, p.mode), "esp", "Sous contrat espagnol :")
	egal(Lieux.pays_du_joueur(null, "", "compagnie"), "", "Sans partie :")

func test_ordre_couleurs_et_plaques() -> void:
	var c := _calque(3.0, Vector2.ZERO)
	c.pays_joueur = "fra"
	var amiens := _lieu("amiens")
	var ville := {"id": "x", "majeur": true, "capitale": false, "taille": 1, "pays": "fra", "fonde": true}
	egal(c._priorite(ville, null), 2, "Petite ville du joueur :")
	egal(c._priorite(ville.merged({"pays": "esp"}, true), null), 3, "Petite ville étrangère :")
	egal(c._priorite(ville.merged({"taille": 2, "pays": "esp"}, true), null), 1, "Grande ville étrangère :")
	egal(c._priorite(ville.merged({"majeur": false}, true), null), 4, "Bourg :")
	egal(c._priorite(_lieu("paris"), null), 0, "Paris capitale :")
	c.vise = "amiens"
	egal(c._priorite(amiens, null), 0, "Amiens visée :")
	egal(c._couleur_du_point("fra"), Color("224479"), "Point du joueur :")
	egal(c._couleur_du_point("esp"), Color("c8a040").darkened(0.39), "Point espagnol :")
	c.free()

func test_mode_pays() -> void:
	var paris := _lieu("paris")
	var c := _calque(3.0, paris.p, 0.8)
	var poses: Array = c.disposer()
	verifier(poses.size() > 5, "Trop peu de lieux en mode Pays")
	for pose in poses:
		verifier(pose.genre != "gravure", "%s gravée en mode Pays" % pose.n.nom)
	c.free()

func test_fenetre_glissante() -> void:
	var paris := _lieu("paris")
	var c := _calque(3.0, paris.p)
	var ids := func(poses: Array): return poses.map(func(x): return x.n.id)
	c.disposer()
	var avant: int = c._proches.size()
	verifier(avant > 0 and avant < Lieux.lieux_fixes().size() / 2, "Fenêtre trop large : %d lieux" % avant)
	# Un petit déplacement reste dans la fenêtre ; le résultat est celui d'un calque neuf.
	c.terrain.centre += Vector2(20, 10)
	var glisse: Array = ids.call(c.disposer())
	var neuf := _calque(3.0, c.terrain.centre)
	egal(glisse, ids.call(neuf.disposer()), "Après glissement :")
	c.free()
	neuf.free()
