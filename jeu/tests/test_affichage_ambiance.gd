extends "res://tests/cas.gd"

# Ambiance de la carte (affichage/calques/35_ambiance.gd) : la lecture ne
# change jamais l'état, une compagnie voit avec sa couronne, les chariots
# avancent du dépôt vers l'armée, et le calque se charge sans carte.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const L = preload("res://affichage/lecture_ambiance.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Calque = preload("res://affichage/calques/35_ambiance.gd")

func _partie() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	return p

func test_lecture_sans_ecriture() -> void:
	var p := _partie()
	var monde = p.partie.monde
	var avant: Dictionary = p.partie.vers_dict()
	var camps := L.camps_amis(monde, Lecture.camp_du_joueur(monde, p.joueur, p.mode))
	var sources := L.sources(monde, camps)
	L.reconnues(monde, camps)
	L.chariots(monde, camps)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	egal(camps.size(), 2, "La compagnie et la couronne du lieu de sa levée :")
	egal(camps[1], "fra", "Levée à Amiens, la compagnie voit avec la France :")
	verifier(sources.size() > 20, "Les villes de France et la compagnie éclairent la carte")
	var amiens := Lecture.lieu("amiens")
	verifier(sources.any(func(s): return s.p.distance_to(amiens.p) < 1.0), "Amiens est une source de vision")
	verifier(sources.all(func(s): return s.R > s.r), "Au-delà de la portée, une bande où l'on aperçoit")

func test_chariot_entre_depot_et_armee() -> void:
	var p := _partie()
	var monde = p.partie.monde
	var armee := ""
	for id in Troupes.armees(monde):
		if Troupes.armee(monde, id).camp == "fra" and not bool(Troupes.armee(monde, id).get("place", false)):
			armee = id
			break
	verifier(armee != "", "Une armée de campagne française")
	monde.etat.lignes.convois["cv-essai"] = {"camp": "fra", "depot": "amiens", "armee": armee, "charge": 300.0,
		"arrivee": Temps.jour(monde) + 3.0}
	var c := L.chariots(monde, ["fra"])
	egal(c.size(), 1, "Un chariot sur la carte :")
	egal(c[0].rations, 300, "Rations portées :")
	var depot: Vector2 = Lecture.lieu("amiens").p
	var km: Array = monde.DOMAINES["marche"].position(monde, armee)
	var cible: Vector2 = Lecture.depuis_km(km[0], km[1])
	verifier(c[0].p.distance_to(depot) + c[0].p.distance_to(cible) <= depot.distance_to(cible) + 1.0,
		"Le chariot est sur la ligne du dépôt à l'armée")
	egal(L.chariots(monde, ["esp"]), [], "Les convois des autres ne se voient pas :")

func test_calque_sans_carte() -> void:
	var c = Calque.new()
	egal(c.terrain, null, "Le terrain vient de la scène :")
	c._ready()
	egal(c.gouttes.size(), 820, "Gouttes de pluie préparées :")
	c.free()
