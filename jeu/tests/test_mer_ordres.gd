extends "res://tests/cas.gd"

# Ordres de flotte de la V250 (mer_ordres.gd) : halte, cabotage ou haute mer, séparer,
# réunir, suivre, abri ; missions patrouille, course, blocus ; solde des couronnes,
# blocus lu par les sièges et l'économie ; escales et marges de traversée.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Mer = preload("res://simulation/mer.gd")
const Ordres = preload("res://simulation/mer_ordres.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")
const Troupes = preload("res://simulation/troupes.gd")

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _flotte(p: Partie, nom: String) -> String:
	for id in Mer.flottes(p.monde):
		if Mer.flotte(p.monde, id).nom == nom:
			return id
	return ""

func _guerre(p: Partie, a: String, b: String) -> void:
	p.monde.etat["diplomatie"].relations[Diplomatie.cle(a, b)] = "guerre"

func _nombre(f: Dictionary) -> int:
	var n := 0
	for k in f.navires:
		n += int(f.navires[k])
	return n

func test_halte_et_mode() -> void:
	var p := Partie.new(1)
	var id := _flotte(p, "Escadre du Ponant")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "lisbonne"}), "", "Cap sur Lisbonne :")
	p.jouer(64)
	verifier(not Mer.flotte(p.monde, id).chemin.is_empty(), "En route")
	egal(_ordre(p, "mer_mode", "ia:fra", {"flotte": id, "mode": "cote"}), "", "Cabotage :")
	egal(Mer.flotte(p.monde, id).mode, "cote", "Mode :")
	var large := Mer.apercu(p.monde, {"flotte": id, "port": "quebec", "mode": "large"})
	var cote := Mer.apercu(p.monde, {"flotte": id, "port": "quebec", "mode": "cote"})
	verifier(cote.km > large.km, "Le cabotage longe les côtes : %d km contre %d" % [cote.km, large.km])
	verifier(not Mer.flotte(p.monde, id).chemin.is_empty(), "Le cap reste après le changement de mode")
	egal(_ordre(p, "mer_mode", "ia:fra", {"flotte": id, "mode": "vite"}), Ordres.TEXTES.mode, "Mode inconnu :")
	egal(_ordre(p, "mer_halte", "ia:fra", {"flotte": id}), "", "Halte :")
	var x: float = Mer.flotte(p.monde, id).x
	p.jouer(64)
	egal(Mer.flotte(p.monde, id).x, x, "La flotte reste en panne :")
	egal(_ordre(p, "mer_halte", "ia:esp", {"flotte": id}), Mer.TEXTES.pas_a_vous, "Flotte d'autrui :")

func test_separer_suivre_reunir() -> void:
	var p := Partie.new(2)
	var id := _flotte(p, "Escadre du Ponant")
	egal(_ordre(p, "mer_separer", "ia:fra", {"flotte": id, "navires": {"flute": 9}}), Ordres.TEXTES.separer_trop, "Trop de flûtes :")
	egal(_ordre(p, "mer_separer", "ia:fra", {"flotte": id, "navires": {"flute": 3, "fregate": 2}}),
		Ordres.TEXTES.separer_tout, "Tout détacher :")
	egal(_ordre(p, "mer_separer", "ia:fra", {"flotte": id, "navires": {"flute": 3}}), "", "Détacher les flûtes :")
	var convoi := _flotte(p, "Convoi de Escadre du Ponant")
	verifier(convoi != "", "Convoi créé")
	egal(Mer.flotte(p.monde, convoi).suit, id, "Le convoi suit la flotte de tête :")
	egal(Mer.flotte(p.monde, id).navires, {"fregate": 2}, "Flotte de tête :")
	egal(_ordre(p, "mer_suivre", "ia:fra", {"flotte": id, "guide": convoi}), Ordres.TEXTES.cercle, "Suivi en cercle :")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "larochelle"}), "", "Départ :")
	p.jouer(64 * 3)
	var f := Mer.flotte(p.monde, id)
	var c := Mer.flotte(p.monde, convoi)
	verifier(Ordres._km(f, c) < 80.0, "Le convoi, plus lent, reste dans le sillage : %.0f km" % Ordres._km(f, c))
	var n := 0
	while not f.chemin.is_empty() and n < 64 * 30:
		p.pas()
		n += 1
	p.jouer(64)
	egal(Mer.flotte(p.monde, convoi).port, "larochelle", "Le convoi mouille avec sa tête :")
	egal(_ordre(p, "mer_reunir", "ia:fra", {"flotte": id, "avec": convoi}), "", "Réunir :")
	verifier(Mer.flotte(p.monde, convoi).is_empty(), "Le convoi a rejoint")
	egal(_nombre(Mer.flotte(p.monde, id)), 5, "Navires réunis :")
	var loin := _flotte(p, "Flotte des Indes")
	egal(_ordre(p, "mer_reunir", "ia:fra", {"flotte": id, "avec": loin}), Mer.TEXTES.pas_a_vous, "Flotte d'autrui :")

func test_separer_garde_les_places_des_troupes() -> void:
	var p := Partie.new(3)
	var id := _flotte(p, "Escadre du Ponant")
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "brest", {"piquiers": 2})
	p.pas()
	egal(_ordre(p, "mer_embarquer", "ia:fra", {"flotte": id, "armee": a}), "", "Embarquement :")
	p.jouer(64)
	egal(_ordre(p, "mer_separer", "ia:fra", {"flotte": id, "navires": {"flute": 3}}), Ordres.TEXTES.separer_bord,
		"Les flûtes portent l'armée :")

func test_abri_demi_solde_et_couronnes() -> void:
	var p := Partie.new(1)
	var id := _flotte(p, "Escadre du Ponant")
	var plein := Mer.solde_des_flottes(p.monde, "fra")
	verifier(plein > 0.0, "La couronne paie ses flottes : %.2f" % plein)
	var b := Economie.budget(p.monde, "fra")
	egal(_ordre(p, "mer_abri", "ia:fra", {"flotte": id, "abri": true}), "", "Mise à l'abri :")
	verifier(absf(Mer.solde_des_flottes(p.monde, "fra") - plein * 0.5) < 0.01, "Demi-solde à l'abri")
	verifier(Economie.budget(p.monde, "fra").depenses <= b.depenses, "Dépenses du budget")
	egal(_ordre(p, "mer_naviguer", "ia:fra", {"flotte": id, "port": "larochelle"}), "", "Départ de l'abri :")
	egal(Mer.flotte(p.monde, id).abri, false, "Réarmée en partant :")
	egal(_ordre(p, "mer_abri", "ia:fra", {"flotte": id, "abri": true}), Ordres.TEXTES.abri_port, "À l'abri en mer :")
	egal(_ordre(p, "mer_abri", "ia:fra", {"flotte": id, "abri": "oui"}), Mer.TEXTES.mal_formee, "Abri mal formé :")

func test_blocus_et_forceurs() -> void:
	var p := Partie.new(4)
	var id := _flotte(p, "Escadre de Heemskerck")
	egal(_ordre(p, "mer_mission", "ia:hol", {"flotte": id, "mission": "blocus", "port": "anvers"}),
		Ordres.TEXTES.pas_ennemi % "Anvers", "Blocus en paix :")
	_guerre(p, "hol", "esp")
	egal(_ordre(p, "mer_mission", "ia:hol", {"flotte": id, "mission": "blocus", "port": "anvers"}), "", "Blocus :")
	var n := 0
	while not Ordres.bloque(p.monde, "anvers") and n < 64 * 20:
		p.pas()
		n += 1
	verifier(Ordres.bloque(p.monde, "anvers") or p.monde.etat["mer"].blocus.has("anvers"), "Anvers bloqué en %d pas" % n)
	egal(Ordres.bloqueur(p.monde, "anvers"), "hol", "Bloqueur :")
	p.jouer(64)
	var avant := Economie.revenu_de_ville(Economie._situation_revenu(p.monde, "anvers", "esp"))
	var libre := Economie.revenu_de_ville({"base": Economie._situation_revenu(p.monde, "anvers", "esp").base,
		"impot": Economie.impot(p.monde, "esp")})
	verifier(avant <= libre, "Revenu d'Anvers bloqué : %d contre %d" % [avant, libre])
	var s := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(s.get("refus", ""), "", "Sauvegarde pendant le blocus :")
	egal(_ordre(p, "mer_mission", "ia:hol", {"flotte": id, "mission": ""}), "", "Fin de mission :")
	p.jouer(64)
	verifier(not p.monde.etat["mer"].blocus.has("anvers"), "Blocus levé")

func test_course_et_patrouille() -> void:
	var p := Partie.new(5)
	var id := _flotte(p, "Escadre de Heemskerck")
	var fra := _flotte(p, "Escadre du Ponant")
	egal(_ordre(p, "mer_mission", "ia:fra", {"flotte": fra, "mission": "course"}), Ordres.TEXTES.sans_guerre % 5,
		"Course sans assez de navires de guerre :")
	_guerre(p, "hol", "esp")
	egal(_ordre(p, "mer_mission", "ia:hol", {"flotte": id, "mission": "course"}), "", "Course :")
	egal(_ordre(p, "mer_naviguer", "ia:hol", {"flotte": id, "x": Grille.mouillage("anvers")[0] - 40.0,
		"y": Grille.mouillage("anvers")[1] - 40.0}), "", "Cap vers les Flandres :")
	egal(Mer.flotte(p.monde, id).mission, "course", "La course continue en route :")
	var or0 := Economie.caisse(p.monde, "hol")
	p.jouer(64 * 6)
	verifier(Ordres.pille(p.monde, "anvers"), "Côtes d'Anvers pillées")
	verifier(Economie.caisse(p.monde, "hol") > or0, "Butin versé")
	# Patrouille : ses navires de guerre comptent comme escorte des convois des parages.
	egal(_ordre(p, "mer_mission", "ia:fra", {"flotte": fra, "mission": "patrouille"}), "", "Patrouille :")
	egal(Ordres.patrouille_pres(p.monde, "fra", [Grille.mouillage("brest"), Grille.mouillage("larochelle")], 300.0), 2,
		"Navires en patrouille près de Brest :")

func test_escales_et_marges() -> void:
	var p := Partie.new(1)
	var id := _flotte(p, "Escadre du Ponant")
	var e := Ordres.escales(p.monde, id)
	verifier(e.size() >= 3, "Escales : %d" % e.size())
	verifier(e.all(func(x): return x.port != "brest" and x.cote > 0 and x.large > 0), "Escales hors du port de départ")
	# Grand large : seulement les ports amis à 2 000 km et plus (Amérique, Afrique…).
	var f: Dictionary = Mer.flotte(p.monde, id)
	var loin := Ordres.escales(p.monde, id, 2000.0, 3)
	verifier(not loin.is_empty() and loin.size() <= 3, "Escales du grand large : %d" % loin.size())
	verifier(loin.all(func(x): return Vector2(Grille.mouillage(x.port)[0] - f.x, Grille.mouillage(x.port)[1] - f.y).length() >= 2000.0),
		"Toutes à 2 000 km et plus")
	var a := Mer.apercu(p.monde, {"flotte": id, "port": "quebec"})
	verifier(a.has("marge_cale") and a.has("marge_vivres"), "Marges de la traversée")
	egal(a.marge_cale, 100 - int(a.jours), "Marge de cale :")
	egal(a.marge_vivres, 20, "Vivres au plein tant que la cale dure :")

func test_pertes_des_convois_en_route() -> void:
	var p := Partie.new(6)
	var Commerce = p.monde.DOMAINES["commerce"]
	var c := {"camp": "fra", "de": "brest", "vers": "quebec", "genre": "mer"}
	p.monde.etat["mer"].tempetes = []
	verifier(not Commerce._tempete_en_route(p.monde, c), "Pas de tempête")
	var a: Array = Commerce._points_de_route(c, 24)[12]
	p.monde.etat["mer"].tempetes = [{"x": a[0], "y": a[1], "rayon": 50.0, "vx": 0.0, "vy": 0.0, "jours": 3}]
	verifier(Commerce._tempete_en_route(p.monde, c), "Tempête sur la route")
	var piste := {"camp": "fra", "de": "quebec", "vers": "tadoussac", "genre": "canot"}
	var q: Array = Commerce._points_de_route(piste, 20)[10]
	p.monde.DOMAINES["colonisation"].forts(p.monde)["ft_essai"] = {"nom": "Fort d'essai", "x": q[0], "y": q[1], "camp": "ang", "niveau": "palissade"}
	egal(Commerce._forts_ennemis_en_route(p.monde, piste).size(), 0, "Fort d'un pays en paix :")
	_guerre(p, "fra", "ang")
	egal(Commerce._forts_ennemis_en_route(p.monde, piste).size(), 1, "Fort ennemi sur la piste :")

func test_blocus_cumule_contre_la_defense() -> void:
	var p := Partie.new(7)
	_guerre(p, "hol", "esp")
	var a := Mer.creer_flotte(p.monde, "hol", "Première", "anvers", {"fregate": 5})
	var b := Mer.creer_flotte(p.monde, "hol", "Seconde", "anvers", {"fregate": 5})
	Mer.creer_flotte(p.monde, "esp", "Défense", "anvers", {"galion": 8})
	for id in [a, b]:
		Mer.flotte(p.monde, id).port = ""
		Mer.flotte(p.monde, id).mission = "blocus"
		Mer.flotte(p.monde, id).cible = "anvers"
	Ordres.journee(p.monde)
	verifier(p.monde.etat["mer"].blocus.has("anvers"), "Dix bloqueurs tiennent contre huit défenseurs")

func test_embuscade_sur_les_pistes() -> void:
	var p := Partie.new(8)
	var Commerce = p.monde.DOMAINES["commerce"]
	var Nations = p.monde.DOMAINES["nations"]
	var piste := {"id": "cv1", "camp": "fra", "de": "quebec", "vers": "tadoussac", "genre": "canot", "depart": 0.0, "arrivee": 400.0}
	egal(Commerce._embuscade(p.monde, piste), "", "En paix, pas d'embuscade :")
	var terres := ""
	for q in Commerce._points_de_route(piste, 10):
		if terres == "":
			terres = Nations.nation_en(q[0], q[1])
	verifier(terres != "", "La piste passe sur les terres d'une nation")
	Nations._e(p.monde).armes[terres] = {"fra": true}
	egal(Commerce._embuscade(p.monde, piste), terres, "En guerre, 400 jours de piste :")
	piste.arrivee = 1.0
	var prises := 0
	for i in 200:
		piste.id = "cv%d" % i
		if Commerce._embuscade(p.monde, piste) != "":
			prises += 1
	verifier(prises < 20, "Un jour de piste : embuscade rare (%d sur 200)" % prises)
