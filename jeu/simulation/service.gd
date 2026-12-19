extends RefCounted

# Service des régiments et des armées (domaine « troupes ») : livret, expérience,
# exercice, citation, réserve du royaume, renforts délégués, doctrines, mission
# de service (veille, repos, initiative du chef) et congés.
# Repris de l'ancien jeu : outils/commandement150.cjs (V250), chevrons du bloc 116.
#
# Dans un régiment : « xp », « batailles », « victoires », « livret » {numero,
# origine, debut, commandant, journal [12 lignes], priorite, citation, exercice}.
# Dans une armée : « service » (veille, repos, initiative ; absent = ordres
# directs), « renforts » (délégués), « prioritaire », « conges » (mois), « rapport ».
# Par camp, dans etat.troupes.service : {reserve, doctrine, reforme, mois, numero}.
# Les actes sont appelés par commandes/service.gd, qui vérifie d'abord refus().

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Generaux = preload("res://simulation/generaux.gd")

const CHEVRONS := [2, 6, 12]
const XP_VAINQUEUR := 2
const XP_VAINCU := 1
const PRIX_EXERCICE := 15
const XP_EXERCICE_MAX := 2          # au-delà, seules les batailles font progresser
const FATIGUE_EXERCICE := 5.0
const MORAL_CITATION := 4.0
const PRIX_MOBILISER := 25
const MOBILISER := 100
const RESERVE_PAR_RANG := 500
const RENFORT_PAR_RANG := 100
const AN_DU_RANG_2 := 1660
const PRIX_DOCTRINE := 40
const REPOS_FATIGUE := 6.0
const JOURNAL := 12
const VEILLE_KM := 40.0

const ACTES := ["exercer", "citer", "prioriser", "mobiliser", "deleguer", "premiere",
	"mission", "conges", "doctrine", "nommer"]
const MISSIONS := ["veille", "repos", "initiative", "direct"]
const DOCTRINES := ["pays", "elan", "ligne", "libre"]
const TRADITIONS := {"fra": "Maison du roi", "ang": "Expéditions", "esp": "Tercios",
	"hol": "École des Provinces", "por": "Outre-mer"}

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"regiment": "Régiment inconnu",
	"base": "Il faut stationner dans une ville amie, hors siège, à l'arrêt",
	"repos": "Pas pendant la marche, le siège ou une mutinerie",
	"tresor": "Trésor insuffisant : %d or",
	"exercice": "Exercice possible une fois par mois, sous 2 XP, fatigue 90 au plus",
	"citation": "Citation unique, après une victoire, au premier chevron",
	"plafond": "La réserve est pleine (%d hommes)",
	"premiere": "Il faut d'abord déléguer les renforts",
	"mission": "Mission déjà en vigueur",
	"conges": "Congés : une fois par mois, s'il y a de la fatigue ou un moral sous 65",
	"doctrine": "Doctrine déjà en vigueur ou réforme déjà faite ce mois-ci",
	"leve": "Levé à %s · %s",
	"registre": "Au registre de %s",
	"ordres": "Passe sous les ordres de %s",
	"victoire": "Victoire près de %s",
	"defaite": "Défaite près de %s",
	"exerce": "Exercice · %d XP",
	"nomme": "Prend le nom de « %s »",
	"cite": "Cité à l'ordre après %d victoire(s)",
	"prioritaire": "Renforts prioritaires",
	"rang": "Retour au rang normal",
	"remplacants": "%d remplaçants à %s",
	"renforts": "%s reçoit %d hommes de la réserve.",
	"repos_chef": "Repos en ville · fatigue −6, moral +3",
	"veille_chef": "Reconnaissance des environs",
	"sur_place": "Maintien sur place",
	"chevron": "%s chevron",
	"ecole_port": "École des ports",
	"ecole_capitale": "Maison de la capitale",
	"ecole_milice": "Milice provinciale",
}

static func _T(monde):
	return monde.DOMAINES["troupes"]

static func mois(monde) -> int:
	return floori(Temps.jour(monde) / Temps.JOURS_PAR_MOIS)

static func rang(monde) -> int:
	return 2 if int(Temps.calendrier(Temps.jour(monde))["annee"]) >= AN_DU_RANG_2 else 1

static func plafond(monde) -> int:
	return RESERVE_PAR_RANG * rang(monde)

static func chevrons(u: Dictionary) -> int:
	var n := 0
	for s in CHEVRONS:
		if float(u.get("xp", 0)) >= s:
			n += 1
	return n

# Politique d'un camp (lecture seule : rien n'est créé).
static func politique(monde, camp: String) -> Dictionary:
	return monde.etat["troupes"].get("service", {}).get(camp, {})

static func _politique(monde, camp: String) -> Dictionary:
	var s: Dictionary = monde.etat["troupes"].get_or_add("service", {})
	return s.get_or_add(camp, {"reserve": 0, "doctrine": "libre", "reforme": -1, "mois": -1, "numero": 0})

static func doctrine(monde, camp: String) -> String:
	return String(politique(monde, camp).get("doctrine", "libre"))

static func doctrines_de(camp: String) -> Array:
	return DOCTRINES if TRADITIONS.has(camp) else DOCTRINES.filter(func(k): return k != "pays")

static func capitale(camp: String) -> String:
	return str(Donnees.lire("puissances").puissances.get(camp, {}).get("capitale", ""))

static func ecole(camp: String, lieu: String) -> String:
	if lieu == "":
		return ""
	if bool(Carte.lieu(lieu).get("port", false)):
		return "ecole_port"
	return "ecole_capitale" if lieu == capitale(camp) else "ecole_milice"

# ---- Livret ----

static func noter(monde, u: Dictionary, texte: String) -> void:
	var l: Dictionary = u.get("livret", {})
	if l.is_empty():
		return
	var ligne := Temps.texte_date(Temps.jour(monde)) + " · " + texte
	var j: Array = l.get_or_add("journal", [])
	if j.is_empty() or j[0] != ligne:
		j.push_front(ligne)
		j.resize(mini(j.size(), JOURNAL))

# Ouvre le livret d'un régiment ; levé dans une capitale : +1 XP.
static func inscrire(monde, a: Dictionary, u: Dictionary, lieu := "") -> void:
	if u.has("livret"):
		return
	var p := _politique(monde, a["camp"])
	p["numero"] = int(p["numero"]) + 1
	u["livret"] = {"numero": p["numero"], "origine": lieu, "debut": floori(Temps.jour(monde)),
		"commandant": a["nom"], "journal": []}
	var e := ecole(a["camp"], lieu)
	if e == "ecole_capitale":
		u["xp"] = float(u.get("xp", 0)) + 1.0
	if lieu != "":
		noter(monde, u, TEXTES["leve"] % [Carte.lieu(lieu).get("nom", lieu), TEXTES[e]])
	else:
		noter(monde, u, TEXTES["registre"] % a["nom"])

# Tient les livrets des camps des joueurs à jour : régiments nouveaux, changement de chef.
static func relever(monde, joueur: Callable) -> void:
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		var a: Dictionary = armees[id]
		if a["place"] or not joueur.call(a["camp"]):
			continue
		for u in a["regiments"]:
			inscrire(monde, a, u)
			if u["livret"]["commandant"] != a["nom"]:
				u["livret"]["commandant"] = a["nom"]
				noter(monde, u, TEXTES["ordres"] % a["nom"])

static func preparer(monde) -> void:
	monde.etat["troupes"].get_or_add("service", {})

# Expérience et souvenirs des régiments engagés, avant le repli du vaincu.
static func apres_bataille(monde, vainqueurs: Array, vaincus: Array) -> void:
	for id in vainqueurs + vaincus:
		var a: Dictionary = _T(monde).armee(monde, id)
		if a.is_empty():
			continue
		var gagne: bool = id in vainqueurs
		var ou: String = monde.DOMAINES["marche"].dernier_lieu(monde, id)
		var nom: String = Carte.lieu(ou).get("nom", ou) if ou != "" else a["nom"]
		for u in a["regiments"]:
			var c0 := chevrons(u)
			u["xp"] = float(u.get("xp", 0)) + (XP_VAINQUEUR if gagne else XP_VAINCU)
			u["batailles"] = int(u.get("batailles", 0)) + 1
			if gagne:
				u["victoires"] = int(u.get("victoires", 0)) + 1
			noter(monde, u, TEXTES["victoire" if gagne else "defaite"] % nom)
			if chevrons(u) > c0:
				noter(monde, u, TEXTES["chevron"] % ["Premier", "Deuxième", "Troisième"][chevrons(u) - 1])

# ---- Situation ----

static func _fatigue(monde, id: String) -> float:
	return monde.DOMAINES["marche"].fatigue(monde, id)

static func _changer_fatigue(monde, id: String, df: float) -> void:
	var c: Dictionary = monde.DOMAINES["marche"].armee(monde, id)
	if not c.is_empty():
		c["fatigue"] = clampf(float(c.get("fatigue", 0.0)) + df, 0.0, 100.0)

# À l'arrêt, ni mutinée, ni au combat, ni dans un lieu assiégé (en rase campagne aussi).
static func calme(monde, id: String) -> bool:
	var a: Dictionary = _T(monde).armee(monde, id)
	if a.is_empty() or a["mutinee"] or a["place"] or monde.DOMAINES["marche"].en_marche(monde, id) \
			or monde.DOMAINES["bataille"].engagee(monde, id):
		return false
	var lieu: String = monde.DOMAINES["marche"].lieu(monde, id)
	return lieu == "" or monde.DOMAINES["sieges"].siege(monde, lieu).is_empty()

# Calme, dans une ville de son camp.
static func base(monde, id: String) -> bool:
	var lieu: String = monde.DOMAINES["marche"].lieu(monde, id)
	return lieu != "" and calme(monde, id) and _T(monde).maitre(monde, lieu) == _T(monde).armee(monde, id)["camp"]

static func _caisse(monde, camp: String) -> float:
	return monde.DOMAINES["economie"].caisse(monde, camp)

# Hommes qui manquent à un régiment (lu aussi par l'affichage).
static func manque(u: Dictionary) -> int:
	return _deficit(u)

static func _deficit(u: Dictionary) -> int:
	return maxi(0, floori(float(Regles.type_de(u["type"]).get("hommes", 0)) - float(u["hommes"])))

# Nom de tradition proposé par le livre des régiments (V250, expeditions116) :
# « 1er de Sully », « 3e de Lesdiguières » (chef de l'armée, sinon son nom).
static func nom_de_tradition(a: Dictionary, i: int) -> String:
	var chef := str(a.get("general", ""))
	return "%d%s de %s" % [i + 1, "er" if i == 0 else "e", chef if chef != "" else str(a.get("nom", ""))]

# ---- Ordres ----

static func refus(monde, id: String, d: Dictionary) -> String:
	var a: Dictionary = _T(monde).armee(monde, id)
	var acte: String = d.get("acte", "")
	if not acte in ACTES or a["place"]:
		return TEXTES["mal_formee"]
	var i := int(d.get("regiment", -1))
	var u: Dictionary = a["regiments"][i] if i >= 0 and i < a["regiments"].size() else {}
	if acte in ["exercer", "citer", "prioriser", "nommer"] and u.is_empty():
		return TEXTES["regiment"]
	var camp: String = a["camp"]
	var l: Dictionary = u.get("livret", {})
	match acte:
		"exercer":
			if not base(monde, id):
				return TEXTES["base"]
			if float(u.get("xp", 0)) >= XP_EXERCICE_MAX or int(l.get("exercice", -1)) == mois(monde) or _fatigue(monde, id) > 90.0:
				return TEXTES["exercice"]
			if _caisse(monde, camp) < PRIX_EXERCICE:
				return TEXTES["tresor"] % PRIX_EXERCICE
		"citer":
			if not calme(monde, id):
				return TEXTES["repos"]
			if l.has("citation") or chevrons(u) < 1 or int(u.get("victoires", 0)) < 1:
				return TEXTES["citation"]
		"mobiliser":
			if not base(monde, id):
				return TEXTES["base"]
			if int(politique(monde, camp).get("reserve", 0)) + MOBILISER > plafond(monde):
				return TEXTES["plafond"] % plafond(monde)
			if _caisse(monde, camp) < PRIX_MOBILISER:
				return TEXTES["tresor"] % PRIX_MOBILISER
		"premiere":
			if not a.get("renforts", false):
				return TEXTES["premiere"]
		"mission":
			var m: String = d.get("valeur", "")
			if not m in MISSIONS:
				return TEXTES["mal_formee"]
			if String(a.get("service", "direct")) == m:
				return TEXTES["mission"]
		"conges":
			if not base(monde, id):
				return TEXTES["base"]
			if not Regles.conges_possibles(_fatigue(monde, id), a["moral"], _caisse(monde, camp), int(a.get("conges", -1)) == mois(monde)):
				return TEXTES["conges"] if _caisse(monde, camp) >= Regles.COUT_CONGES else TEXTES["tresor"] % Regles.COUT_CONGES
		"nommer":   # valeur "tradition" ou "origine" (V250, livre des régiments)
			if not d.get("valeur", "") in ["tradition", "origine"]:
				return TEXTES["mal_formee"]
		"doctrine":
			var k: String = d.get("valeur", "")
			if not k in doctrines_de(camp):
				return TEXTES["mal_formee"]
			if k == doctrine(monde, camp) or int(politique(monde, camp).get("reforme", -1)) == mois(monde):
				return TEXTES["doctrine"]
			if _caisse(monde, camp) < PRIX_DOCTRINE:
				return TEXTES["tresor"] % PRIX_DOCTRINE
	return ""

static func executer(monde, id: String, d: Dictionary) -> void:
	var a: Dictionary = _T(monde).armee(monde, id)
	var camp: String = a["camp"]
	var i := int(d.get("regiment", -1))
	var u: Dictionary = a["regiments"][i] if i >= 0 and i < a["regiments"].size() else {}
	if not u.is_empty():
		inscrire(monde, a, u)
	var eco = monde.DOMAINES["economie"]
	match d["acte"]:
		"exercer":
			eco.payer(monde, camp, PRIX_EXERCICE)
			u["xp"] = float(u.get("xp", 0)) + 1.0
			u["livret"]["exercice"] = mois(monde)
			_changer_fatigue(monde, id, FATIGUE_EXERCICE)
			noter(monde, u, TEXTES["exerce"] % int(u["xp"]))
		"citer":
			u["livret"]["citation"] = Temps.texte_date(Temps.jour(monde))
			a["moral"] = minf(100.0, float(a["moral"]) + MORAL_CITATION)
			noter(monde, u, TEXTES["cite"] % int(u.get("victoires", 0)))
		"prioriser":
			var l: Dictionary = u["livret"]
			l["priorite"] = not l.get("priorite", false)
			noter(monde, u, TEXTES["prioritaire" if l["priorite"] else "rang"])
		"mobiliser":
			eco.payer(monde, camp, PRIX_MOBILISER)
			var p := _politique(monde, camp)
			p["reserve"] = int(p["reserve"]) + MOBILISER
		"deleguer":
			a["renforts"] = not a.get("renforts", false)
			if not a["renforts"]:
				a.erase("prioritaire")
		"premiere":
			a["prioritaire"] = not a.get("prioritaire", false)
		"mission":
			if d["valeur"] == "direct":
				a.erase("service")
			else:
				a["service"] = d["valeur"]
			a.erase("rapport")
		"conges":
			var r := Regles.conges(_fatigue(monde, id), a["moral"], _caisse(monde, camp))
			eco.payer(monde, camp, Regles.COUT_CONGES)
			_changer_fatigue(monde, id, r["fatigue"] - _fatigue(monde, id))
			a["moral"] = r["moral"]
			a["conges"] = mois(monde)
		"nommer":
			if d["valeur"] == "origine":
				u.erase("tradition")
			else:
				u["tradition"] = nom_de_tradition(a, i)
				noter(monde, u, TEXTES["nomme"] % u["tradition"])
		"doctrine":
			eco.payer(monde, camp, PRIX_DOCTRINE)
			var p := _politique(monde, camp)
			p["doctrine"] = d["valeur"]
			p["reforme"] = mois(monde)

# ---- Clôture du mois (camps des joueurs) ----

static func mensuel(monde, joueur: Callable) -> void:
	relever(monde, joueur)
	var m := mois(monde)
	var armees: Dictionary = _T(monde).armees(monde)
	var ordre := armees.keys().filter(func(id): return not armees[id]["place"] and joueur.call(armees[id]["camp"]))
	ordre.sort_custom(func(x, y):
		var px := int(armees[x].get("prioritaire", false))
		var py := int(armees[y].get("prioritaire", false))
		if px != py:
			return px > py
		if armees[x]["moral"] != armees[y]["moral"]:
			return armees[x]["moral"] < armees[y]["moral"]
		return x.naturalnocasecmp_to(y) < 0)
	for id in ordre:
		var a: Dictionary = armees[id]
		var p := _politique(monde, a["camp"])
		if int(p["mois"]) != m:
			p["mois"] = m
		_discipline(monde, id, a)
		_initiative(monde, id, a)
		if a.get("renforts", false) and base(monde, id) and int(p["reserve"]) > 0:
			var n := _renforcer(monde, id, a, p)
			if n > 0:
				_T(monde)._avis(monde, a["camp"], TEXTES["renforts"] % [a["nom"], n])
		if a.get("service", "") == "veille" and calme(monde, id):
			_veiller(monde, id, a)
		if a.get("service", "") == "repos" and base(monde, id):
			_changer_fatigue(monde, id, -REPOS_FATIGUE)

# Coutume du lieu de levée, quand l'armée y stationne : port −4 fatigue, milice +2 moral.
static func _discipline(monde, id: String, a: Dictionary) -> void:
	if not base(monde, id):
		return
	var ici: String = monde.DOMAINES["marche"].lieu(monde, id)
	if not a["regiments"].any(func(u): return u.get("livret", {}).get("origine", "") == ici):
		return
	match ecole(a["camp"], ici):
		"ecole_port":
			_changer_fatigue(monde, id, -4.0)
		"ecole_milice":
			a["moral"] = minf(100.0, float(a["moral"]) + 2.0)

static func _initiative(monde, id: String, a: Dictionary) -> void:
	if a.get("service", "") != "initiative" or not calme(monde, id):
		return
	var g := Generaux.chef_de(monde, id)
	if g.is_empty() or Generaux.blessure(monde, g) > 0:
		return
	var seuil := 35.0 if Generaux.a_trait(g, "prud") else 55.0
	var fat := _fatigue(monde, id)
	var vivres := float(monde.DOMAINES["ravitaillement"].jours(monde, id))
	var texte := TEXTES["sur_place"]
	if base(monde, id) and (fat >= seuil or a["moral"] < 45.0 or vivres < 10.0):
		_changer_fatigue(monde, id, -6.0)
		a["moral"] = minf(100.0, float(a["moral"]) + 3.0)
		texte = TEXTES["repos_chef"]
	elif fat < seuil and a["moral"] >= 45.0 and vivres >= 10.0:
		_veiller(monde, id, a)
		texte = TEXTES["veille_chef"]
	a["rapport"] = Temps.texte_date(Temps.jour(monde)) + " · " + texte

# Éclaireurs : pas sans 7 jours de vivres.
static func _veiller(monde, id: String, a: Dictionary) -> void:
	if monde.DOMAINES["ravitaillement"].jours(monde, id) < 7:
		return
	var p: Array = monde.DOMAINES["marche"].position(monde, id)
	if p.size() >= 2:
		monde.DOMAINES["exploration"].decouvrir(monde, a["camp"], p[0], p[1], VEILLE_KM)

# Comble les manques depuis la réserve : régiments prioritaires d'abord, puis les
# plus entamés ; 100 hommes par armée et par mois (200 dès 1660).
static func _renforcer(monde, id: String, a: Dictionary, p: Dictionary) -> int:
	var liste: Array = a["regiments"].duplicate()
	liste.sort_custom(func(x, y):
		var px := int(x.get("livret", {}).get("priorite", false))
		var py := int(y.get("livret", {}).get("priorite", false))
		if px != py:
			return px > py
		return _part_manquante(x) > _part_manquante(y))
	var n := 0
	var ici: String = monde.DOMAINES["marche"].lieu(monde, id)
	for u in liste:
		var q := mini(mini(_deficit(u), int(p["reserve"])), RENFORT_PAR_RANG * rang(monde) - n)
		if q > 0:
			u["hommes"] = float(u["hommes"]) + q
			p["reserve"] = int(p["reserve"]) - q
			n += q
			noter(monde, u, TEXTES["remplacants"] % [q, Carte.lieu(ici).get("nom", ici)])
	return n

static func _part_manquante(u: Dictionary) -> float:
	var plein := float(Regles.type_de(u["type"]).get("hommes", 1))
	return _deficit(u) / maxf(1.0, plein)

# ---- Lu par la bataille ----

# Multiplicateurs {a, d, m} (attaque, défense, moral) d'un régiment selon la doctrine
# de son camp. genre : genre du type ; defense : le régiment défend ; etranger : hors
# de ses terres. Modestes, comme dans l'ancien jeu.
static func modificateurs(monde, camp: String, genre: String, defense: bool, etranger: bool) -> Dictionary:
	var r := {"a": 1.0, "d": 1.0, "m": 1.0}
	var cav := genre.begins_with("cavalerie")
	match doctrine(monde, camp):
		"elan":
			r.a *= 1.05
			r.d *= 0.97
		"ligne":
			r.d *= 1.05
			r.a *= 0.97
		"pays":
			if camp == "fra" and cav:
				r.a *= 1.08
			elif camp == "esp" and not cav:
				r.m *= 1.06
			elif camp == "hol" and defense:
				r.d *= 1.06
			elif camp in ["ang", "por"] and etranger:
				r.m *= 1.07
	return r
