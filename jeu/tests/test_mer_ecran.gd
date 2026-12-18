extends "res://tests/cas.gd"

# La mer à l'écran : flottes et tempêtes lues pour la carte, clic droit vers un
# port, ports à chantier proches de la compagnie, achat de navires payé comptant,
# solde mensuelle des équipages, armée embarquée dessinée avec sa flotte.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Mer = preload("res://simulation/mer.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")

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
