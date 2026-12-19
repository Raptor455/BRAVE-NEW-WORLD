extends RefCounted

# Lecture de l'état pour l'affichage. Rien ici n'écrit dans le monde :
# ces fonctions rendent des copies prêtes à dessiner.
#
# Positions : coordonnées de la carte « nord en haut » de terrain.gd,
# centrées sur Paris (x vers l'est, y vers le sud, en unités de la carte).
# Les lieux viennent des données de 1607 en lecture seule, en attendant
# les fonctions du domaine carte (carte.lieu) qui les remplaceront.

const FICHIERS_LIEUX := ["res://donnees/1607/lieux.json", "res://donnees/1607/localites.json"]
const Temps = preload("res://simulation/temps.gd")
const Calendrier = preload("res://calendrier.gd")
const Horloge = preload("res://simulation/horloge.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Economie = preload("res://simulation/economie.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Mer = preload("res://simulation/mer.gd")
const T = preload("res://affichage/textes.gd").T
const CouronnesLecture = preload("res://affichage/ecrans/couronnes_lecture.gd")

# Rang d'un nom de lieu sur la carte (0 = capitale, toujours écrit).
const RANG_TAILLE := {3: 0, 2: 1, 1: 2, 0: 3}
const RANG_GENRE := {"ville": 2, "bourg": 3}

static var _lieux := {}
static var _noms := []

# Même projection que geographie.gd (nord) : degrés vers la carte.
static func vers_carte(lon: float, lat: float) -> Vector2:
	return Vector2((lon - 2.35) * 90.0, (48.86 - lat) * 111.195)

static func lieux() -> Dictionary:
	if _lieux.is_empty():
		for chemin in FICHIERS_LIEUX:
			var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
			if not d is Dictionary:
				continue
			for l in d.get("lieux", []):
				# lieux.json fait foi pour un lieu présent dans les deux fichiers.
				if not _lieux.has(l.id):
					_lieux[l.id] = {"nom": l.nom, "p": vers_carte(l.lon, l.lat)}
	return _lieux

static func lieu(id: String) -> Dictionary:
	var l: Dictionary = lieux().get(id, {})
	if l.is_empty():
		# ville née en cours de partie (bourg colonial promu, carte.gd)
		var c := Carte.lieu(id)
		if c.get("nouveau", false):
			return {"nom": c.nom, "p": vers_carte(float(c.lon), float(c.lat))}
	return l

# Compagnies du monde : id -> fiche (nom, couleurs, lieu, joueur…), tenues par
# le domaine compagnie (etat.compagnie).
static func compagnies(monde) -> Dictionary:
	return Compagnie.compagnies(monde)

static func compagnie_du_joueur(monde, joueur: String) -> Dictionary:
	var toutes := compagnies(monde)
	for id in toutes:
		if toutes[id].get("joueur", "") == joueur:
			var c: Dictionary = toutes[id].duplicate(true)
			c["id"] = id
			return c
	return {}

# Noms de lieux à écrire sur la carte : [{nom, p, rang}], du plus important
# au moins important. Villes de lieux.json par taille, puis villes et bourgs
# du réseau détaillé d'Europe (les villages restent dessinés sans nom).
static func noms_de_lieux() -> Array:
	if _noms.is_empty():
		var d1 = JSON.parse_string(FileAccess.get_file_as_string(FICHIERS_LIEUX[0]))
		var d2 = JSON.parse_string(FileAccess.get_file_as_string(FICHIERS_LIEUX[1]))
		var vus := {}
		for l in (d1.get("lieux", []) if d1 is Dictionary else []):
			vus[l.id] = true
			_noms.append({"nom": l.nom, "p": vers_carte(l.lon, l.lat), "rang": RANG_TAILLE.get(int(l.taille), 3)})
		for l in (d2.get("lieux", []) if d2 is Dictionary else []):
			if not vus.has(l.id) and RANG_GENRE.has(l.genre):
				_noms.append({"nom": l.nom, "p": vers_carte(l.lon, l.lat), "rang": RANG_GENRE[l.genre]})
		_noms.sort_custom(func(a, b): return a.rang < b.rang)
	return _noms

# Camp du joueur : sa compagnie en mode compagnie, sa couronne en mode couronne.
static func camp_du_joueur(monde, joueur: String, mode := "compagnie") -> String:
	if mode == "couronne":
		return CouronnesLecture.couronne_du_joueur(monde, joueur)
	return str(compagnie_du_joueur(monde, joueur).get("id", ""))

# Or du camp, et les comptes du dernier mois clos s'il y en a un.
static func tresor(monde, camp: String) -> Dictionary:
	if camp == "":
		return {}
	return {"or": Economie.caisse(monde, camp), "comptes": Economie.comptes(monde, camp).duplicate()}

# Couleurs [fond, bord] d'un camp : compagnie, puissance, État neutre ou nation.
static func couleurs_du_camp(monde, camp: String) -> Array:
	var c: Dictionary = compagnies(monde).get(camp, {})
	if not c.is_empty():
		return [Color(c.couleurs[0]), Color(c.couleurs[1])]
	var p: Dictionary = Donnees.lire("puissances")
	for table in ["puissances", "etats_neutres"]:
		var f: Dictionary = p.get(table, {}).get(camp, {})
		if f.has("couleur"):
			return [Color8(int(f.couleur[0]), int(f.couleur[1]), int(f.couleur[2])), Color("f1e2c0")]
	return [Color("6b5a45"), Color("f1e2c0")]

static func nom_du_camp(monde, camp: String) -> String:
	var c: Dictionary = compagnies(monde).get(camp, {})
	if not c.is_empty():
		return str(c.nom)
	var p: Dictionary = Donnees.lire("puissances")
	for table in ["puissances", "etats_neutres"]:
		if p.get(table, {}).has(camp):
			return str(p[table][camp].nom)
	return str(Donnees.lire("nations").get("nations", {}).get(camp, {}).get("nom", camp))

# Position d'une armée sur la carte : suivie par la marche, sinon à son lieu.
static func position_armee(monde, id: String) -> Vector2:
	var xy: Array = Marche.position(monde, id)
	if xy.size() == 2:
		var ll: Array = Carte.lon_lat(xy[0], xy[1])
		return vers_carte(ll[0], ll[1])
	var l := lieu(Troupes.ou_est(monde, id))
	return l.get("p", Vector2.INF)

# Pions à dessiner : une armée de campagne par pion (pas les garnisons),
# aux couleurs de son camp. L'armée d'une compagnie porte le nom de la compagnie ;
# une compagnie sans armée est dessinée à son lieu.
static func pions(monde) -> Array:
	var liste := []
	var toutes := compagnies(monde)
	var avec_armee := {}
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for id in ids:
		var a: Dictionary = Troupes.armee(monde, id)
		if a.get("place", false) or Mer.a_bord(monde, id) != "":
			continue
		var p := position_armee(monde, id)
		if p == Vector2.INF:
			continue
		var camp := str(a.camp)
		var co := couleurs_du_camp(monde, camp)
		var c: Dictionary = toutes.get(camp, {})
		if not c.is_empty():
			avec_armee[camp] = true
		liste.append({
			"id": id, "genre": "armee", "camp": camp, "p": p,
			"nom": str(c.get("nom", a.get("nom", id))), "joueur": str(c.get("joueur", "")),
			"hommes": int(Troupes.effectif(monde, id)), "fond": co[0], "bord": co[1],
		})
	var cids := toutes.keys()
	cids.sort()
	for id in cids:
		var c: Dictionary = toutes[id]
		var l := lieu(str(c.get("lieu", "")))
		if avec_armee.has(id) or l.is_empty():
			continue
		var couleurs: Array = c.get("couleurs", ["#808080", "#ffffff"])
		liste.append({
			"id": id, "genre": "compagnie", "camp": id, "nom": str(c.get("nom", id)),
			"p": l.p, "lieu": l.nom, "joueur": str(c.get("joueur", "")),
			"fond": Color(couleurs[0]), "bord": Color(couleurs[1]),
		})
	return liste

# Armées du camp, pour l'écran Armées : [{id, nom, hommes, moral, ou, vers, fatigue, regiments, general}].
static func armees_du_camp(monde, camp: String) -> Array:
	var liste := []
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for id in ids:
		var a: Dictionary = Troupes.armee(monde, id)
		if str(a.camp) != camp:
			continue
		liste.append({
			"id": id, "nom": str(a.get("nom", id)), "general": str(a.get("general", "")),
			"hommes": int(Troupes.effectif(monde, id)), "moral": int(Troupes.moral(monde, id)),
			"ou": str(lieu(Troupes.ou_est(monde, id)).get("nom", "")),
			"vers": str(lieu(Marche.destination(monde, id)).get("nom", "")),
			"fatigue": int(Marche.fatigue(monde, id)), "place": bool(a.get("place", false)),
			"regiments": a.get("regiments", []).duplicate(true),
		})
	return liste

# Nouvelles qui concernent le camp, les plus récentes d'abord : [{jour, texte}].
# Domaines lus : économie, troupes, nations, sièges, batailles, journal de la compagnie.
static func nouvelles(monde, camp: String, combien := 60) -> Array:
	var liste := []
	if camp == "":
		return liste
	for d in ["economie", "troupes", "nations"]:
		for n in monde.etat.get(d, {}).get("avis", []):
			if str(n.get("camp", "")) == camp:
				liste.append({"jour": float(n.jour), "texte": str(n.texte)})
	for n in Sieges.avis(monde):
		if camp in n.get("camps", []):
			liste.append({"jour": float(n.jour), "texte": str(n.texte)})
	for b in Bataille.journal(monde):
		var i: int = b.get("camps", []).find(camp)
		if i < 0:
			continue
		var issue: String = T.nulle if int(b.vainqueur) < 0 else (T.victoire if int(b.vainqueur) == i else T.defaite)
		liste.append({"jour": float(b.jour), "texte": T.bataille % [nom_du_camp(monde, str(b.camps[1 - i])), issue,
			int(b.pertes[i]), int(b.pertes[1 - i])]})
	for n in compagnies(monde).get(camp, {}).get("journal", []):
		liste.append({"jour": float(n[0]), "texte": str(n[1])})
	liste.sort_custom(func(a, b): return a.jour > b.jour)
	return liste.slice(0, combien)

static func _a_fonction(script: Script, nom: String) -> bool:
	for m in script.get_script_method_list():
		if m.name == nom:
			return true
	return false

# Date en texte : celle du domaine temps dès qu'il la fournit,
# sinon le calendrier de l'ancien jeu (douze mois de trente jours).
static func date(monde) -> String:
	var temps: Script = Temps
	if _a_fonction(temps, "date_texte"):
		return temps.call("date_texte", monde)
	if _a_fonction(temps, "texte_date"):
		return temps.call("texte_date", Horloge.jour(monde.tick))
	return Calendrier.date(Horloge.jour(monde.tick))

# Batailles en cours : [{cle, camps: [c0, c1], lieu (nom), inst}], l'instance
# étant lue telle quelle (l'écran de bataille ne l'écrit jamais).
static func batailles(monde) -> Array:
	var liste := []
	for inst in Bataille.en_cours(monde):
		liste.append({"cle": cle_bataille(inst), "camps": [_camp_armee(monde, inst.ids[0]),
			_camp_armee(monde, inst.ids[1])], "lieu": _lieu_bataille(monde, inst), "inst": inst})
	return liste

# Une bataille se reconnaît à son jour d'ouverture et à ses armées, en cours comme au journal.
static func cle_bataille(e: Dictionary) -> String:
	var ids: Array = e.get("ids", e.get("armees", []))
	return "%s|%s" % [str(float(e.jour)), str(ids)]

static func _camp_armee(monde, ids: Array) -> String:
	return str(Troupes.armee(monde, str(ids[0])).get("camp", "")) if not ids.is_empty() else ""

static func _lieu_bataille(monde, inst: Dictionary) -> String:
	for cote in inst.ids:
		for aid in cote:
			var l := lieu(Marche.dernier_lieu(monde, str(aid)))
			if not l.is_empty():
				return str(l.nom)
	return ""

# ---- Mer : flottes, tempêtes, ordres donnés sur la carte ----

# Kilomètres de la simulation (Carte.km) vers la carte, et retour.
static func depuis_km(x: float, y: float) -> Vector2:
	var ll: Array = Carte.lon_lat(x, y)
	return vers_carte(ll[0], ll[1])

static func en_km(p: Vector2) -> Array:
	return Carte.km(p.x / 90.0 + 2.35, 48.86 - p.y / 111.195)

# Flottes à dessiner : [{id, camp, nom, p, navires, troupes, chemin, fond, bord}].
# « chemin » : les points qui restent à parcourir, sur la carte.
static func flottes(monde) -> Array:
	var liste := []
	var toutes: Dictionary = Mer.flottes(monde)
	var ids := toutes.keys()
	ids.sort()
	for id in ids:
		var f: Dictionary = toutes[id]
		var n := 0
		for k in f.navires:
			n += int(f.navires[k])
		var co := couleurs_du_camp(monde, str(f.camp))
		var hommes := 0
		for a in f.bord:
			hommes += int(Troupes.effectif(monde, a))
		liste.append({
			"id": id, "camp": str(f.camp), "nom": str(f.nom), "p": depuis_km(f.x, f.y),
			"navires": n, "troupes": hommes, "port": str(lieu(str(f.port)).get("nom", "")),
			"vers": str(lieu(str(f.vers)).get("nom", "")),
			"chemin": f.chemin.map(func(q): return depuis_km(q[0], q[1])),
			"fond": co[0], "bord": co[1],
		})
	return liste

# Tempêtes : [{p, r}], rayon en unités de la carte (environ un kilomètre).
static func tempetes(monde) -> Array:
	return Mer.tempetes(monde).map(func(t): return {"p": depuis_km(t.x, t.y), "r": float(t.rayon)})

# Lieu le plus proche d'un point de la carte, à moins de « rayon » unités, "" sinon.
# port : seulement les lieux où une flotte peut mouiller.
static func lieu_proche(p: Vector2, rayon: float, port := false) -> String:
	var meilleur := ""
	for id in Carte.ids():
		if port and Mer.Grille.mouillage(id).is_empty():
			continue
		var l := lieu(id)
		if l.is_empty():
			continue
		var d: float = l.p.distance_to(p)
		if d < rayon:
			rayon = d
			meilleur = id
	return meilleur

# Ce que vise un clic droit pour une flotte : un port proche, sinon le point en mer.
static func but_en_mer(p: Vector2, rayon: float) -> Dictionary:
	var port := lieu_proche(p, rayon, true)
	if port != "":
		return {"port": port}
	var xy := en_km(p)
	return {"x": xy[0], "y": xy[1]}

# Ports à chantier les plus proches de la compagnie (ou du camp), pour armer des navires.
static func chantiers_proches(monde, camp: String, combien := 2) -> Array:
	var depuis := Vector2.INF
	var c: Dictionary = compagnies(monde).get(camp, {})
	if not c.is_empty():
		depuis = lieu(str(c.get("lieu", ""))).get("p", Vector2.INF)
	if depuis == Vector2.INF:
		return []
	var ports := []
	for id in Carte.ids():
		var l := Carte.lieu(id)
		if bool(l.get("port", false)) and int(l.get("taille", 0)) >= 2 and not Mer.Grille.mouillage(id).is_empty():
			ports.append([lieu(id).get("p", Vector2.INF).distance_to(depuis), id])
	ports.sort()
	return ports.slice(0, combien).map(func(x): return x[1])
