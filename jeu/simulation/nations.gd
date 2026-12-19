extends RefCounted

# Domaine « nations » branché dans la partie (temps 2) : les nations amérindiennes,
# jouées par l'IA, jamais par un joueur. Règles pures : nations_regles.gd. Cahier :
# docs/regles/nations.md. Tout se joue à l'ouverture de chaque mois.
#
# monde.etat["nations"] (nombres, textes, listes et dictionnaires seulement) :
#   pop, pop0   nation -> habitants (aujourd'hui, en 1607)
#   attitude    nation -> {camp: attitude, de −100 à 100}
#   rep         camp -> réputation commune auprès de toutes les nations (50 au départ)
#   base        "nation|camp" -> établissements déjà sur leurs terres en 1607 (sans pression)
#   traites     "nation|camp" -> {clause: {fin, ...}} : commerce, frontiere (fb = établissements
#               à la signature), alliance
#   cessions    "nation|camp" -> jour de la cession
#   armes       nation -> {camp: jour} guerre ouverte contre ce camp
#   guerres     [{a, b, debut, pertes_a, pertes_b}] guerres entre nations
#   epidemies   nation -> jour de la dernière vague
#   visites     "nation|camp" -> jour du dernier émissaire ou de la dernière rencontre
#   avis        [{jour, camp, texte}] dernières nouvelles, 30 par camp

const R = preload("res://simulation/nations_regles.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Economie = preload("res://simulation/economie.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const DT = preload("res://simulation/diplomatie_textes.gd")

const RAYON_VILLAGES := 110.0     # terres sans contour : 110 km autour des villages (bloc 140)
const RAYON_RAID := 320.0
const RAYON_CONTACT := 300.0      # épidémies
const AVIS_MAX := 30
const CHANCE_RAID_GUERRE := 0.45
const PAIX_APRES := 150           # jours de guerre avant une paix possible
const DUREES := {"commerce": 720, "frontiere": 1080, "alliance": 720}
const ATTITUDE_REQUISE := {"commerce": 5.0, "frontiere": -20.0, "alliance": 40.0}
const VISITES := {"emissaire": {"or": 60, "gain": 4.0}, "rencontre": {"or": 0, "gain": 8.0}}
const RENCONTRE_KM := 60.0
const VISITE_DELAI := 30
const PAIX_SEUIL := -40.0
const FONDATION := -6.0           # attitude perdue à chaque fondation sur leurs terres (bloc 140)
const RUPTURE := {"attitude": -20.0, "k": 6.0}

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"inconnue": "Nation inconnue",
	"sans_compagnie": "Il faut une compagnie",
	"trop_tot": "Ils vous ont reçu il y a moins d'un mois",
	"trop_loin": "Votre compagnie doit être à moins de 60 km d'un de leurs villages",
	"or": "Il faut %d or",
	"clause": "Clause inconnue",
	"deja": "Ce traité court déjà",
	"guerre": "Ils sont en guerre contre vous",
	"refus": "%s : refus, il faudrait une attitude de %d au moins (%d aujourd'hui)",
	"sans_commerce": "Une alliance suppose d'abord un traité de commerce",
	"visite": "%s : bon accueil, attitude %+d.",
	"paix": "%s : la paix est faite avec %s.",
	"signe": "%s : traité signé avec %s, %s.",
	"clauses": {"commerce": "un traité de commerce", "frontiere": "une ligne de frontière", "alliance": "une alliance"},
	"guerilla": "Raid sur %s (%s) : %d or perdus.",
	"repousse": "La garnison de %s repousse un raid (%s).",
	"armes": "%s : la nation prend les armes contre %s.",
	"rompu": "Vos colons ont franchi la ligne de frontière (%s) : toutes les nations l'apprennent.",
	"epidemie": "Épidémie de %s (%s) : environ %d morts.",
	"guerre_nations": "Guerre entre %s et %s.",
	"paix_nations": "Paix entre %s et %s.",
}

# ---- Départ ----

static func fiches() -> Dictionary:
	return Donnees.lire("nations").get("nations", {})

static func preparer(monde) -> void:
	var e := {"pop": {}, "pop0": {}, "attitude": {}, "rep": {}, "base": {}, "traites": {}, "cessions": {},
		"armes": {}, "guerres": [], "epidemies": {}, "visites": {}, "avis": []}
	monde.etat["nations"] = e
	var F := fiches()
	for f in _ordre(F):
		var fi: Dictionary = F[f]
		e.pop[f] = int(fi.get("population", 3000))
		e.pop0[f] = e.pop[f]
		e.attitude[f] = {}
		for c in fi.get("attitudes", {}):
			e.attitude[f][c] = float(fi.attitudes[c])
		e.armes[f] = {}
		for c in Diplomatie.COURONNES:
			e.base[f + "|" + c] = _etablis(monde, f, c)
		for g in fi.get("guerres", []):
			if F.has(g) and not _en_guerre(e, f, g):
				e.guerres.append({"a": f, "b": g, "debut": 0, "pertes_a": 0, "pertes_b": 0})

# Une sauvegarde d'avant le temps 2 (état vide) repart de 1607.
static func _e(monde) -> Dictionary:
	if not monde.etat.get("nations", {}).has("pop"):
		preparer(monde)
	return monde.etat["nations"]

static func _ordre(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k

# ---- Terres (contour de la fiche, sinon autour des villages) : calculées une fois ----

static var _terres := {}   # nation -> {poly: PackedVector2Array, villages: [[x, y]], proches: [[lieu, km]]}

static func _terre(f: String) -> Dictionary:
	if _terres.is_empty():
		_construire()
	return _terres.get(f, {})

static func _construire() -> void:
	var F := fiches()
	var lieux := []
	for id in Carte.ids():
		var l := Carte.lieu(id)
		if l.get("genre", "") != "n" and float(l.get("lon", 0)) < -30.0:
			lieux.append(id)
	for f in _ordre(F):
		var t := {"poly": PackedVector2Array(), "villages": [], "proches": []}
		for q in F[f].get("territoire", []):
			var p := Carte.km(float(q[0]), float(q[1]))
			t.poly.append(Vector2(p[0], p[1]))
		for v in F[f].get("villages", []):
			var l := Carte.lieu(v)
			if not l.is_empty():
				t.villages.append([l.x, l.y])
		for id in lieux:
			var l := Carte.lieu(id)
			var d := _au_plus_pres(t.villages, l.x, l.y)
			if d < RAYON_RAID or _sur(t, l.x, l.y):
				t.proches.append([id, d])
		t.proches.sort_custom(func(a, b): return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0]))
		_terres[f] = t

static func _au_plus_pres(villages: Array, x: float, y: float) -> float:
	var d := INF
	for v in villages:
		d = minf(d, Vector2(x, y).distance_to(Vector2(v[0], v[1])))
	return d

static func _sur(t: Dictionary, x: float, y: float) -> bool:
	if t.poly.size() >= 3:
		return Geometry2D.is_point_in_polygon(Vector2(x, y), t.poly)
	return _au_plus_pres(t.villages, x, y) < RAYON_VILLAGES

# La nation dont (x, y) est la terre, ou "".
static func nation_en(x: float, y: float) -> String:
	for f in _ordre(fiches()):
		if _sur(_terre(f), x, y):
			return f
	return ""

# Établissements d'un camp sur les terres d'une nation : ses lieux et ses fondations.
static func _etablis(monde, f: String, camp: String) -> int:
	if camp == "":
		return 0
	var t := _terre(f)
	var k := 0
	for p in t.proches:
		var l := Carte.lieu(p[0])
		if Sieges.maitre(monde, p[0]) == camp and _sur(t, l.x, l.y):
			k += 1
	for et in monde.etat.get("colonisation", {}).get("etablissements", {}).values():
		if et is Dictionary and str(et.get("camp", "")) == camp and _sur(t, float(et.get("x", 0)), float(et.get("y", 0))):
			k += 1
	return k

# ---- Lu par les autres domaines et l'affichage ----

static func attitude(monde, f: String, camp: String) -> float:
	return float(_e(monde).attitude.get(f, {}).get(camp, 0.0))

static func reputation(monde, camp: String) -> float:
	return float(_e(monde).rep.get(camp, R.REPUTATION_DEPART))

static func traite(monde, f: String, camp: String, clause: String) -> bool:
	return _e(monde).traites.get(f + "|" + camp, {}).has(clause)

static func en_guerre_contre(monde, f: String, camp: String) -> bool:
	return _e(monde).armes.get(f, {}).has(camp)

# Une nation au moins est-elle en guerre contre le camp ?
static func en_guerre_avec(monde, camp: String) -> bool:
	for f in _e(monde).armes:
		if _e(monde).armes[f].has(camp):
			return true
	return false

static func pression(monde, f: String, camp: String) -> int:
	var e := _e(monde)
	if e.cessions.has(f + "|" + camp):
		return 0
	return maxi(0, _etablis(monde, f, camp) - int(e.base.get(f + "|" + camp, 0)))

static func palier(monde, f: String, camp: String) -> int:
	return R.palier_tension(attitude(monde, f, camp), pression(monde, f, camp), _accord(monde, f, camp),
		en_guerre_contre(monde, f, camp))

# Pour la colonisation (taux_croissance) : null hors des terres d'une nation.
static func nation_pour_colonie(monde, camp: String, x: float, y: float, fort := false):
	var f := nation_en(x, y)
	if f == "":
		return null
	return {"guerre": en_guerre_contre(monde, f, camp), "fort": fort, "cession": _e(monde).cessions.has(f + "|" + camp),
		"commerce": traite(monde, f, camp, "commerce"), "pression": pression(monde, f, camp)}

# Pour la colonisation : une fondation sur leurs terres fâche la nation tout de suite.
static func signaler_fondation(monde, camp: String, x: float, y: float) -> void:
	var f := nation_en(x, y)
	if f != "" and not _e(monde).cessions.has(f + "|" + camp):
		_ajouter(monde, f, camp, FONDATION)

# Pour le commerce : multiplicateur des achats de la nation à ce camp.
static func traite_de(monde, f: String, camp: String) -> float:
	var e := _e(monde)
	return R.traite(camp, traite(monde, f, camp, "commerce") or traite(monde, f, camp, "alliance"), "",
		int(e.pop.get(f, 1)), int(e.pop0.get(f, 1)))

static func guerriers(monde, f: String) -> int:
	return R.guerriers(int(_e(monde).pop.get(f, 0)), _part(f))

static func avis(monde) -> Array:
	return _e(monde).avis

# Ce que montre un écran : une ligne par nation que le camp connaît (attitude non nulle,
# traité, guerre ou terres voisines de ses lieux).
static func vue(monde, camp: String) -> Array:
	var e := _e(monde)
	var F := fiches()
	var L := []
	for f in _ordre(F):
		var p := palier(monde, f, camp)
		L.append({"id": f, "nom": str(F[f].get("nom", f)), "pop": int(e.pop[f]), "guerriers": guerriers(monde, f),
			"attitude": int(round(attitude(monde, f, camp))), "palier": R.PALIERS[p], "pression": pression(monde, f, camp),
			"traites": e.traites.get(f + "|" + camp, {}).keys(), "reputation": R.texte_reputation(reputation(monde, camp))})
	return L

# ---- Un mois ----

static func pas(monde) -> void:
	if not Temps.nouveau_mois(monde):
		return
	var e := _e(monde)
	var tirer: Callable = monde.hasard.reel
	var jour := int(Temps.jour(monde))
	for f in _ordre(e.pop):
		_traites_du_mois(monde, f, jour)
		for camp in _camps(e, f):
			_tension(monde, f, camp, tirer, jour)
	_guerres_entre_nations(monde, tirer, jour)
	for f in _ordre(e.pop):
		_epidemie(monde, f, tirer, jour)

# Les camps qui comptent pour une nation : les couronnes, et ceux qui l'ont approchée.
static func _camps(e: Dictionary, f: String) -> Array:
	var c := Diplomatie.COURONNES.duplicate()
	for k in _ordre(e.attitude.get(f, {})):
		if not k in c:
			c.append(k)
	return c

static func _accord(monde, f: String, camp: String) -> bool:
	var t: Dictionary = _e(monde).traites.get(f + "|" + camp, {})
	if Diplomatie.COURONNES.has(camp):
		return t.has("frontiere") or t.has("commerce")
	return not t.is_empty()

static func _part(f: String) -> float:
	var fi: Dictionary = fiches().get(f, {})
	return R.part_guerriers(int(fi.get("population", 0)), int(fi.get("guerriers", 0)))

static func _caractere(f: String) -> String:
	return str(fiches().get(f, {}).get("caractere", "prudent"))

# Nom affiché d'une nation (lu par le commerce pour ses avis).
static func nom_de(f: String) -> String:
	return _nom(f)

static func _nom(f: String) -> String:
	return str(fiches().get(f, {}).get("nom", f))

static func _ajouter(monde, f: String, camp: String, v: float) -> void:
	var a: Dictionary = _e(monde).attitude[f]
	a[camp] = clampf(float(a.get(camp, 0.0)) + v, -100.0, 100.0)

# « la France » pour une couronne ; « vous » pour la compagnie qui lit la nouvelle.
static func _qui(camp: String) -> String:
	return DT.le(camp) if Diplomatie.COURONNES.has(camp) else "vous"

# Une nouvelle pour un camp ; AVIS_MAX gardées par camp.
static func _avis(monde, camp: String, texte: String) -> void:
	var e := _e(monde)
	e.avis.append({"jour": int(Temps.jour(monde)), "camp": camp, "texte": texte})
	var siennes: Array = e.avis.filter(func(n): return n.camp == camp)
	if siennes.size() > AVIS_MAX:
		e.avis.erase(siennes[0])

# Une nouvelle d'une nation (épidémie, guerre entre nations) : pour chaque compagnie
# qui l'a approchée ; les couronnes n'ont pas de journal.
static func _avis_nation(monde, nations: Array, texte: String) -> void:
	var camps := {}
	for f in nations:
		for c in _e(monde).attitude.get(f, {}):
			if not Diplomatie.COURONNES.has(c):
				camps[c] = true
	for c in _ordre(camps):
		_avis(monde, c, texte)

static func _traites_du_mois(monde, f: String, jour: int) -> void:
	var e := _e(monde)
	for camp in _camps(e, f):
		var cle: String = f + "|" + camp
		var t: Dictionary = e.traites.get(cle, {})
		for k in _ordre(t):
			if k == "frontiere" and _etablis(monde, f, camp) > int(t[k].fb):
				t.erase(k)
				_rompre(monde, f, camp)
			elif jour >= int(t[k].fin):
				t.erase(k)
				var r := reputation(monde, camp)
				e.rep[camp] = R.reputation_apres_gain(r, 2.0 if Diplomatie.COURONNES.has(camp) else 3.0)
		if t.is_empty():
			e.traites.erase(cle)

# Une parole rompue : la nation lésée se fâche, les autres aussi (bloc 142).
static func _rompre(monde, f: String, camp: String) -> void:
	var e := _e(monde)
	_ajouter(monde, f, camp, RUPTURE.attitude)
	e.rep[camp] = R.reputation_apres_rupture(reputation(monde, camp), RUPTURE.k)
	var F := fiches()
	for g in _ordre(e.pop):
		if g == f:
			continue
		var lien := "ami" if f in F[g].get("amis", []) else "rival" if f in F[g].get("rivaux", []) else ""
		_ajouter(monde, g, camp, -R.atteinte_attitude(RUPTURE.k, lien))
	_avis(monde, camp, TEXTES.rompu % _nom(f))

# Pression des colons, guérilla, guerre ouverte et paix (bloc 143 et tension par étapes).
static func _tension(monde, f: String, camp: String, tirer: Callable, jour: int) -> void:
	var e := _e(monde)
	var k := pression(monde, f, camp)
	if k > 0:
		var terres := false
		for w in fiches()[f].get("desirs", []):
			terres = terres or w.get("type", "") == "terres"
		_ajouter(monde, f, camp, -R.pression_colons(k, terres))
	var p := palier(monde, f, camp)
	var att := attitude(monde, f, camp)
	if p == 3:
		if tirer.call() < CHANCE_RAID_GUERRE:
			_raid(monde, f, camp, tirer, 1.0)
		var depuis := jour - int(e.armes[f][camp])
		var faible := guerriers(monde, f) < int(fiches()[f].get("population", 9000)) * _part(f) * 0.5
		if depuis >= PAIX_APRES and (att > PAIX_SEUIL or faible or tirer.call() < 0.04) \
				and tirer.call() < 0.2:
			_paix(monde, f, camp)
	elif p == 2:
		if tirer.call() < R.CHANCE_GUERILLA:
			_raid(monde, f, camp, tirer, R.PARTI_GUERILLA)
		if tirer.call() < R.chance_guerre_ouverte(att, k, _caractere(f), false):
			e.armes[f][camp] = jour
			e.attitude[f][camp] = minf(att, -60.0)
			_avis(monde, camp, TEXTES.armes % [_nom(f), _qui(camp)])

static func _paix(monde, f: String, camp: String) -> void:
	var e := _e(monde)
	e.armes[f].erase(camp)
	e.attitude[f][camp] = maxf(attitude(monde, f, camp), -25.0)
	_avis(monde, camp, TEXTES.paix % [_nom(f), _qui(camp)])

# Raid sur l'établissement le plus proche du camp (lieu tenu ou fondation à venir).
static func _raid(monde, f: String, camp: String, tirer: Callable, echelle: float) -> void:
	var e := _e(monde)
	for p in _terre(f).proches:
		if Sieges.maitre(monde, p[0]) != camp:
			continue
		var l := Carte.lieu(p[0])
		var r := R.raid_sur_puissance({"pop": int(e.pop[f]), "part": _part(f)}, int(Sieges.garnison(monde, p[0])),
			int(l.get("taille", 0)), Economie.caisse(monde, camp), tirer, echelle)
		if not r.lance:
			return
		if r.reussi:
			Economie.payer(monde, camp, float(r.butin))
			_avis(monde, camp, TEXTES.guerilla % [str(l.nom), _nom(f), int(r.butin)])
		else:
			e.pop[f] = int(r.pop)
			_avis(monde, camp, TEXTES.repousse % [str(l.nom), _nom(f)])
		return

static func _en_guerre(e: Dictionary, a: String, b: String) -> bool:
	for w in e.guerres:
		if (w.a == a and w.b == b) or (w.a == b and w.b == a):
			return true
	return false

# Guerres entre nations : raids, paix d'usure, nouvelles guerres entre rivaux (bloc 143).
static func _guerres_entre_nations(monde, tirer: Callable, jour: int) -> void:
	var e := _e(monde)
	for w in e.guerres.duplicate():
		if tirer.call() < 0.7:
			var r := R.raid_entre_nations({"pop": int(e.pop[w.a]), "part": _part(w.a), "caractere": _caractere(w.a)},
				{"pop": int(e.pop[w.b]), "part": _part(w.b), "caractere": _caractere(w.b)}, tirer)
			if r.lance:
				e.pop[w.a] = int(r.pop_a)
				e.pop[w.b] = int(r.pop_b)
				w.pertes_a = int(w.pertes_a) + int(r.pertes_a)
				w.pertes_b = int(w.pertes_b) + int(r.pertes_b)
		var ch := R.chance_paix_usure(jour - int(w.debut), int(w.pertes_a) + int(w.pertes_b),
			guerriers(monde, w.a) + guerriers(monde, w.b))
		if ch > 0 and tirer.call() < ch:
			e.guerres.erase(w)
			_avis_nation(monde, [w.a, w.b], TEXTES.paix_nations % [_nom(w.a), _nom(w.b)])
	var F := fiches()
	for f in _ordre(e.pop):
		var n := 0
		for w in e.guerres:
			n += 1 if w.a == f or w.b == f else 0
		if n >= 2:
			continue
		for g in F[f].get("rivaux", []):
			if not e.pop.has(g) or _en_guerre(e, f, g):
				continue
			if tirer.call() < 0.01 * R.BELLICOSITE.get(_caractere(f), 1.0):
				e.guerres.append({"a": f, "b": g, "debut": jour, "pertes_a": 0, "pertes_b": 0})
				_avis_nation(monde, [f, g], TEXTES.guerre_nations % [_nom(f), _nom(g)])
				break

# Épidémies : les contacts européens apportent la maladie (bloc 144).
static func _epidemie(monde, f: String, tirer: Callable, jour: int) -> void:
	var e := _e(monde)
	var t := _terre(f)
	if t.villages.is_empty():
		return
	var tailles := []
	for p in t.proches:
		var m := Sieges.maitre(monde, p[0])
		if p[1] < RAYON_CONTACT and m != "" and not e.pop.has(m):
			tailles.append(int(Carte.lieu(p[0]).get("taille", 0)))
	var traites := 0
	for cle in e.traites:
		if cle.begins_with(f + "|") and e.traites[cle].has("commerce"):
			traites += 1
	var depuis := -1 if not e.epidemies.has(f) else jour - int(e.epidemies[f])
	var r := R.epidemie(int(e.pop[f]), R.contacts_epidemie(tailles, traites), depuis, tirer)
	if r.survient:
		e.pop[f] = int(r.pop)
		e.epidemies[f] = jour
		_avis_nation(monde, [f], TEXTES.epidemie % [r.maladie, _nom(f), int(r.morts)])

# ---- Ordres d'une compagnie (commandes/nations_*.gd) ----

static func refus_visite(monde, camp: String, d: Dictionary, ici: String) -> String:
	var f := str(d.get("nation", ""))
	var mode := str(d.get("mode", ""))
	if not VISITES.has(mode):
		return TEXTES.mal_formee
	if not fiches().has(f):
		return TEXTES.inconnue
	if camp == "":
		return TEXTES.sans_compagnie
	var v = _e(monde).visites.get(f + "|" + camp)
	if v != null and int(Temps.jour(monde)) - int(v) < VISITE_DELAI:
		return TEXTES.trop_tot
	if mode == "rencontre":
		var l := Carte.lieu(ici)
		if l.is_empty() or _au_plus_pres(_terre(f).villages, l.x, l.y) > RENCONTRE_KM:
			return TEXTES.trop_loin
	if Economie.caisse(monde, camp) < VISITES[mode].or:
		return TEXTES["or"] % VISITES[mode].or
	return ""

# Émissaire (de loin, plus cher) ou rencontre en personne (sur place) : l'attitude monte ;
# en guerre, une attitude remontée au-dessus de −40 ramène la paix.
static func visiter(monde, camp: String, d: Dictionary) -> void:
	var f := str(d.nation)
	var v: Dictionary = VISITES[str(d.mode)]
	Economie.payer(monde, camp, float(v.or))
	_e(monde).visites[f + "|" + camp] = int(Temps.jour(monde))
	var gain: float = v.gain * (0.5 + reputation(monde, camp) / 100.0)
	_ajouter(monde, f, camp, gain)
	_avis(monde, camp, TEXTES.visite % [_nom(f), int(round(gain))])
	if en_guerre_contre(monde, f, camp) and attitude(monde, f, camp) > PAIX_SEUIL:
		_paix(monde, f, camp)

static func refus_traite(monde, camp: String, d: Dictionary) -> String:
	var f := str(d.get("nation", ""))
	var k := str(d.get("clause", ""))
	if not fiches().has(f):
		return TEXTES.inconnue
	if camp == "":
		return TEXTES.sans_compagnie
	if not DUREES.has(k):
		return TEXTES.clause
	if traite(monde, f, camp, k):
		return TEXTES.deja
	if en_guerre_contre(monde, f, camp):
		return TEXTES.guerre
	if k == "alliance" and not traite(monde, f, camp, "commerce"):
		return TEXTES.sans_commerce
	var a := attitude(monde, f, camp)
	if a < ATTITUDE_REQUISE[k]:
		return TEXTES.refus % [_nom(f), int(ATTITUDE_REQUISE[k]), int(round(a))]
	return ""

static func signer(monde, camp: String, d: Dictionary) -> void:
	var f := str(d.nation)
	var k := str(d.clause)
	var e := _e(monde)
	var cle := f + "|" + camp
	if not e.traites.has(cle):
		e.traites[cle] = {}
	e.traites[cle][k] = {"fin": int(Temps.jour(monde)) + int(DUREES[k]), "fb": _etablis(monde, f, camp)}
	_ajouter(monde, f, camp, 4.0)
	_avis(monde, camp, TEXTES.signe % [_nom(f), _qui(camp), TEXTES.clauses[k]])
