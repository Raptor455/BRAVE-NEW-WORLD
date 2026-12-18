extends "res://affichage/ecrans/fenetre.gd"

# Écran Journal (bouton 4, U) : les nouvelles qui concernent le joueur, les plus
# récentes d'abord : solde et trésor, levées, sièges, batailles, contrats.

const TV = preload("res://affichage/textes.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func montrer_liste() -> void:
	titre.text = TV.journal_titre
	var nouvelles := Lecture.nouvelles(monde(), Lecture.camp_du_joueur(monde(), joueur(), mode()))
	if nouvelles.is_empty():
		ajouter(TV.journal_vide)
	for n in nouvelles:
		ajouter(TV.journal_ligne % [Temps.texte_date(n.jour), n.texte])
