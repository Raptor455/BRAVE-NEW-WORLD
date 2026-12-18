extends "res://tests/cas.gd"

# Mer branchée dans la partie (temps 2) : flottes de 1607 à leur mouillage,
# navigation libre sur la grille de mer, traversée à l'allure de la règle,
# embarquement, débarquement, sauvegarde en mer, ordres refusés.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Mer = preload("res://simulation/mer.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Marche = preload("res://simulation/marche.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _flotte(p: Partie, camp: String) -> String:
	for id in Mer.flottes(p.monde):
		if Mer.flotte(p.monde, id).camp == camp:
			return id
	return ""

# Pas joués jusqu'à ce que la flotte ait jeté l'ancre (au plus « max »).
func _jusqu_a_l_arrivee(p: Partie, id: String, max: int) -> int:
	var n := 0
	while not Mer.flotte(p.monde, id).chemin.is_empty() and n < max:
		p.pas()
		n += 1
	return n

func test_flottes_de_1607_au_mouillage() -> void:
	var p := Partie.new(1)
	verifier(Mer.flottes(p.monde).size() >= 8, "Flottes de départ : %d" % Mer.flottes(p.monde).size())
	for id in Mer.flottes(p.monde):
		var f := Mer.flotte(p.monde, id)
		verifier(Grille.en_mer(f.x, f.y), "%s mouille en mer" % f.nom)
		egal(Grille.mouillage(f.port), [f.x, f.y], "Mouillage de %s :" % f.nom)
	verifier(Mer.route_maritime(p.monde, "plymouth", "jamestown"), "Route Plymouth–Jamestown établie")

func test_trajet_libre_contourne_les_terres() -> void:
	var a := Grille.mouillage("brest")
	var b := Grille.mouillage("quebec")
	var t := Grille.trajet(a[0], a[1], b[0], b[1])
	verifier(t.size() >= 2, "Brest–Québec par mer")
	var prec := a
	for pt in t:
		verifier(Grille.en_mer(pt[0], pt[1]), "Point en mer %s" % [pt])
		prec = pt
	egal(t.back(), b, "Arrivée au mouillage de Québec :")
	var c := Grille.mouillage("amsterdam")
	verifier(not Grille.trajet(a[0], a[1], c[0], c[1]).is_empty(), "Brest–Amsterdam par la Manche")
	var d := Grille.mouillage("stockholm")
	verifier(not Grille.trajet(a[0], a[1], d[0], d[1]).is_empty(), "Brest–Stockholm par le Sund")

func test_traversee_brest_quebec() -> void:
	var p := Partie.new(1)
	var id := _flotte(p, "fra")
	var prevu := Mer.apercu(p.monde, {"flotte": id, "port": "quebec"})
	egal(prevu.get("refus", ""), "", "Aperçu :")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "quebec"}), "", "Ordre :")
	var jours := float(1 + _jusqu_a_l_arrivee(p, id, 64 * 150)) / Temps.PAS_PAR_JOUR
	egal(Mer.flotte(p.monde, id).port, "quebec", "Arrivée :")
	verifier(jours > 30.0 and jours < 110.0, "Traversée de %.1f jours" % jours)
	verifier(absf(jours - float(prevu.jours)) < 0.1 * jours + 2.0,
		"Prévision de l'amirauté %d j, traversée %.1f j" % [prevu.jours, jours])
	verifier(Mer.flotte(p.monde, id).cale < Mer.Regles.CALE, "La cale s'entame au large")

func test_embarquer_traverser_debarquer() -> void:
	var p := Partie.new(2)
	var id := _flotte(p, "fra")
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "brest", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "mer_embarquer", "ia:fra", {"flotte": id, "armee": a}), "", "Embarquement :")
	egal(Mer.a_bord(p.monde, a), id, "À bord :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": a, "vers": "rennes"}), Marche.TEXTES.a_bord, "Marche à bord :")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "larochelle"}), Mer.TEXTES.chaloupes,
		"Départ pendant l'embarquement :")
	p.jouer(64)
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "larochelle"}), "", "Départ :")
	p.jouer(64)
	egal(Marche.position(p.monde, a), Mer.position(p.monde, id), "L'armée suit la flotte :")
	_jusqu_a_l_arrivee(p, id, 64 * 30)
	egal(Mer.flotte(p.monde, id).port, "larochelle", "Arrivée :")
	egal(_ordre(p, "mer_debarquer", "ia:fra", {"flotte": id}), "", "Débarquement :")
	egal(Mer.a_bord(p.monde, a), "", "À terre :")
	egal(Marche.lieu(p.monde, a), "larochelle", "Lieu de l'armée :")

func test_sauvegarde_en_mer() -> void:
	var p := Partie.new(3)
	var id := _flotte(p, "fra")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "lisbonne"}), "", "Ordre :")
	p.jouer(64 * 2 + 9)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	var n1 := _jusqu_a_l_arrivee(p, id, 64 * 40)
	var n2 := _jusqu_a_l_arrivee(q, id, 64 * 40)
	egal(n2, n1, "Pas restants après rechargement :")
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "État à l'arrivée :")

func test_ordres_refuses() -> void:
	var p := Partie.new(1)
	var id := _flotte(p, "fra")
	var paris := Carte.lieu("paris")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "x": paris.x, "y": paris.y}), Mer.TEXTES.pas_en_mer, "Vers Paris :")
	egal(_ordre(p, "mer_naviguer", "ia:esp", {"flotte": id, "port": "cadix"}), Mer.TEXTES.pas_a_vous, "Flotte d'autrui :")
	egal(_ordre(p, "mer_debarquer", "ia:fra", {"flotte": id}), Mer.TEXTES.vide, "Rien à bord :")
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "paris", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "mer_embarquer", "ia:fra", {"flotte": id, "armee": a}), Mer.TEXTES.pas_au_port, "Armée loin du port :")
	egal(_ordre(p, "mer_etablir_route", "ia:fra", {"a": "brest", "b": "brest"}), Mer.TEXTES.meme_port, "Même port :")
	egal(_ordre(p, "mer_etablir_route", "ia:fra", {"a": "brest", "b": "quebec"}), "", "Route Brest–Québec :")
	verifier(Mer.route_maritime(p.monde, "quebec", "brest"), "Route établie dans les deux sens")
	verifier(Mer.duree_route(p.monde, "brest", "quebec", {"flute": 3}, 0.0) < 120.0, "Durée de route Brest–Québec")

func test_interception_des_convois() -> void:
	var p := Partie.new(1)
	egal(Mer.interception(p.monde, "cadix", "veracruz", 4, 4, 0.0, 0.0), 0.0, "Convoi bien escorté :")
	# La Flotte des Indes (8 galions, 2 frégates) mouille à Cadix : elle guette.
	var perte := Mer.interception(p.monde, "cadix", "veracruz", 0, 6, 0.0, 0.05)
	verifier(perte >= 0.25 and perte <= 0.6, "Convoi pris près de Cadix : %.2f" % perte)
	egal(Mer.interception(p.monde, "cadix", "veracruz", 0, 6, 0.0, 0.5), 0.0, "Convoi passé :")
	egal(Mer.interception(p.monde, "brest", "larochelle", 0, 6, 0.0, 0.0), 0.0, "Aucune escadre en chasse :")
	egal(Mer.interception(p.monde, "cadix", "veracruz", 0, 6, 0.0, 0.05, "esp"), 0.0, "Sa propre flotte ne prend pas le convoi :")

func test_a_bord_hors_de_terre() -> void:
	var p := Partie.new(4)
	var id := _flotte(p, "fra")
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "brest", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "mer_embarquer", "ia:fra", {"flotte": id, "armee": a}), "", "Embarquement :")
	p.jouer(64)
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "larochelle"}), "", "Départ :")
	p.jouer(32)
	egal(Marche.lieu(p.monde, a), "", "En mer, l'armée n'est à aucun lieu :")
	egal(Marche.dernier_lieu(p.monde, a), "", "Ni au port quitté :")
