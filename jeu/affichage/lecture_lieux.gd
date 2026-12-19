extends RefCounted

# Lecture des lieux pour le calque des villes : ce qui se dessine (ville gravée,
# bourg, village, passage, campement) et à qui est chaque lieu aujourd'hui.
# Rien ici n'écrit dans le monde. Positions sur la carte de terrain.gd.

const Carte = preload("res://simulation/carte.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Controle = preload("res://simulation/controle.gd")

# Dessin d'un lieu de lieux.json qui n'est pas une ville (genres f, c, m, n).
const FORME_GENRE := {"f": "ville", "c": "village", "m": "bourg", "n": "nation"}
# Dessin d'un établissement fondé en cours de partie, par palier.
const FORME_PALIER := {"ferme": "village", "village": "village", "bourg": "bourg", "ville": "ville"}

const TEXTE_POSTE := "%s · %d hab."
const TEXTE_CHANTIER := "Chantier · %s"

static var _fixes := []

# Lieux de 1607, du plus important au moindre :
# [{id, nom, p, forme, majeur, taille, capitale, port, pays, fort, bien, rang}].
# forme : « gravure » (ville dessinée avec ses clochers), sinon le motif de bourgs180.gd
# (ville, bourg, village, pont, domaine) ou « nation » (campement amérindien).
# Les sites de fondation ne sont pas des lieux tant que personne ne s'y installe.
static func lieux_fixes() -> Array:
	if not _fixes.is_empty():
		return _fixes
	for id in Carte.ids():
		var l := Carte.lieu(id)
		if str(l.origine) == "sites" or l.get("nouveau", false):   # né en cours de partie : voir tous()
			continue
		var majeur: bool = str(l.origine) == "lieux"
		var taille := int(l.get("taille", -1))
		var genre := str(l.genre)
		var n := {
			"id": id, "nom": str(l.nom), "p": Lecture.vers_carte(l.lon, l.lat), "majeur": majeur,
			"taille": taille, "capitale": taille == 3, "port": bool(l.get("port", false)),
			"pays": str(l.get("maitre", l.get("pays", ""))), "bien": str(l.get("bien", "")),
			"fort": bool(l.get("fort", false)) or genre == "f",
			"niveau": clampi(int(l.get("fort", 1 if genre == "f" else 0)), 0, 3),
		}
		if majeur:
			n["forme"] = "gravure" if genre == "v" and taille >= 1 else FORME_GENRE.get(genre, "bourg")
			n["rang"] = 3 - taille
		else:
			n["forme"] = "ville" if genre == "chef" else genre
			n["rang"] = 2 if n.forme == "ville" else 3
		_fixes.append(n)
	_fixes.sort_custom(func(a, b): return a.rang < b.rang)
	return _fixes

# Les lieux de 1607 et les établissements fondés depuis (colonisation).
static func tous(monde) -> Array:
	if monde != null:
		Carte.synchroniser(monde)
	var fondes: Dictionary = monde.etat.get("colonisation", {}).get("etablissements", {}) if monde != null else {}
	if fondes.is_empty():
		return lieux_fixes()
	var liste := lieux_fixes().duplicate()
	# Les établissements fondés passent avec les villes (rang 2), avant les bourgs et villages.
	var i := liste.size()
	while i > 0 and liste[i - 1].rang > 2:
		i -= 1
	var ids := fondes.keys()
	ids.sort()
	for id in ids:
		var v: Dictionary = fondes[id]
		if str(v.get("lieu", "")) != "":
			# Bourg devenu ville : un lieu de la carte (fiche de lieu, siège, levées), sous son nom.
			liste.insert(i, {"id": str(v.lieu), "nom": str(v.nom), "pop": int(v.get("pop", 0)), "p": Lecture.depuis_km(v.x, v.y),
				"majeur": true, "taille": 1, "capitale": false, "port": bool(v.get("port", false)), "pays": str(v.camp),
				"bien": "", "fort": false, "niveau": 0, "forme": "ville", "rang": 2})
			i += 1
			continue
		liste.insert(i, {
			# Comme les postes de l'ancien jeu (etat_major.gd, expeditions) : « nom · n hab. ».
			"id": id, "nom": TEXTE_POSTE % [str(v.nom), int(v.get("pop", 0))], "pop": int(v.get("pop", 0)), "p": Lecture.depuis_km(v.x, v.y), "majeur": false, "fonde": true,
			"taille": -1, "capitale": false, "port": bool(v.get("port", false)), "pays": str(v.camp),
			"bien": "", "fort": false, "niveau": 0, "forme": FORME_PALIER.get(str(v.get("palier", "")), "village"), "rang": 2,
		})
		i += 1
	return liste

# Ce qui change en cours de partie : {pays, siege, occupe, avance}. Le pays est celui de 1607
# tant que la place n'a pas été prise (domaine des sièges) ; avance : part du siège faite (0 à 1).
static func etat(monde, n: Dictionary) -> Dictionary:
	if monde == null or n.get("fonde", false):
		return {"pays": n.pays, "siege": false, "occupe": false, "avance": 0.0}
	var pays := Sieges.maitre(monde, n.id)
	if pays == "":
		pays = n.pays
	var s: Dictionary = monde.etat.get("sieges", {}).get("places", {}).get(n.id, {})
	var avance := clampf(float(s.get("jours", 0.0)) / maxf(float(s.get("besoin", 1.0)), 1.0), 0.0, 1.0)
	var e := {"pays": pays, "siege": not s.is_empty(), "occupe": pays != n.pays, "avance": avance}
	# Place forte secondaire : niveau du jour (améliorations) et réserve posée (V250 : renfort).
	var site := Controle.site(monde, n.id) if n.get("fort", false) and monde.etat.has("controle") else {}
	if not site.is_empty():
		e.merge({"niveau": int(site.niveau), "reserve": bool(site.reserve)})
	return e

# Pays dont les villes ont la plaque de parchemin : la couronne du joueur ; en compagnie,
# la couronne qui l'emploie sous contrat, sinon le maître de son lieu de levée.
static func pays_du_joueur(monde, joueur: String, mode: String) -> String:
	if monde == null:
		return ""
	if mode == "couronne":
		return Lecture.camp_du_joueur(monde, joueur, mode)
	var c := Lecture.compagnie_du_joueur(monde, joueur)
	if c.is_empty():
		return ""
	if not c.get("contrat", {}).is_empty():
		return str(c.contrat.get("pays", ""))
	var origine := str(c.get("origine", ""))
	var maitre := Sieges.maitre(monde, origine)
	var l := Carte.lieu(origine)
	return maitre if maitre != "" else str(l.get("maitre", l.get("pays", "")))

# Change quand un lieu change de mains, qu'un siège s'ouvre ou qu'un village est fondé.
static func revision(monde) -> int:
	var s: Dictionary = monde.etat.get("sieges", {})
	var fondes := []
	var e: Dictionary = monde.etat.get("colonisation", {}).get("etablissements", {})
	for id in e:
		fondes.append([id, e[id].get("palier"), e[id].get("camp"), e[id].get("nom"), int(e[id].get("pop", 0)), e[id].get("lieu")])
	var forts := []
	var sites: Dictionary = monde.etat.get("controle", {}).get("sites", {})
	for id in sites:
		forts.append([id, sites[id].get("niveau"), sites[id].get("reserve")])
	return hash([s.get("maitres", {}), s.get("places", {}).keys(), fondes, forts])

# Change chaque jour de siège : de quoi redessiner l'arc d'avancée sans relire les lieux.
static func jours_de_siege(monde) -> int:
	var places: Dictionary = monde.etat.get("sieges", {}).get("places", {})
	var jours := []
	for id in places:
		jours.append([id, int(places[id].get("jours", 0.0))])
	return hash(jours)

# Travaux des villes (couronne, chantiers des marchés) : {lieu: {texte, grue}}. En cours,
# « Chantier · ouvrage » et la grue sur la gravure ; achevés, le nom de l'ouvrage (villes.gd:156-164).
static func travaux(monde) -> Dictionary:
	var r := {}
	if monde == null or not monde.etat.has("couronne"):
		return r
	for id in Couronne.marches(monde).get("chantiers", {}):
		var c := Couronne.chantier(monde, str(id))
		if not c.is_empty():
			r[str(id)] = {"texte": str(c.nom) if c.acheve else TEXTE_CHANTIER % c.nom, "grue": not c.acheve}
	return r
