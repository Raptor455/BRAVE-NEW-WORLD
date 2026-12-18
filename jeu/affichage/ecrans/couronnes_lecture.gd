extends RefCounted

# Lecture, pour les écrans Gouvernement et Diplomatie, de ce que savent
# les couronnes : cours, relations, guerres, faveur, trésor, provinces.
# Rien ici n'écrit l'état. Chaque fonction demande d'abord au domaine
# qui fait foi (diplomatie, economie, couronne) s'il fournit la réponse ;
# sinon elle lit la situation de départ de 1607 (donnees/1607), en lecture seule.
# Fonctions lues, toutes statiques :
#   Diplomatie : relation_de, guerres_en_cours, faveurs_de, chronique, cout_guerre,
#     treve, date_echeance ; état monde.etat.diplomatie (maitres, reponses).
#   Economie : caisse(monde, camp) -> écus, budget(monde, camp) -> {recettes,
#     depenses, solde} du mois en cours, impot(monde, camp) -> "bas" | "norm" | "haut".
#   Couronne.puissance_du_joueur(monde, joueur) -> "" ou id (mode couronne)


const DOSSIER := "res://donnees/1607/"
# Europe pour le classement « Royaume » ou « Outre-mer » : regroupement
# d'affichage, que remplacera le domaine de la colonisation (zones de contrôle).
const EUROPE := Rect2(-25.0, 34.0, 70.0, 38.0)   # lon, lat, largeur, hauteur

static var _json := {}

static func _fichier(nom: String) -> Dictionary:
	if not _json.has(nom):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + nom))
		_json[nom] = d if d is Dictionary else {}
	return _json[nom]

# Script d'un domaine s'il fournit la fonction, sinon null.
static func _domaine(monde, nom: String, fonction: String) -> Script:
	var s = monde.DOMAINES.get(nom) if monde != null else null
	if s == null:
		return null
	for m in (s as Script).get_script_method_list():
		if m.name == fonction:
			return s
	return null

static func cours() -> Dictionary:
	return _fichier("puissances.json").get("puissances", {})

static func cour(id: String) -> Dictionary:
	return cours().get(id, {})

static func nations() -> Dictionary:
	return _fichier("nations.json").get("nations", {})

# Domaine de la diplomatie s'il est branché (fonctions du temps 2), sinon null.
static func _dip(monde) -> Script:
	return _domaine(monde, "diplomatie", "relation_de")

static func relation(monde, a: String, b: String) -> String:
	var d := _dip(monde)
	if d:
		var r := str(d.relation_de(monde, a, b))
		if r == "paix" and int(d.treve(monde.etat.diplomatie, a, b)) > 0:
			return "treve"
		return "alliance" if r == "allie" else r
	for r in _fichier("puissances.json").get("relations", []):
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return str(r.etat)
	return "paix"

# [{attaquant, defenseur, debut}] : debut en texte (« au printemps 1609 »).
static func guerres(monde) -> Array:
	var d := _dip(monde)
	if d == null:
		return []
	return d.guerres_en_cours(monde).map(func(g): return {"attaquant": g.a, "defenseur": g.b, "debut": d.date_echeance(int(g.debut))})

# {n, texte} ou null tant que le domaine de la diplomatie ne la calcule pas.
static func faveur(monde, compagnie: String, puissance: String):
	var d := _dip(monde)
	return d.faveurs_de(monde, compagnie).get(puissance) if d else null

# Derniers traités et faits : [[date, texte]], les plus récents d'abord.
static func chronique(monde, combien := 3) -> Array:
	var d := _dip(monde)
	var c: Array = d.chronique(monde) if d else []
	c.reverse()
	return c.slice(0, combien)

# Couronne dont le joueur tient la diplomatie (monde.etat.diplomatie.maitres), ou "".
static func couronne_du_joueur(monde, joueur: String) -> String:
	if _dip(monde) == null:
		return ""
	var m: Dictionary = monde.etat.diplomatie.get("maitres", {})
	for p in m:
		if m[p] == joueur:
			return p
	return ""

# Dernière réponse à une démarche de « par » : null (aucune), "" (acceptée) ou ses raisons.
static func reponse(monde, par: String):
	if _dip(monde) == null:
		return null
	return monde.etat.diplomatie.get("reponses", {}).get(par)

# {reputation, mefiance, texte} : ce que coûterait une déclaration de guerre.
# Lu dans le domaine (cout_guerre_de), comme declarer_guerre.executer.
static func cout_guerre(monde, a: String, b: String) -> Dictionary:
	return _dip(monde).cout_guerre_de(monde, a, b)

# {or, depart} : depart vaut true quand c'est le trésor de 1607 des données.
static func tresor(monde, puissance: String) -> Dictionary:
	var d := _domaine(monde, "economie", "caisse")
	if d and monde.etat.has("economie"):
		return {"or": int(d.call("caisse", monde, puissance)), "depart": false}
	return {"or": int(cour(puissance).get("tresor", 0)), "depart": true}

# {recettes, depenses, solde} du mois en cours, ou {} sans le domaine de l'économie.
static func budget(monde, puissance: String) -> Dictionary:
	var d := _domaine(monde, "economie", "budget")
	return d.call("budget", monde, puissance) if d and monde.etat.has("economie") else {}

static func impot(monde, puissance: String) -> String:
	var d := _domaine(monde, "economie", "impot")
	return str(d.call("impot", monde, puissance)) if d and monde.etat.has("economie") else ""

# Lieux tenus par une puissance, triés par taille puis par nom.
static func provinces(puissance: String, outre_mer: bool) -> Array:
	var liste := []
	for l in _fichier("lieux.json").get("lieux", []):
		if l.maitre == puissance and EUROPE.has_point(Vector2(l.lon, l.lat)) != outre_mer:
			liste.append(l)
	liste.sort_custom(func(x, y): return x.nom < y.nom if x.taille == y.taille else x.taille > y.taille)
	return liste

# « ville », « fort », « comptoir »… selon les données de 1607.
static func nature(l: Dictionary) -> String:
	var f := _fichier("lieux.json")
	var g := str(f.get("genres", {}).get(l.get("genre", ""), ""))
	return g if g != "" else str(f.get("tailles", {}).get(str(int(l.get("taille", 0))), ""))

static func nom_lieu(id: String) -> String:
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == id:
			return l.nom
	return id

static func flottes(puissance: String) -> Array:
	return _fichier("puissances.json").get("flottes", []).filter(func(f): return f.puissance == puissance)

static func compagnie_du_joueur(monde, joueur: String) -> Dictionary:
	for id in monde.compagnies:
		if monde.compagnies[id].get("joueur", "") == joueur:
			var c: Dictionary = monde.compagnies[id].duplicate(true)
			c["id"] = id
			return c
	return {}

# Couronne montrée : celle que joue le joueur en mode couronne ; en mode
# compagnie, celle du lieu où se tient sa compagnie (lecture seule).
# Sans domaine de la couronne, le mode couronne montre ce même royaume.
static func couronne_montree(monde, joueur: String, mode := "compagnie") -> Dictionary:
	var d := _domaine(monde, "couronne", "puissance_du_joueur")
	var p := str(d.call("puissance_du_joueur", monde, joueur)) if d and mode == "couronne" else ""
	if p == "" and mode == "couronne":
		p = couronne_du_joueur(monde, joueur)
	if p != "":
		return {"id": p, "joueur": true}
	var a_moi := mode == "couronne"
	var lieu := str(compagnie_du_joueur(monde, joueur).get("lieu", ""))
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == lieu and cours().has(l.maitre):
			return {"id": l.maitre, "joueur": a_moi}
	return {"id": "fra", "joueur": a_moi}   # aucune compagnie placée : la France de 1607
