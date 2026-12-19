extends "res://tests/cas.gd"

# Écran de l'atelier des régiments (touche T) : patron de départ, réglage d'une couleur,
# enregistrement, levée dans une ville, retrait ; planches teintes et drapeaux présents.

const Pilote = preload("res://affichage/pilote.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Tenues = preload("res://affichage/tenues.gd")
const Drapeau = preload("res://affichage/drapeau.gd")
const Troupes = preload("res://simulation/troupes.gd")
const R = preload("res://affichage/raccourcis.gd")
const LA = preload("res://affichage/lecture_armees.gd")
const LB = preload("res://affichage/lecture_bataille.gd")

func _ecran(p) -> Control:
	var e: Control = load("res://affichage/ecrans/atelier.tscn").instantiate()
	e.pilote = p
	(Engine.get_main_loop() as SceneTree).root.add_child(e)
	return e

func test_planches_et_drapeaux() -> void:
	for base in Atelier.donnees()["corps"]:
		verifier(not Tenues.planche(Tenues.revue_de(base)).is_empty(), "Planche de revue de " + base)
		var c := Tenues.carte_de(base)
		verifier(c == "" or not Tenues.planche(c).is_empty(), "Planche de marche de " + base)
	for pays in Atelier.donnees()["patrons"]:
		for t in Atelier.donnees()["patrons"][pays]:
			verifier(Drapeau.texture(Atelier.normaliser(t.base, t)) != null, "Drapeau de %s" % t.name)
	verifier(R.disponible("atelier", "couronne"), "La touche T mène à l'atelier")
	verifier(not R.disponible("atelier", "compagnie"), "Le capitaine garde T pour sa carrière")

func test_atelier_d_une_couronne() -> void:
	var p = Pilote.new(1607)
	p.commencer("couronne", "fra", "normal")
	var e := _ecran(p)
	egal(e.tenue.name, "Gardes françaises", "Premier patron de la France :")
	verifier(not e.dossier.villes.is_empty(), "Villes de levée")
	e.agir("vue:Uniforme")
	e.agir("opt:veste:#b23235")
	egal(e.tenue.veste, "#b23235", "Veste du nuancier :")
	verifier(e.modifie, "Brouillon modifié")
	egal(e.agir("enregistrer"), "", "Enregistrement :")
	egal(Atelier.modeles(p.partie.monde, "fra").size(), 1, "Modèle au registre :")
	verifier(not e.modifie and e.ouvert != "", "Modèle ouvert")
	e.agir("vue:Levée")
	var paris: Array = e.dossier.villes.filter(func(v): return v.id == "paris")
	egal(paris[0].refus if not paris.is_empty() else "absente", "", "Paris peut lever le modèle :")
	egal(e.agir("lever:paris"), "", "Levée à Paris :")
	egal(str(Troupes.levee(p.partie.monde, "paris").get("modele", "")), e.ouvert, "Paris lève le modèle :")
	e.agir("supprimer")
	egal(e.agir("retirer"), "", "Retrait :")
	egal(Atelier.modeles(p.partie.monde, "fra").size(), 0, "Registre vide :")
	e.queue_free()

# Partie qui tourne : le modèle paraît au pas suivant ; le brouillon reste à l'écran jusque-là.
func test_enregistrer_pendant_la_partie() -> void:
	var p = Pilote.new(1607)
	p.commencer("couronne", "fra", "normal")
	p.horloge.en_pause = false
	var e := _ecran(p)
	e.tenue.name = "Bleus du Roi"
	e.modifie = true
	egal(e.agir("enregistrer"), "", "Envoi :")
	egal(e.tenue.name, "Bleus du Roi", "Brouillon gardé :")
	p.partie.pas()
	e.relire()
	egal(e.ouvert, Atelier.modeles(p.partie.monde, "fra")[0].id, "Modèle ouvert dès qu'il paraît :")
	verifier(not e.modifie, "Modèle enregistré")
	e.queue_free()

func test_capitaine_sans_atelier() -> void:
	var p = Pilote.new(1607)
	p.demarrer()
	var e := _ecran(p)
	verifier(e.dossier.is_empty(), "Le capitaine n'a pas d'atelier de couronne")
	e.queue_free()

# Un régiment levé sur modèle porte sa tenue sur la carte, son drapeau en tête de colonne
# et dans la bataille (liste et champ).
func test_tenue_sur_la_carte_et_en_bataille() -> void:
	var p = Pilote.new(1607)
	p.commencer("couronne", "fra", "normal")
	var m = p.partie.monde
	var t: Dictionary = Atelier.patrons("fra", "fra", "mousquet")[0].tenue.duplicate(true)
	t.name = "Gardes rouges"
	t.veste = "#c0201c"
	var id := Atelier.enregistrer(m, "fra", t)
	var aid: String = Troupes.armees(m).keys().filter(func(k): return Troupes.armees(m)[k].camp == "fra")[0]
	var armee: Dictionary = Troupes.armees(m)[aid]
	armee.regiments[0]["modele"] = id
	var vue: Array = LA.armees(m, "fra").filter(func(a): return a.id == aid)
	verifier(vue[0].tenues.any(func(x): return x.get("veste", "") == "#c0201c"), "Tenue du régiment sur la carte")
	egal(vue[0].enseigne.get("name", ""), "Gardes rouges", "Drapeau en tête de colonne :")
	var inst := {"regs": [[aid, [7, 8], 0, "mousquet"], [aid, [9], 1, "piquiers"]]}
	egal(LB.tenues(m, inst).keys(), [7], "Drapeau de l'atelier en bataille :")
	inst = {"regs": [[aid, [7, 8], 0, "mousquet", ""], [aid, [9], 1, "piquiers", id]]}
	egal(LB.tenues(m, inst).keys(), [9], "Modèle noté à l'ouverture de la bataille :")
