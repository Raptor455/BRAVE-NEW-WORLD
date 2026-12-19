extends RefCounted

# Combat naval de campagne : règles pures (aucun état, aucun nœud). Portées des blocs
# 064 (naval vivant : rencontres, manœuvres, prises) et 066 (amiraux, expérience) de
# l'ancien jeu ; références dans tests/references/mer_combat.json
# (node outils/regles/mer_combat.cjs), cahier docs/regles/mer_combat.md.
# Le domaine qui tient l'état et juge les rencontres est simulation/mer_combat.gd.

const MerRegles = preload("res://simulation/mer_regles.gd")

const FORCE := {"vaisseau": 7.0, "galion": 5.0, "fregate": 3.0, "sloop": 1.6, "flute": 0.4}
const FORCE_PIRATE := 2.2 * 1.1     # par navire d'une bande (bandPow)
const ALLURE_PIRATES := 108.0       # km/j : sloops pirates (NV.psp = sloop × 0,9)
const CONTACT_KM := 5.0             # deux escadres plus proches se rencontrent
const TACTIQUES := ["canon", "abord", "prudent"]
# Traits d'amiraux (NTRAITS, bloc 066).
const TRAITS := {
	"man": {"nom": "manœuvrier", "effet": "+10 % de vitesse, se dérobe plus facilement"},
	"aud": {"nom": "audacieux", "effet": "+15 % de force aux bordées et à l'abordage, se dérobe mal"},
	"pru": {"nom": "prudent", "effet": "pertes réduites d'un quart"},
	"nav": {"nom": "navigateur", "effet": "les tempêtes le ralentissent peu"},
	"cor": {"nom": "corsaire", "effet": "butin et prises +50 %"},
}

static func _n(navires: Dictionary, k: String) -> float:
	return float(navires.get(k, 0))

static func canons(navires: Dictionary) -> float:
	return _n(navires, "vaisseau") + _n(navires, "fregate")

static func abordeurs(navires: Dictionary) -> float:
	return _n(navires, "galion") + _n(navires, "sloop")

static func guerre(navires: Dictionary) -> float:
	return canons(navires) + abordeurs(navires)

# Multiplicateur d'expérience des équipages (0 à 100).
static func experience(xp: float) -> float:
	return 0.85 + 0.3 * minf(100.0, xp) / 100.0

# Force d'une flotte : ses navires, plus les troupes à bord (plafonnées par les navires de
# guerre), le tout multiplié par l'expérience des équipages.
static func force(navires: Dictionary, regiments: int, xp: float) -> float:
	var p := 0.0
	for k in FORCE:
		p += _n(navires, k) * FORCE[k]
	return (p + minf(guerre(navires) * 1.5, regiments * 1.2)) * experience(xp)

static func force_pirates(n: int) -> float:
	return n * FORCE_PIRATE

# Manœuvre que prend l'ordinateur : bordées si les vaisseaux et frégates dominent.
static func tactique_ia(navires: Dictionary) -> String:
	return "canon" if canons(navires) >= abordeurs(navires) else "abord"

# Multiplicateur de force d'une manœuvre. troupes : des régiments sont à bord.
static func multiplicateur(navires: Dictionary, tactique: String, troupes: bool, qualite := "") -> float:
	var w := maxf(1.0, guerre(navires))
	var m := 0.85
	if tactique == "canon":
		m = 1.0 + 0.25 * canons(navires) / w - 0.05 * abordeurs(navires) / w
	elif tactique == "abord":
		m = 1.0 + 0.2 * abordeurs(navires) / w + (0.15 if troupes else 0.0)
	if qualite == "aud" and tactique != "prudent":
		m *= 1.15
	return m

static func multiplicateur_pirates(tactique: String) -> float:
	return 1.15 if tactique == "abord" else 0.85 if tactique == "prudent" else 1.0

# tempete : la flotte est dans une tempête (rayon de la tempête) ; pour se dérober, le domaine
# regarde un rayon plus large de 20 km autour du fuyard (evadeChance).
# Allure de combat (km/j) : le navire le plus lent, la côte, la saison, l'amiral, la tempête.
static func allure(navires: Dictionary, types: Dictionary, cote: bool, saison: String, qualite := "",
		tempete := false) -> float:
	var sp := 999.0
	for k in types:
		if int(navires.get(k, 0)) > 0:
			sp = minf(sp, float(types[k].sp))
	if sp > 900.0:
		sp = 80.0
	var v := sp * (0.75 if cote else 1.0) * (0.8 if saison == "Hiver" else 1.0)
	v *= 0.85 if saison == "Hiver" else 0.93 if saison == "Automne" else 1.0
	if qualite == "man":
		v *= 1.1
	if tempete:
		v *= 0.85 if qualite == "nav" else 0.6
	return v

static func allure_pirates(saison: String) -> float:
	return ALLURE_PIRATES * (0.8 if saison == "Hiver" else 1.0)

# Chance de se dérober (0,05 à 0,92). Les traits ne jouent que pour une flotte (pas une bande).
static func chance_derobade(v_fuyard: float, v_poursuivant: float, tempete: bool, trait_fuyard := "",
		trait_poursuivant := "", vigie := false, flotte_fuyard := true, flotte_poursuivant := true) -> float:
	var c := clampf(0.35 + (v_fuyard - v_poursuivant) / 40.0 + (0.2 if tempete else 0.0), 0.05, 0.85)
	if flotte_fuyard:
		c += {"man": 0.15, "aud": -0.1, "pru": 0.08}.get(trait_fuyard, 0.0)
		if vigie:
			c += 0.25
	if flotte_poursuivant and trait_poursuivant == "man":
		c -= 0.08
	return clampf(c, 0.05, 0.92)

# Issue d'une rencontre. forces et multiplicateurs de manœuvre des deux camps, deux tirages.
# Rend {a_gagne, perte_vaincu, perte_vainqueur, prises, prises_vainqueur} : fractions de navires
# perdues, et part de ces pertes que l'adversaire prend (le reste coule).
static func combat(force_a: float, force_b: float, mul_a: float, mul_b: float, tactique_a: String,
		tactique_b: String, tirage_a: float, tirage_b: float, trait_a := "", trait_b := "") -> Dictionary:
	var pa := force_a * mul_a * (0.8 + tirage_a * 0.4)
	var pb := force_b * mul_b * (0.8 + tirage_b * 0.4)
	var somme := pa + pb
	var r := pa / (somme if somme != 0.0 else 1.0)
	var a_gagne := r >= 0.5
	var m := absf(r - 0.5)
	var prud := 0.55 if tactique_a == "prudent" or tactique_b == "prudent" else 1.0
	var t_v := tactique_a if a_gagne else tactique_b
	var perte_vaincu := minf(0.85, (0.22 + m * 1.5) * prud)
	var perte_vainqueur := maxf(0.03, (0.3 - m * 0.8) * prud * 0.8)
	if (trait_b if a_gagne else trait_a) == "pru":
		perte_vaincu *= 0.75
	if (trait_a if a_gagne else trait_b) == "pru":
		perte_vainqueur *= 0.75
	return {"a_gagne": a_gagne, "perte_vaincu": perte_vaincu, "perte_vainqueur": perte_vainqueur,
		"prises": 0.5 if t_v == "abord" else 0.15 if t_v == "canon" else 0.2, "prises_vainqueur": 0.1}

# Navires perdus par une flotte : {coules {type: n}, pris {type: n}, total_coules, total_pris}.
# Les pertes suivent la règle de la mer sans biais d'arrondi (MerRegles.pertes) ; une part
# des navires perdus, arrondie par type, est prise par l'adversaire.
static func pertes(navires: Dictionary, types: Dictionary, fraction: float, part_prise: float, tirer: Callable) -> Dictionary:
	var perdus := MerRegles.pertes(navires, types, fraction, tirer)
	var r := {"coules": {}, "pris": {}, "total_coules": 0, "total_pris": 0}
	for k in perdus:
		var d := int(perdus[k])
		if d <= 0:
			continue
		var c := mini(d, roundi(d * part_prise))
		if c > 0:
			r.pris[k] = c
		if d - c > 0:
			r.coules[k] = d - c
		r.total_pris += c
		r.total_coules += d - c
	return r

# Même chose pour une bande de pirates (n sloops) ; un tirage.
static func pertes_pirates(n: int, fraction: float, part_prise: float, tirage: float) -> Dictionary:
	var x := n * fraction
	var l := mini(n, int(floor(x)) + (1 if tirage < x - floor(x) else 0))
	var c := roundi(l * part_prise)
	return {"coules": {"sloop": l - c} if l - c > 0 else {}, "pris": {"sloop": c} if c > 0 else {},
		"total_coules": l - c, "total_pris": c}

# Butin que des pirates tirent de navires pris : 6 par flûte, 3 par navire lourd.
static func butin_pirates(pris: Dictionary) -> int:
	return int(_n(pris, "flute")) * 6 + int(_n(pris, "vaisseau") + _n(pris, "galion")) * 3

# Or que le vainqueur trouve sur des pirates battus (butin des cales, rançon des prises) ;
# une bande réduite à moins de 3 navires est anéantie et tout son butin est pris.
static func butin_sur_pirates(butin: int, pris: int, restants: int) -> Dictionary:
	var part := roundi(butin * 0.6)
	var g := part + pris * 3
	var reste := butin - part
	if restants < 3:
		g += reste + 25
		reste = 0
	return {"or": g, "reste": reste, "aneantie": restants < 3}

# Butin que des pirates vainqueurs ajoutent à leurs cales : 4 par navire pris, plus 10.
static func butin_victoire_pirates(pris: int) -> int:
	return pris * 4 + 10

# Or d'un vainqueur dont l'amiral est corsaire : +50 % (arrondi).
static func or_corsaire(montant: int, qualite: String) -> int:
	return montant + (roundi(montant * 0.5) if qualite == "cor" and montant > 0 else 0)

# Expérience gagnée par une flotte après une bataille (plafond 100).
static func experience_apres(xp: float, vainqueur: bool) -> float:
	return minf(100.0, xp + (12.0 if vainqueur else 6.0))

# Une flotte cherche-t-elle le combat contre l'autre ?
# p : {chasse (elle poursuit celle-ci), bord (troupes à bord), guerre (navires de guerre),
#      humain, mission ("" / "patrouille" / "chasse" / "escorte" / "course"), force} ;
# autre : {pirates, force}.
static func veut(p: Dictionary, autre: Dictionary) -> bool:
	if p.get("chasse", false):
		return true
	if p.get("bord", false) or float(p.get("guerre", 0)) < 3.0:
		return false
	if p.get("humain", false):
		var m := String(p.get("mission", ""))
		return m in ["patrouille", "escorte", "course"] or (m == "chasse" and autre.get("pirates", false))
	return float(p.get("force", 0.0)) >= float(autre.get("force", 0.0)) * 0.9

# Une bande de pirates attaque-t-elle ? Sa proie, ou une flotte nettement plus faible.
static func pirates_veulent(proie: bool, en_fuite: bool, force_bande: float, force_autre: float) -> bool:
	return proie or (not en_fuite and force_autre < force_bande * 0.7)

# Rapport de forces lu au conseil (navShowQ).
static func rapport(force_moi: float, force_eux: float) -> String:
	var s := force_moi + force_eux
	var r := force_moi / (s if s != 0.0 else 1.0)
	return "nettement favorable" if r > 0.62 else "favorable" if r > 0.53 else "équilibré" if r > 0.47 \
		else "défavorable" if r > 0.38 else "très défavorable"

# ---- Pirates : bandes et repaires (bloc 064 ; sites de l'Atlantique du bloc 130) ----

const PIRATES_PORTEE := 320.0      # km : une bande chasse et pille à cette distance de son repaire
const PIRATES_VUE_PROIE := 220.0   # km : une bande voit un marchand ou une flotte chargée
const BUTIN_CONVOI := 20           # butin d'une bande qui prend un convoi (choix : l'arrivée seule compte)

# Navires d'une nouvelle bande : 6 à 10, plus 2 par année de partie (6 au plus). t : entier 0..4.
static func taille_bande(t: int, jours: float) -> int:
	return 6 + t + mini(6, int(floor(jours / 360.0)) * 2)

# Bandes en mer à la fois pour un repaire : une, deux après 300 jours.
static func bandes_max(jours: float) -> int:
	return 2 if jours > 300.0 else 1

# Une flotte menace-t-elle une bande ? (au moins 3 navires de guerre, force > 0,8 × la bande)
static func menace(guerre_flotte: float, force_flotte: float, force_bande: float) -> bool:
	return guerre_flotte >= 3.0 and force_flotte > force_bande * 0.8

# Une flotte chargée est-elle une proie ? (force < 0,7 × la bande)
static func proie(force_flotte: float, force_bande: float) -> bool:
	return force_flotte <= force_bande * 0.7

# Risque qu'une bande prenne un convoi qui passe : 5 % s'il est escorté d'au moins la moitié
# de ses navires, 30 % sinon ; la flotte de l'argent n'est attaquée que par 12 navires ou plus.
static func risque_convoi_pirates(escorte: int, n: int, flotte_argent := false) -> float:
	if n < 3 or (flotte_argent and n < 12):
		return 0.0
	if flotte_argent:
		return 0.04
	return 0.05 if escorte >= n / 2.0 else 0.3

# Butin d'une journée de pillage autour d'un port : 4 + 3 par taille de la ville.
static func butin_pillage(taille: int) -> int:
	return 4 + taille * 3

# Défenseurs d'un repaire assailli : garnison et bandes au mouillage, × 1,3 (palissade).
static func defense_repaire(garnison: int, au_repaire: int) -> int:
	return roundi((garnison + au_repaire) * 1.3)

# Or pris dans un repaire brûlé : son butin plus 40.
static func butin_repaire(butin: int) -> int:
	return butin + 40
