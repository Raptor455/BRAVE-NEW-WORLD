extends "res://tests/cas.gd"

# Barre et touches de la V250 (fil T1) : rang sous l'écu, case du Conseil,
# « Contrats · C » en capitaine, barre de la flotte, « Préparer la marche vers… »,
# date de la pause prévue et repère de prévision.

const R = preload("res://affichage/raccourcis.gd")
const Interface = preload("res://affichage/interface.gd")
const Panneau = preload("res://affichage/panneau_armees.gd")
const Prevision = preload("res://affichage/calques/86_prevision.gd")
const Pilote = preload("res://affichage/pilote.gd")
const Temps = preload("res://simulation/temps.gd")
const Marche = preload("res://simulation/marche.gd")
const Lecture = preload("res://affichage/lecture.gd")

func test_rang_sous_l_ecu() -> void:
	egal(Interface.rang_du_camp(""), "CAPITAINE", "Capitaine :")
	egal(Interface.rang_du_camp("fra"), "ROYAUME", "France :")
	egal(Interface.rang_du_camp("hol"), "RÉPUBLIQUE", "Provinces-Unies :")

func test_case_du_conseil() -> void:
	var i := Interface.new()
	i._ready()
	i.montrer({"compagnie": {}, "tresor": {"or": 1200}, "nom_du_camp": "France", "date": "1er mai 1607",
		"pause": true, "vitesse": 1, "secondes_par_jour": 1.0, "mode": "couronne", "couronne": "fra"})
	egal(i.case_conseil.text, "CONSEIL · G", "Case en couronne :")
	egal(i.rang.text, "ROYAUME", "Rang :")
	verifier(not i.conseil.disabled, "La case du Conseil se clique")
	var vus := []
	i.action.connect(func(n): vus.append(n))
	i.conseil.pressed.emit()
	egal(vus, ["gouvernement"], "Clic sur la case :")
	i.changer_mode("compagnie")
	i.montrer({"compagnie": {}, "tresor": {}, "nom_du_camp": "", "date": "", "pause": true, "vitesse": 1,
		"secondes_par_jour": 1.0, "mode": "compagnie", "couronne": ""})
	egal(i.case_conseil.text, "MAISON · G", "Case en capitaine :")
	egal(i.rangees.compagnies.text, "Contrats · C", "C en capitaine :")
	egal(i.compte_boutons(), 11, "La barre garde ses 11 boutons :")
	i.free()

func test_contrats_et_compagnies() -> void:
	verifier(R.disponible("compagnies", "compagnie"), "C ouvre les contrats en capitaine")
	verifier(not R.disponible("compagnies", "couronne"), "Louer une compagnie en couronne : à venir")
	verifier(R.aide("compagnies", "couronne").contains("Compagnie louée"), "L'aide dit qui l'apporte")
	egal(R.libelle("compagnies", "couronne"), "Compagnies · C", "C en couronne :")

func test_barre_de_la_flotte() -> void:
	var p := Panneau.new()
	var cles := func(a): return p.ordres_directs(a).map(func(b): return b[0])
	p.etat = {"chantier": "brest"}
	egal(cles.call({"genre": "flotte", "marche": false, "ou": "Brest"}),
		["suivre", "escadres", "grand_large", "chantier", "pause"], "Flotte au port à chantier :")
	p.etat = {}
	egal(cles.call({"genre": "flotte", "marche": false, "ou": "Port-Royal"}),
		["suivre", "escadres", "grand_large", "pause"], "Port sans chantier :")
	egal(cles.call({"genre": "flotte", "marche": true, "ou": ""}),
		["suivre", "escadres", "grand_large", "halte", "pause"], "Flotte en route :")
	p.etat = {"capitale": "Paris"}
	egal(cles.call({"genre": "armee", "marche": false}), ["suivre", "revue", "capitale"], "Armée à l'arrêt :")
	egal(cles.call({"genre": "armee", "marche": true}), ["suivre", "revue", "halte", "forcee", "pause"], "Armée en marche :")
	p.free()

func test_prevision_le_long_du_trajet() -> void:
	var pi = Pilote.new(1607)
	pi.commencer("couronne", "fra", "normal")
	var monde = pi.partie.monde
	var id := ""
	for a in Lecture.armees_du_camp(monde, "fra"):
		if not a.place and pi.essayer("marcher", {"armee": a.id, "vers": "rouen"}) == "":
			id = a.id
			break
	verifier(id != "", "Une armée française marche vers Rouen")
	if id == "":
		return
	var depart := Prevision.position_le(monde, id, Temps.jour(monde))
	var fin := Prevision.position_le(monde, id, Temps.jour(monde) + 400.0)
	var milieu := Prevision.position_le(monde, id, Temps.jour(monde) + 1.0)
	verifier(depart != Vector2.INF and fin != Vector2.INF, "Repère trouvé")
	verifier(fin.distance_to(Lecture.lieu("rouen").p) < 30.0, "Au-delà de l'arrivée, le repère est à Rouen")
	verifier(milieu.distance_to(depart) > 0.0, "Un jour plus tard, l'armée a avancé")

func test_decision_attendue() -> void:
	var i := Interface.new()
	i._ready()
	i._alerte(["tresor", "etats"])
	egal(i.rangees.couronne.text, "Décision · F8", "Rangée en alerte :")
	verifier(i.rangees.couronne.tooltip_text.contains("Trésor, États"), "L'aide nomme les onglets")
	i._alerte([])
	egal(i.rangees.couronne.text, "Couronne · F8", "Sans alerte :")
	i.free()
