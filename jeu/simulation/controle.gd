extends RefCounted

# Domaine « contrôle des provinces » (V190 à V250, une seule règle pour toute l'Europe) :
# les sites secondaires de localites.json (forts, passages, bourgs, villages) changent de
# main quand une armée ennemie s'arrête dessus plus longtemps que leur garnison ne tient ;
# une province se dit sûre, contestée, occupée ou conquise ; une province au front perd
# stabilité et population, et son souverain perd de l'or. Les villes de campagne restent
# au domaine des sièges (sieges.gd), qui fait foi pour elles.
# Règles pures : controle_regles.gd et sieges_regles.gd. Cahier : docs/regles/controle.md.
#
# monde.etat["controle"] (seuls les écarts au printemps 1607 sont gardés, pour une
# sauvegarde légère et la reprise d'une partie faite avant ce domaine) :
#   sites   id -> {pays, niveau, reserve, attaque, jours, coupe}
#   fronts  province -> {stabilite, population, jours_front, accalmie, secours}
#   dettes  pays -> pertes cumulées (or), prélevées par trentièmes
#   avis    [{jour, camps, texte}]

const R = preload("res://simulation/sieges_regles.gd")
const C = preload("res://simulation/controle_regles.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")
const Couronne = preload("res://simulation/couronne.gd")

const AVIS_MAX := 30
const TEXTES := {
	"mal_formee": "Commande mal formée",
	"lieu_inconnu": "Lieu inconnu : %s",
	"province_inconnue": "Province inconnue : %s",
	"pas_a_vous": "Ce pays n'est pas le vôtre",
	"secours_indisponibles": "Secours indisponibles : province intacte ou secours déjà en route",
	"or_secours": "Il faut 15 or pour envoyer des secours.",
	"secours": "%s · secours pour 30 jours.",
	"investi": "Siège de %s · %s.",
	"occupation": "Occupation en cours à %s · %s.",
	"pris": "%s change de mains · %s.",
	"libere": "%s est libérée.",
	"leve": "L’investissement de %s est levé.",
	"paix": "%s revient à %s après la paix.",
}

# ---- Catalogue (statique, hors sauvegarde) ----

static var _sites := {}        # id -> {id, nom, pays, province, region, genre, niveau, chef, fort, poids}
static var _ordre: Array = []  # ids des sites secondaires, ordre du fichier
static var _pays := {}         # pays -> {sites: [{id, chef, fort}], voisins: {id: [ids]}}
static var _provinces := {}    # province -> [ids, chefs compris]

static func _catalogue() -> void:
	if not _sites.is_empty():
		return
	var d := Donnees.lire("localites")
	for l in d.get("lieux", []):
		var chef: bool = l.genre == "chef"
		var niveau := int(l.get("fort", 0))
		var genre := "chef" if chef else "fort" if niveau > 0 else "pont" if l.genre == "pont" else "autre"
		var f := Carte.lieu(l.id)
		var s := {"id": l.id, "nom": l.nom, "pays": l.pays, "province": l.province,
			"region": l.get("region", l.pays), "genre": genre, "niveau": 0 if chef else niveau,
			"chef": chef, "fort": genre == "fort", "poids": R.poids(genre),
			"x": float(f.get("x", 0.0)), "y": float(f.get("y", 0.0))}
		_sites[l.id] = s
		if not _pays.has(l.pays):
			_pays[l.pays] = {"sites": [], "voisins": {}}
		_pays[l.pays].sites.append({"id": l.id, "chef": chef, "fort": s.fort})
		_pays[l.pays].voisins[l.id] = []
		if not _provinces.has(l.province):
			_provinces[l.province] = []
		_provinces[l.province].append(l.id)
		if not chef:
			_ordre.append(l.id)
	for chaine in d.get("routes", []):
		for i in range(1, chaine.size()):
			var a: Dictionary = _sites[chaine[i - 1]]
			var b: Dictionary = _sites[chaine[i]]
			if a.pays != b.pays:
				continue # pas de ligne à travers une frontière
			var v: Dictionary = _pays[a.pays].voisins
			if not b.id in v[a.id]:
				v[a.id].append(b.id)
				v[b.id].append(a.id)

static func fiche(id: String) -> Dictionary:
	_catalogue()
	return _sites.get(id, {})

static func provinces() -> Array:
	_catalogue()
	var l := _provinces.keys()
	l.sort()
	return l

static func sites_de(province: String) -> Array:
	_catalogue()
	return _provinces.get(province, [])

# ---- Contrat avec monde.gd ----

static func preparer(monde) -> void:
	monde.etat["controle"] = {"sites": {}, "fronts": {}, "dettes": {}, "avis": []}

static func _e(monde) -> Dictionary:
	if not monde.etat.has("controle"):
		preparer(monde)
	return monde.etat["controle"]

# ---- Lu par l'affichage et les autres domaines ----

# État brut d'un site secondaire (celui de 1607 s'il n'a pas bougé).
static func site(monde, id: String) -> Dictionary:
	var f := fiche(id)
	if f.is_empty() or f.chef:
		return {}
	var s = _e(monde)["sites"].get(id)
	return R.site_initial(f.pays, f.niveau) if s == null else s

# Qui tient un lieu du réseau : le site, ou le maître de la ville de campagne (sièges).
static func pays_de(monde, id: String) -> String:
	var f := fiche(id)
	if f.is_empty():
		return ""
	return String(monde.DOMAINES["sieges"].maitre(monde, id)) if f.chef else String(site(monde, id)["pays"])

# Qui assiège un lieu du réseau aujourd'hui ("" si personne).
static func attaque_de(monde, id: String) -> String:
	var f := fiche(id)
	if f.chef:
		return String(monde.DOMAINES["sieges"].siege(monde, id).get("camp", ""))
	return String(site(monde, id)["attaque"])

static func front(monde, province: String) -> Dictionary:
	var q = _e(monde)["fronts"].get(province)
	return C.front_initial() if q == null else q

static func reserves_posees(monde, pays: String) -> int:
	var n := 0
	var sites: Dictionary = _e(monde)["sites"]
	for id in sites:
		if sites[id]["pays"] == pays and sites[id]["reserve"]:
			n += 1
	return n

static func avis(monde) -> Array:
	return _e(monde)["avis"]

# Réseau d'un pays aujourd'hui (lieux fermés : occupés ou assiégés). Priorité et impact
# coûtent un parcours par lieu : seulement pour les lieux de mesurer.
static func reseau(monde, pays: String, mesurer: Array = []) -> Dictionary:
	_catalogue()
	var g: Dictionary = _pays.get(pays, {"sites": [], "voisins": {}})
	var fermes := {}
	for s in g.sites:
		if pays_de(monde, s.id) != pays or attaque_de(monde, s.id) != "":
			fermes[s.id] = true
	return C.reseau(g.sites, g.voisins, fermes, mesurer)

# Vue complète d'un site, pour la fiche du lieu : état, garnison, durée, réseau, prix.
static func vue_site(monde, id: String, reseau_pays := {}) -> Dictionary:
	var f := fiche(id)
	if f.is_empty():
		return {}
	var r: Dictionary = reseau_pays if not reseau_pays.is_empty() else reseau(monde, f.pays, [id])
	var info: Dictionary = r.get(id, {})
	var v := {"id": id, "nom": f.nom, "genre": f.genre, "souverain": f.pays, "province": f.province,
		"pays": pays_de(monde, id), "attaque": attaque_de(monde, id), "relie": info.get("relie", false),
		"front": info.get("front", false), "priorite": info.get("priorite", 0), "impact": info.get("impact", 0)}
	if f.chef:
		return v
	var s := site(monde, id)
	var points := _points(monde, f, _armees(monde))
	var appui := C.appui(_fort_relie(s, info, r), points, s.pays == f.pays)
	v.merge({"niveau": s.niveau, "reserve": s.reserve, "jours": s.jours, "appui": appui,
		"garnison": R.garnison(f.genre, s) + appui, "duree": R.duree(f.genre, s, f.pays, v.relie),
		"cout": R.prix_amelioration(int(s.niveau)) if f.fort else 0, "influence": clampi(points, -3, 3)})
	return v

# Bilan d'une province : phase, pays dominant, part, sièges, pertes, front.
static func vue_province(monde, province: String) -> Dictionary:
	var ids := sites_de(province)
	if ids.is_empty():
		return {}
	var souverain: String = fiche(ids[0]).pays
	var liste := []
	var occupes := 0
	var sieges := 0
	var perte := 0
	for id in ids:
		var f := fiche(id)
		var p := pays_de(monde, id)
		var att := attaque_de(monde, id)
		liste.append({"poids": f.poids, "pays": p, "place": f.chef or f.fort, "siege": att != ""})
		if p != souverain:
			occupes += 1
			if not f.chef:
				perte += C.perte_site(f.genre)
		if att != "":
			sieges += 1
	var v := R.phase_de_province(liste, souverain)
	var q := front(monde, province)
	var conteste := occupes > 0 or sieges > 0
	var trouble := C.trouble(q, conteste)
	v.merge({"province": province, "souverain": souverain, "region": fiche(ids[0]).region, "occupes": occupes,
		"sieges": sieges, "disputee": conteste, "trouble": trouble, "perte": perte + int(v.surcout) + trouble,
		"secours_possible": C.secours_possible(q)})
	v.merge(q)
	return v

# ---- Un pas de temps ----

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	_catalogue()
	var e := _e(monde)
	var guerre := func(a, b): return Diplomatie.en_guerre_de(monde, a, b)
	# La paix rend les sites occupés et lève les investissements sans guerre.
	for id in e["sites"].keys():
		var f := fiche(id)
		var s: Dictionary = e["sites"][id]
		var r := R.apres_paix(s, guerre, f.pays)
		# levé aussi quand l'assaillant n'est plus en guerre avec le souverain (V240)
		if r.attaque != "" and r.attaque != f.pays and not guerre.call(r.attaque, f.pays):
			r["attaque"] = ""
			r["jours"] = 0
			r["coupe"] = false
		_suivre(monde, f, s, r, true)
		_ecrire(monde, id, _sans_liaison(r))
	var releve := _releve(monde)
	var forces: Dictionary = releve[0]
	var armees: Array = releve[1]
	var reseaux := {}
	for id in forces:
		var f := fiche(id)
		if not reseaux.has(f.pays):
			reseaux[f.pays] = reseau(monde, f.pays)
		var s := site(monde, id)
		var info: Dictionary = reseaux[f.pays].get(id, {})
		var appui := C.appui(_fort_relie(s, info, reseaux[f.pays]), _points(monde, f, armees), s.pays == f.pays)
		var r := R.jour_de_site(f.genre, s, forces[id], guerre, f.pays, appui, info.get("relie", false))
		# à l'investissement d'un fort du souverain, le chemin vers son fort d'appui est gardé
		if r.attaque != "" and s.attaque != r.attaque and f.fort and s.pays == f.pays:
			r["liaison"] = info.get("rempart", [])
		_suivre(monde, f, s, r)
		_ecrire(monde, id, _sans_liaison(r))
	# investissements sans armée devant : deux jours perdus par jour
	for id in e["sites"].keys():
		if forces.has(id) or e["sites"][id]["attaque"] == "":
			continue
		var f := fiche(id)
		var s: Dictionary = e["sites"][id]
		var r := R.jour_de_site(f.genre, s, {}, guerre, f.pays, 0, true)
		_suivre(monde, f, s, r)
		_ecrire(monde, id, _sans_liaison(r))
	_fronts_et_pertes(monde, armees)

# Appui du fort voisin : par le réseau du jour, ou pendant un siège par le chemin gardé
# à l'investissement, tant que tous ses lieux restent reliés.
static func _fort_relie(s: Dictionary, info: Dictionary, r: Dictionary) -> bool:
	if s.attaque == "":
		return info.get("appui", "") != ""
	var l: Array = s.get("liaison", [])
	if l.is_empty():
		return false
	for id in l:
		if not r.get(id, {}).get("relie", false):
			return false
	return true

static func _sans_liaison(s: Dictionary) -> Dictionary:
	if s.attaque == "" and s.has("liaison"):
		s.erase("liaison")
	return s

# Relevé du jour en une passe sur les armées de campagne : [forces, armées].
# forces : armées à l'arrêt sur un site secondaire, hommes par camp ({lieu: {camp: hommes}}).
# armées : celles de 100 hommes et plus, [camp, x, y, points].
static func _releve(monde) -> Array:
	var forces := {}
	var liste := []
	for aid in Troupes.armees(monde):
		var a := Troupes.armee(monde, aid)
		if a.place or a.get("mutinee", false):
			continue
		var hommes := Troupes.effectif(monde, aid)
		var ou := Marche.ou(monde, aid)
		var l: String = ou.lieu
		if l != "" and not Marche.en_marche(monde, aid):
			var f := fiche(l)
			if not f.is_empty() and not f.chef:
				if not forces.has(l):
					forces[l] = {}
				forces[l][a.camp] = float(forces[l].get(a.camp, 0.0)) + hommes
		var pts := C.points_armee(hommes)
		var pos: Array = ou.pos
		if pts > 0 and not pos.is_empty():
			liste.append([String(a.camp), float(pos[0]), float(pos[1]), pts])
	return [forces, liste]

# Armées de campagne de 100 hommes et plus : [camp, x, y, points].
static func _armees(monde) -> Array:
	return _releve(monde)[1]

# Présence autour d'un site (16 km) : amie moins ennemie, 1 à 3 points par armée.
static func _points(monde, f: Dictionary, armees: Array) -> int:
	var p := 0
	var r2 := C.RAYON_INFLUENCE * C.RAYON_INFLUENCE
	for a in armees:
		if pow(a[1] - f.x, 2) + pow(a[2] - f.y, 2) > r2:
			continue
		if a[0] == f.pays:
			p += a[3]
		elif Diplomatie.en_guerre_de(monde, a[0], f.pays):
			p -= a[3]
	return p

static func _suivre(monde, f: Dictionary, avant: Dictionary, apres: Dictionary, paix := false) -> void:
	if apres.pays != avant.pays:
		Carte.ceder(monde, f.id, apres.pays)
		var t: String = TEXTES["paix"] % [f.nom, nom_pays(f.pays)] if paix else TEXTES["libere"] % f.nom \
			if apres.pays == f.pays else TEXTES["pris"] % [f.nom, nom_pays(apres.pays)]
		_avis(monde, [apres.pays, avant.pays], t)
	elif apres.attaque != "" and apres.attaque != avant.attaque:
		_avis(monde, [apres.attaque, avant.pays], TEXTES["investi" if f.fort else "occupation"] % [f.nom, nom_pays(apres.attaque)])
	elif apres.attaque == "" and avant.attaque != "":
		_avis(monde, [avant.attaque, avant.pays], TEXTES["leve"] % f.nom)

# Garde seulement les écarts à 1607.
static func _ecrire(monde, id: String, s: Dictionary) -> void:
	var f := fiche(id)
	var sites: Dictionary = _e(monde)["sites"]
	if s == R.site_initial(f.pays, f.niveau):
		sites.erase(id)
	else:
		sites[id] = s

static func nom_pays(code: String) -> String:
	return String(Donnees.lire("localites").get("pays", {}).get(code, code))

static func _fronts_et_pertes(monde, armees: Array) -> void:
	var e := _e(monde)
	var jour := int(Temps.jour(monde))
	var pertes := {}
	for province in _provinces_touchees(monde):
		var v := vue_province(monde, province)
		pertes[v.souverain] = int(pertes.get(v.souverain, 0)) + int(v.perte)
		var q := front(monde, province)
		if not v.disputee and q == C.front_initial():
			continue
		var points := 0
		for id in sites_de(province):
			if not fiche(id).chef:
				points += _points(monde, fiche(id), armees)
		q = C.jour_de_front(q, v.disputee, int(v.surcout), points, jour)
		if q == C.front_initial():
			e["fronts"].erase(province)
		else:
			e["fronts"][province] = q
	for pays in pertes:
		if not Economie.puissance(pays) or (pertes[pays] == 0 and not e["dettes"].has(pays)):
			continue
		var r := C.prelevement(int(e["dettes"].get(pays, 0)), int(pertes[pays]), Economie.caisse(monde, pays))
		if r.paye > 0:
			Economie.payer(monde, pays, r.paye)
		if r.dette == 0:
			e["dettes"].erase(pays)
		else:
			e["dettes"][pays] = r.dette

# Provinces où quelque chose a bougé : site écarté de 1607, ville de campagne prise ou
# assiégée, front pas encore refermé. Les autres sont sûres et intactes.
static func _provinces_touchees(monde) -> Array:
	var e := _e(monde)
	var p := {}
	for id in e["sites"]:
		p[fiche(id).province] = true
	for province in e["fronts"]:
		p[province] = true
	var s: Dictionary = monde.etat.get("sieges", {})
	for k in ["maitres", "places"]:
		for id in s.get(k, {}):
			if not fiche(id).is_empty():
				p[fiche(id).province] = true
	var l := p.keys()
	l.sort()
	return l

# ---- Ordres du joueur ou de l'ordinateur (commandes/place_ordre.gd, province_secours.gd) ----

static func _parle_pour(monde, joueur: String, pays: String) -> bool:
	return Couronne.commande_par(monde, joueur, pays) or Troupes.commande_par(monde, joueur, pays)

# Ordre sur une place secondaire : d = {pays, lieu, action (ameliorer, renforcer, retirer)}.
static func ordre_de_place(monde, joueur: String, d: Dictionary, appliquer := false) -> Dictionary:
	if not (d.get("pays") is String and d.get("lieu") is String and d.get("action") is String):
		return {"refus": TEXTES["mal_formee"]}
	if not _parle_pour(monde, joueur, d.pays):
		return {"refus": TEXTES["pas_a_vous"]}
	var f := fiche(d.lieu)
	if f.is_empty() or f.chef:
		return {"refus": TEXTES["lieu_inconnu"] % d.lieu}
	var r := R.ordre_de_place(d.action, f.genre, site(monde, d.lieu), d.pays, f.nom,
		Economie.caisse(monde, d.pays), reserves_posees(monde, d.pays))
	if appliquer and r.refus == "":
		if r.cout > 0:
			Economie.payer(monde, d.pays, r.cout)
		_ecrire(monde, d.lieu, r.site)
		_avis(monde, [d.pays], r.message)
	return r

# Secours à une province éprouvée : d = {pays, province}.
static func refus_secours(monde, joueur: String, d: Dictionary) -> String:
	if not (d.get("pays") is String and d.get("province") is String):
		return TEXTES["mal_formee"]
	if not _parle_pour(monde, joueur, d.pays):
		return TEXTES["pas_a_vous"]
	if sites_de(d.province).is_empty() or fiche(sites_de(d.province)[0]).pays != d.pays:
		return TEXTES["province_inconnue"] % d.province
	if not C.secours_possible(front(monde, d.province)):
		return TEXTES["secours_indisponibles"]
	if Economie.caisse(monde, d.pays) < C.PRIX_SECOURS:
		return TEXTES["or_secours"]
	return ""

static func secourir(monde, d: Dictionary) -> void:
	Economie.payer(monde, d.pays, C.PRIX_SECOURS)
	_e(monde)["fronts"][d.province] = C.secourir(front(monde, d.province))
	_avis(monde, [d.pays], TEXTES["secours"] % d.province)

static func _avis(monde, camps: Array, texte: String) -> void:
	var a: Array = _e(monde)["avis"]
	a.append({"jour": int(Temps.jour(monde)), "camps": camps, "texte": texte})
	if a.size() > AVIS_MAX:
		a.pop_front()
