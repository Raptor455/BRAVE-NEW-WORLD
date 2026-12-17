extends RefCounted

# Domaine « nations » de la simulation : les nations amérindiennes, tenues par
# l'IA, jamais jouables. Ce fichier appartient au chantier du même nom (voir
# STUDIO/CHANTIERS.md). Son état vit dans monde.etat["nations"].
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Temps 1 : règles pures, sans état, prouvées par jeu/tests/references/nations.json
# (cahier docs/regles/nations.md). Le hasard arrive par un Callable `tirer` qui
# rend un réel de [0, 1[ : au temps 2, monde.hasard.reel.

static func preparer(monde) -> void:
	monde.etat["nations"] = {}

static func pas(_monde) -> void:
	pass

# ---- Textes (regroupés pour la traduction) ----

const TEXTES_REPUTATION := [
	[70, "parole respectée"], [55, "on vous écoute"], [45, "on attend de voir"],
	[30, "on se méfie"], [15, "langue fourchue"], [-INF, "parjure chez toutes les nations"],
]
const PALIERS := ["paix", "méfiance", "guérilla", "guerre ouverte"]

# ---- Constantes de la règle ----

const POPULATION_PLANCHER := 500
const PART_GUERRIERS := {"min": 0.12, "max": 0.3, "defaut": 0.22}
const REPUTATION_DEPART := 50.0
# Belliqueux attaquent plus et plus fort ; inconnu = 1.
const BELLICOSITE := {"belliqueux": 2.0, "ambitieux": 1.4, "fier": 1.2, "cupide": 1.0, "fidele": 0.8, "prudent": 0.6}
const LIEN_ATTEINTE := {"ami": 1.5, "rival": 0.5}
const RAID_MIN_GUERRIERS := 100
const RAID_PUISSANCE_MIN_PARTI := 40
# Nom, mortalité basse et haute.
const MALADIES := [["variole", 0.3, 0.45], ["rougeole", 0.15, 0.3], ["grippe", 0.1, 0.2], ["typhus", 0.1, 0.25]]
const EPIDEMIE_REPIT := 1800            # jours sans nouvelle vague
const EPIDEMIE_RISQUE := 0.0025         # par point de contact et par mois
const EPIDEMIE_RISQUE_MAX := 0.035
const BONUS_TERRAIN := {"foret": 0.35, "marais": 0.15}
# Tension par étapes (règle nouvelle, voir le cahier).
const SEUIL_GUERILLA := -25.0
const SEUIL_GUERRE := -45.0
const SEUIL_GUERRE_SANS_COLONS := -70.0
const CHANCE_GUERRE := 0.06
const CHANCE_GUERILLA := 0.3
const PARTI_GUERILLA := 0.5
const PAIX_USURE_DUREE := 240

# Math.round de JavaScript : la moitié monte, aussi pour les négatifs.
static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func _borne(v: float, a: float, b: float) -> float:
	return maxf(a, minf(b, v))

static func _bellicosite(caractere: String) -> float:
	return BELLICOSITE.get(caractere, 1.0)

# ---- Guerriers ----

# Part des combattants : celle de la fiche, entre 12 et 30 %, sinon 22 %.
static func part_guerriers(fiche_pop: int, fiche_guerriers: int) -> float:
	if fiche_guerriers > 0 and fiche_pop > 0:
		return _borne(float(fiche_guerriers) / fiche_pop, PART_GUERRIERS.min, PART_GUERRIERS.max)
	return PART_GUERRIERS.defaut

static func guerriers(pop: int, part: float) -> int:
	return arrondi(pop * part)

# ---- Réputation commune (une parole rompue fâche toutes les nations) ----

static func reputation_apres_rupture(rep: float, k: float) -> float:
	return _borne(rep - k * 1.5, 0.0, 100.0)

# Baisse de l'attitude d'une autre nation : lien « ami » ou « rival » de la lésée, ou "".
static func atteinte_attitude(k: float, lien: String) -> int:
	return arrondi(k * LIEN_ATTEINTE.get(lien, 1.0))

static func reputation_apres_gain(rep: float, k: float) -> float:
	return _borne(rep + k, 0.0, 100.0)

static func texte_reputation(rep: float) -> String:
	for t in TEXTES_REPUTATION:
		if rep >= t[0]:
			return t[1]
	return TEXTES_REPUTATION[-1][1]

# ---- Pression des colons ----

# Baisse mensuelle de l'attitude pour des établissements sur leurs terres, sans cession.
static func pression_colons(etablissements: int, veut_terres: bool) -> float:
	if etablissements <= 0:
		return 0.0
	return minf(5.0, 1.2 * etablissements) * (1.4 if veut_terres else 1.0)

# ---- Tension par étapes : paix, méfiance, guérilla, guerre ouverte ----

# accord : pour le joueur, tout traité en cours avec la nation ; pour une
# puissance de l'IA, une ligne de frontière ou un traité de commerce (bloc 143).
# Une cession n'est pas un accord : elle annule la pression.
static func palier_tension(attitude: float, pression: int, accord: bool, en_guerre: bool) -> int:
	if en_guerre:
		return 3
	if accord:
		return 0
	if attitude <= SEUIL_GUERRE_SANS_COLONS or (pression > 0 and attitude <= SEUIL_GUERILLA):
		return 2
	return 1 if pression > 0 else 0

# Chance mensuelle de passer de la guérilla à la guerre déclarée (bloc 143, étape 3).
static func chance_guerre_ouverte(attitude: float, pression: int, caractere: String, accord: bool) -> float:
	if accord or attitude > SEUIL_GUERRE or (pression == 0 and attitude > SEUIL_GUERRE_SANS_COLONS):
		return 0.0
	return CHANCE_GUERRE * _bellicosite(caractere)

# Chance mensuelle de paix d'usure entre deux nations (bloc 143, étape 2).
# 0 : pas de tirage. Comme l'ancien jeu, l'appelant tire, PUIS refuse la paix si
# l'une des deux est alliée d'une puissance contre l'autre (le tirage est perdu).
static func chance_paix_usure(duree: int, pertes: int, guerriers_total: int) -> float:
	if duree < PAIX_USURE_DUREE:
		return 0.0
	return 0.03 + float(pertes) / (guerriers_total + 1) * 0.25

# ---- Raids ----

# Raid entre deux nations en guerre. a et b : {pop, part, caractere}.
# Rend lance, attaquant ("a" ou "b"), gagne, pop_a, pop_b, pertes_a, pertes_b et
# prise_tentee (le village pris est choisi au temps 2).
static func raid_entre_nations(a: Dictionary, b: Dictionary, tirer: Callable) -> Dictionary:
	var r := {"lance": false, "attaquant": "", "gagne": false, "pop_a": a.pop, "pop_b": b.pop,
		"pertes_a": 0, "pertes_b": 0, "prise_tentee": false}
	var att_a: bool = tirer.call() < 0.5
	var x: Dictionary = a if att_a else b
	var y: Dictionary = b if att_a else a
	var wx := guerriers(x.pop, x.part)
	var wy := guerriers(y.pop, y.part)
	if wx < RAID_MIN_GUERRIERS or wy < RAID_MIN_GUERRIERS:
		return r
	var sx: float = wx * (0.5 + tirer.call()) * _bellicosite(x.get("caractere", ""))
	var sy: float = wy * (0.5 + tirer.call()) * 1.15
	var gagne := sx > sy
	var parti := arrondi(minf(wx, 40 + wx * (0.04 + tirer.call() * 0.08)))
	var perdus := arrondi(parti * (0.05 if gagne else 0.25))
	var tues := arrondi(parti * 0.35 + tirer.call() * parti * 0.3) if gagne else arrondi(parti * 0.08)
	var pop_x: int = maxi(POPULATION_PLANCHER, x.pop - perdus - (0 if gagne else tues))
	var pop_y: int = maxi(POPULATION_PLANCHER, y.pop - (tues if gagne else 0))
	r.lance = true
	r.attaquant = "a" if att_a else "b"
	r.gagne = gagne
	r.pop_a = pop_x if att_a else pop_y
	r.pop_b = pop_y if att_a else pop_x
	r[("pertes_a" if att_a else "pertes_b")] = perdus
	r[("pertes_b" if att_a else "pertes_a")] = tues if gagne else 0
	r.prise_tentee = gagne and sx > sy * 2.2 and tirer.call() < 0.25
	return r

# Raid d'une nation sur l'établissement le plus proche d'une puissance.
# nation : {pop, part}. echelle : 1 en guerre ouverte, PARTI_GUERILLA en guérilla.
# Rend lance, reussi, butin (or pris) et pop (de la nation).
static func raid_sur_puissance(nation: Dictionary, garnison: int, taille: int, tresor: float,
		tirer: Callable, echelle := 1.0) -> Dictionary:
	var r := {"lance": false, "reussi": false, "butin": 0, "pop": nation.pop}
	var w := guerriers(nation.pop, nation.part)
	var parti := arrondi(minf(w, 60 + w * (0.03 + tirer.call() * 0.07)) * echelle)
	if parti < RAID_PUISSANCE_MIN_PARTI:
		return r
	r.lance = true
	if parti * (0.6 + tirer.call() * 0.8) > garnison * 0.7 + taille * 120:
		r.reussi = true
		r.butin = mini(maxi(0, int(floor(tresor))), 20 + taille * 25 + arrondi(tirer.call() * 20))
	else:
		r.pop = maxi(POPULATION_PLANCHER, nation.pop - arrondi(parti * 0.3))
	return r

# ---- Épidémies ----

# Contacts européens : établissements à moins de 300 km (tailles 0 à 3),
# traités de commerce (avec toute puissance) et mission.
static func contacts_epidemie(tailles: Array, traites_commerce: int, mission := false) -> float:
	var c := 0.0
	for t in tailles:
		c += 1 + t * 0.5
	return c + (3 if mission else 0) + traites_commerce * 2

static func arrondi_compte(v: float) -> int:
	if v >= 1000:
		return arrondi(v / 100) * 100
	if v >= 100:
		return arrondi(v / 10) * 10
	return arrondi(v)

# jours_depuis : jours depuis la dernière vague (-1 : jamais). L'appelant ne
# l'appelle pas pour une nation sans village (aucun tirage dans l'ancien jeu).
# Rend survient, maladie, taux, morts et pop.
static func epidemie(pop: int, contacts: float, jours_depuis: int, tirer: Callable) -> Dictionary:
	var r := {"survient": false, "maladie": "", "taux": 0.0, "morts": 0, "pop": pop}
	if jours_depuis >= 0 and jours_depuis < EPIDEMIE_REPIT:
		return r
	if contacts <= 0 or tirer.call() >= minf(EPIDEMIE_RISQUE_MAX, EPIDEMIE_RISQUE * contacts):
		return r
	var m: Array = MALADIES[int(floor(tirer.call() * MALADIES.size()))]
	var taux: float = m[1] + tirer.call() * (m[2] - m[1])
	var morts := arrondi_compte(pop * taux)
	r.survient = true
	r.maladie = m[0]
	r.taux = taux
	r.morts = morts
	r.pop = maxi(POPULATION_PLANCHER, pop - morts)
	return r

# ---- Bataille : guerriers sous les arbres ----

# Chances de l'attaquant corrigées par la part de guerriers amérindiens de chaque camp.
# assaut : vrai dès que la bataille est un assaut, même sur le lieu d'indice 0
# (l'ancien jeu teste b.assault != null).
static func bonus_foret(chances: float, terrain: String, part_att: float, part_def: float, assaut := false) -> float:
	var k: float = BONUS_TERRAIN.get(terrain, 0.0)
	if assaut or not (chances > 0 and chances < 1) or k == 0:
		return chances
	var ma := 1 + k * part_att
	var md := 1 + k * part_def
	if ma == md:
		return chances
	var q := sqrt(chances / (1 - chances)) * ma / md
	return q * q / (1 + q * q)

# ---- Traite ----

# Multiplicateur des achats d'une nation à une puissance (cote) : nul si une
# autre a le monopole, ×1,5 avec un traité de commerce ou le monopole, et la
# population qui reste (de 20 à 100 %).
static func traite(cote: String, traite_commerce: bool, monopole: String, pop: int, pop0: int) -> float:
	if monopole != "" and monopole != cote:
		return 0.0
	var reste := _borne(float(maxi(pop, 1)) / maxi(pop0, 1), 0.2, 1.0)
	return (1.5 if traite_commerce or monopole == cote else 1.0) * reste
