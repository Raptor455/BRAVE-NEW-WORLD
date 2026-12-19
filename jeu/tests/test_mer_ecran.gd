extends "res://tests/cas.gd"

# La mer à l'écran : flottes et tempêtes lues pour la carte, clic droit vers un
# port, ports à chantier proches de la compagnie, achat de navires payé comptant,
# solde mensuelle des équipages, armée embarquée dessinée avec sa flotte.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Mer = preload("res://simulation/mer.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const Fiche = preload("res://affichage/fiche_flotte.gd")
const TM = preload("res://affichage/textes_mer.gd").T

func _pilote() -> Pilote:
	var p := Pilote.new(5)
	p.demarrer()
	return p

func test_flottes_lues_pour_la_carte() -> void:
	var p := _pilote()
	var avant: Dictionary = p.partie.vers_dict()
	var f := Lecture.flottes(p.partie.monde)
	verifier(f.size() >= 8, "Flottes à dessiner : %d" % f.size())
	for x in f:
		verifier(x.p is Vector2 and x.navires > 0 and x.port != "", "Flotte mal lue : %s" % str(x))
	verifier(Lecture.tempetes(p.partie.monde) is Array, "Tempêtes")
	egal(p.partie.vers_dict(), avant, "État après lecture :")

func test_clic_droit_vers_un_port_ou_la_mer() -> void:
	var dieppe := Lecture.lieu("dieppe")
	egal(Lecture.but_en_mer(dieppe.p + Vector2(3, 3), 10.0), {"port": "dieppe"}, "Clic près de Dieppe :")
	var large := Lecture.but_en_mer(Lecture.vers_carte(-20, 45), 10.0)
	verifier(large.has("x") and large.has("y"), "Clic en plein océan : %s" % str(large))
	var xy := Lecture.en_km(Lecture.vers_carte(-20, 45))
	verifier(Lecture.depuis_km(xy[0], xy[1]).distance_to(Lecture.vers_carte(-20, 45)) < 1e-3, "Aller-retour km/carte")

func test_armer_une_flute_a_dieppe() -> void:
	var p := _pilote()
	var m = p.partie.monde
	var camp := Lecture.camp_du_joueur(m, p.joueur)
	egal(Lecture.chantiers_proches(m, camp)[0], "dieppe", "Chantier le plus proche d'Amiens :")
	var avant := Economie.caisse(m, camp)
	var prix := Mer.prix({"flute": 1})
	verifier(prix > 0, "Prix d'une flûte")
	egal(p.envoyer("mer_acheter", {"port": "dieppe", "navires": {"flute": 1}}), "", "Ordre :")
	p.partie.pas()
	egal(Economie.caisse(m, camp), avant - prix, "Payée comptant :")
	egal(Lecture.flottes(m).filter(func(f): return f.camp == camp).size(), 0, "Rien avant la fin du chantier :")
	verifier(_refus(p, {"port": "dieppe", "navires": {"sloop": 1}}) != "", "Un chantier, une commande à la fois")
	p.partie.jouer(Mer.delai_chantier({"flute": 1}) * Temps.PAS_PAR_JOUR + 1)
	var miennes := Lecture.flottes(m).filter(func(f): return f.camp == camp)
	egal(miennes.size(), 1, "Flotte de la compagnie :")
	if miennes.size() == 1:
		egal(miennes[0].port, "Dieppe", "Mouillage :")
	verifier(_refus(p, {"port": "amiens", "navires": {"flute": 1}}) != "", "Amiens n'est pas un port")
	verifier(_refus(p, {"port": "dieppe", "navires": {"vaisseau": 999}}) != "", "Trop cher")

func _refus(p: Pilote, d: Dictionary) -> String:
	var r := p.envoyer("mer_acheter", d)
	if r == "":
		p.partie.pas()
		r = p.refus_recent()
	return r

func test_solde_des_equipages_chaque_mois() -> void:
	var p := _pilote()
	var m = p.partie.monde
	var camp := Lecture.camp_du_joueur(m, p.joueur)
	p.envoyer("mer_acheter", {"port": "dieppe", "navires": {"fregate": 10}})
	p.partie.jouer(Mer.delai_chantier({"fregate": 10}) * Temps.PAS_PAR_JOUR + 1)
	var avant := Economie.caisse(m, camp)
	var n := 0
	while not Temps.nouveau_mois(m) and n < 40 * Temps.PAS_PAR_JOUR:
		p.partie.pas()
		n += 1
	verifier(Economie.caisse(m, camp) < avant, "Solde non payée : %s puis %s" % [avant, Economie.caisse(m, camp)])

# Fiche de flotte de la V250 : vent, réserves, ordres, missions, escales ; un clic envoie l'ordre.
func test_fiche_de_flotte() -> void:
	var p := _pilote()
	var m = p.partie.monde
	var camp := Lecture.camp_du_joueur(m, p.joueur)
	p.envoyer("mer_acheter", {"port": "dieppe", "navires": {"fregate": 2, "flute": 2}})
	# Le chantier livre au bout de son délai (navires.json « chantier »).
	var id := ""
	for i in 64 * 70:
		p.partie.pas()
		for f in Mer.flottes(m):
			if Mer.flotte(m, f).camp == camp:
				id = f
		if id != "":
			break
	var envoyes := []
	var ordre := func(type: String, d: Dictionary) -> void:
		envoyes.append([type, d])
	var avant: Dictionary = p.partie.vers_dict()
	var lignes := Fiche.lignes(m, p.joueur, id, ordre)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	var textes := lignes.map(func(l): return str(l[0]) if l is Array else str(l))
	verifier(textes.any(func(t): return t.begins_with("Vent ")), "Vent du jour : %s" % str(textes))
	for t in [TM.cabotage, TM.detacher_flutes % 2, TM.abri, TM.patrouiller, TM.escales]:
		verifier(textes.has(t), "Ligne « %s » absente : %s" % [t, str(textes)])
	verifier(not textes.has(TM.course), "Course refusée à deux frégates")
	var escale = lignes.filter(func(l): return l is Array and l.size() > 2 and l[2] is Callable and str(l[0]).contains("j de cabotage"))
	verifier(not escale.is_empty(), "Escales cliquables")
	if not escale.is_empty():
		escale[0][2].call()
		egal(envoyes.back()[0], "mer_naviguer", "Clic sur une escale :")

func test_calque_de_mer() -> void:
	var p := _pilote()
	var c = load("res://affichage/calques/38_mer.gd").new()
	c.pilote = p
	c.terrain = load("res://terrain.gd").new()
	c.lire(p.partie.monde)
	verifier(c._routes.size() > 0, "Routes maritimes tracées : %d" % c._routes.size())
	verifier(c._zones.size() > 0, "Zones de colonisation : %d" % c._zones.size())
	verifier(c._flottes.size() >= 8, "Flottes : %d" % c._flottes.size())
	if c.terrain is Node:
		c.terrain.free()
	c.free()

func test_planche_et_voiles_inconnues() -> void:
	var p := _pilote()
	var m = p.partie.monde
	var id := ""
	for f in Mer.flottes(m):
		if Mer.flotte(m, f).nom == "Escadre du Ponant":
			id = f
	var v := Fiche.planche(m, id)
	egal(v.composition, "2 frégates  ·  3 flûtes", "Composition :")
	egal([v.nombre, v.flutes, v.eau, v.vivres], [5, 3, 8, 20], "Navires et réserves :")
	verifier(v.allure > 50, "Allure : %d km/j" % v.allure)
	var L = load("res://affichage/lecture_armees.gd")
	var liste: Array = L.flottes(m)
	L.identifier(m, "fra", liste)
	var vues := {}
	for f in liste:
		vues[f.nom] = f.vue
	egal(vues["Escadre du Ponant"], true, "Sa propre flotte :")
	egal(vues["Armada de Barlovento"], false, "Voiles inconnues à La Havane :")
	p.partie.monde.etat["diplomatie"].relations[load("res://simulation/diplomatie.gd").cle("fra", "esp")] = "guerre"
	L.identifier(m, "fra", liste)
	verifier(liste.filter(func(f): return f.camp == "esp").all(func(f): return f.hostile), "Flottes espagnoles hostiles en guerre")

func test_fiche_de_fort_au_clic() -> void:
	var p := _pilote()
	var m = p.partie.monde
	m.DOMAINES["colonisation"].forts(m)["ft_essai"] = {"nom": "Fort d'essai", "x": 100.0, "y": 100.0, "camp": "fra",
		"niveau": "palissade", "garnison": 120.0, "vivres": 30.0}
	var c = load("res://affichage/calques/38_mer.gd").new()
	c.pilote = p
	c.terrain = load("res://terrain.gd").new()
	c.lire(m)
	var fo = c._forts.filter(func(x): return x.nom == "Fort d'essai")
	egal(fo.size(), 1, "Fort lu :")
	if fo.size() == 1:
		verifier(fo[0].fiche.contains("garnison 120") and fo[0].fiche.contains("palissade"), "Fiche : %s" % fo[0].fiche)
	if c.terrain is Node:
		c.terrain.free()
	c.free()
