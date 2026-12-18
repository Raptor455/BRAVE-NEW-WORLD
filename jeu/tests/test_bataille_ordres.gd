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
	# Avant le premier choc : placement, bataille arrêtée.
	verifier(Ordres.en_placement(inst), "Commandement pris au début : placement")
	var t_place := float(inst.b.temps)
	_seconde(p)
	egal(float(inst.b.temps), t_place, "Rien ne bouge pendant le placement :")
	var z := Ordres.zone_de_placement(camp)
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "placer", "x": 1700.0, "y": 1000.0, "regs": regs}), Ordres.Types.Textes.HORS_ZONE, "Placer au milieu du champ :")
	var but := Vector2(z.position.x + 400.0, z.get_center().y)
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "placer", "x": but.x, "y": but.y, "regs": regs}), "", "Placer :")
	_seconde(p)
	var dedans := true
	for u in Ordres.carres_de(inst, camp, regs):
		dedans = dedans and z.grow(20.0).has_point(Vector2(u.x, u.y)) and Vector2(u.x, u.y).distance_to(but) < 700.0
	verifier(dedans, "Les régiments sont posés près du point, dans leur moitié")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "lancer"}), "", "Lancer :")
	_seconde(p)
	verifier(not Ordres.en_placement(inst) and float(inst.b.temps) > t_place, "La bataille est lancée")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "placer", "x": but.x, "y": but.y, "regs": regs}), Ordres.Types.Textes.PLACEMENT_FINI, "Placer après le début :")
	# Rendre puis reprendre la main ne rouvre pas le placement.
	p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "auto"})
	_seconde(p)
	p.essayer("ordonner_bataille", {"armee": a, "ordre": "commandement", "mode": "joueur"})
	_seconde(p)
	verifier(Ordres.commande(inst, camp) and not Ordres.en_placement(inst), "Le placement ne se rouvre pas")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "placer", "x": [1], "y": 2.0, "regs": regs}), Ordres.Types.Textes.PLACEMENT_FINI, "Placer mal formé :")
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
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "lancer"}), "", "Lancer :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "feu", "mode": "hold", "regs": _regs(inst, camp)}), "", "Feu retenu :")
	egal(p.essayer("ordonner_bataille", {"armee": a, "ordre": "halte", "regs": _regs(inst, camp)}), "", "Halte :")
	var e2 := _finir(p)
	verifier(int(e1.vainqueur) != int(e2.vainqueur) or absf(float(e1.pertes[1 - camp]) - float(e2.pertes[1 - camp])) > 300.0,
		"L'ordre change l'issue : %s contre %s" % [str([e1.vainqueur, e1.pertes]), str([e2.vainqueur, e2.pertes])])

# Le terrain vient du lieu : relief des passages, couvert du pays ; il ne
# donne jamais l'avantage à un camp au départ.
func test_terrain_du_lieu() -> void:
	egal(Bataille.pays_du_lieu("quebec"), "foret", "Québec :")
	egal(Bataille.pays_du_lieu("madrid"), "montagne", "Madrid :")
	egal(Bataille.pays_du_lieu("paris"), "campagne", "Paris :")
	egal(Bataille.pays_du_lieu("inconnu"), "campagne", "Lieu inconnu :")
	verifier(Bataille.terrain_du_champ(5, "foret").forets.size() >= 8, "Forêt profonde : au moins huit bois")
	verifier(Bataille.terrain_du_champ(5, "montagne").collines.size() >= 2, "Montagne : au moins deux collines")
	var lignes := Rect2(1200.0, 650.0, 1000.0, 700.0)   # là où les deux armées se déploient
	for pays in Bataille.PAYS:
		for g in 30:
			var t := Bataille.terrain_du_champ(g, pays)
			for f in t.forets:
				var c := Vector2(f.x, f.y)
				verifier(c.distance_to(Vector2(clampf(c.x, lignes.position.x, lignes.end.x), clampf(c.y, lignes.position.y, lignes.end.y))) > float(f.r),
					"%s, graine %d : un bois touche les lignes de départ" % [pays, g])
			var miroir: bool = t.forets.all(func(f): return absf(float(f.y) - 1000.0) < 0.5 or t.forets.any(
				func(g): return g.x == f.x and g.r == f.r and absf(float(g.y) + float(f.y) - 2000.0) < 0.5))
			verifier(miroir, "%s, graine %d : les bois ne sont pas en miroir" % [pays, g])
			for q in t.collines:
				verifier(absf(float(q.y) - 750.0) > float(q.r) and absf(float(q.y) - 1250.0) > float(q.r),
					"%s, graine %d : une colline touche une ligne de départ" % [pays, g])
