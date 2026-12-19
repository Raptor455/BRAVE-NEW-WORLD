extends "res://tests/cas.gd"

# Fronts (V250 fronts220, ligne230) : réseau des relais du pays, coupures et lieux
# isolés quand une ville tombe ; bouton « Ligne » dans la fiche d'un lieu tenu ;
# volet Fronts de l'onglet Missions. La lecture ne change pas l'état.

const Partie = preload("res://simulation/partie.gd")
const Pilote = preload("res://affichage/pilote.gd")
const LF = preload("res://affichage/lecture_fronts.gd")

func test_amiens_tombe() -> void:
	var p := Partie.new(1)
	var avant: Dictionary = p.monde.vers_dict()
	var r := LF.resume(p.monde, "fra")
	var isoles: int = r.isoles
	egal(r.alertes.size(), 0, "En 1607, aucun conflit :")
	verifier(r.relies > 400, "Relais reliés : %d" % r.relies)
	verifier(not r.sensibles.is_empty(), "Des relais à protéger")
	egal(p.monde.vers_dict(), avant, "État après lecture :")
	p.monde.etat.carte.proprietaires["amiens"] = "esp"
	p.monde.tick += 1
	r = LF.resume(p.monde, "fra")
	egal(r.alertes, [], "Amiens cédée en paix n'est pas un front :")
	var D = p.monde.DOMAINES["diplomatie"]
	p.monde.etat.diplomatie.relations[D.cle("fra", "esp")] = "guerre"
	p.monde.tick += 1
	r = LF.resume(p.monde, "fra")
	egal(r.alertes, ["amiens"], "Amiens prise par l'ennemi :")
	verifier(r.isoles >= isoles + 2, "Des lieux isolés derrière Amiens : %d" % r.isoles)
	var infos := LF.reseau(p.monde, "fra")
	verifier(infos["amiens"].priorite >= 2, "Amiens à reconnecter en priorité")
	verifier(infos["rouen"].relie and infos["rouen"].front, "Rouen reste reliée, sur le front")
	verifier(LF.coupures(p.monde, "fra").any(func(c): return "amiens" in c), "Coupures autour d'Amiens")

func test_bouton_ligne() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	p.mode = "couronne"
	p.joueur = "ia:fra"
	p.partie.monde.etat.diplomatie.maitres["fra"] = "ia:fra"
	var e: Control = load("res://affichage/ecrans/lieu.tscn").instantiate()
	e.pilote = p
	e.lieu = "amiens"
	Engine.get_main_loop().root.add_child(e)
	e.rafraichir()
	var cles: Array = e.fiche.actions.map(func(x): return x.cle)
	verifier("ligne" in cles, "Bouton Ligne sur un lieu tenu : %s" % str(cles))
	e.agir({"cle": "ligne", "refus": ""})
	verifier(e.ligne, "Ligne montrée")
	verifier("ligne_fermer" in e.fiche.actions.map(func(x): return x.cle), "Puis masquée par le même bouton")
	e.free()
	var c = load("res://affichage/calques/45_fronts.gd").new()
	verifier(c is Node2D and not c.fronts_montres(), "Calque des fronts chargé, rien à montrer sans écran")
	c.free()
