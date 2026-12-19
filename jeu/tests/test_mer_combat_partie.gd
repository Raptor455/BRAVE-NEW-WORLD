extends "res://tests/cas.gd"

# Combat naval branché dans la partie : contact de deux escadres ennemies, bataille et
# prises entre ordinateurs, conseil d'un joueur et sa réponse, décision à sa place passé
# le délai, poursuite, flottes engagées, amiraux, sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Temps = preload("res://simulation/temps.gd")

# Deux escadres en Manche, espagnole et hollandaise, en guerre.
func _partie(humain := "") -> Partie:
	var p := Partie.new(3)
	var e: Dictionary = p.monde.etat["diplomatie"]
	e.relations[Diplomatie.cle("esp", "hol")] = "guerre"
	if humain != "":
		e.maitres[humain] = "joueur"
	return p

func _en_mer(p: Partie, camp: String, navires: Dictionary, x: float, y: float) -> String:
	var id := Mer.creer_flotte(p.monde, camp, "Escadre " + camp, "brest", navires)
	var f := Mer.flotte(p.monde, id)
	f.port = ""
	f.x = x
	f.y = y
	return id

func _point() -> Array:
	var a := Grille.mouillage("brest")
	var t := Grille.trajet(a[0], a[1], Grille.mouillage("plymouth")[0], Grille.mouillage("plymouth")[1])
	return t[t.size() / 2]

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_bataille_entre_ordinateurs() -> void:
	var p := _partie()
	var c := _point()
	var a := _en_mer(p, "esp", {"galion": 4, "fregate": 4}, c[0], c[1])
	var b := _en_mer(p, "hol", {"fregate": 4, "galion": 4}, c[0] + 1.0, c[1])
	var avant: Dictionary = Mer.flotte(p.monde, a).navires.duplicate()
	p.pas()
	var j := Combat.batailles(p.monde)
	egal(j.size(), 1, "Une bataille :")
	if j.is_empty():
		return
	var r: Dictionary = j[0]
	verifier(r.vainqueur in [0, 1], "Les deux cherchent le combat : bataille, pas de dérobade : %s" % r.texte)
	verifier(r.texte != "", "Récit de la bataille")
	if r.vainqueur >= 0:
		verifier(r.pertes[1 - r.vainqueur].coules + r.pertes[1 - r.vainqueur].pris > 0, "Le vaincu perd des navires")
	verifier(r.vainqueur == -1 or Mer.flotte(p.monde, a).get("xp", 0.0) > Combat.XP_DEPART
		or not Mer.flottes(p.monde).has(a), "Les équipages gagnent de l'expérience : %s" % r.texte)
	verifier(Mer.flotte(p.monde, a).get("navires", {}) != avant or Mer.flotte(p.monde, b).is_empty() or r.vainqueur == -1,
		"La flotte espagnole a changé")
	p.pas()
	egal(Combat.batailles(p.monde).size(), 1, "Pas de seconde bataille au pas suivant :")

func test_amiral_donne_une_fois() -> void:
	var p := _partie()
	var c := _point()
	var a := _en_mer(p, "esp", {"galion": 1}, c[0], c[1])
	p.pas()
	var am: Dictionary = Mer.flotte(p.monde, a).amiral
	verifier(am.nom in Combat.AMIRAUX.esp, "Amiral espagnol : %s" % am.nom)
	verifier(am.qualite in Combat.QUALITES, "Trait connu")
	p.pas()
	egal(Mer.flotte(p.monde, a).amiral, am, "Amiral inchangé :")

func test_conseil_du_joueur() -> void:
	var p := _partie("hol")
	var c := _point()
	var a := _en_mer(p, "esp", {"galion": 8, "fregate": 4}, c[0], c[1])
	var b := _en_mer(p, "hol", {"fregate": 3}, c[0] + 1.0, c[1])
	p.pas()
	egal(Combat.rencontres(p.monde).size(), 1, "Rencontre en attente :")
	egal(Combat.batailles(p.monde).size(), 0, "Rien n'est jugé avant la réponse :")
	verifier(Combat.engagee(p.monde, b), "Flotte du joueur engagée")
	verifier(_ordre(p, "mer_naviguer", "joueur", {"flotte": b, "port": "amsterdam"}) != "", "Pas d'autre ordre pendant le conseil")
	var rid: String = Combat.rencontres(p.monde)[0].id
	verifier(_ordre(p, "mer_rencontre", "ia:esp", {"rencontre": rid, "choix": "canon"}) != "", "Un autre camp ne répond pas")
	egal(_ordre(p, "mer_rencontre", "joueur", {"rencontre": rid, "choix": "abord"}), "", "Réponse :")
	egal(Combat.rencontres(p.monde).size(), 0, "Rencontre jugée :")
	var j := Combat.batailles(p.monde)
	egal(j.size(), 1, "Journal :")
	if not j.is_empty():
		egal(j[0].id, rid, "La bataille garde l'identifiant de la rencontre :")
		verifier(j[0].vainqueur == -1 or "abord" in j[0].tactiques, "Manœuvre du joueur appliquée : %s" % [j[0].tactiques])

func test_decision_a_la_place_du_joueur() -> void:
	var p := _partie("hol")
	var c := _point()
	_en_mer(p, "esp", {"galion": 8}, c[0], c[1])
	_en_mer(p, "hol", {"fregate": 3}, c[0] + 1.0, c[1])
	p.pas()
	egal(Combat.rencontres(p.monde).size(), 1, "En attente :")
	for i in Temps.PAS_PAR_JOUR + 2:
		p.pas()
	verifier(not Combat.batailles(p.monde).is_empty(), "Jugée à sa place passé le délai")

func test_poursuite() -> void:
	var p := _partie("hol")
	var c := _point()
	var a := _en_mer(p, "esp", {"galion": 2}, c[0], c[1])
	var b := _en_mer(p, "hol", {"fregate": 6}, c[0] + 40.0, c[1])
	verifier(_ordre(p, "mer_poursuivre", "joueur", {"flotte": b, "cible": "inconnue"}) != "", "Cible inconnue refusée")
	egal(_ordre(p, "mer_poursuivre", "joueur", {"flotte": b, "cible": a}), "", "Ordre de poursuite :")
	egal(Mer.flotte(p.monde, b).poursuite, a, "Cible notée :")
	var n := 0
	while Combat.rencontres(p.monde).is_empty() and Combat.batailles(p.monde).is_empty() and n < Temps.PAS_PAR_JOUR * 3:
		p.pas()
		n += 1
	verifier(not Combat.rencontres(p.monde).is_empty() or not Combat.batailles(p.monde).is_empty(),
		"La poursuite mène au contact (%d pas)" % n)
	var e: Dictionary = p.monde.etat["diplomatie"]
	e.relations[Diplomatie.cle("esp", "hol")] = "paix"
	var d := _en_mer(p, "esp", {"sloop": 1}, c[0] + 80.0, c[1])
	verifier(_ordre(p, "mer_poursuivre", "joueur", {"flotte": b, "cible": d}) != "", "Pas de poursuite en paix")

func test_sauvegarde_avec_rencontre() -> void:
	var p := _partie("hol")
	var c := _point()
	_en_mer(p, "esp", {"galion": 8}, c[0], c[1])
	_en_mer(p, "hol", {"fregate": 3}, c[0] + 1.0, c[1])
	p.pas()
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	egal(Combat.rencontres(q.monde), Combat.rencontres(p.monde), "Rencontre sauvegardée :")
	for i in Temps.PAS_PAR_JOUR + 2:
		p.pas()
		q.pas()
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même issue après rechargement :")

func test_pas_de_conseil_en_boucle() -> void:
	var p := _partie("hol")
	var c := _point()
	_en_mer(p, "esp", {"galion": 8}, c[0], c[1])
	_en_mer(p, "hol", {"fregate": 3}, c[0] + 1.0, c[1])
	p.pas()
	var rid: String = Combat.rencontres(p.monde)[0].id
	egal(_ordre(p, "mer_rencontre", "joueur", {"rencontre": rid, "choix": "fuir"}), "", "Se dérober :")
	for i in Temps.PAS_PAR_JOUR / 2:
		p.pas()
	egal(Combat.rencontres(p.monde).size(), 0, "Pas de nouveau conseil aussitôt :")

func test_paix_pendant_le_conseil() -> void:
	var p := _partie("hol")
	var c := _point()
	_en_mer(p, "esp", {"galion": 8}, c[0], c[1])
	_en_mer(p, "hol", {"fregate": 3}, c[0] + 1.0, c[1])
	p.pas()
	p.monde.etat["diplomatie"].relations[Diplomatie.cle("esp", "hol")] = "paix"
	for i in Temps.PAS_PAR_JOUR + 2:
		p.pas()
	egal(Combat.batailles(p.monde).size(), 0, "Pas de bataille après la paix :")
	egal(Combat.rencontres(p.monde).size(), 0, "Rencontre close :")

func test_usure_et_reparation() -> void:
	var p := _partie()
	var c := _point()
	var a := _en_mer(p, "esp", {"galion": 5}, c[0], c[1])
	var f := Mer.flotte(p.monde, a)
	var v0 := Mer.vitesse(f, f.x, f.y, 1.0, 0.0, 3)
	for i in Temps.PAS_PAR_JOUR * 31:
		p.pas()
	verifier(float(f.get("usure", 0.0)) >= 2.0, "Un mois au large use les navires : %s" % f.get("usure", 0.0))
	verifier(Mer.vitesse(f, f.x, f.y, 1.0, 0.0, 3) < v0, "Navires usés plus lents")
	verifier(_ordre(p, "mer_reparer", "ia:esp", {"flotte": a}) != "", "Pas de radoub en mer")
	f.chemin = []
	f.port = "cadix"
	egal(_ordre(p, "mer_reparer", "ia:esp", {"flotte": a}), "", "Radoub à Cadix :")
	egal(float(f.usure), 0.0, "Usure effacée :")
	egal(Mer.prix_reparation(p.monde, a), 0, "Plus rien à payer :")
