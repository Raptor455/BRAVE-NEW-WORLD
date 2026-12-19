extends "res://tests/cas.gd"

# Ordres du joueur en bataille (AF-8) : prendre le commandement, refus, et une
# bataille dont l'issue change parce que le joueur a donné un ordre.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Ordres = preload("res://simulation/bataille_ordres.gd")

# Une partie neuve où l'armée du joueur rencontre un tercio et des cavaliers espagnols.
func _rencontre() -> Array:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	var camp := str(Lecture.compagnie_du_joueur(m, p.joueur).id)
	m.etat.diplomatie.relations[Diplomatie.cle(camp, "esp")] = "guerre"
	Troupes.creer_armee(m, camp, "Essai", "reims", {"mousquet": 2, "piquiers": 1})
	Troupes.creer_armee(m, "esp", "Essai", "reims", {"tercio": 1, "chevleg": 1})
	var n := 0
	while Bataille.en_cours(m).is_empty() and n < 128:
		p.partie.pas()
		n += 1
	# L'armée du joueur engagée (la marche choisit laquelle rencontre l'ennemi).
	for inst in Bataille.en_cours(m):
		for cote in inst.ids:
			for aid in cote:
				if str(Troupes.armee(m, aid).get("camp", "")) == camp:
					return [p, str(aid)]
	return [p, ""]

# Une seconde de bataille commandée, comme le pilote au temps réel : les ordres
# du moment, puis la bataille seule, la campagne restant arrêtée.
func _seconde(p) -> void:
	p.partie.appliquer_file()
	Bataille.pas_commandees(p.partie.monde)

func _finir(p) -> Dictionary:
	var m = p.partie.monde
	var n := 0
	while not Bataille.en_cours(m).is_empty() and n < 20000:
		if Bataille.une_commandee(m):
			_seconde(p)
		else:
			p.partie.pas()
		n += 1
	return Bataille.journal(m)[-1]

func _regs(inst: Dictionary, camp: int) -> Array:
	var r := []
	for x in inst.regs:
		if int(inst.b.carres[int(x[1][0])].camp) == camp:
			r.append(int(x[1][0]))
	return r

func test_commandement_et_refus() -> void:
	var r := _rencontre()
	var p = r[0]
	var a: String = r[1]
	var m = p.partie.monde
	var inst := Bataille.de_l_armee(m, a)
	verifier(not inst.is_empty(), "La bataille s'ouvre")
	if inst.is_empty():
		return
	var camp := Ordres.camp_de(inst, a)
	var regs := _regs(inst, camp)
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "halte", "regs": regs}), Ordres.Types.Textes.PAS_COMMANDE, "Sans commandement :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"}), "", "Prendre le commandement :")
	p.partie.pas()
	verifier(Ordres.commande(inst, camp), "Le camp du joueur est commandé")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "feu", "mode": "salve", "regs": regs}), "", "Salve :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "attaque", "cible": inst.regs[0][1][0], "regs": regs}),
		Ordres.Types.Textes.CIBLE if int(inst.b.carres[int(inst.regs[0][1][0])].camp) == camp else "", "Attaquer un ami :")
	var esp := str(inst.ids[1 - camp][0])
	verifier(p.essayer("ordonner_bataille", {"armee": esp, "ordre": "halte", "regs": _regs(inst, 1 - camp)}) == Ordres.Types.Textes.PAS_A_VOUS,
		"On ne commande pas l'armée espagnole")
	_seconde(p)
	var t0 := float(inst.b.temps)
	var tick: int = m.tick
	_seconde(p)
	verifier(is_equal_approx(float(inst.b.temps) - t0, Ordres.PAS_COMMANDE * 0.1), "Bataille commandée : une seconde par appel")
	egal(m.tick, tick, "La campagne est arrêtée pendant la bataille commandée :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "auto"}), "", "Confier à l'IA :")
	_seconde(p)
	egal(str(inst.plans[camp]), "attaquer", "Plan rendu à l'IA :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"}), "", "Reprendre :")
	_seconde(p)
	verifier(Ordres.commande(inst, camp), "Commandement repris")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "marche", "regs": regs}), Ordres.Types.Textes.ORDRE_INCONNU, "Marche sans but :")
	# Si la campagne repart (écran fermé, partie rechargée), l'IA reprend la main.
	p.partie.pas()
	verifier(not Ordres.commande(inst, camp), "L'IA reprend dès que la campagne avance")

func test_formations() -> void:
	for f in Ordres.FORMES:
		var e := Ordres.emplacements(f, 5)
		egal(e.size(), 5, "Emplacements %s :" % f)
		for i in 5:
			for j in range(i + 1, 5):
				verifier(e[i].distance_to(e[j]) > 50.0, "%s : régiments %d et %d à plus de 50 m" % [f, i, j])

# Le même tirage, deux fois : laissée à l'IA, la bataille se gagne ; si le joueur
# retient le feu de toute sa ligne et la tient sur place, l'issue change.
func test_un_ordre_change_l_issue() -> void:
	var r := _rencontre()
	var e1 := _finir(r[0])
	r = _rencontre()
	var p = r[0]
	var a: String = r[1]
	var inst := Bataille.de_l_armee(p.partie.monde, a)
	var camp := Ordres.camp_de(inst, a)
	p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"})
	p.partie.pas()
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "feu", "mode": "hold", "regs": _regs(inst, camp)}), "", "Feu retenu :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "halte", "regs": _regs(inst, camp)}), "", "Halte :")
	var e2 := _finir(p)
	verifier(int(e1.vainqueur) != int(e2.vainqueur) or absf(float(e1.pertes[1 - camp]) - float(e2.pertes[1 - camp])) > 300.0,
		"L'ordre change l'issue : %s contre %s" % [str([e1.vainqueur, e1.pertes]), str([e2.vainqueur, e2.pertes])])

# B1 : la formation reçue est gardée pour la marche suivante, et la bataille
# commandée va à ×1, ×8, ×40 (secondes de bataille par seconde réelle).
func test_forme_gardee_et_vitesses() -> void:
	var r := _rencontre()
	var p = r[0]
	var a: String = r[1]
	var inst := Bataille.de_l_armee(p.partie.monde, a)
	if inst.is_empty():
		verifier(false, "La bataille s'ouvre")
		return
	var camp := Ordres.camp_de(inst, a)
	var regs := _regs(inst, camp)
	p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"})
	p.partie.pas()
	egal(Ordres.forme_de(inst, regs), "ligne", "Forme par défaut :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "formation", "forme": "colonne", "regs": regs}), "", "Colonne :")
	_seconde(p)
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "marche", "x": 1600.0, "y": 900.0, "regs": regs}), "", "Marche :")
	_seconde(p)
	egal(Ordres.forme_de(inst, regs), "colonne", "La marche garde la colonne :")
	egal(Ordres.forme_de(inst, regs.slice(0, 1)), "colonne", "Un régiment seul :")
	p.ralenti = true
	p.horloge.en_pause = false
	for v in [1, 2, 3]:
		p.choisir_vitesse(v)
		var t0 := float(inst.b.temps)
		for i in 4:
			p.avancer(0.25)
		verifier(absf(float(inst.b.temps) - t0 - Pilote.VITESSES_BATAILLE[v - 1]) < 1.01,
			"Vitesse %d : %.1f s de bataille par seconde" % [v, float(inst.b.temps) - t0])

# B1 : avant « Lancer » (temps 0), une marche pose les régiments tout de suite
# dans la bande du camp ; un front tracé leur donne sa face. Une fois lancée, la
# marche redevient un ordre.
func test_placement_et_front() -> void:
	var r := _rencontre()
	var p = r[0]
	var a: String = r[1]
	var inst := Bataille.de_l_armee(p.partie.monde, a)
	if inst.is_empty():
		verifier(false, "La bataille s'ouvre")
		return
	var camp := Ordres.camp_de(inst, a)
	var regs := _regs(inst, camp)
	verifier(not Ordres.placement(inst, camp), "Pas de placement sans commandement")
	p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"})
	p.partie.pas()
	egal(float(inst.b.temps), 0.0, "La bataille attend le lancement :")
	verifier(Ordres.placement(inst, camp), "Placement ouvert")
	var bande := Ordres.bande(camp)
	var but := bande.get_center() + Vector2(-600, 0)
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "marche", "x": but.x, "y": but.y, "largeur": 400.0, "face": -PI / 2.0, "regs": regs}), "", "Placer :")
	var poses := Ordres.carres_de(inst, camp, regs)
	verifier(poses.all(func(u): return u.ordre == null and bande.grow(1.0).has_point(Vector2(u.x, u.y))), "Posés dans la bande, sans ordre")
	verifier(poses.all(func(u): return absf(angle_difference(float(u.ang), -PI / 2.0)) < 0.01), "Face au nord, comme le front tracé")
	verifier(absf(Ordres._centre(poses).x - but.x) < 60.0, "Centrés sur le front")
	_seconde(p)
	verifier(not Ordres.placement(inst, camp), "Lancée, la bataille sort du placement")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "marche", "x": but.x, "y": but.y - 300.0, "regs": regs}), "", "Marche :")
	verifier(Ordres.carres_de(inst, camp, regs).all(func(u): return u.ordre != null), "Après le lancement, la marche est un ordre")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "marche", "x": 1.0, "y": 1.0, "face": "nord", "regs": regs}), Ordres.Types.Textes.ORDRE_INCONNU, "Face invalide :")

# B1 : Pousser fait reculer l'ennemi au contact, Repli recule (ancien moteur, 013).
func _duel(tenue: String) -> Array:
	var P = load("res://simulation/bataille_pas.gd")
	var R = load("res://simulation/bataille_regles.gd")
	var b: Dictionary = R.nouvelle({}, 7, 0.5, false)
	var u: Dictionary = R.carre_seul(b, 0, "piquiers", 1600.0, 1000.0, -PI / 2.0)
	var e: Dictionary = R.carre_seul(b, 1, "piquiers", 1600.0, 1000.0 - R.SQ, PI / 2.0)
	u.tenue = tenue
	for i in 30:
		P.pas(b, 0.1)
	return [u.y, e.y]

func test_postures_bougent() -> void:
	var libre := _duel("")
	var pousse := _duel("pousser")
	var repli := _duel("repli")
	verifier(pousse[1] < libre[1] - 3.0, "Pousser fait reculer l'ennemi : %.1f contre %.1f" % [pousse[1], libre[1]])
	verifier(repli[0] > libre[0] + 3.0, "Repli recule : %.1f contre %.1f" % [repli[0], libre[0]])
