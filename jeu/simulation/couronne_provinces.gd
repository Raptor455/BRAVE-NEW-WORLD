extends RefCounted

# Règles pures des habitants du royaume (mode pays), reprises du gouvernement de 1607
# (ancien bloc 173) : disette et épidémie des villes d'Europe, familles qui partent
# vers un refuge, soupes et lazarets. La contestation des villes d'Amérique est tenue
# par possessions.gd (domaine colonisation). Aucune lecture de la partie ici :
# couronne.gd fournit les villes et écrit le résultat.
# Prouvé par jeu/tests/references/royaume.json (node outils/regles/royaume.cjs),
# cahier docs/regles/royaume.md.
#
# Fiche civile d'une ville (monde.etat.couronne.villes[lieu]) :
#   maitre    couronne qui tient le registre ; une fiche d'un autre maître est ignorée
#   pop       habitants (registre civil, distinct des recrues)
#   faim      0 à 6 ; fievre : mois d'épidémie restants
#   secours, lazaret : mois de fin des soupes et du lazaret
#   entrees, sorties, deces : mouvements du dernier mois

const PEUPLES := [1200, 3600, 9800, 24000]
const REFUGE_PLACES := 60
const REFUGE_DESIGNE_PLACES := 240

# Actes d'une ville : coût, et coût avec la dîme des hospices (privilège 1).
const SOUPES := [18, 9]
const LAZARET := [24, 12]
const REFUGE := 12

const TEXTES := {
	"accueil": "Ouvrir un refuge",
	"accueil_effet": "Jusqu’à 240 arrivées par mois au lieu de 60. Repli automatique si la ville est menacée.",
	"ble": "Financer les soupes",
	"ble_effet": "Trois mois de grains pour la moitié des besoins. Réduit la faim.",
	"soins": "Ouvrir un lazaret",
	"soins_effet": "Trois mois de protection. Le foyer se résorbe à la clôture. Production −10 %.",
	"refus_refuge": "Refuge désigné.",
	"refus_assiegee": "Ville assiégée.",
	"refus_secours": "Secours en cours.",
	"refus_siege_livraison": "Le siège empêche la livraison.",
	"refus_lazaret": "Lazaret en service.",
	"refus_deja": "Un acte déjà signé ce mois dans cette rubrique.",
	"refus_tresor": "Trésor insuffisant.",
	"refus_inconnue": "Décision inconnue.",
	"accueille": "%s accueille %d habitants déplacés.",
}

# Arrondi de l'ancien jeu (Math.round) et bornes, comme couronne.gd.
static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func borne(v: float, bas := 0, haut := 100) -> int:
	return clampi(arrondi(v), bas, haut)

static func peuples(taille: int) -> int:
	return PEUPLES[taille] if taille >= 0 and taille < PEUPLES.size() else PEUPLES[0]

# La fiche d'une ville pour ce maître : la sienne, ou une neuve qui garde habitants,
# faim et fièvre d'une fiche d'un autre maître (ville prise).
static func fiche(z, taille: int, maitre: String) -> Dictionary:
	if z is Dictionary and z.get("maitre", "") == maitre:
		return z
	var ancien: Dictionary = z if z is Dictionary else {}
	return {"maitre": maitre, "pop": int(ancien.get("pop", peuples(taille))), "faim": int(ancien.get("faim", 0)),
		"fievre": int(ancien.get("fievre", 0)), "secours": 0, "lazaret": 0, "entrees": 0, "sorties": 0, "deces": 0}

# Ajoute q habitants (négatif : en retire) entre le quart et le double de la taille.
# Rend {delta, recrues} : dix habitants font une recrue de plus ou de moins.
static func population(z: Dictionary, taille: int, q: float) -> Dictionary:
	var avant: int = z.pop
	z.pop = borne(avant + q, ceili(peuples(taille) * 0.25), peuples(taille) * 2)
	var delta: int = z.pop - avant
	return {"delta": delta, "recrues": int(delta / 10.0)}

# ---- 1. Une ville d'Europe à la clôture ----

# v : {taille, port, i (rang fixe de la ville), manque (grains manquants ou siège)}.
# La faim monte d'un point par mois de manque sans soupes, baisse de deux sinon.
# Un foyer naît sans tirage, dans un port ou une ville affamée, selon le rang et le mois.
# Rend {trouble, recrues}.
static func interieur(z: Dictionary, v: Dictionary, m: int) -> Dictionary:
	var manque: bool = v.get("manque", false)
	var aide: bool = z.secours >= m
	var soin: bool = z.lazaret >= m
	z.faim = borne(z.faim + (1 if manque and not aide else -2), 0, 6)
	if z.fievre:
		z.fievre = maxi(0, z.fievre - (3 if soin else 1))
	elif not soin and (v.get("port", false) or z.faim > 1) \
			and (int(v.get("i", 0)) * 31 + m * 13) % (19 if z.faim > 1 else 241) == 0:
		z.fievre = 3
	var recrues := 0
	var mortalite := (0.003 if z.fievre else 0.0) + (0.0025 if z.faim > 1 else 0.0)
	z.deces = 0
	if mortalite > 0.0:
		var p := population(z, int(v.get("taille", 0)), -ceili(z.pop * mortalite))
		z.deces = -p.delta
		recrues += p.recrues
	if not manque and not z.fievre and not z.faim and m % 3 == 0:
		recrues += population(z, int(v.get("taille", 0)), ceili(z.pop * 0.002)).recrues
	return {"trouble": z.faim > 0 or z.fievre > 0 or (manque and not aide), "recrues": recrues}

# ---- 2. Les villes d'une couronne : disettes, malades, refuge ----

# x : le royaume (accueil, flux, pertes, malades, disettes y sont écrits).
# villes : [{id, taille, port, i, manque, siege, amerique}] dans l'ordre des lieux.
# fiches : lieu -> fiche du registre (lue, jamais modifiée). Rend
# {villes: lieu -> fiche du mois, recrues: lieu -> recrues gagnées ou perdues, note}.
static func habitants(x: Dictionary, villes: Array, fiches: Dictionary, m: int) -> Dictionary:
	x.flux = 0
	x.pertes = 0
	x.malades = 0
	x.disettes = 0
	var R := {}
	var recrues := {}
	var refuge := {}
	var departs := []
	var accueil := String(x.get("accueil", ""))
	for v in villes:
		var z := fiche(fiches.get(v.id), int(v.taille), String(v.get("maitre", x.get("puissance", "")))).duplicate()
		z.entrees = 0
		z.sorties = 0
		z.deces = 0
		R[v.id] = z
		if v.get("amerique", false):
			continue
		var r := interieur(z, v, m)
		_ajouter(recrues, v.id, r.recrues)
		if r.trouble:
			if z.fievre:
				x.malades += 1
			if z.faim:
				x.disettes += 1
			x.pertes += z.deces
			departs.append(v)
		elif not v.get("siege", false) and (refuge.is_empty() or v.id == accueil
				or (refuge.id != accueil and peuples(int(v.taille)) > peuples(int(refuge.taille)))):
			refuge = v
	if accueil != "" and not villes.any(func(v): return v.id == accueil and not v.get("amerique", false)):
		x.accueil = ""
	var note := ""
	if not refuge.is_empty():
		var cible: Dictionary = R[refuge.id]
		var places: int = mini(peuples(int(refuge.taille)) * 2 - cible.pop,
			REFUGE_DESIGNE_PLACES if refuge.id == x.get("accueil", "") else REFUGE_PLACES)
		for v in departs:
			var z: Dictionary = R[v.id]
			var q := mini(places, ceili(z.pop * (0.008 if z.faim > 1 else 0.003)))
			if q <= 0:
				break
			var p := population(z, int(v.taille), -q)
			z.sorties = -p.delta
			_ajouter(recrues, v.id, p.recrues)
			var e := population(cible, int(refuge.taille), z.sorties)
			cible.entrees += e.delta
			_ajouter(recrues, refuge.id, e.recrues)
			places -= z.sorties
			x.flux += z.sorties
		if x.flux:
			note = TEXTES.accueille % [String(refuge.get("nom", refuge.id)), x.flux]
	return {"villes": R, "recrues": recrues, "note": note}

static func _ajouter(d: Dictionary, k: String, n: int) -> void:
	if n:
		d[k] = int(d.get(k, 0)) + n

# ---- 3. Actes d'une ville d'Europe ----

# page : province (la seule rubrique ici) ; v : {id, siege}. Chaque acte :
# {action, nom, cout, effet, refus} ("" si permis). Un acte par mois et par rubrique.
static func actes(x: Dictionary, z: Dictionary, v: Dictionary, page: String, m: int, tresor: float) -> Array:
	var liste := []
	var dime: int = 1 if x.privileges[1] else 0
	var siege: bool = v.get("siege", false)
	if page == "province":
		liste.append(_acte(x, page, m, tresor, "accueil", TEXTES.accueil, REFUGE, TEXTES.accueil_effet,
			TEXTES.refus_refuge if x.get("accueil", "") == v.id else TEXTES.refus_assiegee if siege else ""))
		liste.append(_acte(x, page, m, tresor, "ble", TEXTES.ble, SOUPES[dime], TEXTES.ble_effet,
			TEXTES.refus_secours if z.secours > m else TEXTES.refus_siege_livraison if siege else ""))
		liste.append(_acte(x, page, m, tresor, "soins", TEXTES.soins, LAZARET[dime], TEXTES.soins_effet,
			TEXTES.refus_lazaret if z.lazaret > m else ""))
	return liste

static func _acte(x: Dictionary, page: String, m: int, tresor: float, action: String, nom: String,
		cout: int, effet: String, bloc: String) -> Dictionary:
	var refus := bloc
	if refus == "":
		if x.actes.get(page, -1) == m:
			refus = TEXTES.refus_deja
		elif not tresor >= cout:
			refus = TEXTES.refus_tresor
	return {"action": action, "nom": nom, "cout": cout, "effet": effet, "refus": refus}

# Signe un acte. Rend {refus} ou {refus: "", royaume, fiche, tresor} (copies).
static func signer(x: Dictionary, z: Dictionary, v: Dictionary, page: String, action: String,
		m: int, tresor: float) -> Dictionary:
	var a := {}
	for k in actes(x, z, v, page, m, tresor):
		if k.action == action:
			a = k
	if a.is_empty():
		return {"refus": TEXTES.refus_inconnue}
	if a.refus != "":
		return {"refus": a.refus}
	var r := x.duplicate(true)
	var f := z.duplicate(true)
	r.actes[page] = m
	match action:
		"accueil":
			r.accueil = v.id
		"ble":
			f.secours = m + 3
		"soins":
			f.lazaret = m + 3
	return {"refus": "", "royaume": r, "fiche": f, "tresor": tresor - a.cout}

# ---- 4. Effets lus par les autres domaines ----

# Points retirés à l'ordre public d'une ville par sa faim et sa fièvre. Le soulèvement
# d'une ville d'Amérique (−15 dans l'ancien jeu) relève de possessions.gd.
static func malus_d_ordre(z) -> int:
	if not z is Dictionary:
		return 0
	return (5 if z.faim > 1 else 0) + (4 if z.fievre else 0)

# Facteurs des marchés : besoin et production selon les habitants, la fièvre et le
# lazaret ; aide = soupes en cours. {} sans fiche de ce maître.
static func facteurs(z, taille: int, jour: float) -> Dictionary:
	if not z is Dictionary:
		return {}
	var ratio := clampf(z.pop / float(peuples(taille)), 0.8, 1.2)
	return {"besoin": ratio, "production": (0.5 + 0.5 * ratio) * (0.82 if z.fievre else 1.0)
		* (0.9 if z.lazaret >= jour / 30.0 else 1.0), "aide": z.secours >= jour / 30.0}
