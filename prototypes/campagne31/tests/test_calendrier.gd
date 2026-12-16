extends "res://tests/cas.gd"

# Premier exemple de test rapide : le calendrier de la campagne 1607
# (douze mois de trente jours, départ en mars 1607).

const Calendrier = preload("res://calendrier.gd")

func test_premier_jour() -> void:
	egal(Calendrier.date(0.0), "1er mars 1607", "Jour 0 :")

func test_jours_du_mois() -> void:
	egal(Calendrier.date(1.0), "2 mars 1607", "Jour 1 :")
	egal(Calendrier.date(29.5), "30 mars 1607", "Jour 29,5 :")

func test_changement_de_mois_et_d_annee() -> void:
	egal(Calendrier.date(30.0), "1er avril 1607", "Jour 30 :")
	egal(Calendrier.date(300.0), "1er janvier 1608", "Jour 300 :")
	egal(Calendrier.date(659.0), "30 décembre 1608", "Jour 659 :")
