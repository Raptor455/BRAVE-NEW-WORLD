extends "res://tests/cas.gd"

# Exploration (simulation/exploration.gd, bloc 124) : les armées, flottes et
# lieux tenus découvrent autour d'eux à l'ouest de 25° O, et seulement là ;
# la sauvegarde garde ce qui a été reconnu.

const Partie = preload("res://simulation/partie.gd")
const Exploration = preload("res://simulation/exploration.gd")
const Carte = preload("res://simulation/carte.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func test_disque_a_l_ouest_seulement() -> void:
	var p := Partie.new(3)
	var quebec: Array = Carte.km(-71.2, 46.8)
	var n := Exploration.decouvrir(p.monde, "fra", quebec[0], quebec[1], 25.0)
	verifier(n >= 4 and n <= 8, "Un disque de 25 km couvre quelques cases de 20 km, obtenu %d" % n)
	egal(Exploration.decouvrir(p.monde, "fra", quebec[0], quebec[1], 25.0), 0, "Rien de neuf au même endroit :")
	verifier(Exploration.connue(p.monde, "fra", quebec[0], quebec[1]), "Québec reconnu par la France")
	verifier(not Exploration.connue(p.monde, "ang", quebec[0], quebec[1]), "Chaque camp a sa propre carte")
	var paris: Array = Carte.km(2.35, 48.86)
	egal(Exploration.decouvrir(p.monde, "fra", paris[0], paris[1], 25.0), 0, "L'Europe n'est pas notée :")

func test_les_lieux_tenus_decouvrent_au_trentieme_jour() -> void:
	var p := Partie.new(3)
	var mexico := Carte.lieu("mexico")
	while p.monde.DOMAINES["temps"].jour(p.monde) < 30.0:
		p.pas()
	verifier(Exploration.connue(p.monde, "esp", mexico.x, mexico.y), "Les abords de Mexico, tenue par l'Espagne")
	verifier(not Exploration.connue(p.monde, "fra", mexico.x, mexico.y), "La France ne connaît pas Mexico")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Refus au rechargement :")
	egal(Exploration.cases(r.partie.monde, "esp"), Exploration.cases(p.monde, "esp"), "Cases après rechargement :")

func test_sauvegarde_d_avant_l_exploration() -> void:
	var p := Partie.new(3)
	p.monde.etat.erase("exploration")
	egal(Exploration.cases(p.monde, "fra"), {}, "Rien de reconnu :")
	var quebec: Array = Carte.km(-71.2, 46.8)
	verifier(Exploration.decouvrir(p.monde, "fra", quebec[0], quebec[1], 25.0) > 0, "La reconnaissance reprend")
