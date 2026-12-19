extends "res://tests/cas.gd"

# Écran Buts (affichage/ecrans/buts.gd) : il lit les buts sans écrire l'état,
# montre cinq buts et le classement des cinq puissances, avec peu de boutons.

const Pilote = preload("res://affichage/pilote.gd")
const Ecran = preload("res://affichage/ecrans/buts.gd")
const LB = preload("res://affichage/lecture_buts.gd")

func test_ecran_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	var e = Ecran.new()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	var v := LB.vue(p.partie.monde, "fra")
	egal(v.buts.size(), 5, "Cinq buts :")
	verifier(v.titre != "", "Un verdict si la paix se signait")
	e.choisir("classement")
	var dessins: Array = e.liste.get_children().filter(func(n): return "valeurs" in n)
	egal(dessins[0].valeurs.lignes.size(), 5, "Classement des cinq puissances :")
	verifier(e.compte_boutons() <= 4, "Peu de boutons (trois onglets et ✕) : %d" % e.compte_boutons())
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	e.free()

const Buts = preload("res://simulation/buts.gd")

func test_vieille_sauvegarde_lue_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	m.etat.erase("buts")
	var v := LB.vue(m, "fra")
	egal(v.buts.size(), 5, "Cinq buts sans état des buts :")
	LB.classement(m)
	LB.courbe(m)
	verifier(not m.etat.has("buts"), "La lecture n'a pas créé l'état des buts")

func test_partie_jugee_score_fige() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	Buts.finir(m, 38200, "1713")
	var f := Buts.fin(m)
	f.s["fra"] = {"score": 91, "verdict": "triomphe"}
	m.etat.buts.cap["fra"] = 38000
	var v := LB.vue(m, "fra")
	egal(v.score, 91, "Score figé à la paix :")
	egal(v.verdict, "triomphe", "Verdict figé :")
	egal(v.chute, "", "Plus de chute de capitale après la paix :")
	var l := LB.classement(m)
	egal(l[0].p, "fra", "Classement sur les scores de la paix :")

func test_couronne_hors_de_combat() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	m.etat.buts.out["esp"] = {"jour": 1, "raison": "capitale", "par": "fra"}
	egal(LB.vue(m, "esp").verdict, "defaite", "Hors de combat = défaite :")

func test_echeances_bilan_et_detail() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	var avant: Dictionary = p.partie.vers_dict()
	var e := LB.echeance(m, "fra")
	egal(e.cas, "utrecht", "En 1607, on attend la paix d'Utrecht :")
	verifier(e.ligne.begins_with("Prochain relevé"), "Prochain relevé : " + e.ligne)
	egal(e.bilan.lieux, e.bilan.origine, "Bilan : lieux de 1607 :")
	verifier(e.conditions.begins_with("Paix honorable") or e.conditions.begins_with("Victoire"), "Prochain seuil : " + e.conditions)
	var d := LB.detail(m, "fra", 0)
	verifier(d.nom != "" and d.eco != "", "Détail du premier but")
	var lieux := -1
	for i in 5:
		if not LB.detail(m, "fra", i).villes.is_empty():
			lieux = i
	verifier(lieux >= 0, "Un but de la France désigne des villes")
	egal(LB.ecart(m, "fra", "fra"), "C'est votre puissance.", "Comparaison avec soi :")
	var ecran = Ecran.new()
	ecran.pilote = p
	Engine.get_main_loop().root.add_child(ecran)
	ecran.choisir("echeances")
	ecran.ouvrir_but(lieux, "fra")
	ecran.choisir("classement")
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	ecran.free()

func test_fin_et_offre() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	m.etat.diplomatie.maitres["fra"] = p.joueur
	m.etat.buts.off["fra"] = 30
	egal(LB.echeance(m, "fra").cas, "offre", "Offre de triomphe :")
	egal(LB.echeance(m, "fra").onglet, "Décision", "Onglet Décision :")
	Buts.finir(m, 38200, "1713")
	var e := LB.echeance(m, "fra")
	egal(e.cas, "fin", "Paix signée :")
	egal(e.onglet, "Verdict", "Onglet Verdict :")
	verifier(e.repere.begins_with("Repère historique"), "Repère historique de 1713")
	var ecran = Ecran.new()
	ecran.pilote = p
	Engine.get_main_loop().root.add_child(ecran)
	ecran.decider("fra", "libre")
	verifier(Buts.libre(m) >= 0, "Continuer sans échéance par l'écran")
	egal(LB.echeance(m, "fra").cas, "libre", "Après la paix :")
