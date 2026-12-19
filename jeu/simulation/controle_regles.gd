extends RefCounted

# Règles pures du contrôle des provinces (V190 à V250) : réseau des lieux d'un pays,
# présence des armées alentour, usure des provinces au front, pertes fiscales.
# Les règles d'un site (garnison, durée, prise, réserve, amélioration) et la phase
# d'une province sont dans sieges_regles.gd. Le domaine branché est controle.gd.
# Preuve : jeu/tests/references/controle.json (outils/regles/controle.cjs fait tourner
# le moteur européen de l'ancien jeu, jeu/outils/europe240.cjs, tel quel).

const RAYON_INFLUENCE := 16.0   # km autour d'une armée de 100 hommes ou plus
const APPUI_FORT := 50          # hommes d'un fort voisin relié (trois liaisons au plus)
const APPUI_PAR_POINT := 10
const PRIX_SECOURS := 15
const STABILITE_SEUIL := 75
const POPULATION_SEUIL := 90
const POPULATION_MIN := 40

# Points de présence d'une armée : 1 dès 100 hommes, 2 dès 1 000, 3 dès 3 000.
static func points_armee(hommes: float) -> int:
	if hommes < 100.0:
		return 0
	return 3 if hommes >= 3000.0 else 2 if hommes >= 1000.0 else 1

# Réseau d'un pays. sites : [{id, chef (ville de campagne), fort}] dans l'ordre du catalogue ;
# voisins : id -> [ids] (liaisons du même pays) ; fermes : id -> vrai si le lieu est
# occupé ou assiégé. Les lignes partent des villes de campagne ouvertes.
# Rend id -> {relie, ligne (ids depuis la source), priorite (lieux regagnés si on le
# rouvre), impact (lieux perdus s'il ferme ; un parcours par lieu, donc seulement pour les
# lieux de la liste mesurer, tous si null), front (fermé ou voisin d'un fermé), appui
# (nom de l'id du fort voisin relié, "" sinon), rempart (ids jusqu'à ce fort)}.
static func reseau(sites: Array, voisins: Dictionary, fermes: Dictionary, mesurer = null) -> Dictionary:
	var lignes := _parcourir(sites, voisins, fermes, "")
	var forts := {}
	for s in sites:
		if s["fort"]:
			forts[s["id"]] = true
	var infos := {}
	for n in sites:
		var id: String = n["id"]
		var ligne: Array = lignes.get(id, [])
		var relie := not ligne.is_empty()
		var priorite := 0
		var impact := 0
		var vs: Array = voisins.get(id, [])
		if mesurer != null and not id in mesurer:
			pass
		elif fermes.get(id, false):
			priorite = maxi(0, _parcourir(sites, voisins, fermes, id).size() - lignes.size() - 1)
		elif relie and vs.size() > 1:
			impact = maxi(0, lignes.size() - _parcourir(sites, voisins, fermes, id).size() - 1)
		var appui := ""
		var rempart := []
		if n["fort"] and relie:
			var vus := {id: true}
			var file := [[id, []]]
			var k := 0
			while k < file.size():
				var u: String = file[k][0]
				var chemin: Array = file[k][1]
				k += 1
				if u != id and forts.has(u):
					appui = u
					rempart = chemin
					break
				if chemin.size() < 3:
					for v in voisins.get(u, []):
						if not vus.has(v) and lignes.has(v):
							vus[v] = true
							file.append([v, chemin + [v]])
		var front: bool = fermes.get(id, false)
		for v in vs:
			front = front or fermes.get(v, false)
		infos[id] = {"relie": relie, "ligne": ligne, "priorite": priorite, "impact": impact,
			"front": front, "appui": appui, "rempart": rempart}
	return infos

# Parcours en largeur depuis les villes de campagne ouvertes ; « change » inverse
# l'état d'un lieu (pour mesurer ce qu'il gagne ou fait perdre).
static func _parcourir(sites: Array, voisins: Dictionary, fermes: Dictionary, change: String) -> Dictionary:
	var ouvert := func(id: String) -> bool:
		return fermes.get(id, false) if id == change else not fermes.get(id, false)
	var file := []
	var lignes := {}
	for n in sites:
		if n["chef"] and ouvert.call(n["id"]):
			file.append(n["id"])
			lignes[n["id"]] = [n["id"]]
	var k := 0
	while k < file.size():
		var id: String = file[k]
		k += 1
		for v in voisins.get(id, []):
			if ouvert.call(v) and not lignes.has(v):
				lignes[v] = lignes[id] + [v]
				file.append(v)
	return lignes

# Appui d'un site tenu par son souverain : 50 hommes si un fort voisin est relié par
# des lieux ouverts, plus 10 par point de présence amie (trois au plus).
static func appui(fort_relie: bool, points: int, tenu_par_le_souverain: bool) -> int:
	return (APPUI_FORT if fort_relie else 0) + \
		(mini(3, maxi(0, points)) * APPUI_PAR_POINT if tenu_par_le_souverain else 0)

# Perte fiscale par mois d'un site secondaire occupé.
static func perte_site(genre: String) -> int:
	return 3 if genre == "fort" else 2 if genre == "pont" else 1

# Une province au front : l'état {stabilite, population, jours_front, accalmie, secours}
# un jour de plus. conteste : un site occupé ou assiégé ; surcout : 1 occupée, 2 conquise ;
# points : présence amie moins ennemie sur ses sites ; jour : jour de la partie.
static func jour_de_front(q: Dictionary, conteste: bool, surcout: int, points: int, jour: int) -> Dictionary:
	var r := q.duplicate()
	if conteste:
		r["jours_front"] = int(r["jours_front"]) + 1
		r["accalmie"] = 0
		var intensite := 1 + surcout
		r["stabilite"] = maxi(0, int(r["stabilite"]) - maxi(0, intensite - signi(points) - (1 if r["secours"] else 0)))
		if int(r["jours_front"]) % 5 == 0 and not r["secours"]:
			r["population"] = maxi(POPULATION_MIN, int(r["population"]) - intensite)
	else:
		if int(r["jours_front"]) > 0:
			r["accalmie"] = int(r["accalmie"]) + 1
			if r["accalmie"] >= 7:
				r["jours_front"] = 0
				r["accalmie"] = 0
		r["stabilite"] = mini(100, int(r["stabilite"]) + (2 if r["secours"] else 1))
		if r["secours"] or jour % 3 == 0:
			r["population"] = mini(100, int(r["population"]) + 1)
	if r["secours"]:
		r["secours"] = int(r["secours"]) - 1
	return r

static func front_initial() -> Dictionary:
	return {"stabilite": 100, "population": 100, "jours_front": 0, "accalmie": 0, "secours": 0}

# Troubles d'une province disputée : un point sous 75 de stabilité, un sous 90 de population.
static func trouble(q: Dictionary, conteste: bool) -> int:
	if not conteste:
		return 0
	return int(int(q["stabilite"]) < STABILITE_SEUIL) + int(int(q["population"]) < POPULATION_SEUIL)

# Secours possibles : une fois à la fois, si la province a souffert.
static func secours_possible(q: Dictionary) -> bool:
	return not q["secours"] and (int(q["stabilite"]) < 100 or int(q["population"]) < 100)

static func secourir(q: Dictionary) -> Dictionary:
	var r := q.duplicate()
	r["stabilite"] = mini(100, int(q["stabilite"]) + 12)
	r["population"] = mini(100, int(q["population"]) + 4)
	r["secours"] = 30
	return r

# Pertes cumulées jour après jour (or par mois), prélevées par pièces entières dans
# la limite du trésor. Rend {paye, dette}.
static func prelevement(dette: int, perte_du_jour: int, tresor: float) -> Dictionary:
	var total := dette + perte_du_jour
	var du := total / 30
	return {"paye": mini(du, maxi(0, floori(tresor))), "dette": total % 30}
