extends "res://tests/cas.gd"

# Fenêtre Couronne (F8) : huit dossiers de la V250, chacun rempli et menant à son
# écran ; le livre des régiments donne nom de tradition, exercice et repos par
# les commandes du service ; la lecture ne change pas l'état.

const Troupes = preload("res://simulation/troupes.gd")

func _pilote():
	var p = load("res://affichage/pilote.gd").new(1607)
	p.commencer("couronne", "fra", "normal")
	return p

func _ouvrir(p) -> Control:
	var e: Control = load("res://affichage/ecrans/couronne.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	return e

func _textes(e) -> String:
	var s := ""
	for n in e.liste.get_children():
		if n is Label or n is Button:
			s += n.text + "\n"
	return s

func test_huit_dossiers_remplis() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir(p)
	egal(e.compte_boutons(), 9, "Huit dossiers et ✕ :")
	verifier(e.titre.text.contains("France"), "Titre : %s" % e.titre.text)
	var ouverts := []
	e.ouvrir.connect(func(n): ouverts.append(n))
	for i in 8:
		e.choisir(i)
		e.rafraichir()
		verifier(e.liste.get_child_count() >= 4, "Dossier %d vide" % i)
		var dernier: Node = null
		for n in e.liste.get_children():
			if n is Button and n.text.begins_with("▸"):
				dernier = n
		verifier(dernier != null, "Dossier %d sans lien" % i)
		if dernier:
			dernier.pressed.emit()
	for n in ouverts:
		verifier(ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % n), "Écran absent : %s" % n)
	egal(ouverts.size(), 8, "Liens suivis :")
	e.choisir(5)
	e.rafraichir()
	verifier(_textes(e).contains("régiments"), "Livre des régiments :\n%s" % _textes(e))
	egal(p.partie.monde.vers_dict(), avant, "État changé par la lecture :")
	e.queue_free()

func test_nom_de_tradition() -> void:
	var p = _pilote()
	var m = p.partie.monde
	var id := ""
	for a in Troupes.armees(m):
		if Troupes.armee(m, a).camp == "fra" and not Troupes.armee(m, a).place:
			id = a
			break
	verifier(id != "", "Une armée de campagne française")
	if id == "":
		return
	var e := _ouvrir(p)
	e._ouvrir_regiment(id, 0)
	var nommer: Button = null
	for n in e.liste.get_children():
		if n is Button and n.text.begins_with("Nom de tradition"):
			nommer = n
	verifier(nommer != null, "Ligne Nom de tradition :\n%s" % _textes(e))
	if nommer:
		nommer.pressed.emit()
		p.partie.appliquer_file()
		var u: Dictionary = Troupes.armee(m, id).regiments[0]
		verifier(str(u.get("tradition", "")).begins_with("1er de "), "Nom : %s" % str(u.get("tradition", "")))
	e.queue_free()

func test_f11_agrandit_le_volet() -> void:
	var e := _ouvrir(_pilote())
	var avant: float = e.size.x
	var k := InputEventKey.new()
	k.keycode = KEY_F11
	k.pressed = true
	e._unhandled_key_input(k)
	verifier(e.grand and e.size.x > avant, "Volet agrandi : %s" % e.size.x)
	e._unhandled_key_input(k)
	egal(e.size.x, avant, "Volet réduit :")
	e.queue_free()
