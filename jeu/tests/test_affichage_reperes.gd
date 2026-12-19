extends "res://tests/cas.gd"

# Vision des armées étrangères (lecture_armees.vues) et repères du calque 48_reperes.gd :
# la lecture n'écrit rien, une armée hors de vue disparaît, aperçue elle devient « ? »,
# la cible d'une mission, un convoi en mer et des chaloupes se lisent.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const LA = preload("res://affichage/lecture_armees.gd")
const Amb = preload("res://affichage/lecture_ambiance.gd")
const L = preload("res://affichage/lecture_reperes.gd")
const Mer = preload("res://simulation/mer.gd")

func _partie() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func test_niveau_de_vue() -> void:
	var s := [{"k": Vector2.ZERO, "r": 15.0, "R": 21.0}]
	egal(LA.niveau_vu(Vector2(10, 0), s), 2, "Dans la portée :")
	egal(LA.niveau_vu(Vector2(18, 0), s), 1, "Dans la bande :")
	egal(LA.niveau_vu(Vector2(30, 0), s), 0, "Au-delà :")

func test_armees_etrangeres_dans_la_vue() -> void:
	var p := _partie()
	var monde = p.partie.monde
	var camp := Lecture.camp_du_joueur(monde, p.joueur, p.mode)
	var avant: Dictionary = p.partie.vers_dict()
	var amis := Amb.camps_amis(monde, camp)
	var toutes := LA.armees(monde, camp)
	var vues := LA.vues(LA.armees(monde, camp), amis, LA.en_km(Amb.sources(monde, amis)))
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	verifier(vues.size() < toutes.size(), "Des armées lointaines devraient être cachées")
	verifier(vues.any(func(a): return a.camp == camp), "Les siennes restent visibles")
	var loin := toutes.filter(func(a): return not amis.has(a.camp) and not a.compagnie)
	verifier(not loin.is_empty(), "Il faut une armée étrangère pour l'essai")
	var a: Dictionary = loin[0]
	var proche := LA.vues([a.duplicate()], amis, [{"k": LA._km(a.p) + Vector2(18, 0), "r": 15.0, "R": 21.0}])
	egal(proche.size(), 1, "Aperçue dans la bande :")
	egal(proche[0].incertain, true, "Marquée « ? » :")
	egal(LA.vues([a.duplicate()], [], []).size(), 1, "Sans camp, tout se voit :")

func test_reperes() -> void:
	var p := _partie()
	var monde = p.partie.monde
	var camp := Lecture.camp_du_joueur(monde, p.joueur, p.mode)
	var id: String = LA.armees(monde, camp).back().id
	egal(L.cible_de_mission(monde, id), {}, "Pas de mission au départ :")
	monde.etat.ia.missions[id] = {"cible": "paris", "region": "", "etat": "", "raison": ""}
	egal(L.cible_de_mission(monde, id).get("id", ""), "paris", "Cible de la mission :")
	monde.etat.ia.missions.erase(id)
	var jour: float = Lecture.Temps.jour(monde)
	monde.etat.commerce.convois.append({"id": "essai", "genre": "mer", "camp": camp, "de": "dieppe", "vers": "quebec", "depart": jour - 10.0, "arrivee": jour + 10.0})
	var c: Array = L.convois(monde, camp)
	egal(c.size(), 1, "Convoi du joueur :")
	egal(c[0].avancement, 50, "À mi-route :")
	monde.etat.commerce.convois.back().genre = "caravane"
	egal(L.convois(monde, camp).size(), 0, "Une caravane n'est pas un convoi en mer :")
	monde.etat.commerce.convois.pop_back()
	var flottes: Dictionary = Mer.flottes(monde)
	verifier(not flottes.is_empty(), "Il faut une flotte pour l'essai")
	var f: Dictionary = flottes[flottes.keys()[0]]
	f.pret = jour + 0.5
	var ch := L.chaloupes(monde)
	verifier(ch.any(func(x): return x.id == flottes.keys()[0] and absf(x.reste - 0.5) < 0.01), "Chaloupes au travail : %s" % [ch])
	var etranger := "zzz" if f.camp != "zzz" else "yyy"
	egal(L.chaloupes(monde, [etranger], []).filter(func(x): return x.id == flottes.keys()[0]).size(), 0, "Hors de vue, pas de chaloupes :")

# Chantier d'une ville (CA-27) et phase d'une province (AR-138), lus pour la carte.
func test_chantier_et_phase() -> void:
	var p := _partie()
	var monde = p.partie.monde
	const Lieux = preload("res://affichage/lecture_lieux.gd")
	const LP = preload("res://affichage/lecture_provinces.gd")
	egal(Lieux.travaux(monde), {}, "Pas de travaux au départ :")
	if not monde.etat.couronne.has("marches"):
		monde.etat.couronne["marches"] = {}
	var m: Dictionary = monde.etat.couronne.marches
	if not m.has("chantiers"):
		m["chantiers"] = {}
	m.chantiers["rouen"] = {"g": 2, "fin": 999999}
	egal(Lieux.travaux(monde).get("rouen", {}), {"texte": "Chantier · Tissages", "grue": true}, "Chantier en cours :")
	m.chantiers["rouen"].fin = 0
	egal(Lieux.travaux(monde).get("rouen", {}), {"texte": "Tissages", "grue": false}, "Ouvrage achevé :")
	m.chantiers.erase("rouen")
	egal(LP.registre(monde, "Amiénois").get("phase", ""), "sure", "Phase de l'Amiénois en 1607 :")
