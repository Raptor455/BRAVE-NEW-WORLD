extends RefCounted

# Trésor à 90 jours, comme le Conseil de l'ancien jeu (conseil.gd, trajectoire) :
# l'or d'aujourd'hui, puis à 30, 60 et 90 jours si le solde courant est reconduit.
# Compagnie : la solde de chaque semaine. Couronne : le solde du mois (Economie.budget).
# Rien n'est écrit dans l'état.

const Economie = preload("res://simulation/economie.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/compagnie_regles.gd")
const JOURS := [0, 30, 60, 90]

# {points: [or à J, J+30, J+60, J+90], par_mois, sous_zero (jour où la caisse passe
# sous zéro, -1 sinon)} ; vide si le camp n'a pas de caisse.
static func prevision(monde, camp: String, compagnie: bool) -> Dictionary:
	if monde == null or camp == "":
		return {}
	var tresor := Economie.caisse(monde, camp)
	if compagnie:
		var v := Compagnie.vue_compagnie(monde, camp)
		if v.is_empty():
			return {}
		return paies(tresor, float(v.solde), int(v.paie))
	if Economie.puissance(camp):
		return trajectoire(tresor, float(Economie.budget(monde, camp).solde) / 30.0)
	return {}

# Règle de la compagnie : la solde part en entier chaque semaine, à partir du jour
# « prochaine » ; une paie que la caisse ne couvre pas manque et la caisse reste telle
# quelle (Economie.payer). « sous_zero » = jour de la première paie manquée.
static func paies(tresor: float, solde: float, prochaine: int) -> Dictionary:
	var points := []
	var manque := -1
	var c := tresor
	var jour := prochaine
	for j in JOURS:
		while jour <= j:
			if c >= solde:
				c -= solde
			elif manque < 0:
				manque = jour
			jour += Regles.JOURS_PAIE
		points.append(roundf(c))
	return {"points": points, "par_mois": roundf(-solde * 30.0 / Regles.JOURS_PAIE), "sous_zero": manque, "compagnie": true}

# Règle pure : la trajectoire d'un trésor qui gagne (ou perd) « par_jour » chaque jour.
static func trajectoire(tresor: float, par_jour: float) -> Dictionary:
	var points := []
	for j in JOURS:
		points.append(roundf(tresor + par_jour * j))
	var sous_zero := -1
	if tresor < 0.0:
		sous_zero = 0
	elif par_jour < 0.0:
		sous_zero = maxi(0, floori(tresor / -par_jour))
	return {"points": points, "par_mois": roundf(par_jour * 30.0), "sous_zero": sous_zero}

const TC = preload("res://affichage/textes_caisse.gd").T

# Phrase sous la courbe : combien de temps la caisse tient.
static func verdict(p: Dictionary) -> String:
	if p.get("compagnie", false):
		return TC.paie_manque % p.sous_zero if p.sous_zero >= 0 else TC.tient
	if p.sous_zero == 0:
		return TC.vide
	if p.sous_zero > 0 and p.sous_zero <= 90:
		return TC.sous_zero % p.sous_zero
	return TC.tient
