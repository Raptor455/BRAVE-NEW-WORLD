extends "res://affichage/ecrans/fenetre.gd"

# Écran Armées (bouton 3, F10) : les armées du joueur, hommes, moral, où elles
# sont et où elles vont ; un clic ouvre le détail des régiments. Les escadres
# auront leur onglet quand la mer sera branchée (bouton grisé d'ici là).

const TV = preload("res://affichage/textes.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Interface = preload("res://affichage/interface.gd")

func construire() -> void:
	onglets.add_child(bouton("terre", TV.terre, "", Vector2(128, 36), rafraichir))
	onglets.add_child(bouton("escadres", TV.escadres, TV.escadres_aide, Vector2(128, 36), rafraichir))
	griser("escadres", TV.escadres_aide)
	boutons.terre.add_theme_stylebox_override("normal", style(OR, OR, 1, 1, 1, 1))
	boutons.terre.add_theme_color_override("font_color", CUIR)
	actes.visible = false

func montrer_liste() -> void:
	titre.text = TV.armees_titre
	var camp := Lecture.camp_du_joueur(monde(), joueur(), mode())
	var armees := Lecture.armees_du_camp(monde(), camp)
	if armees.is_empty():
		ajouter(TV.armees_vide)
	for a in armees:
		ajouter([TV.armee_ligne % [a.nom, Interface.nombre(a.hommes), a.moral], _ou(a), ouvrir_detail.bind(_detail_de(a))])
		ajouter([_ou(a), "", null, Color(ENCRE, 0.7), 15])

static func _ou(a: Dictionary) -> String:
	if a.place:
		return TV.armee_garnison % a.ou
	if a.vers != "":
		return TV.armee_route % [a.ou, a.vers, a.fatigue]
	return TV.armee_ou % a.ou

static func _detail_de(a: Dictionary) -> Array:
	var lignes := [[a.nom, "", null, ROUGE, 20], _ou(a)]
	if a.general != "":
		lignes.append(TV.armee_general % a.general)
	for r in a.regiments:
		var nom: String = str(Regles.type_de(str(r.type)).get("nom", r.type))
		lignes.append(TV.regiment % [nom, Interface.nombre(r.hommes)])
	return lignes
