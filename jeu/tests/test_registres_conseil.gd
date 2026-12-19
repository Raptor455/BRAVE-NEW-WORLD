extends "res://tests/cas.gd"

# Registres du Conseil (V250) dans le Gouvernement : convois sur la courbe,
# encaissements du commerce, échanges filtrés, recherche, tri et pages du royaume.

const G = preload("res://affichage/ecrans/lecture_gouvernement.gd")

func _pilote():
	var p = load("res://affichage/pilote.gd").new(1607)
	p.commencer("couronne", "fra", "normal")
	return p

func test_convois_sur_la_courbe() -> void:
	var p = _pilote()
	var m = p.partie.monde
	var sans := G.trajectoire(m, "fra", false)
	var avec := G.trajectoire(m, "fra", true)
	var plus := G.convois_attendus(m, "fra")
	egal(plus.size(), 4, "Quatre relevés :")
	for k in 4:
		egal(avec.points[k], sans.points[k] + plus[k], "Relevé %d :" % k)
		verifier(k == 0 or plus[k] >= plus[k - 1], "Cumul croissant")

func test_encaissements_et_echanges() -> void:
	var p = _pilote()
	var m = p.partie.monde
	for i in 40 * 64:
		p.partie.pas()
	var mois := G.encaissements(m, "fra")
	verifier(mois.size() >= 1 and mois.size() <= 6, "Mois lus : %s" % str(mois))
	var tous := G.echanges(m, "fra", true)
	verifier(not tous.is_empty(), "Des échanges prévus")
	var somme := 0
	for s in ["interieur", "entree", "sortie"]:
		var l := G.echanges(m, "fra", true, s)
		somme += l.size()
		verifier(l.all(func(x): return x.sens == s), "Filtre %s" % s)
	egal(somme, tous.size(), "Les trois sens font le tout :")

func test_ecran_tri_pages_recherche() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e = load("res://affichage/ecrans/gouvernement.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	e.choisir("royaume")
	e.rafraichir()
	var n: int = e.liste.get_children().filter(func(x): return x is Button and x.text.contains(" · ")).size()
	verifier(n <= e.PAR_PAGE + 2, "Une page de villes : %d" % n)
	e.tri_royaume = "nom"
	e.rafraichir()
	e.choisir("marches")
	e.recherche = "Rouen"
	e.rafraichir()
	var textes: Array = e.liste.get_children().filter(func(x): return x is Button).map(func(x): return x.text)
	verifier(textes.any(func(t): return t.contains("Rouen")), "Rouen trouvée : %s" % str(textes))
	verifier(not textes.any(func(t): return t.contains("Lyon")), "Lyon écartée")
	e.choisir("tresor")
	e.rafraichir()
	verifier(e.liste.get_children().any(func(x): return x is Button and x.text.begins_with("Convois inclus")), "Bascule des convois")
	egal(p.partie.monde.vers_dict(), avant, "État changé par l'écran :")
	e.queue_free()

func test_acte_au_registre_du_conseil() -> void:
	var p = _pilote()
	var m = p.partie.monde
	egal(p.envoyer("signer_acte", {"puissance": "fra", "action": "convoquer"}), "", "Réunir les États :")
	p.partie.appliquer_file()
	var D = load("res://affichage/lecture_depeches.gd")
	var d: Array = D.depeches(m, "fra")
	verifier(d.any(func(x): return x.texte.contains("Réunir les États") and x.rubrique == "affaires"), "Acte aux Affaires : %s" % str(d.slice(0, 3)))

func test_filtres_des_escadres() -> void:
	var p = load("res://affichage/pilote.gd").new(1607)
	p.commencer("couronne", "esp", "normal")
	var L = load("res://affichage/lecture.gd")
	var n: int = L.flottes(p.partie.monde).filter(func(f): return f.camp == "esp").size()
	var e = load("res://affichage/ecrans/armees.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	e.rafraichir()
	var lignes := func(): return e.liste.get_children().filter(func(x): return x is Button and x.text.contains(" navires · ")).size()
	if n > 1:
		egal(lignes.call(), n, "Toutes les escadres :")
		verifier(e.liste.get_children().any(func(x): return x is Button and x.text == "Escortes"), "Filtre Escortes")
		e.filtre_flottes = "suivies"
		e.rafraichir()
		verifier(lignes.call() < n, "Le filtre écarte des escadres")
	e.queue_free()

func test_pages_et_tri_du_royaume() -> void:
	var p = _pilote()
	var e = load("res://affichage/ecrans/gouvernement.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	e.choisir("royaume")
	e.tri_royaume = "nom"
	e.rafraichir()
	var noms: Array = e.liste.get_children().filter(func(x): return x is Button and x.text.contains(" · ordre ")).map(func(x): return x.text)
	var tries := noms.duplicate()
	tries.sort()
	egal(noms, tries, "Tri par nom :")
	verifier(e.liste.get_children().any(func(x): return x is Button and x.text == "Villes suivantes ›"), "Page suivante")
	e.page = 1
	e.rafraichir()
	verifier(e.liste.get_children().any(func(x): return x is Button and x.text == "‹ Villes précédentes"), "Page précédente")
	e.queue_free()
