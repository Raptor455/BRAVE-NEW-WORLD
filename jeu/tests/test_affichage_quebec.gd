extends "res://tests/cas.gd"

# Journal de Champlain : la lecture propose à chaque étape la décision de la V250
# (outils/depart.cjs), et jouer ces décisions par leurs commandes mène au printemps.

const Pilote = preload("res://affichage/pilote.gd")
const LQ = preload("res://affichage/lecture_quebec.gd")
const Quebec = preload("res://simulation/quebec.gd")
const Temps = preload("res://simulation/temps.gd")
const Raccourcis = preload("res://affichage/raccourcis.gd")

func _ids(g: Dictionary) -> Array:
	return g.actions.map(func(a): return a.id)

# Joue la première décision proposée, ou fait passer un jour.
func _avancer(p, g: Dictionary) -> void:
	if not g.actions.is_empty() and g.actions[0].id != "secours":
		egal(p.essayer(g.actions[0].type, g.actions[0].donnees), "", "Décision %s :" % g.actions[0].id)
	else:
		p.partie.jouer(Temps.PAS_PAR_JOUR)

func test_hors_du_guide() -> void:
	var p := Pilote.new()
	egal(LQ.situation(p.partie.monde, p.joueur), {}, "Rien hors du guide :")
	egal(LQ.a_faire(p.partie.monde), "", "Pas de ligne À faire :")
	verifier(Raccourcis.disponible("guide", "couronne"), "F6 mène au journal")

func test_parcours_par_le_journal() -> void:
	var p := Pilote.new()
	p.horloge.en_pause = true
	egal(p.envoyer("quebec_commencer", {}), "", "Départ guidé :")
	var m = p.partie.monde
	var g := LQ.situation(m, p.joueur)
	egal(_ids(g), ["choisir"], "Étape 1 :")
	egal(LQ.a_faire(m), "★  Québec 1608 · 1/5 · Choisissez Champlain", "À faire :")
	var vus := {}
	for i in 400:
		g = LQ.situation(m, p.joueur)
		if g.fin:
			break
		for a in g.actions:
			vus[a.id] = true
		_avancer(p, g)
	verifier(g.fin, "Printemps atteint par le journal : %s" % str(g))
	for id in ["choisir", "marcher", "fonder", "convoi", "offrir", "rentrer", "don"]:
		verifier(vus.has(id), "Décision proposée : %s" % id)
	egal(g.bilan.size(), 4, "Bilan :")
	egal(LQ.a_faire(m), "", "Plus de ligne À faire :")
