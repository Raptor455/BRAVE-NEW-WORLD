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
