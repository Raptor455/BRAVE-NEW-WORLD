extends "res://tests/cas.gd"

# Marche branchée dans la partie (temps 2) : positions des armées, ordres
# marcher / halte / marche forcée, fatigue au relevé quotidien, sauvegarde en
# route, rencontres d'armées ennemies.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Marche = preload("res://simulation/marche.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

# Une armée française d'un régiment de piquiers à Paris, menée par l'ordinateur.
func _essai(p: Partie, lieu := "paris", camp := "fra") -> String:
	return Troupes.creer_armee(p.monde, camp, "Essai", lieu, {"piquiers": 1})

# Pas joués jusqu'à l'arrivée (au plus « max »).
func _jusqu_a_l_arrivee(p: Partie, id: String, max: int) -> int:
	var n := 0
	while Marche.en_marche(p.monde, id) and n < max:
		p.pas()
		n += 1
	return n

func test_armees_placees_a_leur_lieu() -> void:
	var p := Partie.new(1)
	egal(Marche.armee(p.monde, "x").is_empty(), true, "Armée inconnue :")
	for id in Troupes.armees(p.monde):
		var l: String = Troupes.armee(p.monde, id).lieu
		egal(Marche.lieu(p.monde, id), l, "Lieu de %s :" % id)
		var f := Carte.lieu(l)
		egal(Marche.position(p.monde, id), [float(f.x), float(f.y)], "Position de %s :" % id)

func test_levee_suivie_au_pas_suivant() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	egal(Marche.lieu(p.monde, id), "paris", "Nouvelle armée :")

func test_paris_amiens_au_delai_de_la_regle() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	var ch := Carte.chemin("paris", "amiens")
	verifier(not ch.is_empty(), "Pas de chemin Paris–Amiens")
	var troncons := []
	for t in ch.troncons:
		troncons.append([float(t.km), t.type, float(t.tf)])
	var depart := Temps.jour(p.monde)
	var attendu := Marche.trajet({"genres": ["infanterie"], "bagages": true}, troncons, depart, true, Temps.PAS_PAR_JOUR)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	var n := 1 + _jusqu_a_l_arrivee(p, id, 64 * 60)
	egal(float(n) / Temps.PAS_PAR_JOUR, attendu.jours, "Jours de marche :")
	egal(Marche.lieu(p.monde, id), "amiens", "Arrivée :")
	var f := Carte.lieu("amiens")
	egal(Marche.position(p.monde, id), [float(f.x), float(f.y)], "Position à l'arrivée :")
	verifier(Marche.fatigue(p.monde, id) > 0.0, "La marche fatigue")

func test_sauvegarde_a_mi_chemin() -> void:
	var p := Partie.new(3)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	p.jouer(64 * 3 + 17)
	egal(Marche.lieu(p.monde, id), "", "En route :")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	var n1 := _jusqu_a_l_arrivee(p, id, 64 * 60)
	var n2 := _jusqu_a_l_arrivee(q, id, 64 * 60)
	egal(n2, n1, "Pas restants après rechargement :")
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "État à l'arrivée :")

func test_marche_forcee_plus_rapide_et_plus_fatigante() -> void:
	var p := Partie.new(1)
	var lente := _essai(p)
	var vive := _essai(p)
	p.pas()
	egal(_ordre(p, "marche_forcee", "ia:fra", {"armee": vive, "oui": true}), "", "Marche forcée :")
	for id in [lente, vive]:
		p.soumettre(Commande.creer("marcher", "ia:fra", p.monde.tick, {"armee": id, "vers": "amiens"}))
	p.jouer(64 * 2)
	var xl: float = Marche.position(p.monde, lente)[0]
	var xv: float = Marche.position(p.monde, vive)[0]
	var f := Carte.lieu("paris")
	var dl: float = absf(xl - float(f.x)) + absf(Marche.position(p.monde, lente)[1] - float(f.y))
	var dv: float = absf(xv - float(f.x)) + absf(Marche.position(p.monde, vive)[1] - float(f.y))
	verifier(dv > dl, "La marche forcée va plus loin (%.1f contre %.1f)" % [dv, dl])
	egal(Marche.fatigue(p.monde, lente), 8.0, "Deux jours à allure normale :")
	egal(Marche.fatigue(p.monde, vive), 18.0, "Deux jours de marche forcée :")

func test_halte_et_repos() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	p.jouer(64 * 2)
	egal(_ordre(p, "halte", "ia:fra", {"armee": id}), "", "Halte :")
	var pos := Marche.position(p.monde, id)
	var fat := Marche.fatigue(p.monde, id)
	p.jouer(64)
	egal(Marche.position(p.monde, id), pos, "Arrêtée :")
	egal(Marche.en_marche(p.monde, id), false, "Plus d'étape :")
	egal(Marche.fatigue(p.monde, id), maxf(0.0, fat - 8.0), "Un jour de halte en campagne :")
	# Reprise depuis la rase campagne : elle repart par le bout du tronçon le plus utile.
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Reprise :")
	_jusqu_a_l_arrivee(p, id, 64 * 60)
	egal(Marche.lieu(p.monde, id), "amiens", "Arrivée après la halte :")

func test_refus() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id}), Marche.TEXTES.mal_formee, "Sans destination :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": "a999", "vers": "amiens"}), Marche.TEXTES.inconnue, "Armée inconnue :")
	egal(_ordre(p, "marcher", "ia:esp", {"armee": id, "vers": "amiens"}), Marche.TEXTES.pas_a_vous, "Armée d'un autre :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "nulle_part"}), Marche.TEXTES.lieu_inconnu % "nulle_part", "Lieu inconnu :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "paris"}), Marche.TEXTES.deja_la, "Déjà là :")
	Troupes.armee(p.monde, id).mutinee = true
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), Marche.TEXTES.mutinee, "Mutinée :")

func test_mutinee_reste_sur_place() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	p.jouer(10)
	Troupes.armee(p.monde, id).mutinee = true
	var pos := Marche.position(p.monde, id)
	p.jouer(20)   # avant le relevé du jour, où les troupes peuvent la calmer
	egal(Marche.position(p.monde, id), pos, "Une armée mutinée n'avance pas :")

func test_apercu() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	var a := Marche.apercu(p.monde, id, "amiens")
	egal(a.lieux.front(), "paris", "Départ :")
	egal(a.lieux.back(), "amiens", "Arrivée :")
	verifier(a.km > 100.0 and a.km < 200.0, "Paris–Amiens en %.0f km" % a.km)
	verifier(a.jours > 5.0 and a.jours < 12.0, "Paris–Amiens en %.1f jours" % a.jours)
	egal(a.ferme, false, "Chemin ouvert :")
	egal(Marche.apercu(p.monde, id, "paris").get("refus", ""), Marche.TEXTES.deja_la, "Aperçu sur place :")

func test_rencontre_d_armees_ennemies() -> void:
	var p := Partie.new(1)
	# Pas de guerre ouverte au 1er mars 1607 : on en pose une pour l'essai.
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var g := {"a": "fra", "b": "esp"}
	var b := _essai(p, "amiens", g.b)
	var c := _essai(p, "amiens", g.a)
	var vue := false
	for i in 64:
		p.pas()
		if Marche.rencontres(p.monde).has([b, c]) or Marche.rencontres(p.monde).has([c, b]):
			vue = true
			break
	verifier(vue, "Ennemis dans la même ville")
	# La rencontre ouvre une bataille (domaine bataille) : la suite se joue sur une autre partie.
	p = Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var a := _essai(p, "paris", g.a)
	b = _essai(p, "amiens", g.b)
	p.jouer(64)
	verifier(not Marche.rencontres(p.monde).has([a, b]), "Pas encore de rencontre")
	egal(_ordre(p, "marcher", "ia:" + g.a, {"armee": a, "vers": "amiens"}), "", "Ordre :")
	_jusqu_a_l_arrivee(p, a, 64 * 60)
	verifier(Marche.rencontres(p.monde).has([a, b]), "Rencontre à l'arrivée")

func test_refus_sans_toucher_a_l_etat() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	var avant := Sauvegarde.en_texte(p)
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, "amiens"), "", "Armée levée ce pas :")
	egal(Marche.refus_marcher(p.monde, "ia:esp", id, "amiens"), Marche.TEXTES.pas_a_vous, "Refus :")
	egal(Sauvegarde.en_texte(p), avant, "État inchangé :")

func test_halte_puis_repart_sans_revenir_en_arriere() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	var premier: String = Marche.prochain_lieu(p.monde, id)
	# Presque au bout du premier tronçon.
	while Marche.armee(p.monde, id).etapes.size() > 0 and Marche.prochain_lieu(p.monde, id) == premier:
		var e: Dictionary = Marche.armee(p.monde, id).etapes[0]
		if e.vers == "":
			p.pas()
			continue
		var reste := sqrt(pow(e.x - Marche.position(p.monde, id)[0], 2) + pow(e.y - Marche.position(p.monde, id)[1], 2))
		if reste < 1.0:
			break
		p.pas()
	egal(_ordre(p, "halte", "ia:fra", {"armee": id}), "", "Halte :")
	var it := Marche.apercu(p.monde, id, "amiens")
	egal(it.lieux[0], premier, "Repart vers le bout le plus proche :")

func test_ancienne_sauvegarde_sans_marche() -> void:
	var p := Partie.new(1)
	var d := p.vers_dict()
	d.monde.etat.marche = {}
	var q := Partie.new()
	egal(q.charger(d), "", "Chargement :")
	q.jouer(64)
	egal(Marche.armee(q.monde, Troupes.armees(q.monde).keys()[0]).is_empty(), false, "Armées replacées :")

func test_neige_au_pied_du_col() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	var c := Marche.armee(p.monde, id)
	var f := Carte.lieu("amiens")
	c.lieu = ""
	c.etapes = [{"x": float(f.x), "y": float(f.y), "type": "piste", "tf": 1.0, "detour": 1.0, "vers": "amiens"},
		{"x": float(f.x) + 10.0, "y": float(f.y), "type": "col", "tf": 1.0, "detour": 1.0, "vers": "paris",
			"sommet": 9000.0, "latitude": 45.0}]
	p.monde.etat.marche.en_route = [id]
	_jusqu_a_l_arrivee(p, id, 64 * 30)
	egal(Marche.lieu(p.monde, id), "amiens", "Arrêtée dans la ville au pied du col :")
	egal(Marche.dernier_lieu(p.monde, id), "amiens", "Dernier lieu :")

func test_dans_un_col() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	egal(Marche.dans_un_col(p.monde, id), false, "À l'arrêt :")
	Marche.armee(p.monde, id).etapes = [{"x": 0.0, "y": 0.0, "type": "col", "vers": "paris"}]
	egal(Marche.dans_un_col(p.monde, id), true, "Sur un col :")
	egal(Marche.dans_un_col(p.monde, "a999"), false, "Armée inconnue :")

# ---- Déplacement libre : marcher vers un point [x, y] de la carte ----

# Un point de rase campagne en Picardie, loin de toute ville.
func _champ() -> Array:
	return Carte.km(2.6, 49.5)

func test_de_la_ville_au_point_libre_et_retour() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	var but := _champ()
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "x": but[0], "y": but[1]}), "", "Ordre vers un point :")
	egal(Marche.destination_point(p.monde, id), but, "Point visé :")
	var types := {}
	for e in Marche.armee(p.monde, id).etapes:
		types[e.type] = true
	verifier(types.size() > 1 and types.has("hors"), "Routes puis hors route (%s)" % str(types.keys()))
	_jusqu_a_l_arrivee(p, id, 64 * 60)
	egal(Marche.position(p.monde, id), but, "Arrivée au point :")
	egal(Marche.lieu(p.monde, id), "", "En rase campagne :")
	egal(Marche.en_marche(p.monde, id), false, "Arrêtée :")
	var pres: String = Marche.dernier_lieu(p.monde, id)
	verifier(pres != "paris" and sqrt(pow(Carte.lieu(pres).x - but[0], 2) + pow(Carte.lieu(pres).y - but[1], 2)) < 30.0,
		"Dernier lieu = lieu voisin du camp (%s)" % pres)
	# Sauvegardée en rase campagne, elle se recharge au même point et repart vers une ville.
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	egal(Marche.position(q.monde, id), but, "Position rechargée :")
	for partie in [p, q]:
		egal(_ordre(partie, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Du point à la ville :")
		_jusqu_a_l_arrivee(partie, id, 64 * 60)
		egal(Marche.lieu(partie.monde, id), "amiens", "Arrivée à Amiens :")
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même état après rechargement :")

func test_tout_droit_quand_c_est_plus_court() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	var f := Carte.lieu("paris")
	var but := [float(f.x) + 4.0, float(f.y) + 3.0]
	var a := Marche.apercu(p.monde, id, but)
	egal(a.points.size(), 2, "Une seule ligne droite :")
	egal(a.km, 5.0, "Cinq kilomètres à travers champs :")
	egal(a.points[1], but, "Fin du tracé :")
	verifier(absf(a.jours - 5.0 / 8.5) < 1e-9, "Hors route avec bagages, 8,5 km par jour (%.3f j)" % a.jours)
	egal(a.arrivee, Temps.jour(p.monde) + a.jours, "Jour d'arrivée :")
	verifier(a.fatigue > 0.0 and a.vivres > 0, "Fatigue et vivres prévus")

func test_refus_en_mer_et_point_mal_forme() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	var manche := Carte.km(-3.0, 49.8)
	var avant := Sauvegarde.en_texte(p)
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, manche), Marche.TEXTES.en_mer, "En pleine Manche :")
	egal(Marche.apercu(p.monde, id, manche).get("refus", ""), Marche.TEXTES.en_mer, "Aperçu en mer :")
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, [-50000.0, 0.0]), Marche.TEXTES.en_mer, "Hors de la carte :")
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, Carte.km(-71.5, 47.2)),
		Marche.TEXTES.sans_chemin % Marche.TEXTES.ce_point, "Outre-mer, pas de chemin par terre :")
	egal(Sauvegarde.en_texte(p), avant, "Un refus ne change rien :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "x": manche[0], "y": manche[1]}), Marche.TEXTES.en_mer, "Ordre en mer :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "x": 12.0}), Marche.TEXTES.mal_formee, "Point incomplet :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "x": "a", "y": 3.0}), Marche.TEXTES.mal_formee, "Point mal typé :")
	var f := Carte.lieu("paris")
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, [float(f.x), float(f.y) + 0.1]), Marche.TEXTES.deja_la, "Sur place :")

func test_la_mer_ne_se_traverse_pas_en_ligne_droite() -> void:
	var a := Carte.km(1.6, 50.3)    # côte picarde
	var b := Carte.km(0.6, 50.9)    # côte du Sussex
	egal(Marche.mer_entre(a[0], a[1], b[0], b[1]), true, "À travers la Manche :")
	var c := _champ()
	var f := Carte.lieu("paris")
	egal(Marche.mer_entre(c[0], c[1], f.x, f.y, false, true), false, "En Île-de-France :")

func test_quitter_la_route_en_chemin() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	p.jouer(64 * 2)
	var pos := Marche.position(p.monde, id)
	var but := [pos[0] + 3.0, pos[1]]
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "x": but[0], "y": but[1]}), "", "Quitter la route :")
	egal(Marche.armee(p.monde, id).etapes.size(), 1, "Tout droit vers le point voisin :")
	_jusqu_a_l_arrivee(p, id, 64 * 5)
	egal(Marche.position(p.monde, id), but, "Arrivée à côté de la route :")
	egal(Marche.fatigue(p.monde, id) >= 8.0, true, "Fatigue gardée :")

func test_deux_ordres_sans_pas_entre_eux() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	Marche.marcher(p.monde, id, "amiens")
	egal(Marche.lieu(p.monde, id), "paris", "Pas encore partie :")
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, "paris"), Marche.TEXTES.deja_la, "Contre-ordre vers la ville non quittée :")
	var a := Marche.apercu(p.monde, id, "amiens")
	egal(a.points[0] != a.points[1], true, "Pas d'étape de longueur nulle :")
	p.pas()
	egal(Marche.lieu(p.monde, id), "", "Partie :")

# Distance d'un point au tracé dessiné du tronçon a–b (bouts compris).
func _ecart_au_trace(x: float, y: float, a: String, b: String) -> float:
	var t := Carte.troncon(a, b)
	var pts := Marche.points_troncon(a, b, t)
	var d := INF
	for i in range(1, pts.size()):
		d = minf(d, Marche._distance_segment(x, y, pts[i - 1], pts[i]))
	return d

func test_la_colonne_suit_le_trace_de_la_route() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	var lieux: Array = Marche.apercu(p.monde, id, "amiens").get("lieux", [])
	var etapes: Array = Marche.armee(p.monde, id).etapes
	verifier(etapes.size() > lieux.size(), "Étapes aux coudes du tracé : %d pour %d lieux" % [etapes.size(), lieux.size()])
	var pire := 0.0
	var n := 0
	while Marche.en_marche(p.monde, id) and n < 64 * 20:
		p.pas()
		n += 1
		var c := Marche.armee(p.monde, id)
		var a: String = c.dernier
		var b: String = Marche.prochain_lieu(p.monde, id)
		if b != "" and a != b:
			pire = maxf(pire, _ecart_au_trace(c.x, c.y, a, b))
	egal(Marche.lieu(p.monde, id), "amiens", "Arrivée :")
	verifier(pire < 0.05, "La colonne s'écarte du tracé de %f km" % pire)

func test_demi_tour_par_la_route() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	for _i in 64:
		p.pas()
	var avant := Marche.prochain_lieu(p.monde, id)
	var depart: String = Marche.armee(p.monde, id).dernier
	verifier(avant != "" and Marche.lieu(p.monde, id) == "", "En route après un jour")
	egal(_ordre(p, "halte", "ia:fra", {"armee": id}), "", "Halte :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": depart}), "", "Demi-tour :")
	var premiere: Dictionary = Marche.armee(p.monde, id).etapes[0]
	verifier(premiere.type != "hors", "Le demi-tour reprend la route, pas les champs (%s)" % premiere.type)
	_jusqu_a_l_arrivee(p, id, 64 * 10)
	egal(Marche.lieu(p.monde, id), depart, "Revenue :")

func test_deux_demi_tours_restent_sur_la_route() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	for _i in 64:
		p.pas()
	var depart: String = Marche.armee(p.monde, id).dernier
	var plus_loin := Marche.prochain_lieu(p.monde, id)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": depart}), "", "Demi-tour :")
	for _i in 8:
		p.pas()
	egal(_ordre(p, "halte", "ia:fra", {"armee": id}), "", "Halte :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": plus_loin}), "", "Second demi-tour :")
	var premiere: Dictionary = Marche.armee(p.monde, id).etapes[0]
	verifier(premiere.type != "hors", "Le second demi-tour reprend la route (%s)" % premiere.type)

# Marche par une ville étape (« Via X », itineraires.cjs:181-240).
func test_marche_par_une_etape() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	var direct := Marche.apercu(p.monde, id, "amiens")
	var via := Marche.apercu(p.monde, id, "amiens", "rouen")
	verifier(via.lieux.has("rouen"), "Le trajet passe par Rouen : %s" % [via.lieux])
	verifier(via.km > direct.km, "Plus long par Rouen : %d > %d km" % [via.km, direct.km])
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, "amiens", "amiens"), Marche.TEXTES.etape, "Étape = destination :")
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, "amiens", "madrid"), Marche.TEXTES.etape, "Étape étrangère :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens", "via": "rouen"}), "", "Ordre par Rouen :")
	_jusqu_a_l_arrivee(p, id, 64 * 90)
	egal(Marche.lieu(p.monde, id), "amiens", "Arrivée à Amiens :")

# Une étape avec un point libre pour but est refusée sans erreur.
func test_etape_vers_un_point_libre() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	p.pas()
	egal(Marche.refus_marcher(p.monde, "ia:fra", id, [5000.0, 5000.0], "rouen"), Marche.TEXTES.etape, "Point libre et étape :")
