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
