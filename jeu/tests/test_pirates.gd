extends "res://tests/cas.gd"

# Pirates branchés dans la partie : repaires de l'Atlantique, bandes, rencontres avec les
# flottes (ordinateur et joueur), assaut du repaire, convois, pillage, vigies, sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const Pirates = preload("res://simulation/pirates.gd")
const R = preload("res://simulation/mer_combat_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")

func _partie(humain := "") -> Partie:
	var p := Partie.new(3)
	if humain != "":
		p.monde.etat["diplomatie"].maitres[humain] = "joueur"
	p.pas()
	return p

func _en_mer(p: Partie, camp: String, navires: Dictionary, x: float, y: float) -> String:
	var id := Mer.creer_flotte(p.monde, camp, "Escadre " + camp, "brest", navires)
	var f := Mer.flotte(p.monde, id)
	f.port = ""
	f.x = x
	f.y = y
	return id

# Une bande du groupe g posée en (x, y), n navires, en maraude.
func _bande(p: Partie, g: String, n: int, x: float, y: float) -> String:
	var id: String = p.monde.nouvel_id("pb")
	Pirates.bandes(p.monde)[id] = {"id": id, "groupe": g, "chef": "Jan Janszoon", "nom": "Corsaires de Jan Janszoon",
		"camp": "pirates", "port": "", "x": x, "y": y, "chemin": [], "n": n, "mode": "rove", "cible": {},
		"butin": 30, "attente": 0, "cap": 0}
	return id

# Un point en mer à ~30 km du mouillage du repaire g (au large).
func _large(p: Partie, g: String) -> Array:
	var r: Dictionary = Pirates.repaires(p.monde)[g]
	for k in 16:
		var a := TAU * k / 16.0
		var x: float = r.ax + cos(a) * 30.0
		var y: float = r.ay + sin(a) * 30.0
		if Grille.en_mer(x, y) and Grille.en_mer(x + 2.0, y):
			return [x, y]
	return [r.ax, r.ay]

# Les bandes bougent un pas sur deux : deux pas suffisent à une rencontre.
func _tour(p: Partie) -> void:
	for i in Pirates.TOUR:
		p.pas()

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_repaires_et_premieres_bandes() -> void:
	var p := _partie()
	for i in Temps.PAS_PAR_JOUR:
		p.pas()
	var rs := Pirates.repaires(p.monde)
	egal(rs.keys().size(), 3, "Trois repaires :")
	for g in rs:
		var r: Dictionary = rs[g]
		var sites: Array = Pirates.GROUPES[g].sites.map(func(s): return s[2])
		verifier(r.site in sites, "Site historique : %s" % r.site)
		verifier(Grille.en_mer(r.ax, r.ay), "Mouillage en mer à %s" % r.site)
		verifier(r.chef in Pirates.GROUPES[g].chefs, "Chef du groupe : %s" % r.chef)
	# Le jour 0 tombe au printemps : chaque repaire lâche une bande au premier jour.
	egal(Pirates.bandes(p.monde).size(), 3, "Une bande par repaire :")
	for id in Pirates.bandes(p.monde):
		var b: Dictionary = Pirates.bandes(p.monde)[id]
		verifier(b.n >= 6 and b.n <= 10, "6 à 10 sloops : %d" % b.n)

func test_escadre_ecrase_une_bande() -> void:
	var p := _partie()
	var c := _large(p, "sal")
	var f := _en_mer(p, "esp", {"vaisseau": 6, "fregate": 6}, c[0], c[1])
	var b := _bande(p, "sal", 4, c[0] + 1.0, c[1])
	var caisse: float = p.monde.DOMAINES["economie"].caisse(p.monde, "esp")
	_tour(p)
	var j := Combat.batailles(p.monde)
	egal(j.size(), 1, "Une bataille contre les pirates :")
	if j.is_empty():
		return
	verifier(j[0].flottes.has(b), "La bande est dans le journal")
	if j[0].vainqueur >= 0:
		verifier(j[0].flottes[j[0].vainqueur] == f, "L'escadre l'emporte : %s" % j[0].texte)
		verifier(p.monde.DOMAINES["economie"].caisse(p.monde, "esp") > caisse, "Butin encaissé")
		verifier(not Pirates.bandes(p.monde).has(b) or Pirates.bande(p.monde, b).mode == "flee",
			"La bande est anéantie ou fuit")
	else:
		verifier(Pirates.bande(p.monde, b).mode == "flee", "La bande s'est dérobée et fuit")

func test_bande_attaque_une_flotte_chargee() -> void:
	var p := _partie()
	var c := _large(p, "sal")
	var f := _en_mer(p, "por", {"flute": 4}, c[0], c[1])
	var b := _bande(p, "sal", 10, c[0] + 1.0, c[1])
	_tour(p)
	var j := Combat.batailles(p.monde)
	egal(j.size(), 1, "Les pirates attaquent :")
	if j.is_empty():
		return
	var rang: int = j[0].flottes.find(b)
	verifier(j[0].vainqueur == rang or j[0].vainqueur == -1, "La bande l'emporte ou les flûtes s'échappent : %s" % j[0].texte)
	if j[0].vainqueur == rang:
		verifier(Mer.flotte(p.monde, f).get("navires", {}).get("flute", 0) < 4, "Flûtes perdues")

func test_conseil_du_joueur_contre_pirates() -> void:
	var p := _partie("ang")
	var c := _large(p, "sal")
	var f := _en_mer(p, "ang", {"flute": 3}, c[0], c[1])
	var b := _bande(p, "sal", 10, c[0] + 1.0, c[1])
	_tour(p)
	var rs := Combat.rencontres(p.monde)
	egal(rs.size(), 1, "Le conseil attend le joueur :")
	if rs.is_empty():
		return
	verifier(rs[0].init == b, "Les pirates engagent")
	egal(_ordre(p, "mer_rencontre", "joueur", {"rencontre": rs[0].id, "choix": "fuir"}), "", "Ordre de fuir accepté :")
	egal(Combat.rencontres(p.monde).size(), 0, "Rencontre jugée :")
	verifier(Combat.batailles(p.monde).size() == 1, "Issue notée")
	verifier(Mer.flottes(p.monde).has(f) or Combat.batailles(p.monde)[0].vainqueur == 0, "Flotte encore là ou battue")

func test_poursuite_d_une_bande() -> void:
	var p := _partie("ang")
	var c := _large(p, "sal")
	var f := _en_mer(p, "ang", {"fregate": 4}, c[0], c[1])
	var b := _bande(p, "sal", 8, c[0] + 30.0, c[1])
	egal(_ordre(p, "mer_poursuivre", "joueur", {"flotte": f, "cible": b}), "", "Chasse acceptée :")
	egal(Mer.flotte(p.monde, f).poursuite, b, "La flotte poursuit la bande :")

# Mission « chasse » donnée depuis la fiche de flotte : au jour suivant, la flotte prend en
# chasse la bande la plus proche.
func test_mission_de_chasse() -> void:
	var p := _partie("ang")
	var c := _large(p, "sal")
	var f := _en_mer(p, "ang", {"fregate": 4}, c[0], c[1])
	var b := _bande(p, "sal", 8, c[0] + 60.0, c[1])
	egal(_ordre(p, "mer_mission", "joueur", {"flotte": f, "mission": "chasse"}), "", "Mission de chasse acceptée :")
	egal(Mer.flotte(p.monde, f).mission, "chasse", "Mission notée :")
	for i in Temps.PAS_PAR_JOUR + 1:
		p.pas()
	egal(String(Mer.flotte(p.monde, f).get("poursuite", "")), b, "La flotte en chasse poursuit la bande :")

func test_assaut_du_repaire() -> void:
	var p := _partie("ang")
	var r: Dictionary = Pirates.repaires(p.monde)["sal"]
	var f := _en_mer(p, "ang", {"vaisseau": 10, "fregate": 6}, r.ax, r.ay)
	for id in Pirates.bandes(p.monde).keys():
		Pirates.retirer_bande(p.monde, id)
	r.connu.erase("ang")
	verifier(_ordre(p, "mer_assaut", "joueur", {"flotte": f}) != "", "Repaire inconnu : refus")
	r.connu["ang"] = true
	var caisse: float = p.monde.DOMAINES["economie"].caisse(p.monde, "ang")
	var butin: int = r.butin
	egal(_ordre(p, "mer_assaut", "joueur", {"flotte": f}), "", "Assaut accepté :")
	verifier(r.mort, "Seize navires contre une garnison de %d : le repaire brûle" % r.garnison)
	if r.mort:
		verifier(p.monde.DOMAINES["economie"].caisse(p.monde, "ang") >= caisse + butin + 40 - 1.0, "Butin du repaire")
		verifier(float(r.retour) >= Temps.jour(p.monde) + 700.0, "Mer sûre deux ans")

func test_vigies_et_repaire_connu() -> void:
	var p := _partie()
	var r: Dictionary = Pirates.repaires(p.monde)["ter"]
	verifier(not r.connu.has("fra"), "Repaire d'abord inconnu")
	_en_mer(p, "fra", {"fregate": 1}, r.ax, r.ay)
	for i in Temps.PAS_PAR_JOUR:
		p.pas()
	verifier(r.connu.has("fra"), "Une flotte tout près repère le repaire")

func test_convoi_guette() -> void:
	var p := _partie()
	var a := Grille.mouillage("brest")
	var z := Grille.mouillage("plymouth")
	var b := _bande(p, "sal", 8, (a[0] + z[0]) / 2.0, (a[1] + z[1]) / 2.0)
	egal(Mer.interception(p.monde, "brest", "plymouth", 0, 40, 0.0, 0.1, "fra"), 0.5, "Convoi sans escorte pris :")
	verifier(Pirates.bande(p.monde, b).butin > 30, "Butin de la bande")
	egal(Mer.interception(p.monde, "brest", "plymouth", 10, 40, 0.0, 0.1, "fra"), 0.0, "Escorté : 5 %, tirage 0,1 passe :")

func test_pillage_d_un_port() -> void:
	var p := _partie()
	var m := Grille.mouillage("brest")
	var b := _bande(p, "sal", 8, m[0], m[1])
	var bd := Pirates.bande(p.monde, b)
	bd.mode = "raid"
	bd.cible = {"port": "brest", "jours": 0}
	var maitre: String = Mer._maitre(p.monde, "brest")
	var caisse: float = p.monde.DOMAINES["economie"].caisse(p.monde, maitre)
	Pirates._jour_de_bande(p.monde, b, false)
	egal(bd.cible.get("jours", 0), 1, "Un jour de pillage :")
	verifier(bd.butin > 30, "Butin du pillage")
	verifier(p.monde.DOMAINES["economie"].caisse(p.monde, maitre) < caisse or caisse <= 0.0, "Caisse du maître touchée")

func test_sauvegarde_avec_pirates() -> void:
	var p := _partie()
	for i in 5:
		p.pas()
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	egal(Pirates.bandes(q.monde).keys(), Pirates.bandes(p.monde).keys(), "Bandes relues :")
	for i in 5:
		p.pas()
		q.pas()
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même suite après rechargement :")

func test_regles_des_bandes() -> void:
	egal(R.taille_bande(0, 0.0), 6, "Bande de départ :")
	egal(R.taille_bande(4, 800.0), 14, "Deux ans plus tard :")
	egal(R.taille_bande(4, 5000.0), 16, "Plafond :")
	egal(R.bandes_max(100.0), 1, "Une bande au début :")
	egal(R.bandes_max(301.0), 2, "Deux après 300 jours :")
	egal(R.risque_convoi_pirates(4, 8), 0.05, "Escorte suffisante :")
	egal(R.risque_convoi_pirates(3, 8), 0.3, "Escorte trop faible :")
	egal(R.risque_convoi_pirates(8, 10, true), 0.0, "Flotte de l'argent : il faut 12 sloops :")
	egal(R.defense_repaire(6, 10), 21, "Défense d'un repaire :")
	egal(R.butin_pillage(3), 13, "Pillage :")

func test_flotte_de_l_argent_et_assaut_manque() -> void:
	var p := _partie("ang")
	var a := Grille.mouillage("brest")
	var z := Grille.mouillage("plymouth")
	_bande(p, "sal", 8, (a[0] + z[0]) / 2.0, (a[1] + z[1]) / 2.0)
	egal(Mer.interception(p.monde, "brest", "plymouth", 8, 40, 0.0, 0.01, "esp", true), 0.0,
		"La flotte de l'argent ne craint pas 8 sloops :")
	var r: Dictionary = Pirates.repaires(p.monde)["sal"]
	for id in Pirates.bandes(p.monde).keys():
		Pirates.retirer_bande(p.monde, id)
	r.connu["ang"] = true
	r.garnison = 20
	var f := _en_mer(p, "ang", {"sloop": 6}, r.ax, r.ay)
	egal(_ordre(p, "mer_assaut", "joueur", {"flotte": f}), "", "Assaut tenté :")
	verifier(r.mort or int(r.garnison) <= 20, "Un assaut manqué n'ajoute pas de défenseurs : %d" % r.garnison)
