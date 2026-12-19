extends RefCounted

# Règles pures des troupes : régiments Pike & Shot aux effectifs de 1607, levées,
# moral, désertion, mutinerie. Cahier : docs/regles/troupes.md ; références :
# tests/references/troupes.json (outils/regles/troupes.cjs). Le branchement dans
# la partie (état, pas, commandes) est dans troupes.gd.
#
# Données en entrée, résultat en sortie, sans lire ni écrire l'état. Le moral va
# de 0 à 100 ; les hommes sont des réels (les pertes au jour le jour ne tombent pas juste).

const Donnees = preload("res://simulation/donnees.gd")

# Jours de levée selon le genre (bloc 002, TRAIN).
const JOURS_DE_LEVEE := {
	"infanterie": 20, "tirailleurs": 15, "cavalerie": 25, "cavalerie légère": 20, "artillerie": 45,
}

const MORAL_DE_BASE := 65.0
const MORAL_DESERTION := 35.0     # en dessous, des hommes désertent chaque jour
const MORAL_MUTINERIE := 20.0     # en dessous, sans solde ou sans pain, risque de mutinerie
const MORAL_FIN_MUTINERIE := 40.0 # au-dessus, la mutinerie s'éteint
const RISQUE_MUTINERIE := 0.08    # par jour
const PART_DISSOLUTION := 0.1     # un régiment sous 10 % de son effectif plein est dissous

const TEXTES := {
	"desertion": "%s : le moral est au plus bas, %d hommes ont déserté ces dix derniers jours.",
	"mutinerie": "Mutinerie dans %s ! Sans solde ni pain, les soldats refusent d'avancer. Payez une prime ou faites un exemple.",
	"fin_mutinerie": "%s : la mutinerie s'éteint d'elle-même.",
	"donativum": "%s : une prime de %d or apaise les mutins (moral +20).",
	"decimation": "%s : on fait un exemple, les meneurs sont passés par les armes devant la troupe. La peur rétablit l'ordre (−10 %% d'hommes, moral +15).",
	"dissoute": "%s s'est dissoute.",
	"conges_ville": "Les congés se donnent dans une ville amie",
	"conges_deja": "Des congés ont déjà été accordés ce mois-ci",
	"conges_inutiles": "L'armée est reposée",
	"or": "Pas assez d'or : %d or",
}


# ---- Types de troupe ----

static func effectifs() -> Dictionary:
	return Donnees.lire("effectifs")

# {nom, hommes, prix, genre, garnison, jours_de_levee}, ou {} si le type est inconnu.
# Troupes sans combat de la colonisation (bloc 120 de la V250) : levées dans un port,
# elles ne se battent pas ; surprises par l'ennemi, elles se dispersent.
const SANS_COMBAT := {
	"colons": {"nom": "Colons", "hommes": 200, "cout": 60, "genre": "civils"},
	"explorateurs": {"nom": "Explorateurs", "hommes": 40, "cout": 40, "genre": "civils"},
}

static func sans_combat(t: String) -> bool:
	return SANS_COMBAT.has(t)

static var _types := {}

static func type_de(t: String) -> Dictionary:
	var fiche = _types.get(t)
	if fiche != null:
		return fiche
	var u: Dictionary = effectifs()["unites"].get(t, SANS_COMBAT.get(t, {}))
	if u.is_empty():
		return {}
	# Les données sont figées : la fiche se calcule une fois par type, en lecture seule.
	fiche = {
		"nom": u["nom"], "hommes": int(u["hommes"]), "prix": int(u["cout"]), "genre": u["genre"],
		"garnison": bool(u.get("garnison", false)), "jours_de_levee": int(JOURS_DE_LEVEE.get(u["genre"], 0)),
	}
	fiche.make_read_only()
	_types[t] = fiche
	return fiche

# Un régiment tombé sous 10 % de son effectif plein est dissous.
static func garde(t: String, hommes: float) -> bool:
	return hommes >= float(type_de(t)["hommes"]) * PART_DISSOLUTION

# Plafond de régiments de campagne de l'ordinateur (moitié en plus en guerre) ; -1 = sans plafond.
static func plafond_ordinateur(puissance: String, en_guerre: bool) -> int:
	var p: int = int(effectifs()["plafond_regiments_ia"].get(puissance, 0))
	if p <= 0:
		return -1
	return int(round(p * (float(effectifs()["plafond_en_guerre"]) if en_guerre else 1.0)))

# ---- Levée en ville ----

# Un jour de file : {jours_restants, finie, levee}. Le régiment paraît le jour où la
# file tombe à zéro, si la ville est encore tenue ; sinon la levée est perdue.
static func avancer_levee(jours_restants: int, ville_tenue: bool) -> Dictionary:
	var reste := jours_restants - 1
	var finie := reste <= 0
	return {"jours_restants": maxi(reste, 0), "finie": finie, "levee": finie and ville_tenue}

# ---- Moral du jour ----

# s : {etoiles (-1 sans général), traits (du général), fatigue, camp, chez_soi,
#      garnison (armée de campagne à l'abri en ville), armee_de_place (garnison
#      permanente d'une ville), affamee, solde_impayee, saison, col, pertes_du_jour, hommes}
static func moral_cible(s: Dictionary) -> float:
	var etoiles: int = s.get("etoiles", -1)
	var traits: Array = s.get("traits", []) if etoiles >= 0 else []
	var chez_soi: bool = s.get("chez_soi", false)
	var place: bool = s.get("armee_de_place", false)
	var c := MORAL_DE_BASE
	c -= 10.0 if float(s.get("fatigue", 0.0)) > 60.0 else 0.0
	c += 4.0 if s.get("camp", false) else 0.0
	c += 3.0 * etoiles if etoiles >= 0 else -5.0
	c += 12.0 if "aime" in traits else 0.0
	c -= 12.0 if "impop" in traits else 0.0
	c += 5.0 if chez_soi else 0.0
	c += 5.0 if s.get("garnison", false) else 0.0
	c -= 25.0 if s.get("affamee", false) and not place else 0.0
	c -= 15.0 if s.get("solde_impayee", false) else 0.0
	c -= 10.0 if not chez_soi and s.get("saison", "") == "Hiver" else 0.0
	c -= 8.0 if s.get("col", false) else 0.0
	c -= 8.0 if float(s.get("pertes_du_jour", 0.0)) > float(s.get("hommes", 0.0)) * 0.01 else 0.0
	if place:
		c = maxf(c, 55.0)
	return clampf(c, 5.0, 95.0)

# Le moral va vers sa cible d'au plus deux points par jour.
static func moral_du_jour(moral: float, cible: float) -> float:
	return moral + clampf(cible - moral, -2.0, 2.0)

# ---- Désertion ----

# Hommes de chaque régiment après un jour de désertion (aucune à 35 de moral et au-dessus).
static func desertion(moral: float, aime: bool, hommes: Array) -> Array:
	if moral >= MORAL_DESERTION:
		return hommes.duplicate()
	var k := (MORAL_DESERTION - moral) * 0.0004
	if aime:
		k *= 0.5
	var apres := []
	for h in hommes:
		apres.append(float(h) - float(h) * k)
	return apres

# Le joueur est prévenu tous les dix jours, si au moins vingt hommes sont partis ce jour-là.
static func prevenir_desertion(partis: float, jour: int) -> bool:
	return partis >= 20.0 and jour % 10 == 0

# ---- Mutinerie ----

# a : {moral, mutinee, joueur (le joueur de ce poste), ordinateur, affamee, solde_impayee, hommes}.
# Les armées de place et les flottes ne se mutinent pas : ne pas les passer ici.
# tirer() rend un réel de [0, 1) (le hasard de la partie).
# Rend {moral, mutinee, arretee, hommes, pause, message} (message : clé de TEXTES ou "").
static func mutinerie_du_jour(a: Dictionary, tirer: Callable) -> Dictionary:
	var m: float = a["moral"]
	var r := {"moral": m, "mutinee": a["mutinee"], "arretee": false, "hommes": a["hommes"].duplicate(),
		"pause": false, "message": ""}
	if a["mutinee"]:
		if m > MORAL_FIN_MUTINERIE:
			r["mutinee"] = false
			r["message"] = "fin_mutinerie" if a["joueur"] else ""
		else:
			r["arretee"] = true
			r["moral"] = maxf(0.0, m - 0.3)
			r["hommes"] = _fois(r["hommes"], 0.997)
		return r
	var sans_solde_ni_pain: bool = a["solde_impayee"] or a["affamee"]
	if m < MORAL_MUTINERIE and sans_solde_ni_pain and tirer.call() < RISQUE_MUTINERIE:
		r["mutinee"] = true
		r["arretee"] = true
		if a["joueur"]:
			r["message"] = "mutinerie"
			r["pause"] = true
		elif a.get("ordinateur", false) and tirer.call() < 0.5:
			# l'ordinateur fait un exemple une fois sur deux
			r["hommes"] = _fois(r["hommes"], 0.9)
			r["mutinee"] = false
			r["moral"] = m + 15.0
	return r

# Prime aux mutins : max(20, 4 par régiment) or.
static func cout_donativum(regiments: int) -> int:
	return maxi(20, regiments * 4)

# {or, moral, mutinee} après la prime ; rien ne change si le trésor ne suffit pas.
static func donativum(regiments: int, tresor: float, moral: float) -> Dictionary:
	var c := cout_donativum(regiments)
	if tresor < c:
		return {"or": tresor, "moral": moral, "mutinee": true}
	return {"or": tresor - c, "moral": minf(100.0, moral + 20.0), "mutinee": false}

# Décimation (« faire un exemple ») : regiments [{type, hommes}] ; rend {moral, regiments,
# mutinee, perd_aime} sans les régiments dissous. Un général aimé perd ce trait.
static func decimation(moral: float, regiments: Array) -> Dictionary:
	return {"moral": minf(100.0, moral + 15.0), "regiments": _dissoudre(regiments, 0.9), "mutinee": false, "perd_aime": true}

# ---- Suites d'une bataille ----

# Rôle : "vainqueur", "vaincu", "camp_vainqueur" (autres armées du camp), "camp_vaincu", "" (tiers).
static func moral_apres_bataille(moral: float, role: String) -> float:
	match role:
		"vainqueur":
			return minf(100.0, moral + 18.0)
		"vaincu":
			return maxf(0.0, moral - 25.0)
		"camp_vainqueur":
			return minf(100.0, moral + 3.0)
		"camp_vaincu":
			return maxf(0.0, moral - 4.0)
	return moral

# Repli du vaincu : −8 % d'hommes (−3 % avec un général prudent, la dissolution se
# jugeant sur les −8 %), −8 de moral, encore −5 % d'hommes sous 30.
# regiments : [{type, hommes}] ; rend {moral, regiments} sans les régiments dissous.
static func repli(moral: float, regiments: Array, prudent := false) -> Dictionary:
	var r := []
	for u in regiments:
		var h0: float = float(u["hommes"])
		var h := h0 * 0.92
		if garde(u["type"], h):
			r.append(_avec_hommes(u, minf(h0, h / 0.92 * 0.97) if prudent else h))
	var m := maxf(0.0, moral - 8.0)
	if m < 30.0:
		r = _dissoudre(r, 0.95)
	return {"moral": m, "regiments": r}

# Moral d'une armée qui reçoit un régiment : moyenne pondérée par les hommes.
static func moral_apres_renfort(moral_armee: float, hommes_armee: float, moral_regiment: float, hommes_regiment: float) -> float:
	var total := hommes_armee + hommes_regiment
	if total <= 0.0:
		return moral_armee
	return (moral_armee * hommes_armee + moral_regiment * hommes_regiment) / total

# Solde impayée à la clôture du mois : −10 de moral dans toutes les armées du camp.
static func moral_solde_impayee(moral: float) -> float:
	return maxf(0.0, moral - 10.0)

# ---- Armée type ----

# n régiments répartis selon les poids de l'armée type de la puissance (restes les plus
# forts d'abord, à égalité dans l'ordre de la table). Rend {type: nombre}, {} sans armée type.
static func composition(puissance: String, n: int) -> Dictionary:
	var poids: Dictionary = effectifs()["armees_types"].get(puissance, {}).get("composition", {})
	var total := 0.0
	for t in poids:
		total += float(poids[t])
	if total <= 0.0:
		return {}
	var parts := []
	var reste := n
	var i := 0
	for t in poids:
		var x := n * float(poids[t]) / total
		parts.append({"type": t, "nombre": int(floor(x)), "reste": x - floor(x), "rang": i})
		reste -= int(floor(x))
		i += 1
	var ordre := parts.duplicate()
	ordre.sort_custom(func(a, b): return a["reste"] > b["reste"] or (a["reste"] == b["reste"] and a["rang"] < b["rang"]))
	for p in ordre:
		if reste <= 0:
			break
		p["nombre"] += 1
		reste -= 1
	var r := {}
	for p in parts:
		if p["nombre"] > 0:
			r[p["type"]] = p["nombre"]
	return r

# ---- Congés ----

# Dans une ville amie, une fois par mois : 20 or, −12 de fatigue, +5 de moral.
const COUT_CONGES := 20

static func conges_possibles(fatigue: float, moral: float, tresor: float, deja_ce_mois: bool) -> bool:
	return not deja_ce_mois and (fatigue > 0.0 or moral < 65.0) and tresor >= COUT_CONGES

static func conges(fatigue: float, moral: float, tresor: float) -> Dictionary:
	return {"fatigue": maxf(0.0, fatigue - 12.0), "moral": minf(100.0, moral + 5.0), "or": tresor - COUT_CONGES}

# ---- Outils ----

static func _fois(hommes: Array, k: float) -> Array:
	var r := []
	for h in hommes:
		r.append(float(h) * k)
	return r

static func _dissoudre(regiments: Array, k: float) -> Array:
	var r := []
	for u in regiments:
		var h: float = float(u["hommes"]) * k
		if garde(u["type"], h):
			r.append(_avec_hommes(u, h))
	return r

# Copie du régiment avec d'autres effectifs : corps, garde, expérience et livret suivent.
static func _avec_hommes(u: Dictionary, h: float) -> Dictionary:
	var c := u.duplicate(true)
	c["hommes"] = h
	return c
