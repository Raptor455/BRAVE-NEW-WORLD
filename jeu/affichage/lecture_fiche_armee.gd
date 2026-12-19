extends RefCounted

# Fiche d'une armée (chantier O1), reprise de la revue (jeu/revue.gd:217-245) et du
# volet de commandement (outils/commandement150.cjs) : fatigue, allures expliquées,
# halte, bagages, discipline, congés, convois depuis les dépôts ; puis l'allure de
# chaque régiment. Lecture seule : les refus sont ceux que la règle opposerait.

const Lecture = preload("res://affichage/lecture.gd")
const Marche = preload("res://simulation/marche.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Lignes = preload("res://simulation/lignes.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")
const DEPOTS_MONTRES := 1

# {id, fatigue, lente (au-dessus de 70), forcee, en_marche, bagages, mutinee, repos
# (fatigue perdue par jour de halte ici), base (km/j du plus lent), km_jour [par
# régiment], actions [{cle, type, donnees, refus, n?, actif?}]}, ou {} si inconnue.
static func fiche(monde, joueur: String, id: String) -> Dictionary:
	var a := Troupes.armee(monde, id)
	if a.is_empty():
		return {}
	var m := Marche.armee(monde, id)
	var genres: Array = a.regiments.map(func(r): return str(Regles.type_de(str(r.type)).get("genre", "infanterie")))
	var f := {"id": id, "fatigue": int(Marche.fatigue(monde, id)), "forcee": str(m.get("allure", "")) == "forcee",
		"en_marche": Marche.en_marche(monde, id), "bagages": Ravitaillement.bagages(monde, id),
		"mutinee": bool(a.get("mutinee", false)), "base": Marche.vitesse_de_base(genres),
		"km_jour": genres.map(func(g): return Marche.vitesse_de_base([g])), "actions": []}
	f["lente"] = f.fatigue > Marche.SEUIL_FATIGUE_LENTE
	var ici := Marche.lieu(monde, id)
	f["repos"] = Marche.REPOS.ville_amie if ici != "" and Troupes.maitre(monde, ici) == str(a.camp) else Marche.REPOS.campagne
	# Camp fortifié (marche_ordres.gd) : 6 pendant les travaux, 15 une fois prêt
	# (ordre de Marche._fatigue_du_jour).
	match str(m.get("camp", "")):
		"pret": f["repos"] = Marche.REPOS.camp
		"travaux":    # même ordre que la simulation : la ville amie passe avant les travaux
			if f.repos != Marche.REPOS.ville_amie:
				f["repos"] = Marche.REPOS.camp_travaux
	f["camp"] = str(m.get("camp", ""))
	f["camp_possible"] = preload("res://simulation/marche_ordres.gd").refus_camper(monde, joueur, id) == ""
	var x: Array = f.actions
	x.append(_ordre(monde, joueur, "normale", "marche_forcee", {"armee": id, "oui": false}, not f.forcee))
	x.append(_ordre(monde, joueur, "forcee", "marche_forcee", {"armee": id, "oui": true}, f.forcee))
	if f.en_marche:
		x.append(_ordre(monde, joueur, "halte", "halte", {"armee": id}))
	x.append(_ordre(monde, joueur, "laisser_bagages" if f.bagages else "prendre_bagages", "bagages",
		{"armee": id, "avec": not f.bagages}))
	if f.mutinee:
		var p := _ordre(monde, joueur, "prime", "verser_prime", {"armee": id})
		p["n"] = Troupes.cout_prime(monde, id)
		x.append(p)
		x.append(_ordre(monde, joueur, "exemple", "faire_un_exemple", {"armee": id}))
	else:
		x.append(_ordre(monde, joueur, "conges", "accorder_conges", {"armee": id}))
	# Compagnie louée (bloc 233) : la couronne en engage une ; la compagnie louée peut
	# devenir celle du joueur (« Incarner son capitaine », en deux clics).
	if bool(a.get("louee", false)):
		x.append(_ordre(monde, joueur, "passation", "incarner_capitaine", {"armee": id}))
	elif preload("res://simulation/diplomatie.gd").COURONNES.has(str(a.camp)) and not a.place:
		x.append(_ordre(monde, joueur, "louer", "louer_compagnie", {"armee": id}))
	for d in depots_proches(monde, str(a.camp), id):
		var c := _ordre(monde, joueur, "convoi", "lignes_convoi", {"lieu": d.lieu, "armee": id})
		c["n"] = [d.nom, d.vivres]
		x.append(c)
		var auto: bool = d.auto == id
		var o := _ordre(monde, joueur, "auto_non" if auto else "auto", "lignes_auto", {"lieu": d.lieu, "armee": "" if auto else id})
		o["n"] = d.nom
		x.append(o)
	return f

# Dépôts du camp, les plus proches de l'armée d'abord : [{lieu, nom, vivres, auto}].
static func depots_proches(monde, camp: String, id: String) -> Array:
	var p := Lecture.position_armee(monde, id)
	var r := []
	var depots: Dictionary = monde.etat.get("lignes", {}).get("depots", {})
	for l in depots:
		if str(depots[l].camp) == camp:
			r.append({"lieu": l, "nom": str(Lecture.lieu(l).get("nom", l)), "vivres": int(depots[l].vivres),
				"auto": str(depots[l].get("auto", "")), "d": p.distance_to(Lecture.lieu(l).get("p", p))})
	r.sort_custom(func(u, v): return u.d < v.d)
	return r.slice(0, DEPOTS_MONTRES)

static func _ordre(monde, joueur: String, cle: String, type: String, d: Dictionary, actif := false) -> Dictionary:
	var r = Registre.regle(type)
	var refus = "?" if r == null else r.refus(monde, Commande.creer(type, joueur, monde.tick, d))
	return {"cle": cle, "type": type, "donnees": d, "refus": "?" if refus == null else str(refus), "actif": actif}
