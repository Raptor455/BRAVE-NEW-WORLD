extends RefCounted

# Lecture du contrôle des provinces pour la carte (calque 18_provinces.gd) : provinces,
# régions, teintes, centres, disputes et alertes de front. Rien ici n'écrit le monde.

const Controle = preload("res://simulation/controle.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Lecture = preload("res://affichage/lecture.gd")
const T = preload("res://affichage/textes_outils.gd").T

# Palette de pilote180.gd : une teinte par région (France) ou par pays (reste de l'Europe).
const PALETTE := ["d59379", "e4cc7a", "a3c584", "b498c9", "ce8394", "9fb8cf", "aca46c", "77b9ad",
	"d4ac8f", "bda4db", "db9866", "88b8c9"]

static var _infos := {}  # province -> {region, souverain, chef, centre, teinte, sites}
static var _regions := {}  # region -> {nom, centre}

# Provinces du réseau d'Europe, avec leur région (France) ou leur pays, leur chef-lieu,
# leur centre sur la carte et leur teinte (claire ou sombre une province sur deux).
static func provinces() -> Dictionary:
	if not _infos.is_empty():
		return _infos
	var d := Donnees.lire("localites")
	var regions: Array = []
	var sommes := {}
	for nom in Controle.provinces():
		var ids: Array = Controle.sites_de(nom)
		var f := Controle.fiche(ids[0])
		var region: String = f.region
		if not region in regions:
			regions.append(region)
		var c := Vector2.ZERO
		var chef := ""
		var sites := []
		for id in ids:
			var p: Vector2 = Lecture.lieu(id).get("p", Vector2.ZERO)
			c += p
			sites.append([id, p])
			if Controle.fiche(id).chef and chef == "":
				chef = id
		c /= ids.size()
		if not sommes.has(region):
			sommes[region] = [Vector2.ZERO, 0]
		sommes[region][0] += c
		sommes[region][1] += 1
		var teinte := Color(PALETTE[regions.find(region) % PALETTE.size()])
		teinte = teinte.lightened(0.24) if _infos.size() % 2 else teinte.darkened(0.13)
		_infos[nom] = {"region": region, "souverain": f.pays, "chef": chef if chef != "" else ids[0],
			"centre": c, "teinte": teinte, "sites": sites}
	for r in sommes:
		var nom: String = d.get("regions_de_france", {}).get(r, d.get("pays", {}).get(r, r))
		_regions[r] = {"nom": nom, "centre": sommes[r][0] / sommes[r][1]}
	return _infos

static func regions() -> Dictionary:
	provinces()
	return _regions

# Provinces disputées aujourd'hui (un lieu occupé ou assiégé), triées.
static func disputees(monde) -> Array:
	var l := []
	if monde == null:
		return l
	for nom in provinces():
		var v := Controle.vue_province(monde, nom)
		if v.get("disputee", false):
			l.append(nom)
	l.sort()
	return l

# Alertes de front d'un pays, comme fronts220.gd : lieux assiégés d'abord, puis occupés,
# puis provinces éprouvées. [{lieu, nom, province, texte, gravite}] (gravité : 3 siège, 2 occupé).
static func alertes(monde, pays: String) -> Array:
	var l := []
	if monde == null or pays == "":
		return l
	for nom in provinces():
		var info: Dictionary = _infos[nom]
		if info.souverain != pays:
			continue
		for s in info.sites:
			var id: String = s[0]
			var att := Controle.attaque_de(monde, id)
			var tenu := Controle.pays_de(monde, id)
			if att != "":
				l.append({"lieu": id, "nom": Controle.fiche(id).nom, "province": nom, "gravite": 3,
					"texte": T.assiege % Controle.nom_pays(att)})
			elif tenu != pays:
				l.append({"lieu": id, "nom": Controle.fiche(id).nom, "province": nom, "gravite": 2,
					"texte": T.tenu % Controle.nom_pays(tenu)})
	l.sort_custom(func(a, b): return a.gravite > b.gravite or (a.gravite == b.gravite and a.nom < b.nom))
	return l

# Change quand un lieu change de mains ou qu'un siège s'ouvre ou se lève (pas chaque jour
# de siège : seuls le maître et l'assiégeant comptent).
static func revision(monde) -> int:
	if monde == null:
		return 0
	var s: Dictionary = monde.etat.get("sieges", {})
	var sites: Dictionary = monde.etat.get("controle", {}).get("sites", {})
	var cle := []
	for id in sites:
		cle.append([id, sites[id].get("pays", ""), sites[id].get("attaque", "")])
	return hash([cle, s.get("maitres", {}), s.get("places", {}).keys()])

# ---- Vue Pays et registre des provinces (europe240.gd) ----

const NIVEAUX := ["", "I", "II", "III"]
static var _types := {}  # id -> genre de localites.json (ville, bourg, pont…)

# Ordre de l'atlas de la V250 (atlas240.gd), puis les pays que le réseau ajouterait.
const ORDRE := ["fra", "ang", "esp", "por", "hol", "sue", "dan", "emp", "pol", "sav", "vni", "sui", "pap", "tos"]
static var _liste_pays := []
static var _par_pays := {}
static var _total := Vector2i(-1, -1)

# Pays du réseau et leurs provinces : ne dépendent que des données, lus une fois.
# Les listes rendues sont partagées : ne pas les modifier.
static func pays() -> Array:
	if _liste_pays.is_empty():
		for nom in provinces():
			var c: String = _infos[nom].souverain
			if not _par_pays.has(c):
				_par_pays[c] = []
				_liste_pays.append(c)
			_par_pays[c].append(nom)
		_liste_pays.sort_custom(func(a, b): return (ORDRE.find(a) if a in ORDRE else 99) < (ORDRE.find(b) if b in ORDRE else 99))
	return _liste_pays

static func provinces_du_pays(code: String) -> Array:
	pays()
	return _par_pays.get(code, [])

# Lieux et liaisons locales du réseau, pour l'en-tête de l'atlas.
static func reseau_total() -> Vector2i:
	if _total.x < 0:
		Controle._catalogue()
		var lieux := 0
		var liaisons := 0
		for c in Controle._pays:
			lieux += Controle._pays[c].sites.size()
			for id in Controle._pays[c].voisins:
				liaisons += Controle._pays[c].voisins[id].size()
		_total = Vector2i(lieux, liaisons / 2)
	return _total

# Liste des provinces d'un pays pour l'atlas : part tenue, disputée, nombre de lieux.
static func liste_du_pays(monde, code: String) -> Array:
	var l := []
	for nom in provinces_du_pays(code):
		var v: Dictionary = Controle.vue_province(monde, nom) if monde != null else {}
		l.append({"nom": nom, "part": v.get("part", 100), "disputee": v.get("disputee", false),
			"lieux": _infos[nom].sites.size()})
	return l

# Bilan d'un pays : lieux, isolés (tenus, libres, coupés de leurs lignes), sièges, disputé.
static func bilan_pays(monde, code: String) -> Dictionary:
	var r := {"lieux": 0, "isoles": 0, "sieges": 0, "disputee": false, "provinces": 0}
	var reseau := Controle.reseau(monde, code) if monde != null else {}
	for nom in provinces_du_pays(code):
		r.provinces += 1
		for s in _infos[nom].sites:
			var id: String = s[0]
			r.lieux += 1
			if monde == null:
				continue
			var att := Controle.attaque_de(monde, id)
			var tenu := Controle.pays_de(monde, id)
			if att != "":
				r.sieges += 1
			if att != "" or tenu != code:
				r.disputee = true
			elif not reseau.get(id, {}).get("relie", true):
				r.isoles += 1
	return r

# Registre d'une province : une ligne par lieu, avec son genre et sa situation
# (Siège, Attaque, Occupé, Isolé, « n en aval » s'il coupe n lieux en fermant, Appui).
static func registre(monde, province: String) -> Dictionary:
	if _types.is_empty():
		for l in Donnees.lire("localites").get("lieux", []):
			_types[l.id] = l.genre
	var info: Dictionary = provinces().get(province, {})
	if info.is_empty() or monde == null:
		return {}
	var ids := []
	for s in info.sites:
		ids.append(s[0])
	var reseau := Controle.reseau(monde, info.souverain, ids)
	var v := Controle.vue_province(monde, province)
	# phase : sûre, contestée, occupée ou conquise (FRONTS220.md, V219-V220) ; perte : or perdu par mois.
	var r := {"part": v.part, "sieges": v.sieges, "disputee": v.disputee, "isoles": 0, "lieux": [],
		"phase": str(v.get("phase", "sure")), "perte": int(v.get("perte", 0))}
	var noms_genres: Dictionary = Donnees.lire("localites").get("genres", {})
	for id in ids:
		var f := Controle.fiche(id)
		var s := Controle.vue_site(monde, id, reseau)
		var statut: String = T.fort % NIVEAUX[int(s.get("niveau", 0))] if f.fort else \
			(T.chef_lieu if f.chef else String(noms_genres.get(_types.get(id, ""), "")))
		var etat: String = T.relie
		var danger := true
		if s.attaque != "":
			etat = T.siege if f.fort or f.chef else T.attaque
		elif s.pays != f.pays:
			etat = T.occupe
		elif not s.relie:
			etat = T.isole
			r.isoles += 1
		else:
			danger = false
			if int(s.impact) > 0:
				etat = T.en_aval % int(s.impact)
			elif reseau.get(id, {}).get("appui", "") != "":
				etat = T.appui
		r.lieux.append({"id": id, "nom": f.nom, "statut": statut, "etat": etat, "danger": danger, "fort": f.fort})
	return r

# Lieu à montrer pour une province : celui qui rouvrirait le plus de lieux, puis un lieu
# pris ou assiégé, puis le fort le plus haut (europe240.gd, prioritaire).
static func prioritaire(monde, province: String) -> String:
	var info: Dictionary = provinces().get(province, {})
	if info.is_empty():
		return ""
	var ids := []
	for s in info.sites:
		ids.append(s[0])
	if monde == null:
		return ids[0]
	var reseau := Controle.reseau(monde, info.souverain, ids)
	var cible: String = ids[0]
	var meilleur := -1
	for id in ids:
		var s := Controle.vue_site(monde, id, reseau)
		var score := 100 * int(s.priorite) + 20 * int(s.attaque != "" or s.pays != info.souverain) + int(s.get("niveau", 0))
		if score > meilleur:
			cible = id
			meilleur = score
	return cible
