extends RefCounted

# Lecture de la partie guidée Québec 1608 pour le journal de Champlain (F6) et le
# bandeau « À faire » : l'étape, les chiffres et les décisions possibles, comme
# situation() de outils/depart.cjs (V250). Chaque décision porte la commande qui
# l'exécute ; seules celles que la règle accepte maintenant sont proposées.
# Lit l'état, ne l'écrit jamais.

const Quebec = preload("res://simulation/quebec.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Temps = preload("res://simulation/temps.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")
const T = preload("res://affichage/textes_quebec.gd").T

static func actif(monde) -> bool:
	return monde != null and Quebec.actif(monde)

# Refus que la règle opposerait maintenant à cet ordre ("" s'il passe).
static func refus(monde, joueur: String, type: String, donnees: Dictionary) -> String:
	var r = Registre.regle(type)
	if r == null:
		return "?"
	var v = r.refus(monde, Commande.creer(type, joueur, monde.tick, donnees))
	return str(v) if v != null else "?"

static func situation(monde, joueur: String) -> Dictionary:
	if not actif(monde):
		return {}
	var e := Quebec.etat(monde)
	var a := Quebec.champlain(monde)
	var villages := Quebec.villages(monde)
	var v := Colonisation.etablissement(monde, villages[0]) if not villages.is_empty() else {}
	var g := {"etape": mini(int(e.etape), Quebec.FIN_DU_GUIDE), "fin": int(e.fin) > 0, "jour": floorf(Temps.jour(monde)),
		"compagnons": Quebec.compagnons(monde), "chef": a, "habitants": roundi(float(v.get("pop", 0.0))),
		"nom": str(v.get("nom", "")), "grains": floori(float(v.get("grain", 0.0))), "famine": bool(v.get("famine", false)),
		"livre": int(e.liv) > 0, "convoi": int(e.cv) > 0, "glaces": int(e.gl) > 0, "partage": int(e.inn),
		"bilan": e.get("bilan", []), "actions": [], "attente": "", "conseil": "", "conseil_or": 0, "part": 0}
	var proposer := func(id: String, type: String, donnees: Dictionary, cout := 0) -> String:
		var r := refus(monde, joueur, type, donnees)
		if r == "":
			g.actions.append({"id": id, "nom": T["a_" + id], "cout": cout, "type": type, "donnees": donnees})
		return r
	g.conseil_or = Quebec.CADEAUX
	g.part = int(Quebec.PART)
	if g.fin:
		g.conseil = T.fin
	elif a == "":
		g.conseil = T.sans_champlain
	elif g.partage == 1:
		g.conseil = T.c_innus % int(Quebec.PART)
		proposer.call("don", "quebec_innus", {"donner": true})
		proposer.call("refus", "quebec_innus", {"donner": false})
	elif g.etape == 0:
		g.conseil = T.c_choisir
		proposer.call("choisir", "quebec_choisir", {})
	elif g.etape == 1:
		if Quebec.en_route(monde):
			g.conseil = T.c_marche
			g.attente = T.marche_cours
		elif Quebec.km_de_beaupre(monde) > Quebec.ARRIVEE_KM:
			g.conseil = T.c_beaupre % Colonisation.Regles.POSTE.or
			var b := Quebec.beaupre()
			g.attente = proposer.call("marcher", "marcher", {"armee": a, "x": b[0], "y": b[1]})
		else:
			var r: String = proposer.call("fonder", "quebec_fonder", {}, Colonisation.Regles.POSTE.or)
			g.conseil = r if r != "" else T.c_fonder % Colonisation.Regles.POSTE.pop
	elif g.etape == 2:
		var d := {"vers": Quebec.QUEBEC, "mission": "secours", "escorte": false}
		var devis: Dictionary = monde.DOMAINES["commerce"].devis_atlantique(monde, Quebec.CAMP, d)
		var r: String = proposer.call("convoi", "commerce_affreter", d, int(devis.get("or", 0)))
		g.conseil = r if r != "" else T.c_convoi
	elif g.etape == 3:
		var r: String = proposer.call("offrir", "nations_traite", {"nation": "inn", "clause": "cadeaux", "or": Quebec.CADEAUX}, Quebec.CADEAUX)
		g.conseil = T.c_traite % Quebec.CADEAUX if r == "" else r
	else:
		if Quebec.en_route(monde):
			g.conseil = T.c_marche
			g.attente = T.marche_cours
		elif not Quebec.a_quebec(monde):
			g.conseil = T.c_rentrer
			g.attente = proposer.call("rentrer", "marcher", {"armee": a, "vers": Quebec.QUEBEC})
		else:
			g.conseil = T.c_hiver
			g.attente = T.printemps_attente
			if not villages.is_empty():
				proposer.call("secours", "livrer_vivres", {"etablissement": villages[0]},
					Colonisation.Regles.cout_vivres(float(v.pop)))
	return g

# Ligne « À faire » de l'étape en cours, "" hors du guide ou une fois l'hiver passé.
static func a_faire(monde) -> String:
	if not actif(monde) or int(Quebec.etat(monde).fin) > 0:
		return ""
	var p := mini(int(Quebec.etat(monde).etape), 4)
	return T.a_faire % [p + 1, T.etapes[p]]
