extends "res://tests/cas.gd"

# Chaîne de commandement : seconds, corps, garde, détacher, rejoindre, promouvoir,
# céder un régiment, réunir deux armées (simulation/etat_major.gd, commande etat_major).

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Generaux = preload("res://simulation/generaux.gd")
const EtatMajor = preload("res://simulation/etat_major.gd")
const Economie = preload("res://simulation/economie.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Marche = preload("res://simulation/marche.gd")
const Temps = preload("res://simulation/temps.gd")

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

func _ordre(p: Partie, donnees: Dictionary, joueur := "ia:fra", type := "etat_major") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _corps(p: Partie, id: String) -> Array:
	var r := []
	for c in EtatMajor.corps(Troupes.armee(p.monde, id)):
		r.append(c["regiments"].size())
	return r

func test_nommer_un_second_et_repartir() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var or_avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, {"armee": sully, "acte": "second", "general": ""}), "", "Recruter un second :")
	egal(Economie.caisse(p.monde, "fra"), or_avant - 70.0, "70 or :")
	var a := Troupes.armee(p.monde, sully)
	egal(a["seconds"].size(), 1, "Un second :")
	egal(Generaux.general(p.monde, a["seconds"][0])["nom"], "Bassompierre", "Le premier officier libre :")
	egal(_corps(p, sully), [4, 4], "Corps équilibrés :")
	egal(_ordre(p, {"armee": sully, "acte": "repartir", "mode": "chef"}), "", "")
	egal(_corps(p, sully), [8, 0], "Tout au chef :")
	egal(_ordre(p, {"armee": sully, "acte": "corps", "regiment": 2, "corps": 1}), "", "")
	egal(_corps(p, sully), [7, 1], "Un régiment au Ier corps :")
	egal(_ordre(p, {"armee": sully, "acte": "garde", "regiment": 2}), "La garde sert auprès du chef", "")
	egal(_ordre(p, {"armee": sully, "acte": "garde", "regiment": -1}), "", "Choisir la garde :")
	egal((a["regiments"] as Array).filter(func(u): return u.get("garde", false)).size(), 1, "Une seule garde :")
	egal(_ordre(p, {"armee": sully, "acte": "liberer", "corps": 1}), "", "Libérer :")
	egal(_corps(p, sully), [8], "Le corps revient au chef :")
	egal(Generaux.libres(p.monde, "fra", "paris").size(), 1, "Il attend à Paris :")
	egal(_ordre(p, {"armee": sully, "acte": "second", "general": Generaux.libres(p.monde, "fra", "paris")[0]}), "",
		"Le renommer, sans frais :")

func test_detacher_puis_rejoindre() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	_ordre(p, {"armee": sully, "acte": "second", "general": ""})
	var vivres := Ravitaillement.vivres(p.monde, sully)
	var ids := Troupes.armees(p.monde).keys()
	egal(_ordre(p, {"armee": sully, "acte": "detacher", "corps": 1}), "", "Détacher :")
	var d := ""
	for id in Troupes.armees(p.monde):
		if not id in ids:
			d = id
	var b := Troupes.armee(p.monde, d)
	egal(b["general"], "Bassompierre", "Le second commande le détachement :")
	egal(b["regiments"].size(), 4, "Son corps part avec lui :")
	egal(b["detache_de"], sully, "Lien avec l'armée mère :")
	egal(Marche.lieu(p.monde, d), "paris", "Même place :")
	verifier(absf(Ravitaillement.vivres(p.monde, sully) + Ravitaillement.vivres(p.monde, d) - vivres) < 30.0,
		"Vivres partagés, pas recréés")
	egal(_ordre(p, {"armee": d, "acte": "rejoindre"}), "", "Rejoindre :")
	verifier(Troupes.armee(p.monde, d).is_empty(), "Le détachement disparaît")
	egal(_corps(p, sully), [4, 4], "Il reprend son corps :")

func test_promesse_tenue_et_reunion() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	_ordre(p, {"armee": sully, "acte": "second", "general": ""})
	egal(_ordre(p, {"armee": sully, "acte": "promettre", "corps": 1}), "", "Promettre :")
	egal(_ordre(p, {"armee": sully, "acte": "promettre", "corps": 1}), "Promesse déjà faite", "")
	var ids := Troupes.armees(p.monde).keys()
	var moral := Troupes.moral(p.monde, sully)
	egal(_ordre(p, {"armee": sully, "acte": "promouvoir", "corps": 1}), "", "Promouvoir :")
	var d := ""
	for id in Troupes.armees(p.monde):
		if not id in ids:
			d = id
	var g := Generaux.chef_de(p.monde, d)
	verifier(g["promu"] and int(g["promesse"]) == -1, "Promu, promesse tenue")
	verifier(not Troupes.armee(p.monde, d).has("detache_de"), "Armée indépendante")
	verifier(Troupes.moral(p.monde, d) >= moral + 3.0, "Promesse tenue : +4 de moral")
	# céder un régiment, puis réunir : Bassompierre redevient second de Sully
	egal(_ordre(p, {"armee": sully, "acte": "ceder", "vers": d, "regiment": 0}), "", "Céder :")
	egal(Troupes.armee(p.monde, d)["regiments"].size(), 5, "")
	egal(_ordre(p, {"armee": sully, "acte": "reunir", "vers": d}), "", "Réunir :")
	verifier(Troupes.armee(p.monde, d).is_empty(), "L'autre armée est fondue")
	egal(_corps(p, sully), [3, 5], "Son armée devient le Ier corps :")

func test_refus() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	egal(_ordre(p, {"armee": sully, "acte": "second", "general": ""}, "ia:esp"), "Cette armée n'est pas la vôtre", "")
	egal(_ordre(p, {"armee": sully, "acte": "detacher", "corps": 1}), "Corps inconnu", "")
	egal(_ordre(p, {"armee": sully, "acte": "reunir", "vers": _armee_de(p, "Lesdiguières")}),
		"Les deux armées doivent être à l'arrêt, à moins de 6 km", "")
	egal(_ordre(p, {"armee": sully, "vers": "rouen"}, "ia:fra", "marcher"), "", "En route :")
	egal(_ordre(p, {"armee": sully, "acte": "second", "general": ""}),
		"Organisation suspendue pendant la marche, le siège ou une mutinerie", "")

func test_grandes_armees_de_l_ordinateur() -> void:
	var p := Partie.new(1)
	p.jouer(11 * Temps.PAS_PAR_JOUR)
	var spinola := Troupes.armee(p.monde, _armee_de(p, "Ambrogio Spinola"))
	egal(spinola["seconds"].size(), 1, "Spinola (16 régiments) reçoit un second :")
	egal((spinola["regiments"] as Array).filter(func(u): return u.get("garde", false)).size(), 1, "et une garde :")
	verifier(not Troupes.armee(p.monde, _armee_de(p, "Sully")).has("seconds"), "Pas Sully (8 régiments)")
