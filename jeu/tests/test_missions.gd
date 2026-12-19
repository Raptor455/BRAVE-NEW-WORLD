extends "res://tests/cas.gd"

# Missions confiées aux généraux, jouées en partie (simulation/missions.gd) :
# le général choisit sa cible dans la région et s'y rend ; un ordre à la main
# reprend le commandement.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Missions = preload("res://simulation/missions.gd")
const Temps = preload("res://simulation/temps.gd")

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

func _ordre(p: Partie, type: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, "ia:fra", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_regions() -> void:
	egal(Missions.region_de("rouen"), "Normandie", "Rouen :")
	egal(Missions.region_de("paris"), "Île-de-France", "Paris :")
	verifier(Missions.regions().size() >= 90, "Régions de lieux.json")

func test_defendre_la_normandie() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	egal(_ordre(p, "confier_mission", {"armee": sully, "action": "defendre", "region": "Normandie"}), "", "Confier :")
	p.jouer(Temps.PAS_PAR_JOUR)
	var m := Missions.mission(p.monde, sully)
	egal(Missions.region_de(m.cible), "Normandie", "Cible en Normandie :")
	egal(m.etat, "En marche", "")
	egal(Marche.destination(p.monde, sully), m.cible, "Il y marche :")
	# une halte à la main reprend le commandement
	egal(_ordre(p, "halte", {"armee": sully}), "", "Halte :")
	verifier(Missions.mission(p.monde, sully).is_empty(), "La mission prend fin")
