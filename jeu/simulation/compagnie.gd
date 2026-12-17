extends RefCounted

# Domaine « compagnie » de la simulation : le mode principal du jeu.
# Son état vit dans monde.etat["compagnie"] (dictionnaire sauvegardé avec la partie).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Temps 1 : les règles pures, portées de l'ancien jeu (blocs 186, 187, 188, 191, 233)
# et prouvées par jeu/tests/references/compagnie.json. Cahier : docs/regles/compagnie.md.
# Chaque règle prend un « contexte » (ce que la compagnie voit et possède) et rend
# le résultat, sans rien écrire ailleurs. Le branchement (temps 2) lira ces règles.

# Compagnie neuve, puis ralliement des survivants après sa dispersion (bloc 233).
const DEPART := {"hommes": 36, "or": 85, "vivres": 12, "moral": 80, "renom": 0}
const RALLIEMENT := {"hommes": 12, "vivres": 7, "moral": 50, "renom": 0}
# Une compagnie franche de 1607 (jeu/donnees/1607/effectifs.json, « cfranche »).
const EFFECTIF_MAX := 120

const JOURS_PAIE := 7
const IMPAYE_MORAL := 15
const IMPAYE_RESTE := 0.85        # part des hommes qui reste après un impayé
const FIDELITE := {"paie": 3, "impaye": -30, "reussite": 5, "echec": -12, "commission": 10}
const FIDELITE_DEPART := 65
const ATTENTE_APRES_DEPART := 14  # jours sans recrutement d'officier après un départ
const RENOM_CONTRAT := 2
const RENOM_COMMISSION := 4
const RETOUR_CONTRAT := 21        # jours avant qu'un contrat rempli soit proposé de nouveau
const DELAI_APRES_RUPTURE := 30   # jours sans commission chez un employeur après un échec avec avance
const LOT := 10                   # un lot de grain, en dixièmes

# Un seul poste au départ, deux à 4 de renom, trois à 8 (bloc 188).
const POSTES := [[8, 3], [4, 2], [0, 1]]
const OFFICIERS := {
	"quartier": {"nom": "Mathieu Delcourt", "role": "Quartier-maître", "prix": 10, "paie": 1,
		"texte": "Sur la route, réduit de 25 % la consommation de vivres de votre troupe."},
	"secretaire": {"nom": "Isabel de Mendoza", "role": "Secrétaire aux contrats", "prix": 15, "paie": 2,
		"texte": "Négocie 6 or de plus pour chaque nouveau contrat."},
	"lieutenant": {"nom": "Hendrik van Aelst", "role": "Lieutenant", "prix": 12, "paie": 2,
		"texte": "Lève 18 volontaires à la fois au lieu de 12. Un jour de repos en ville rend 3 de moral."},
}
const QUARTIER_VIVRES := 0.25
const SECRETAIRE_PRIME := 6
const LIEUTENANT_RECRUES := 18
const LIEUTENANT_REPOS := 3
const RECRUES := 12

const TEXTES := {
	"blé": "Le convoi de %s",
	"garde": "Service de garde à %s",
	"liaison": "Auprès de %s",
	"front": "Campagne de %s",
	"commission": "Service de %s",
	"guilde": "Guilde locale",
	"delai": "Délai dépassé.",
	"objectif": "Objectif perdu.",
	"garnison": "Garnison dispersée.",
	"paix": "La paix est signée.",
	"soutien": "Le général a reçu votre soutien.",
	"livre": "Un lot livré au marché.",
	"renforcee": "Garnison renforcée.",
	"absence": "Service interrompu : %d jours de présence sur 15.",
	"achevee": "Commission achevée.",
	"general": "Général indisponible.",
}

static func preparer(monde) -> void:
	monde.etat["compagnie"] = {}

static func pas(_monde) -> void:
	pass

# --- Solde, recrues, officiers --------------------------------------------------

static func paie_officier(cle: String) -> int:
	return OFFICIERS[cle].paie if OFFICIERS.has(cle) else 0

# Or par semaine : un sixième de l'effectif (arrondi au-dessus), plus les officiers,
# moins le talent de gestion du capitaine, au moins 1.
static func solde_hebdomadaire(hommes: float, officiers: Array, gestion := 0) -> int:
	var paie := 0
	for o in officiers:
		paie += paie_officier(o if o is String else o[0])
	return maxi(1, ceili(roundf(hommes) / 6.0) + paie - gestion)

# Un jour de paie (multiple de 7). c : {jour, or, unites: [hommes…], moral, officiers: [[clé, fidélité]…]}.
static func paie(c: Dictionary) -> Dictionary:
	var r := {"or": c.or, "unites": c.unites.duplicate(), "moral": c.moral, "officiers": c.officiers.duplicate(true), "paye": true}
	if int(c.jour) % JOURS_PAIE != 0:
		return r
	var hommes := 0.0
	for u in c.unites:
		hommes += u
	var prix := solde_hebdomadaire(hommes, c.officiers, c.get("gestion", 0))
	var verse := minf(c.or, prix)
	r.or = c.or - verse
	if verse < prix:
		r.paye = false
		r.officiers = fidelite(c.officiers, FIDELITE.impaye)
		r.moral = maxf(0, c.moral - IMPAYE_MORAL)
		r.unites = c.unites.map(func(u): return u * IMPAYE_RESTE)
	else:
		r.officiers = fidelite(c.officiers, FIDELITE.paie)
	return r

# Volontaires levés en une fois dans une ville, à 1 or par homme. Comme dans l'ancien
# jeu, le plafond porte sur la première unité de la compagnie (celle du capitaine).
static func recrues(hommes_premiere_unite: float, reserve: float, lieutenant: bool) -> int:
	var lot := LIEUTENANT_RECRUES if lieutenant else RECRUES
	return maxi(0, floori(minf(minf(lot, reserve), EFFECTIF_MAX - hommes_premiere_unite)))

static func postes(renom: int) -> int:
	for p in POSTES:
		if renom >= p[0]:
			return p[1]
	return 1

# officiers : [[clé, fidélité]…]. Plafond 100 ; à zéro ou moins, l'officier part.
# Rend ceux qui restent ; partis() dit qui s'en va (le recrutement ferme alors
# ATTENTE_APRES_DEPART jours).
static func fidelite(officiers: Array, delta: float) -> Array:
	var restent := []
	for o in officiers:
		var f := minf(100, o[1] + delta)
		if f > 0:
			restent.append([o[0], f])
	return restent

static func partis(officiers: Array, delta: float) -> Array:
	return officiers.filter(func(o): return o[1] + delta <= 0).map(func(o): return o[0])

# Un point de talent tous les deux points d'expérience.
static func apprendre(experience: int, points: int, gain: int) -> Dictionary:
	var e := experience + gain
	return {"experience": e, "points": points + e / 2 - experience / 2}

# --- Contrats locaux ------------------------------------------------------------

# Bonus de négociation sur une prime de contrat local.
static func bonus_prime(renom: int, cour: int, secretaire: bool) -> int:
	return 2 * cour + mini(20, renom) + (SECRETAIRE_PRIME if secretaire else 0)

# Offres proposées à la compagnie. c : {jour, renom, cour, secretaire, accompli,
# ville: {id, pays, grain, garnison} ou null, voisins: [{id, jours}], tresors,
# generaux: [{id, pays, distance, en_guerre}]} (voir docs/regles/compagnie.md).
static func offres_locales(c: Dictionary) -> Array:
	var offres := []
	var jour := int(c.jour)
	var bonus := bonus_prime(c.renom, c.cour, c.secretaire)
	var proposer := func(o: Dictionary) -> void:
		o.cle = "%s-%s" % [o.type, o.general if o.general != "" else o.ville]
		if c.accompli.get(o.cle, -1) > jour:
			return
		o.prime += bonus
		if c.tresors.get(o.pays, 0) >= o.prime:
			offres.append(o)
		elif o.type == "blé":
			o.prive = true
			o.prime = 16
			offres.append(o)
	var v = c.ville
	if v != null:
		if v.grain >= LOT:
			for b in c.voisins.slice(0, 5):
				var jours := ceili(b.jours)
				proposer.call(_offre("blé", v.pays, b.id, "", 22 + jours * 3, jour + jours + 6, 0, v.id))
				if offres.size() > 0:
					break
		if v.garnison:
			proposer.call(_offre("garde", v.pays, v.id, "", 23, jour + 10, 7))
	var vus := []
	for g in c.generaux:
		if vus.has(g.pays) or c.tresors.get(g.pays, 0) <= 15 or g.distance >= 430:
			continue
		vus.append(g.pays)
		var d: float = g.distance
		var type := "front" if g.en_guerre else "liaison"
		proposer.call(_offre(type, g.pays, "", g.id, 94 if g.en_guerre else 33 + floori(d / 10.0),
			jour + 14 + ceili(d / 12.0), 7 if g.en_guerre else 3))
		if vus.size() == 3:
			break
	return offres

static func _offre(type: String, pays: String, ville: String, general: String, prime: int, fin: int, reste: int, depart := "") -> Dictionary:
	return {"type": type, "pays": pays, "ville": ville, "general": general, "depart": depart,
		"prime": prime, "fin": fin, "reste": reste, "prive": false, "cle": ""}

# Signature. c : {contrat, tresor (de l'employeur), grain (au départ), deja_engage, guerres}.
# La prime est réservée sur le trésor de l'employeur ; un convoi emporte un lot.
static func signature_locale(c: Dictionary) -> Dictionary:
	var j: Dictionary = c.contrat
	var prive: bool = j.get("prive", false)
	var r := {"signe": false, "tresor": c.tresor, "grain": c.grain, "en_guerre_avec": []}
	if c.deja_engage or (not prive and c.tresor < j.prime):
		return r
	if j.get("depart", "") != "":
		if c.grain - LOT < 0:
			return r
		r.grain = c.grain - LOT
	if not prive:
		r.tresor = c.tresor - j.prime
	if j.type == "front":
		r.en_guerre_avec = c.guerres.get(j.pays, []).duplicate()
	r.signe = true
	return r

# Règlement. c : {ok, jour, contrat, renom, appuis, officiers, or, tresor, grain (au départ)}.
static func reglement_local(c: Dictionary) -> Dictionary:
	var j: Dictionary = c.contrat
	var prive: bool = j.get("prive", false)
	var r := {"or": c.or, "tresor": c.tresor, "renom": c.renom, "appuis": c.appuis.duplicate(),
		"accompli": {j.cle: int(c.jour) + RETOUR_CONTRAT}, "experience": 0, "grain": c.grain,
		"officiers": fidelite(c.officiers, FIDELITE.reussite if c.ok else FIDELITE.echec)}
	if c.ok:
		r.or = c.or + j.prime
		r.renom = c.renom + RENOM_CONTRAT
		r.experience = 1
		if not prive:
			r.appuis[j.pays] = c.appuis.get(j.pays, 0) + 1
	else:
		if not prive:
			r.tresor = c.tresor + j.prime
		r.renom = maxi(0, c.renom - RENOM_CONTRAT)
		if j.get("depart", "") != "":
			r.grain = c.grain + LOT
	return r

# Un jour de mission (jour_paye = jour courant) ou l'arrivée dans une ville (jour_paye = 0).
# c : {jour, jour_paye, contrat, lieu, en_marche, proprietaire (de la ville visée), garnison,
# distance_general (null sans général), guerres, vivres, unites, moral_garnison, moral_general}.
# Rend {issue: "" | "reussi" | "echec", raison, reste, vivres, moral_garnison, moral_general, grain_livre}.
static func mission_locale(c: Dictionary) -> Dictionary:
	var j: Dictionary = c.contrat
	var r := {"issue": "", "raison": "", "reste": j.get("reste", 0), "vivres": c.vivres, "grain_livre": 0,
		"moral_garnison": c.get("moral_garnison", 70), "moral_general": c.get("moral_general", 70)}
	var general: bool = j.get("general", "") != ""
	if (general and c.distance_general == null) or (not general and c.proprietaire != j.pays):
		return _issue(r, false, TEXTES.objectif)
	if int(c.jour) > j.fin:
		return _issue(r, false, TEXTES.delai)
	var jour_paye := int(c.jour_paye)
	if general:
		if j.type == "front" and c.guerres.get(j.pays, []).is_empty():
			return _issue(r, true, TEXTES.paix)
		if jour_paye != 0 and c.distance_general <= 15:
			r.reste -= 1
			if r.reste == 0:
				r.moral_general = minf(100, r.moral_general + 5)
				return _issue(r, true, TEXTES.soutien)
	elif not c.en_marche and c.lieu == j.ville:
		if j.type == "blé":
			r.grain_livre = LOT
			return _issue(r, true, TEXTES.livre)
		if jour_paye != 0:
			r.vivres = minf(c.get("vivres_max", INF), c.vivres + c.unites)
			if not c.garnison:
				return _issue(r, false, TEXTES.garnison)
			r.reste -= 1
			if r.reste == 0:
				r.moral_garnison = minf(100, r.moral_garnison + 8)
				return _issue(r, true, TEXTES.renforcee)
	return r

static func _issue(r: Dictionary, ok: bool, raison: String) -> Dictionary:
	r.issue = "reussi" if ok else "echec"
	r.raison = raison
	return r

# --- Commissions auprès d'un général (30 ou 90 jours, payées par quinzaine) -----

# Taux de base d'une quinzaine.
static func prix_commission(hommes: float, duree: int, renom: int, cour: int, secretaire: bool) -> int:
	return ceili(roundf(hommes) / 6.0) * 2 + (16 if duree == 90 else 11) + 2 * cour \
		+ (SECRETAIRE_PRIME if secretaire else 0) + mini(8, renom)

# Termes : « fixe », « avance » (versée à la signature) ou « victoire » (bonus).
# Un employeur qui vous doit 2 d'appui paie 4 de plus par quinzaine sur 90 jours.
static func termes_commission(duree: int, base: int, choix: String, appui: int) -> Dictionary:
	var nb := duree / 15.0
	var prestige := appui >= 2 and duree == 90
	var fixe := base + (4 if prestige else 0) - (4 if choix == "victoire" else 6 if choix == "avance" else 0)
	var avance := 4 * nb if choix == "avance" else 0.0
	var bonus := 9 * nb if choix == "victoire" else 0.0
	return {"choix": choix, "prime": fixe * nb + avance + bonus, "quinzaine": fixe, "avance": avance,
		"bonus": bonus, "prestige": prestige}

# Signature. c : {jour, duree, choix, distance, or, tresor, hommes, renom, employeur_servi,
# deja_engage (contrat ou commission en cours), delai (jour avant lequel l'employeur refuse),
# appui, cour, secretaire}.
static func signature_commission(c: Dictionary) -> Dictionary:
	var r := {"signe": false, "or": c.or, "tresor": c.tresor, "commission": null}
	var duree := int(c.duree)
	if c.get("delai", 0) > c.jour or not ["fixe", "avance", "victoire"].has(c.choix) \
			or not [30, 90].has(duree) or c.employeur_servi or c.get("deja_engage", false) or c.distance > 420:
		return r
	var base := prix_commission(c.hommes, duree, c.renom, c.get("cour", 0), c.get("secretaire", false))
	var t := termes_commission(duree, base, c.choix, c.get("appui", 0))
	if c.tresor < t.prime:
		return r
	r.signe = true
	r.tresor = c.tresor - t.prime
	r.or = c.or + t.avance
	r.commission = {"prime": t.prime, "quinzaine": t.quinzaine, "avance": t.avance, "bonus": t.bonus,
		"verse": t.avance, "debut": int(c.jour), "fin": int(c.jour) + duree}
	return r

# Un jour de commission. c : {jour, debut, fin, duree, presence, proche, prime, quinzaine, verse,
# or, tresor, renom, vivres, unites, moral_general, avance, appuis, officiers, pays,
# general_disponible (faux si le général est mort, embarqué, en garnison ou d'un autre camp)}.
# La quinzaine est payée si la compagnie a passé au moins 10 jours sur 15 près du général.
static func quinzaine_commission(c: Dictionary) -> Dictionary:
	var r := {"en_cours": true, "presence": c.presence, "verse": c.verse, "or": c.or, "tresor": c.tresor,
		"renom": c.renom, "vivres": c.vivres, "moral_general": c.moral_general, "appuis": c.get("appuis", {}).duplicate(),
		"officiers": c.get("officiers", []).duplicate(true), "experience": 0, "delai": 0, "raison": ""}
	if not c.get("general_disponible", true):
		return _fin_commission(r, c, false, TEXTES.general)
	if c.proche:
		r.presence += 1
		r.vivres = minf(c.get("vivres_max", INF), c.vivres + c.unites)
	var jour := int(c.jour)
	if jour <= c.debut or (jour - int(c.debut)) % 15 != 0:
		return r
	var present: int = r.presence
	r.presence = 0
	if present < 10:
		return _fin_commission(r, c, false, TEXTES.absence % present)
	r.or += c.quinzaine
	r.verse += c.quinzaine
	r.moral_general = minf(100, r.moral_general + 3)
	if jour >= c.fin:
		return _fin_commission(r, c, true, TEXTES.achevee)
	return r

# Fin d'une commission : le reste de la prime revient à l'employeur.
static func _fin_commission(r: Dictionary, c: Dictionary, ok: bool, raison: String) -> Dictionary:
	r.en_cours = false
	r.raison = raison
	r.tresor += c.prime - r.verse
	if not ok and c.get("avance", 0) > 0:
		r.delai = int(c.jour) + DELAI_APRES_RUPTURE
	if ok:
		var xp := 3 if int(c.duree) == 90 else 2
		r.appuis[c.pays] = r.appuis.get(c.pays, 0) + xp
		r.experience = xp
	r.officiers = fidelite(r.officiers, FIDELITE.commission if ok else FIDELITE.echec)
	r.renom = maxi(0, r.renom + (RENOM_COMMISSION if ok else -RENOM_CONTRAT))
	return r
