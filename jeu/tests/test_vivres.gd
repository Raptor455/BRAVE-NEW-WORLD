extends "res://tests/cas.gd"

# Greniers du royaume (touche X) : lecture_vivres.gd classe les marchés comme la
# V250 (pénurie, moins de 30 jours, bon), compte l'histogramme et lit les vivres
# des armées ; l'écran s'ouvre sur la France et ouvre la fiche d'un marché.

const Partie = preload("res://simulation/partie.gd")
const LV = preload("res://affichage/lecture_vivres.gd")
const Pilote = preload("res://affichage/pilote.gd")

func test_etats_et_bilan() -> void:
	var penurie := {"manque": [2, 0, 0], "jours": 40}
	var fragile := {"manque": [0, 0, 0], "jours": 29}
	var bon := {"manque": [0, 0, 0], "jours": 30}
	egal([LV.etat_de(penurie), LV.etat_de(fragile), LV.etat_de(bon)], ["penurie", "fragile", "bon"], "Trois tons :")
	var liste := [penurie, fragile, bon, {"manque": [0, 0, 0], "jours": 0}]
	for v in liste:
		v["etat"] = LV.etat_de(v)
	var b := LV.bilan(liste)
	egal([b.marches, b.sous_seuil, b.penuries], [4, 3, 1], "Marchés, sous le seuil, pénuries :")
	egal(b.tranches, [1, 0, 1, 2, 0], "Tranches 0, <15, 15-30, 30-60, ≥60 :")

func test_marches_et_armees_de_france() -> void:
	var p := Partie.new(1)
	var m := LV.marches(p.monde, "fra")
	verifier(m.size() >= 10, "La France tient ses marchés en 1607 (%d)" % m.size())
	verifier(m.all(func(v): return v.has("etat") and v.has("jours")), "Chaque marché porte son état et ses jours")
	for i in range(1, m.size()):
		if not m[i].priorite and not m[i - 1].priorite:
			verifier(m[i - 1].jours <= m[i].jours, "Du plus menacé au mieux pourvu")
	var a := LV.armees(p.monde, "fra")
	verifier(not a.is_empty() and a.all(func(x): return x.jours > 0), "Les armées de France ont des vivres")

func test_ecran_et_fiche() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	p.joueur = "j1"
	p.partie.monde.etat.diplomatie.maitres["fra"] = "j1"
	var e = load("res://affichage/ecrans/vivres.tscn").instantiate()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	verifier(e.greniers, "L'écran se signale au calque des greniers")
	var m: Array = e.marches()
	verifier(not m.is_empty(), "L'écran lit les marchés de France")
	e.choisir_marche(m[0].id)
	egal(e.marche, m[0].id, "La fiche ouverte est retenue pour la carte :")
	e.fermer_detail()
	egal(e.marche, "", "Fermer la fiche la retire :")
	e.queue_free()

# Écusson des places (calque 20_villes, V250 places190.fanion) : niveau du jour et réserve posée.
const Lieux = preload("res://affichage/lecture_lieux.gd")
const Controle = preload("res://simulation/controle.gd")

func test_ecusson_niveau_et_reserve() -> void:
	var p := Partie.new(1)
	Controle.preparer(p.monde)
	var n := {}
	for x in Lieux.lieux_fixes():
		if x.fort and not Controle.site(p.monde, x.id).is_empty():
			n = x
			break
	verifier(not n.is_empty(), "Une place forte secondaire existe")
	var avant := Lieux.revision(p.monde)
	var s := Controle.site(p.monde, n.id).duplicate()
	s.niveau = 3
	s.reserve = true
	p.monde.etat.controle.sites[n.id] = s
	var e := Lieux.etat(p.monde, n)
	egal([e.niveau, e.reserve], [3, true], "Niveau et réserve lus dans le contrôle :")
	verifier(Lieux.revision(p.monde) != avant, "L'écusson se redessine quand la place change")
