extends "res://tests/cas.gd"

# Service des régiments et des armées : livret, expérience, exercice, citation,
# réserve et renforts délégués, doctrines, missions de service, congés
# (simulation/service.gd, commande service).

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Service = preload("res://simulation/service.gd")
const Economie = preload("res://simulation/economie.gd")
const Marche = preload("res://simulation/marche.gd")

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

func _ordre(p: Partie, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer("service", "ia:fra", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_livrets_ouverts_au_depart() -> void:
	var p := Partie.new(1)
	verifier(not Troupes.armee(p.monde, _armee_de(p, "Sully"))["regiments"][0].has("livret"), "Pas de livret pour l'ordinateur :")
	Service.relever(p.monde, func(_c): return true)
	var a := Troupes.armee(p.monde, _armee_de(p, "Sully"))
	var u: Dictionary = a["regiments"][0]
	verifier(u.has("livret"), "Chaque régiment a son livret :")
	egal(u["livret"]["commandant"], a["nom"], "Sous les ordres de son armée :")
	verifier(String(u["livret"]["journal"][0]).ends_with("Au registre de " + a["nom"]), "Première ligne du journal :")
	egal(Service.chevrons({"xp": 1}), 0, "")
	egal(Service.chevrons({"xp": 6}), 2, "Chevrons à 2, 6 et 12 XP :")

func test_exercer_citer_et_bataille() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	var or_avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, {"armee": sully, "acte": "exercer", "regiment": 0}), "", "Exercer à Paris :")
	egal(Economie.caisse(p.monde, "fra"), or_avant - 15.0, "15 or :")
	egal(float(a["regiments"][0]["xp"]), 1.0, "+1 XP :")
	egal(Marche.fatigue(p.monde, sully), 5.0, "+5 de fatigue :")
	verifier(_ordre(p, {"armee": sully, "acte": "exercer", "regiment": 0}) != "", "Une fois par mois :")
	egal(_ordre(p, {"armee": sully, "acte": "citer", "regiment": 0}), Service.TEXTES["citation"], "Pas de citation sans victoire :")
	Service.apres_bataille(p.monde, [sully], [])
	var u: Dictionary = a["regiments"][0]
	egal(float(u["xp"]), 3.0, "+2 XP au vainqueur :")
	egal([u["batailles"], u["victoires"]], [1, 1], "Bataille et victoire comptées :")
	verifier(String(u["livret"]["journal"][0]).contains("chevron"), "Le chevron gagné est noté :")
	var moral: float = a["moral"]
	egal(_ordre(p, {"armee": sully, "acte": "citer", "regiment": 0}), "", "Citer à l'ordre :")
	egal(a["moral"], minf(100.0, moral + 4.0), "+4 de moral :")
	verifier(_ordre(p, {"armee": sully, "acte": "citer", "regiment": 0}) != "", "Une seule citation :")

func test_repli_garde_le_livret() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	a["regiments"][0]["xp"] = 7.0
	Service.relever(p.monde, func(_c): return true)
	Troupes.apres_bataille(p.monde, [], [sully])
	a = Troupes.armee(p.monde, sully)
	egal(float(a["regiments"][0]["xp"]), 8.0, "L'expérience survit au repli :")
	verifier(a["regiments"][0].has("livret"), "Le livret aussi :")

func test_reserve_et_renforts_delegues() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	for i in 5:
		egal(_ordre(p, {"armee": sully, "acte": "mobiliser"}), "", "Mobiliser 100 hommes :")
	egal(_ordre(p, {"armee": sully, "acte": "mobiliser"}), Service.TEXTES["plafond"] % 500, "Plafond de 500 avant 1660 :")
	egal(Service.politique(p.monde, "fra")["reserve"], 500, "")
	egal(_ordre(p, {"armee": sully, "acte": "premiere"}), Service.TEXTES["premiere"], "Priorité sans délégation :")
	egal(_ordre(p, {"armee": sully, "acte": "deleguer"}), "", "Déléguer :")
	var plein := float(a["regiments"][1]["hommes"])
	a["regiments"][0]["hommes"] = plein - 300.0
	a["regiments"][1]["hommes"] = plein - 50.0
	egal(_ordre(p, {"armee": sully, "acte": "prioriser", "regiment": 1}), "", "Prioriser le second régiment :")
	Service.mensuel(p.monde, func(_c): return true)
	egal(float(a["regiments"][1]["hommes"]), plein, "Le prioritaire d'abord :")
	egal(float(a["regiments"][0]["hommes"]), plein - 250.0, "Puis 50 autres, 100 au plus par mois :")
	egal(Service.politique(p.monde, "fra")["reserve"], 400, "Pris dans la réserve :")

func test_doctrine_mission_et_conges() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	egal(_ordre(p, {"armee": sully, "acte": "doctrine", "valeur": "elan"}), "", "Adopter l'élan :")
	egal(Service.modificateurs(p.monde, "fra", "infanterie", false, false), {"a": 1.05, "d": 0.97, "m": 1.0}, "Attaque +5 %, défense −3 % :")
	egal(_ordre(p, {"armee": sully, "acte": "doctrine", "valeur": "pays"}), Service.TEXTES["doctrine"], "Une réforme par mois :")
	egal(Service.doctrines_de("sue"), ["elan", "ligne", "libre"], "Pas de tradition pour tous :")
	egal(_ordre(p, {"armee": sully, "acte": "mission", "valeur": "repos"}), "", "Organiser le repos :")
	egal(a["service"], "repos", "")
	egal(_ordre(p, {"armee": sully, "acte": "mission", "valeur": "repos"}), Service.TEXTES["mission"], "Déjà en vigueur :")
	Marche.armee(p.monde, sully)["fatigue"] = 30.0
	Service.mensuel(p.monde, func(_c): return true)
	egal(Marche.fatigue(p.monde, sully), 24.0, "−6 de fatigue au repos :")
	var or_avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, {"armee": sully, "acte": "conges"}), "", "Congés :")
	egal(Marche.fatigue(p.monde, sully), 12.0, "−12 de fatigue :")
	egal(Economie.caisse(p.monde, "fra"), or_avant - 20.0, "20 or :")
	egal(_ordre(p, {"armee": sully, "acte": "conges"}), Service.TEXTES["conges"], "Une fois par mois :")
	egal(_ordre(p, {"armee": sully, "acte": "mission", "valeur": "direct"}), "", "Révoquer :")
	verifier(not a.has("service"), "Retour aux ordres directs :")

func test_pas_de_base_dans_une_ville_assiegee() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	p.monde.etat["sieges"]["places"]["paris"] = {"camp": "esp"}
	egal(_ordre(p, {"armee": sully, "acte": "exercer", "regiment": 0}), Service.TEXTES["base"], "Paris assiégée :")
	egal(_ordre(p, {"armee": sully, "acte": "mobiliser"}), Service.TEXTES["base"], "")
