extends "res://tests/cas.gd"

# Entrées et raccourcis de la V250 : chaque touche mène à une entrée connue,
# une entrée absente dit qui l'apporte, et les deux rangées sont posées.

const R = preload("res://affichage/raccourcis.gd")
const Interface = preload("res://affichage/interface.gd")

func test_touches_connues() -> void:
	for k in R.TOUCHES:
		verifier(R.ENTREES.has(R.TOUCHES[k]), "Touche sans entrée : %s" % R.TOUCHES[k])
	for cle in R.RANGEE_PARTIE + R.RANGEE_CARTE:
		verifier(R.ENTREES.has(cle), "Rangée sans entrée : %s" % cle)

func test_touches_de_la_v250() -> void:
	var attendues := {KEY_F2: "menu", KEY_F3: "buts", KEY_F4: "depart", KEY_F7: "registres",
		KEY_F8: "couronne", KEY_U: "journal", KEY_X: "vivres", KEY_K: "relief", KEY_J: "atlas",
		KEY_C: "compagnies", KEY_I: "revue", KEY_T: "atelier", KEY_W: "missions", KEY_D: "diplomatie", KEY_R: "mesure"}
	for k in attendues:
		egal(R.TOUCHES.get(k), attendues[k], "Touche %s :" % OS.get_keycode_string(k))

func test_absente_dit_qui_l_apporte() -> void:
	for cle in R.ENTREES:
		if not R.disponible(cle, "couronne"):
			verifier(R.entree(cle)[4] != "", "Entrée absente sans chantier : %s" % cle)
			verifier(R.aide(cle, "couronne").contains(R.entree(cle)[4]), "Aide de %s" % cle)
	verifier(R.disponible("depart", "compagnie"), "Départ disponible")
	egal(R.chemin("couronne", "couronne"), "res://affichage/ecrans/gouvernement.tscn", "F8 en pays :")
	egal(R.chemin("gouvernement", "compagnie"), "res://affichage/ecrans/compagnie.tscn", "G en capitaine :")

func test_rangees_posees() -> void:
	var i := Interface.new()
	i._ready()
	egal(i.rangees.size(), R.RANGEE_PARTIE.size() + R.RANGEE_CARTE.size(), "Entrées des rangées :")
	egal(i.rangees.depart.text, "Départ · F4", "Libellé :")
	egal(i.compte_boutons(), 11, "La barre garde ses 11 boutons :")
	i.free()

func test_registres_menent_aux_ecrans() -> void:
	var Pilote = load("res://affichage/pilote.gd")
	var p = Pilote.new(1607)
	p.commencer("couronne", "fra", "normal")
	var e = load("res://affichage/ecrans/registres.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	e.rafraichir()
	var ouverts := []
	e.ouvrir.connect(func(n): ouverts.append(n))
	for b in e.liste.get_children():
		if b is Button:
			b.pressed.emit()
	verifier("gouvernement" in ouverts and "armees" in ouverts, "Registres ouverts : %s" % str(ouverts))
	for n in ouverts:
		verifier(ResourceLoader.exists(R.chemin(n, "couronne")) or ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % n), "Écran absent : %s" % n)
	e.queue_free()
