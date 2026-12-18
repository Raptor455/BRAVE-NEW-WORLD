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
	"economie": "tresor", "commerce": "tresor", "nations": "affaires", "colonisation": "affaires", "buts": "affaires"}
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
