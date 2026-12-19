extends "res://tests/cas.gd"

# Garnisons et patrouilles (simulation/garnison.gd, commande garnison) : entrer et
# sortir, effets sur le moral, le regain et les rencontres, armée enfermée par un
# siège puis repliée, patrouilles levées, payées, taillées en pièces.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Garnison = preload("res://simulation/garnison.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Economie = preload("res://simulation/economie.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Marche = preload("res://simulation/marche.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func _sully(p: Partie) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == "Sully":
			return id
	return ""

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "ia:fra") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _jours(p: Partie, n: int) -> void:
	for k in n:
		p.pas()
		while not Temps.nouveau_jour(p.monde):
			p.pas()

func test_entrer_et_sortir() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	egal(Marche.lieu(p.monde, s), "paris", "Sully à Paris :")
	verifier(Garnison.en_garnison(p.monde, s), "En garnison au départ, comme dans l'ancien jeu (garStart)")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "sortir"}), "", "Sortir :")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "sortir"}), Garnison.TEXTES.dehors, "Rien à quitter :")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "entrer"}), "", "Entrer en garnison :")
	verifier(Garnison.en_garnison(p.monde, s), "En garnison")
	egal(Garnison.enfermees(p.monde, "paris"), [s], "Dans les murs de Paris :")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "entrer"}), Garnison.TEXTES.deja, "Une fois :")
	var a := Troupes.armee(p.monde, s)
	egal(Ravitaillement._situation(p.monde, a, s)["situation"], Ravitaillement.GARNISON, "Regain de garnison :")
	egal(Troupes._situation(p.monde, s, a, "Printemps")["garnison"], true, "+5 de moral visé :")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "sortir"}), "", "Quitter :")
	verifier(not Garnison.en_garnison(p.monde, s), "Dehors")
	egal(Ravitaillement._situation(p.monde, a, s)["situation"], Ravitaillement.CHEZ_SOI, "Chez soi :")

func test_marcher_quitte_la_garnison() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	_ordre(p, "garnison", {"armee": s, "acte": "entrer"})
	egal(_ordre(p, "marcher", {"armee": s, "vers": "rouen"}), "", "Départ :")
	_jours(p, 1)
	verifier(not Troupes.armee(p.monde, s).has("garnison"), "La marche fait quitter la garnison")

func test_entree_a_l_arrivee() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	egal(_ordre(p, "marcher", {"armee": s, "vers": "rouen"}, "j1"), "", "Vers Rouen :")
	verifier(Troupes.armee(p.monde, s).get("garnison_vers", "") == "rouen", "Garnison visée")
	var n := 0
	while Marche.lieu(p.monde, s) != "rouen" and n < 30:
		_jours(p, 1)
		n += 1
	_jours(p, 1)
	egal(Garnison.lieu_de_garnison(p.monde, s), "rouen", "En garnison à l'arrivée :")

func test_hors_ville_amie() -> void:
	var p := Partie.new(1)
	var e := Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 1})
	egal(_ordre(p, "garnison", {"armee": e, "acte": "entrer"}), Garnison.TEXTES.base, "Pas dans une ville espagnole :")
	egal(_ordre(p, "garnison", {"armee": _sully(p), "acte": "entrer"}, "ia:esp"), "Cette armée n'est pas la vôtre", "Pas l'armée d'un autre :")

func _siege_de_paris(p: Partie, regiments: int) -> Array:
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var s := _sully(p)
	var esp := Troupes.creer_armee(p.monde, "esp", "Assiégeants", "paris", {"piquiers": regiments})
	_jours(p, 1)
	return [s, esp]

func test_armee_enfermee_plus_forte_gele_le_siege() -> void:
	var p := Partie.new(3)
	var e := _siege_de_paris(p, 2)
	egal(Sieges.siege(p.monde, "paris").get("camp"), "esp", "L'armée en garnison n'empêche pas le siège :")
	verifier(not Troupes.armee(p.monde, e[1]).is_empty(), "Pas de bataille en rase campagne")
	var avant: float = Sieges.siege(p.monde, "paris")["jours"]
	_jours(p, 5)
	egal(Sieges.siege(p.monde, "paris")["jours"], avant, "Sully est plus fort : le siège n'avance pas :")

func test_place_emportee_l_armee_se_rend() -> void:
	var p := Partie.new(3)
	var e := _siege_de_paris(p, 2)
	var chef := String(Troupes.armee(p.monde, e[0]).get("chef", ""))
	Sieges._prendre(p.monde, "paris", "esp", "epargner")
	verifier(Troupes.armee(p.monde, e[0]).is_empty(), "L'armée enfermée se rend avec la place")
	if chef != "":
		verifier(bool(Troupes.Generaux.general(p.monde, chef).get("mort", false)), "Son chef aussi")

func test_reddition_negociee_l_armee_sort_libre() -> void:
	var p := Partie.new(3)
	var e := _siege_de_paris(p, 2)
	var moral: float = Troupes.armee(p.monde, e[0])["moral"]
	Sieges._prendre(p.monde, "paris", "esp", "negocier")
	var a := Troupes.armee(p.monde, e[0])
	verifier(not a.is_empty(), "L'armée sort libre")
	verifier(not a.has("garnison"), "Plus en garnison")
	verifier(absf(float(a["moral"]) - (moral - 5.0)) < 0.01, "−5 de moral")
	verifier(Marche.en_marche(p.monde, e[0]) or Marche.lieu(p.monde, e[0]) != "paris", "Repliée hors de Paris")

func test_regain_et_solde_en_garnison() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	var plein := Troupes.effectif(p.monde, s)
	Troupes.pertes(p.monde, s, plein * 0.1)
	var avant := Troupes.effectif(p.monde, s)
	p.jouer(Temps.PAS_PAR_JOUR)
	verifier(absf(Troupes.effectif(p.monde, s) - minf(plein, avant + plein * 0.012)) < 1e-6, "En garnison, 1,2 %% de l'effectif plein revient")
	var dedans: float = Economie.budget(p.monde, "fra")["depenses"]
	Troupes.armee(p.monde, s).erase("garnison")
	var dehors: float = Economie.budget(p.monde, "fra")["depenses"]
	verifier(dedans < dehors, "Solde de moitié en garnison")

func test_assaut_contre_l_armee_enfermee() -> void:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var s := _sully(p)
	_ordre(p, "garnison", {"armee": s, "acte": "entrer"})
	Troupes.creer_armee(p.monde, "esp", "Assiégeants", "paris", {"piquiers": 1})
	_jours(p, 1)
	var avant := Troupes.effectif(p.monde, s)
	egal(_ordre(p, "siege_assaut", {"lieu": "paris"}, "ia:esp"), "", "Assaut :")
	var B = p.monde.DOMAINES["bataille"]
	verifier(B.engagee(p.monde, s), "L'armée enfermée tient les murs dans la bataille d'assaut")
	for k in 10:
		if not B.engagee(p.monde, s):
			break
		_jours(p, 1)
	egal(Sieges.maitre(p.monde, "paris"), "fra", "Un régiment ne prend pas Paris défendu par Sully :")
	verifier(Troupes.effectif(p.monde, s) < avant, "L'armée enfermée a combattu aux murs")

func test_patrouilles() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	var tresor := Economie.caisse(p.monde, "fra")
	for k in 3:
		egal(_ordre(p, "garnison", {"armee": s, "acte": "patrouille"}), "", "Patrouille %d :" % (k + 1))
	egal(_ordre(p, "garnison", {"armee": s, "acte": "patrouille"}), Garnison.TEXTES.patrouilles_max % 3, "Trois pour Paris :")
	egal(Garnison.patrouilles(p.monde, "paris"), {"camp": "fra", "n": 3}, "Tenues par la France :")
	verifier(Economie.caisse(p.monde, "fra") <= tresor - 9.0 + 0.01, "3 or chacune")
	egal(Garnison.positions(p.monde, "paris").size(), 3, "Trois positions :")
	for q in Garnison.positions(p.monde, "paris"):
		var d := Vector2(q[0] - float(Lecture_lieu("paris").x), q[1] - float(Lecture_lieu("paris").y)).length()
		verifier(d <= Garnison.PATROUILLE_RAYON + 0.01, "Dans les 22 km")
	egal(_ordre(p, "garnison", {"armee": s, "acte": "rappeler"}), "", "Rappeler :")
	egal(int(Garnison.patrouilles(p.monde, "paris").n), 2, "Deux restent :")
	var texte := Sauvegarde.en_texte(p)
	egal(Sauvegarde.depuis_texte(texte).get("refus", ""), "", "Sauvegarde :")

func test_patrouille_taillee_en_pieces() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var s := _sully(p)
	egal(_ordre(p, "garnison", {"armee": s, "acte": "patrouille"}), "", "Patrouille :")
	var esp := Troupes.creer_armee(p.monde, "esp", "Coureurs", "paris", {"piquiers": 1})
	var q: Array = Garnison.positions(p.monde, "paris")[0]
	p.pas()
	verifier(not Garnison._ennemi_pres(p.monde, "fra", [q[0] + 30.0, q[1]]), "Personne à 30 km")
	var pos: Array = Marche.position(p.monde, esp)
	verifier(Garnison._ennemi_pres(p.monde, "fra", [pos[0] + 1.0, pos[1]]), "Ennemi à 1 km")
	verifier(not Garnison._ennemi_pres(p.monde, "ang", [pos[0] + 1.0, pos[1]]), "Rien entre camps en paix")
	# au relevé, l'armée posée sur la patrouille la taille en pièces
	var m: Dictionary = Marche.armee(p.monde, esp)
	var ici: Array = Garnison.positions(p.monde, "paris")[0]
	m.x = ici[0]
	m.y = ici[1]
	Garnison.jour(p.monde)
	verifier(Garnison.patrouilles(p.monde, "paris").is_empty(), "Patrouille taillée en pièces")
	verifier(str(p.monde.etat.troupes.avis.back().texte).contains("taillée en pièces"), "Le joueur est prévenu")

func test_patrouille_dispersee_faute_d_or() -> void:
	var p := Partie.new(1)
	p.monde.etat["troupes"]["patrouilles"] = {"paris": {"camp": "fra", "n": 2}}
	Economie.payer(p.monde, "fra", Economie.caisse(p.monde, "fra"))
	# la France n'est pas tenue par l'ordinateur pour ce test : un joueur la prend
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	var depart := Temps.jour(p.monde)
	while Temps.jour(p.monde) - depart < 32.0 and not Garnison.patrouilles(p.monde, "paris").is_empty():
		_jours(p, 1)
	verifier(Garnison.patrouilles(p.monde, "paris").is_empty(), "Sans or, la patrouille se disperse à la clôture")

func Lecture_lieu(id: String) -> Dictionary:
	return preload("res://simulation/carte.gd").lieu(id)
