extends "res://tests/cas.gd"

# Ponts coupés (simulation/ponts.gd, V250 bloc 013) : données, trajets qui font le tour,
# colonne qui s'arrête devant le pont, gens du pays qui rebâtissent, l'ordinateur qui
# coupe devant l'ennemi, sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Marche = preload("res://simulation/marche.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Carte = preload("res://simulation/carte.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Ponts = preload("res://simulation/ponts.gd")

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _km(p: Partie, id: String, pont: Dictionary) -> float:
	var q := Marche.position(p.monde, id)
	return Vector2(q[0] - pont.x, q[1] - pont.y).length()

func _avis(p: Partie, morceau: String) -> bool:
	for a in p.monde.etat.troupes.avis:
		if String(a.texte).contains(morceau):
			return true
	return false

func test_donnees() -> void:
	var liste := Ponts.ponts()
	verifier(liste.size() > 1000, "Plus de mille ponts : %d" % liste.size())
	var orphelins := 0
	for b in liste:
		if Carte.troncon(b.a, b.b).is_empty():
			orphelins += 1
	egal(orphelins, 0, "Ponts hors des tronçons :")
	var b := Ponts.pont("honfleur-rouen-0")
	egal(Ponts.nom(b), "le pont sur la Seine", "Nom :")
	egal(Ponts.travaux(b), 5, "Travaux d'une piste :")

func test_le_trajet_fait_le_tour() -> void:
	var avant := Carte.chemin("rouen", "honfleur")
	egal(avant.lieux, ["rouen", "honfleur"], "Tout droit :")
	var apres := Carte.chemin("rouen", "honfleur", false, {Ponts.cle("rouen", "honfleur"): true})
	verifier(not apres.is_empty() and apres.lieux.size() > 2, "Détour : %s" % [apres.get("lieux")])

func test_la_colonne_s_arrete_devant_le_pont() -> void:
	var p := Partie.new(1)
	var id := Troupes.creer_armee(p.monde, "fra", "Essai", "rouen", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "honfleur"}), "", "Ordre :")
	var b := Ponts.pont("honfleur-rouen-0")
	Ponts.couper(p.monde, b.id, "ang")
	p.jouer(64 * 12)
	egal(Marche.en_marche(p.monde, id), false, "Arrêtée :")
	verifier(_km(p, id, b) < 1.0, "Devant le pont : %.2f km" % _km(p, id, b))
	egal(Marche.lieu(p.monde, id) == "honfleur", false, "Pas passée :")
	verifier(_avis(p, "le pont sur la Seine est coupé"), "Avis d'arrêt")
	# Demi-tour : le pont est derrière, rien ne barre la route du retour.
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "rouen"}), "", "Retour :")
	var r := Marche.armee(p.monde, id)
	egal(Ponts.barrage(p.monde, r.x, r.y, r.etapes), [], "Retour libre :")
	p.jouer(64 * 12)
	egal(Marche.lieu(p.monde, id), "rouen", "Revenue à Rouen :")
	# Un nouvel ordre fait le tour : il ne repasse pas le pont coupé.
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "honfleur"}), "", "Nouvel ordre :")
	var c := Marche.armee(p.monde, id)
	egal(Ponts.barrage(p.monde, c.x, c.y, c.etapes), [], "Pas de pont coupé sur le nouveau trajet :")

func test_les_gens_du_pays_rebatissent() -> void:
	var p := Partie.new(1)
	var b := Ponts.pont("honfleur-rouen-0")
	Ponts.couper(p.monde, b.id, "ang")
	p.jouer(64 * 100)
	egal(Ponts.coupe(p.monde, b.id), true, "Encore coupé après 100 jours :")
	p.jouer(64 * 25)
	egal(Ponts.coupe(p.monde, b.id), false, "Rebâti au bout de quatre mois :")
	verifier(_avis(p, "Les gens du pays ont rebâti"), "Avis des habitants")

func test_une_armee_rebatit() -> void:
	var p := Partie.new(1)
	var b := Ponts.pont("honfleur-rouen-0")
	var id := Troupes.creer_armee(p.monde, "fra", "Essai", "rouen", {"piquiers": 1})
	p.pas()
	Marche.armee(p.monde, id).x = b.x + 0.5
	Marche.armee(p.monde, id).y = b.y
	Ponts.couper(p.monde, b.id, "ang")
	var caisse: float = p.monde.etat.economie.tresors.get("fra", 0.0)
	verifier(Ponts.rebatir(p.monde, b.id, id), "Chantier ouvert")
	egal(p.monde.etat.economie.tresors.fra, caisse - Ponts.COUT, "20 or :")
	p.jouer(64 * 6)
	egal(Ponts.coupe(p.monde, b.id), false, "Rebâti en cinq jours :")

func test_l_ordinateur_coupe_devant_l_ennemi() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var id := Troupes.creer_armee(p.monde, "esp", "Tercio", "honfleur", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "marcher", "ia:esp", {"armee": id, "vers": "rouen"}), "", "Ordre :")
	var coupes := 0
	for i in 12:
		p.jouer(64)
		coupes = Ponts.coupes(p.monde).size()
		if coupes > 0:
			break
	verifier(coupes > 0, "Un pont coupé devant l'armée espagnole")
	for id_pont in Ponts.coupes(p.monde):
		egal(Ponts.coupes(p.monde)[id_pont].par, "fra", "Coupé par la France :")
	verifier(_avis(p, "devant Tercio"), "Avis au camp espagnol")

func test_sauvegarde() -> void:
	var p := Partie.new(2)
	Ponts.couper(p.monde, "honfleur-rouen-0", "ang")
	p.pas()
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	egal(Ponts.coupe(q.monde, "honfleur-rouen-0"), true, "Toujours coupé :")
	p.jouer(64)
	q.jouer(64)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même suite :")
