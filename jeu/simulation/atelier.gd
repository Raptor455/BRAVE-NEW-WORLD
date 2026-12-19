extends RefCounted

# Atelier des régiments (V250 : atelier T, src/campagne/003 et jeu/outils/armees.cjs).
# Une couronne dessine des modèles de régiment : corps, instruction, tenue, enseigne.
# Elle les lève ensuite dans ses villes ; le régiment garde son modèle (tenue et drapeau
# sur la carte et au combat), même si le modèle est retiré du registre plus tard.
#
# Les modèles vivent dans l'état des troupes : etat.troupes.modeles {id -> tenue + camp, retire}.
# Données : donnees/atelier/atelier.json (outils/donnees/atelier.cjs).

const Regles = preload("res://simulation/troupes_regles.gd")
const Carte = preload("res://simulation/carte.gd")

const FICHIER := "res://donnees/atelier/atelier.json"
const NOM_MAX := 32
const MODELES_MAX := 40       # par camp, retirés non compris

const TEXTES := {
	"compagnie": "Cet atelier est réservé aux armées d'une Couronne",
	"corps": "Ce corps ne peut être levé ici",
	"inconnu": "Modèle introuvable",
	"nom": "Un autre modèle porte déjà ce nom",
	"plein": "Le registre des modèles est plein",
	"ville": "Cette ville ne peut pas lever ce modèle",
	"ville_requise": "Un bourg ne fournit ni cavalerie ni vétérans : il faut une ville",
	"deja": "Une levée est déjà en cours dans cette ville",
	"tenue": "Ville tenue requise",
}

static var _donnees := {}

static func donnees() -> Dictionary:
	if _donnees.is_empty():
		var lu = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
		_donnees = lu if lu is Dictionary else {}
		_donnees.make_read_only()
	return _donnees

# ---- Règles pures ----

# Corps qu'une couronne recrute (son armée type), dans l'ordre de son armée type (psPool).
static func corps_du_camp(camp: String) -> Array:
	var types: Dictionary = Regles.effectifs().get("armees_types", {})
	var compo: Dictionary = types.get(camp, types.get("fra", {})).get("composition", {})
	return compo.keys().filter(func(t): return donnees()["corps"].has(t))

static func _couleur(v, defaut: String) -> String:
	var s := str(v) if v is String else ""
	return s.to_lower() if s.length() == 7 and s.begins_with("#") and s.substr(1).is_valid_hex_number() else defaut

static func _option(v, table: Dictionary, defaut: String) -> String:
	return v if v is String and table.has(v) else defaut

# Tenue complète et valide, à partir d'un brouillon quelconque (wsPSDesign de la V250).
static func normaliser(base: String, t: Dictionary) -> Dictionary:
	var dn := donnees()
	var c: Dictionary = dn["choix"]
	var etoffe := _option(t.get("cloth"), dn["etoffes"], "azur")
	var fond := str(dn["etoffes"][etoffe]["couleur"])
	var veste := _couleur(t.get("veste"), fond)
	var metal := base in ["cuirass", "tercio", "piquiers", "reitres"]
	var nom := str(t.get("name", "")).strip_edges()
	for ch in ["<", ">"]:
		nom = nom.replace(ch, "")
	var initiales := ""
	for ch in str(t.get("initiales", "BN")).to_upper():
		if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" and initiales.length() < 3:
			initiales += ch
	return {
		"base": base, "name": nom.left(NOM_MAX), "cloth": etoffe,
		"train": _option(t.get("train"), dn["instruction"], "reg"),
		"veste": veste, "bas": _couleur(t.get("bas"), "#69442f"), "passement": _couleur(t.get("passement"), "#edd08a"),
		"coupe": _option(t.get("coupe"), c["coupe"], "galon"),
		"coiffe": _option(t.get("coiffe"), c["coiffe"], "morion" if metal else "feutre"),
		"bottes": _option(t.get("bottes"), c["bottes"], "brun"),
		"plume": _option(t.get("plume"), c["plume"], "simple"), "plumage": _couleur(t.get("plumage"), "#f7ecd4"),
		"habit": _couleur(t.get("habit"), veste), "echarpe": _couleur(t.get("echarpe"), "#edac48"),
		"chef": _option(t.get("chef"), c["chef"], "large"), "panache": _option(t.get("panache"), c["panache"], "double"),
		"plumeChef": _couleur(t.get("plumeChef"), "#c34430"), "bottesChef": _option(t.get("bottesChef"), c["bottesChef"], "revers"),
		"robe": _option(t.get("robe"), c["robe"], "mix"), "selle": _option(t.get("selle"), c["selle"], "brode"),
		"tapis": _couleur(t.get("tapis"), veste), "bride": _couleur(t.get("bride"), "#673e2c"),
		"fond": _couleur(t.get("fond"), fond), "motif": _couleur(t.get("motif"), "#fff0cd"), "metal": _couleur(t.get("metal"), "#ffd477"),
		"pattern": _option(t.get("pattern"), c["pattern"], "croix"), "embleme": _option(t.get("embleme"), c["embleme"], "aucun"),
		"place": _option(t.get("place"), c["place"], "centre"), "initiales": initiales,
	}

# Effectif, prix, délai et moral ajouté d'une tenue (wsPSStats de la V250, sur les types de main).
static func stats(tenue: Dictionary) -> Dictionary:
	var t := Regles.type_de(str(tenue.get("base", "")))
	if t.is_empty():
		return {}
	var a: Dictionary = donnees()["instruction"].get(str(tenue.get("train", "reg")), donnees()["instruction"]["reg"])
	return {"hommes": t.hommes, "genre": t.genre, "prix": int(round(t.prix * float(a.prix))),
		"jours": int(ceil(t.jours_de_levee * float(a.delai))), "moral": float(a.moral),
		"moral_depart": Regles.MORAL_DE_BASE + float(a.moral)}

# Faut-il une ville (taille 2 et plus) plutôt qu'un bourg ? Cavalerie et vétérans (popBigOnly).
static func ville_requise(tenue: Dictionary) -> bool:
	return str(tenue.get("train", "")) == "vet" or str(Regles.type_de(str(tenue.get("base", ""))).get("genre", "")) == "cavalerie"

# Patrons d'un pays (collections du XVIIe siècle) ; un corps que le camp ne recrute pas
# est adapté au corps du brouillon (« Adapter à… »).
static func patrons(pays: String, camp: String, base_du_brouillon: String) -> Array:
	var pool := corps_du_camp(camp)
	var r := []
	for p in donnees()["patrons"].get(pays, []):
		var adapter := not pool.has(str(p.base))
		var t := normaliser(base_du_brouillon if adapter else str(p.base), p)
		r.append({"tenue": t, "adapter": adapter})
	return r

static func livree(i: int, tenue: Dictionary) -> Dictionary:
	var t := tenue.duplicate()
	t.merge(donnees()["livrees"][i]["teintes"], true)
	return t

# ---- Registre des modèles (état) ----

static func _registre(monde) -> Dictionary:
	var tr: Dictionary = monde.etat["troupes"]
	if not tr.has("modeles"):
		tr["modeles"] = {}
	return tr["modeles"]

static func modele(monde, id: String) -> Dictionary:
	return monde.etat["troupes"].get("modeles", {}).get(id, {})

# Modèles en service d'un camp, dans l'ordre d'enregistrement : [{id, tenue}].
static func modeles(monde, camp: String) -> Array:
	var r := []
	var reg: Dictionary = monde.etat["troupes"].get("modeles", {})
	for id in reg:
		var m: Dictionary = reg[id]
		if str(m.camp) == camp and not m.get("retire", false):
			r.append({"id": id, "tenue": m})
	return r

static func refus_modele(camp: String, tenue: Dictionary) -> String:
	if not corps_du_camp(camp).has(str(tenue.get("base", ""))):
		return TEXTES["corps"]
	return ""

# Nom donné à une tenue : le sien, ou celui du corps.
static func nom_de(t: Dictionary) -> String:
	var n := str(t.get("name", "")).strip_edges()
	return n if n != "" else str(Regles.type_de(str(t.get("base", ""))).get("nom", t.get("base", "")))

# Un autre modèle en service du camp porte-t-il déjà ce nom ?
static func nom_pris(monde, camp: String, nom: String, sauf := "") -> bool:
	return modeles(monde, camp).any(func(m): return m.id != sauf and str(m.tenue.name) == nom)

# Enregistre un modèle et rend son id. Remplacer (id donné) retire l'ancien et en crée
# un nouveau : les régiments levés et les levées en cours gardent la tenue payée (V250).
static func enregistrer(monde, camp: String, brouillon: Dictionary, id := "") -> String:
	var t := normaliser(str(brouillon.base), brouillon)
	t.name = nom_de(t)
	t["camp"] = camp
	if id != "":
		retirer(monde, id)
	var nouveau: String = monde.nouvel_id("m")
	_registre(monde)[nouveau] = t
	return nouveau

# Retire un modèle du registre ; les régiments levés et les levées en cours le gardent.
static func retirer(monde, id: String) -> void:
	var m: Dictionary = _registre(monde).get(id, {})
	if not m.is_empty():
		m["retire"] = true

# Tenue d'un régiment levé sur modèle, ou {} (tenue de sa couronne).
static func tenue_du_regiment(monde, u: Dictionary) -> Dictionary:
	return modele(monde, str(u.get("modele", ""))) if u.has("modele") else {}
