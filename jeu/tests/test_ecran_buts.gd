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
	verifier(e.compte_boutons() <= 3, "Peu de boutons : %d" % e.compte_boutons())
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
