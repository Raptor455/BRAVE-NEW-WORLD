extends "res://tests/cas.gd"

# Gouvernement, lignes du royaume (T8) : dette et emprunts au Trésor, succession et
# fronde aux États, faim, épidémie et actes de province au Royaume, institution et
# contestation des colonies. La lecture ne change pas l'état ; Signer passe par les
# commandes acte_du_tresor, acte_de_la_maison et acte_de_ville.

const Couronne = preload("res://simulation/couronne.gd")

func _pilote(p := "fra"):
	var pi = load("res://affichage/pilote.gd").new(1607)
	pi.commencer("couronne", p, "normal")
	return pi

func _ouvrir(p) -> Control:
	var e: Control = load("res://affichage/ecrans/gouvernement.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	return e

func _textes(e) -> String:
	var s := ""
	for n in e.liste.get_children():
		if n is Label or n is Button:
			s += n.text + "\n"
	return s

func _appuyer(e, debut: String) -> bool:
	for n in e.liste.get_children():
		if n is Button and n.text.begins_with(debut):
			n.pressed.emit()
			return true
	return false

func test_lignes_du_royaume() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir(p)
	e.choisir("tresor")
	var t := _textes(e)
	verifier(t.contains("Dette et emprunts") and t.contains("Aucune dette.") and t.contains("Emprunter "), "Trésor :\n%s" % t)
	e.choisir("etats")
	t = _textes(e)
	for k in ["Succession", "Relève du pouvoir en ", "Investir la ligne directe", "Fronde et renseignements",
			"Recouper les dépêches", "Parlementer · Noblesse"]:
		verifier(t.contains(k), "États sans « %s » :\n%s" % [k, t])
	e.choisir("royaume")
	verifier(_appuyer(e, "Paris"), "Ligne de Paris :\n%s" % _textes(e))
	t = _textes(e)
	for k in ["habitants", "Prospérité", "Actes de la province", "Financer les soupes", "Fiscalité · "]:
		verifier(t.contains(k), "Fiche de Paris sans « %s » :\n%s" % [k, t])
	egal(p.partie.monde.vers_dict(), avant, "État changé par la lecture :")
	e.queue_free()

func test_emprunt_signe() -> void:
	var p = _pilote()
	var e := _ouvrir(p)
	e.choisir("tresor")
	verifier(_appuyer(e, "Emprunter "), "Ligne d'emprunt")
	verifier(_textes(e).contains("Sans coût") and _textes(e).contains("700 → 1060"), "Emprunt versé :\n%s" % _textes(e))
	verifier(_appuyer(e, "✒"), "Signer :\n%s" % _textes(e))
	p.partie.appliquer_file()
	var d: Dictionary = Couronne.comptes_du_tresor(p.partie.monde, "fra").dette
	verifier(int(d.get("solde", 0)) > 0, "Dette après l'emprunt : %s" % d)
	e.choisir("tresor")
	verifier(_textes(e).contains("Solder la dette"), "Solder proposé :\n%s" % _textes(e))
	e.queue_free()

func test_soupes_d_une_ville_affamee() -> void:
	var p = _pilote()
	var m = p.partie.monde
	# Fiche laissée par un ancien maître : la règle garde habitants et faim, l'écran aussi.
	var ancienne := Couronne.Provinces.fiche(null, int(Couronne.Carte.lieu("paris").get("taille", 0)), "esp")
	ancienne.faim = 2
	m.etat["couronne"]["villes"]["paris"] = ancienne
	var e := _ouvrir(p)
	e.choisir("royaume")
	verifier(_textes(e).contains("faim 2"), "Marque de faim :\n%s" % _textes(e))
	_appuyer(e, "Paris")
	verifier(_textes(e).contains("Disette : faim 2"), "Disette :\n%s" % _textes(e))
	verifier(_appuyer(e, "Financer les soupes"), "Soupes")
	verifier(_appuyer(e, "✒"), "Signer :\n%s" % _textes(e))
	p.partie.appliquer_file()
	verifier(int(Couronne.fiche_de_ville(m, "paris").secours) > Couronne.mois(m), "Soupes en cours")
	e.queue_free()

func test_colonies_contestees() -> void:
	var p = _pilote("esp")
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir(p)
	e.choisir("royaume")
	verifier(_textes(e).contains("Gouverneur · contestation "), "Colonies espagnoles :\n%s" % _textes(e))
	verifier(_appuyer(e, "Lima"), "Ligne de Lima")
	verifier(not _textes(e).contains("Fiscalité · "), "Pas de fiscalité d'Europe à Lima :\n%s" % _textes(e))
	egal(p.partie.monde.vers_dict(), avant, "État changé par la lecture :")
	e.queue_free()

func test_batir_un_marche_par_la_fiche() -> void:
	var p = _pilote()
	var e := _ouvrir(p)
	e.choisir("royaume")
	_appuyer(e, "Paris")
	verifier(_textes(e).contains("Bâtiments") and _textes(e).contains("Aucun bâtiment."), "Bâtiments de Paris :\n%s" % _textes(e))
	verifier(not _textes(e).contains("Port marchand"), "Pas de port à Paris :\n%s" % _textes(e))
	verifier(_appuyer(e, "Bâtir · Marché"), "Ligne du marché")
	verifier(_appuyer(e, "✒"), "Signer :\n%s" % _textes(e))
	p.partie.appliquer_file()
	verifier(not Couronne.chantier_de_batiment(p.partie.monde, "paris").is_empty(), "Chantier ouvert à Paris")
	e.choisir("royaume")
	_appuyer(e, "Paris")
	verifier(_textes(e).contains("Travaux : marché, encore "), "Chantier affiché :\n%s" % _textes(e))
	e.queue_free()
