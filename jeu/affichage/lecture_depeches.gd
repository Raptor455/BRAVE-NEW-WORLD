extends RefCounted

# Dépêches du joueur, rangées en quatre rubriques comme l'ancien registre
# (depeches.gd) : Guerre, Troupes, Trésor, Affaires. Lues telles quelles dans les
# avis des domaines ; rien n'est écrit dans l'état. Sert au Journal et aux billets
# de la carte (calques/90_depeches.gd).

const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")

const RUBRIQUES := ["guerre", "troupes", "tresor", "affaires"]
const SIGNES := {"guerre": "batailles", "troupes": "compagnies", "tresor": "conseil", "affaires": "journal"}
# Domaine qui écrit l'avis -> rubrique.
const SOURCES := {"sieges": "guerre", "troupes": "troupes", "lignes": "troupes",
	"economie": "tresor", "commerce": "tresor", "nations": "affaires", "colonisation": "affaires", "buts": "affaires",
	"couronne": "affaires", "quebec": "affaires"}
# Journal de la compagnie : rubrique de chaque modèle de texte ; les autres vont aux Affaires.
const Compagnie = preload("res://simulation/compagnie.gd")
const DE_LA_COMPAGNIE := {"paie": "tresor", "impaye": "tresor", "recrues": "troupes", "officier": "troupes",
	"parti": "troupes", "disperse": "troupes", "quartiers": "troupes"}

# Les dépêches du camp, les plus récentes d'abord : [{jour, texte, rubrique, cle}].
static func depeches(monde, camp: String, combien := 60) -> Array:
	var liste := []
	if monde == null or camp == "":
		return liste
	for d in SOURCES:
		for n in monde.etat.get(d, {}).get("avis", []):
			if str(n.get("camp", "")) == camp or camp in n.get("camps", []):
				liste.append(_billet(float(n.jour), str(n.texte), SOURCES[d]))
	for b in monde.etat.get("bataille", {}).get("journal", []):
		var i: int = b.get("camps", []).find(camp)
		if i < 0:
			continue
		var issue: String = Lecture.T.nulle if int(b.vainqueur) < 0 else (Lecture.T.victoire if int(b.vainqueur) == i else Lecture.T.defaite)
		liste.append(_billet(float(b.jour), Lecture.T.bataille % [Lecture.nom_du_camp(monde, str(b.camps[1 - i])), issue,
			int(b.pertes[i]), int(b.pertes[1 - i])], "guerre"))
	for n in Lecture.compagnies(monde).get(camp, {}).get("journal", []):
		liste.append(_billet(float(n[0]), str(n[1]), rubrique_compagnie(str(n[1]))))
	liste.sort_custom(func(a, b): return a.jour > b.jour)
	return liste.slice(0, combien)

# Le texte suit-il le modèle (morceaux fixes autour des %s et %d, dans l'ordre) ?
static func rubrique_compagnie(texte: String) -> String:
	for k in DE_LA_COMPAGNIE:
		if suit_le_modele(texte, str(Compagnie.TEXTES.get(k, ""))):
			return DE_LA_COMPAGNIE[k]
	return "affaires"

static func suit_le_modele(texte: String, modele: String) -> bool:
	var morceaux := modele.replace("%d", "%s").split("%s")
	if modele == "" or not texte.begins_with(morceaux[0]) or not texte.ends_with(morceaux[-1]):
		return false
	var i := morceaux[0].length()
	for m in morceaux.slice(1, morceaux.size() - 1):
		i = texte.find(m, i)
		if i < 0:
			return false
		i += m.length()
	return i <= texte.length() - morceaux[-1].length()

static func _billet(jour: float, texte: String, rubrique: String) -> Dictionary:
	return {"jour": jour, "texte": texte, "rubrique": rubrique, "cle": "%d|%s|%s" % [floori(jour), rubrique, texte]}

static func date(d: Dictionary) -> String:
	return Temps.texte_date(d.jour)

# ---- Ce que montre une dépêche : une armée du camp ou un lieu nommé dans le texte ----

static var _noms := {}   # nom de lieu -> id, du plus long au plus court
static func _noms_des_lieux() -> Dictionary:
	if _noms.is_empty():
		var l := Lecture.lieux()
		var ids := l.keys()
		ids.sort_custom(func(a, b): return str(l[a].nom).length() > str(l[b].nom).length())
		for id in ids:
			if str(l[id].nom).length() >= 3 and not _noms.has(str(l[id].nom)):
				_noms[str(l[id].nom)] = id
	return _noms

# {armee: id} si le texte nomme une armée du camp, {lieu: id} s'il nomme un lieu, {} sinon.
static func cible(monde, camp: String, texte: String) -> Dictionary:
	if camp != "":
		for a in Lecture.armees_du_camp(monde, camp):
			if str(a.get("nom", "")) != "" and texte.contains(str(a.nom)):
				return {"armee": str(a.id)}
	for n in _noms_des_lieux():
		if texte.contains(n):
			return {"lieu": _noms[n]}
	return {}

# ---- Chronique : batailles, prises de villes et traités de tous les camps ----

const TD = preload("res://affichage/textes_depeches.gd").T

static func chronique(monde, combien := 60) -> Array:
	var liste := []
	if monde == null:
		return liste
	for b in monde.etat.get("bataille", {}).get("journal", []):
		var n := [Lecture.nom_du_camp(monde, str(b.camps[0])), Lecture.nom_du_camp(monde, str(b.camps[1]))]
		var issue: String = TD.indecise if int(b.vainqueur) < 0 else TD.victoire_de % n[int(b.vainqueur)]
		liste.append(_billet(float(b.jour), TD.bataille_chronique % [n[0], n[1], issue, int(b.pertes[0]), int(b.pertes[1])], "guerre"))
	for n in monde.etat.get("sieges", {}).get("avis", []):
		liste.append(_billet(float(n.jour), str(n.texte), "guerre"))
	for t in monde.etat.get("diplomatie", {}).get("traites", []):
		liste.append(_billet(float(t[0]), str(t[1]), "affaires"))
	liste.sort_custom(func(a, b): return a.jour > b.jour)
	return liste.slice(0, combien)

# ---- Échéances du camp : arrivées des armées en marche, levées en cours ----

const Marche = preload("res://simulation/marche.gd")

# [{jour, texte}] du plus proche au plus lointain.
static func echeances(monde, camp: String) -> Array:
	var r := []
	if monde == null or camp == "":
		return r
	for a in Lecture.armees_du_camp(monde, camp):
		var id := str(a.id)
		var vers := Marche.destination(monde, id) if Marche.en_marche(monde, id) else ""
		if vers == "":
			continue
		var ap := Marche.apercu(monde, id, vers)
		if ap.has("arrivee"):
			r.append({"jour": floorf(float(ap.arrivee)) + 1.0, "texte": TD.arrivee % ["%s", str(a.get("nom", id)), Lecture.lieu(vers).get("nom", vers)]})
	var aujourd_hui := floorf(Temps.jour(monde))
	for lieu in monde.etat.get("troupes", {}).get("levees", {}):
		var q: Dictionary = monde.etat.troupes.levees[lieu]
		if str(q.get("camp", "")) == camp:
			r.append({"jour": aujourd_hui + ceilf(float(q.get("jours", 0))), "texte": TD.levee % ["%s", str(q.get("type", "")), Lecture.lieu(lieu).get("nom", lieu)]})
	r.sort_custom(func(a, b): return a.jour < b.jour)
	return r


# Journal des marches du camp, le plus récent d'abord : [{tete, texte, armee, lieu, vivante}].
static func marches(monde, camp: String) -> Array:
	var r := []
	if monde == null or camp == "":
		return r
	var vivantes := {}
	for a in Lecture.armees_du_camp(monde, camp):
		vivantes[str(a.id)] = true
	var l: Array = Marche.journal(monde, camp).duplicate()
	l.reverse()
	for x in l:
		var de := str(Lecture.lieu(str(x.de)).get("nom", TD.en_campagne))
		var vers := str(Lecture.lieu(str(x.vers)).get("nom", TD.en_campagne))
		var texte := ""
		match str(x.nature):
			"depart": texte = TD.marche_depart % [x.nom, de, vers, int(x.km)]
			"halte": texte = TD.marche_halte % [x.nom, vers]
			_: texte = TD.marche_arrivee % [x.nom, vers]
		r.append({"tete": TD.marche_tete % [Temps.texte_date(float(x.jour)), TD.natures.get(str(x.nature), ""), int(x.hommes)],
			"texte": texte, "armee": str(x.armee), "lieu": str(x.vers if x.vers != "" else x.de), "vivante": vivantes.has(str(x.armee))})
	return r
