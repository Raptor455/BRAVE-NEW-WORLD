extends RefCounted

# Lecture des greniers du royaume (touche X), comme greniers.gd et la page
# « vivres » de la V250 : jours de grains de chaque marché à la clôture, classés
# en pénurie, fragile (moins de 30 jours) ou bon ; vivres des armées en campagne.
# Ne modifie rien.

const G = preload("res://affichage/ecrans/lecture_gouvernement.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")

const SEUIL := 30
const PENURIE := Color("ff947a")
const FRAGILE := Color("ffcd7f")
const BON := Color("a4e3bf")
# Tranches de l'histogramme : [borne haute exclue, libellé].
const TRANCHES := [[1, "0"], [15, "< 15"], [30, "15-30"], [60, "30-60"], [1 << 30, "≥ 60"]]

static func etat_de(v: Dictionary) -> String:
	if float(v.manque[0]) > 0.0:
		return "penurie"
	return "fragile" if int(v.jours) < SEUIL else "bon"

static func couleur(v: Dictionary) -> Color:
	return {"penurie": PENURIE, "fragile": FRAGILE, "bon": BON}[etat_de(v)]

# Marchés de la couronne p, du plus menacé au mieux pourvu : lecture_gouvernement.villes
# augmentée de « etat ».
static func marches(monde, p: String) -> Array:
	if monde == null or p == "" or not G.domaine_present(monde):
		return []
	var liste := G.villes(monde, p)
	for v in liste:
		v["etat"] = etat_de(v)
	return liste

# {marches, sous_seuil, penuries, tranches: [n par tranche]}.
static func bilan(liste: Array) -> Dictionary:
	var b := {"marches": liste.size(), "sous_seuil": 0, "penuries": 0, "tranches": []}
	b.tranches.resize(TRANCHES.size())
	b.tranches.fill(0)
	for v in liste:
		if v.etat != "bon":
			b.sous_seuil += 1
		if v.etat == "penurie":
			b.penuries += 1
		for i in TRANCHES.size():
			if int(v.jours) < TRANCHES[i][0]:
				b.tranches[i] += 1
				break
	return b

# Armées de campagne du camp p : [{id, nom, jours, affamee, bagages}], les plus courtes d'abord.
static func armees(monde, p: String) -> Array:
	var liste := []
	if monde == null:
		return liste
	for id in Troupes.armees(monde):
		var a: Dictionary = Troupes.armee(monde, id)
		if a.get("camp", "") != p or a.get("place", false):
			continue
		liste.append({"id": id, "nom": String(a.get("nom", id)), "jours": Ravitaillement.jours(monde, id),
			"affamee": Ravitaillement.affamee(monde, id), "bagages": Ravitaillement.bagages(monde, id)})
	liste.sort_custom(func(a, b): return [a.jours, a.nom] < [b.jours, b.nom])
	return liste
