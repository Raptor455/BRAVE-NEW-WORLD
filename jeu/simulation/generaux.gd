extends RefCounted

# Registre des généraux (domaine « troupes ») : étoiles, traits, blessures,
# jalousie, promesses, rivalités. Repris de l'ancien jeu (blocs 031, 048, 053,
# 056 et outils/commandement150.cjs). Ce script n'est pas un domaine : troupes.gd
# l'appelle à la préparation, au relevé quotidien et après chaque bataille.
#
# monde.etat["troupes"]["generaux"] : id (« g1 ») -> {
#   nom, camp, xp, traits [clés], blessure (jour de guérison, 0 sinon),
#   jalousie (0-100), combats (livrés en second), armee (id qu'il commande, ""),
#   second_de (id de l'armée qu'il seconde, ""), lieu (où il attend, libre),
#   promesse (jour limite d'une promesse de grade, -1), engage (promesse faite),
#   promu, mort, averti }
# monde.etat["troupes"]["prochain_general"] : compteur propre (les ids d'armées
# et des autres domaines ne bougent pas).
# Chaque armée de campagne porte « chef » (id du général) à côté de « general »
# (son nom, lu par l'affichage).
#
# Le hasard ne puise pas dans le tirage commun de la partie : un tirage propre à
# chaque événement (clé + pas), pour que les autres domaines gardent leurs suites.

const FICHIER := "res://donnees/etat_major/generaux.json"
const XP_ETOILE := [0, 3, 7, 12, 18, 25]
const BONS := ["tact", "fouge", "prud", "cav", "march", "inten", "aime", "dur", "polio"]
const MAUVAIS := ["lent", "impop", "tem", "avide"]

# Blessures et pertes au combat (blocs 031 et 053).
const BLESSURE := {"vainqueur": 0.05, "vaincu": 0.14}
const MORT := {"vainqueur": 0.03, "vaincu": 0.10, "detruite": 0.45}
const MORT_SECOND := {"vainqueur": 0.03, "vaincu": 0.10}
const BLESSURE_JOURS := [15, 40]         # 15 + 0..24 jours
const XP_VICTOIRE := 3
const XP_VICTOIRE_INATTENDUE := 5
const XP_DEFAITE := 1
const MORAL_CHEF_TOMBE := 15.0
# Jalousie des seconds (bloc 056), relevée tous les dix jours.
const JALOUSIE_RELEVE := 10
const JALOUSIE_RECLAME := 60.0
const JALOUSIE_DEPART := 85.0
const DEPART_CHANCE := 0.35
const PROMESSE_ROMPUE := 30.0
const RIVAL_KM := 6.0

const TEXTES := {
	"blesse": "%s est blessé au combat : %d jours de convalescence.",
	"gueri": "%s est remis de ses blessures.",
	"tombe": "%s tombe au combat.",
	"tombe_second": "%s, qui commandait un corps de %s, est tué au combat.",
	"remplace": "%s prend le commandement de %s.",
	"renommee": "%s gagne en renommée (%d étoiles).",
	"renommee_trait": "%s gagne en renommée (%d étoiles) : %s.",
	"reclame": "%s réclame un commandement à lui. Promouvez-le, ou sa jalousie grandira.",
	"part": "%s quitte l'armée de %s, faute d'avoir été promu.",
	"promesse_rompue": "%s attendait son commandement. Promesse rompue : +30 de jalousie.",
	"rival": "Rivalité avec %s : −%d %% ensemble.",
	"capitaine": "Capitaine %d",
}

static var _donnees := {}

static func donnees() -> Dictionary:
	if _donnees.is_empty():
		var lu = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
		if lu is Dictionary:
			_donnees = lu
		else:
			push_error("Données illisibles : " + FICHIER)
			_donnees = {"traits": {}, "chefs": {}}
	return _donnees

static func trait_nom(k: String) -> String:
	return String(donnees()["traits"].get(k, {}).get("nom", k))

static func trait_effet(k: String) -> String:
	return String(donnees()["traits"].get(k, {}).get("effet", ""))

# ---- Registre ----

# Lecture seule : {} tant que preparer() n'a pas tourné.
static func registre(monde) -> Dictionary:
	return monde.etat["troupes"].get("generaux", {})

static func general(monde, gid: String) -> Dictionary:
	return registre(monde).get(gid, {})

# Crée les chefs des armées qui n'en ont pas encore (partie neuve, ou sauvegarde
# faite avant le registre).
static func preparer(monde) -> void:
	var t: Dictionary = monde.etat["troupes"]
	if not t.has("generaux"):
		t["generaux"] = {}
		t["prochain_general"] = 1
		# graine de la partie, lue sans tirer : les autres domaines gardent leurs suites
		t["graine_generaux"] = String(monde.hasard.vers_dict()["graine"])
	var armees: Dictionary = monde.etat["troupes"]["armees"]
	for aid in armees:
		var a: Dictionary = armees[aid]
		if a.get("place", false) or a.has("chef") or String(a.get("general", "")) == "":
			continue
		var gid := creer(monde, a.camp, a.general)
		a["chef"] = gid
		registre(monde)[gid]["armee"] = aid

# Nouveau général : traits et expérience historiques s'il est connu, sinon un
# bon trait tiré, un mauvais une fois sur trois, et 3 XP une fois sur trois.
static func creer(monde, camp: String, nom: String) -> String:
	var t: Dictionary = monde.etat["troupes"]
	var gid := "g%d" % int(t["prochain_general"])
	t["prochain_general"] = int(t["prochain_general"]) + 1
	var h: Dictionary = donnees()["chefs"].get(nom, {})
	var traits := []
	var xp := 0
	if not h.is_empty():
		traits = h["traits"].duplicate()
		xp = int(h["xp"])
	else:
		traits.append(BONS[int(tirage(monde, gid + "t") * BONS.size())])
		if tirage(monde, gid + "m") < 0.35:
			traits.append(MAUVAIS[int(tirage(monde, gid + "n") * MAUVAIS.size())])
		xp = 3 if tirage(monde, gid + "x") < 0.3 else 0
	registre(monde)[gid] = {"nom": nom, "camp": camp, "xp": xp, "traits": traits, "blessure": 0,
		"jalousie": 0.0, "combats": 0, "armee": "", "second_de": "", "lieu": "", "promesse": -1,
		"engage": false, "promu": false, "mort": false, "averti": false}
	return gid

# Nom d'un nouvel officier : la liste des généraux de la puissance, dans l'ordre,
# en sautant ceux déjà servis ; un capitaine numéroté ensuite.
static func prochain_nom(monde, camp: String) -> String:
	var pris := {}
	for gid in registre(monde):
		pris[registre(monde)[gid]["nom"]] = true
	var p: Dictionary = monde.DOMAINES["troupes"].Donnees.lire("puissances")["puissances"].get(camp, {})
	for n in p.get("generaux", []):
		if not pris.has(n):
			return n
	return TEXTES["capitaine"] % int(monde.etat["troupes"]["prochain_general"])

# Tirage propre à un événement : même partie, même résultat.
static func tirage(monde, cle: String) -> float:
	var graine := String(monde.etat["troupes"].get("graine_generaux", "0"))
	return float(hash("%s|%s|%d" % [graine, cle, monde.tick]) & 0xFFFFFF) / float(0x1000000)

# ---- Lectures ----

static func etoiles(g: Dictionary) -> int:
	var s := 0
	while s < 5 and float(g.get("xp", 0)) >= XP_ETOILE[s + 1]:
		s += 1
	return s

static func a_trait(g: Dictionary, k: String) -> bool:
	return not g.is_empty() and g.get("traits", []).has(k)

static func blessure(monde, g: Dictionary) -> int:
	var b := float(g.get("blessure", 0))
	var j: float = monde.DOMAINES["temps"].jour(monde)
	return int(ceil(b - j)) if b > j else 0

static func chef_de(monde, aid: String) -> Dictionary:
	var a: Dictionary = monde.etat["troupes"]["armees"].get(aid, {})
	var g := general(monde, String(a.get("chef", "")))
	return {} if g.is_empty() or g["mort"] else g

# Généraux libres d'un camp qui attendent dans un lieu.
static func libres(monde, camp: String, lieu: String) -> Array:
	var r := []
	for gid in registre(monde):
		var g: Dictionary = registre(monde)[gid]
		if g["camp"] == camp and not g["mort"] and g["armee"] == "" and g["second_de"] == "" \
				and g["lieu"] == lieu and blessure(monde, g) == 0:
			r.append(gid)
	return r

# Deux chefs se disputent le commandement quand aucun ne domine l'autre
# (moins de 2 étoiles d'écart) : ×0,9, ×0,85 si un fougueux ou téméraire
# commande avec un prudent (bloc 048). 1,0 sans rivalité.
static func rivalite(g: Dictionary, h: Dictionary) -> float:
	if g.is_empty() or h.is_empty() or absi(etoiles(g) - etoiles(h)) >= 2:
		return 1.0
	var vif := func(x): return a_trait(x, "fouge") or a_trait(x, "tem")
	return 0.85 if (vif.call(g) and a_trait(h, "prud")) or (vif.call(h) and a_trait(g, "prud")) else 0.9

# Armée amie à moins de 6 km dont le chef est rival : {armee, k} ou {}.
static func rival_proche(monde, aid: String) -> Dictionary:
	var T = monde.DOMAINES["troupes"]
	var g := chef_de(monde, aid)
	var p: Array = monde.DOMAINES["marche"].position(monde, aid)
	if g.is_empty() or p.is_empty():
		return {}
	for bid in T.armees(monde):
		if bid == aid or T.armee(monde, bid)["camp"] != T.armee(monde, aid)["camp"]:
			continue
		var q: Array = monde.DOMAINES["marche"].position(monde, bid)
		if q.is_empty() or Vector2(p[0] - q[0], p[1] - q[1]).length() >= RIVAL_KM:
			continue
		var k := rivalite(g, chef_de(monde, bid))
		if k < 1.0:
			return {"armee": bid, "k": k}
	return {}

# ---- Changements ----

static func gagner_xp(monde, gid: String, x: int) -> void:
	var g := general(monde, gid)
	if g.is_empty() or g["mort"]:
		return
	var avant := etoiles(g)
	g["xp"] = int(g["xp"]) + x
	var apres := etoiles(g)
	if apres <= avant:
		return
	if apres == 2 or apres == 4:
		var choix := BONS.filter(func(k): return not g["traits"].has(k))
		if not choix.is_empty():
			var k: String = choix[int(tirage(monde, gid + "r") * choix.size())]
			g["traits"].append(k)
			_avis(monde, g, TEXTES["renommee_trait"] % [g["nom"], apres, trait_nom(k).to_lower()])
			return
	_avis(monde, g, TEXTES["renommee"] % [g["nom"], apres])

# Le chef tombe : l'armée perd 15 de moral et un nouvel officier la reprend.
static func tuer(monde, gid: String) -> void:
	var g := general(monde, gid)
	g["mort"] = true
	_avis(monde, g, TEXTES["tombe"] % g["nom"])
	var aid: String = g["armee"]
	g["armee"] = ""
	var a: Dictionary = monde.etat["troupes"]["armees"].get(aid, {})
	if a.is_empty():
		return
	a["moral"] = maxf(0.0, float(a["moral"]) - MORAL_CHEF_TOMBE)
	var n := creer(monde, a.camp, prochain_nom(monde, a.camp))
	general(monde, n)["armee"] = aid
	a["chef"] = n
	a["general"] = general(monde, n)["nom"]
	_avis(monde, g, TEXTES["remplace"] % [a["general"], a["nom"]])

# Le carré du général a fui pendant la bataille (chaîne de commandement, bloc 012) :
# il est blessé, sauf s'il l'est déjà.
static func blesser(monde, gid: String) -> void:
	var g := general(monde, gid)
	if g.is_empty() or g["mort"] or blessure(monde, g) > 0:
		return
	var j := BLESSURE_JOURS[0] + int(tirage(monde, "%s/%d/%dw" % [gid, int(g["xp"]), int(monde.DOMAINES["temps"].jour(monde))]) * (BLESSURE_JOURS[1] - BLESSURE_JOURS[0]))
	g["blessure"] = floorf(monde.DOMAINES["temps"].jour(monde)) + j
	_avis(monde, g, TEXTES["blesse"] % [g["nom"], j])

# Suites d'une bataille pour les chefs (bloc 031 l. 113-114, bloc 053) :
# expérience, blessures, morts. detruits : chefs des armées vaincues disparues.
static func apres_bataille(monde, vainqueurs: Array, vaincus: Array, detruits: Array) -> void:
	var armees: Dictionary = monde.etat["troupes"]["armees"]
	for role in ["vainqueur", "vaincu"]:
		for aid in (vainqueurs if role == "vainqueur" else vaincus):
			var gid := String(armees.get(aid, {}).get("chef", ""))
			var g := general(monde, gid)
			if g.is_empty() or g["mort"]:
				continue
			gagner_xp(monde, gid, XP_VICTOIRE if role == "vainqueur" else XP_DEFAITE)
			var cle := "%s/%d" % [gid, int(g["xp"])]   # deux batailles au même pas : tirages distincts
			if tirage(monde, cle + "b") < BLESSURE[role] and blessure(monde, g) == 0:
				var j := BLESSURE_JOURS[0] + int(tirage(monde, cle + "j") * (BLESSURE_JOURS[1] - BLESSURE_JOURS[0]))
				g["blessure"] = floorf(monde.DOMAINES["temps"].jour(monde)) + j
				_avis(monde, g, TEXTES["blesse"] % [g["nom"], j])
			if tirage(monde, cle + "d") < MORT[role]:
				tuer(monde, gid)
			for sid in armees.get(aid, {}).get("seconds", []).duplicate():
				var s := general(monde, sid)
				if role == "vainqueur":
					gagner_xp(monde, sid, 1)
				s["combats"] = int(s["combats"]) + 1
				if tirage(monde, "%s/%d/%dd" % [sid, int(s["xp"]), int(s["combats"])]) < MORT_SECOND[role]:
					s["mort"] = true
					monde.DOMAINES["troupes"].retirer_second(monde, aid, sid)
					_avis(monde, s, TEXTES["tombe_second"] % [s["nom"], armees[aid]["nom"]])
	for gid in detruits:
		var g := general(monde, gid)
		if not g.is_empty() and not g["mort"]:
			gagner_xp(monde, gid, XP_DEFAITE)
			if tirage(monde, "%s/%dc" % [gid, int(g["xp"])]) < MORT["detruite"]:
				g["mort"] = true
				_avis(monde, g, TEXTES["tombe"] % g["nom"])

# Relevé quotidien : guérison (un jour de plus chez soi), jalousie des seconds
# tous les dix jours, promesses échues. joueur(camp) : vrai pour un camp tenu
# par un joueur (la jalousie ne touche que lui, comme dans l'ancien jeu).
static func jour(monde, jour_: int, joueur: Callable) -> void:
	var T = monde.DOMAINES["troupes"]
	for gid in registre(monde):
		var g: Dictionary = registre(monde)[gid]
		if g["mort"]:
			continue
		if float(g["blessure"]) > 0.0:
			if jour_ >= float(g["blessure"]):
				g["blessure"] = 0
				_avis(monde, g, TEXTES["gueri"] % g["nom"])
			elif g["armee"] != "" and T.maitre(monde, T.ou_est(monde, g["armee"])) == g["camp"]:
				g["blessure"] = float(g["blessure"]) - 1.0
		if int(g["promesse"]) >= 0 and jour_ >= int(g["promesse"]) and not g["promu"]:
			g["promesse"] = -1
			g["jalousie"] = minf(100.0, float(g["jalousie"]) + PROMESSE_ROMPUE)
			_avis(monde, g, TEXTES["promesse_rompue"] % g["nom"])
	if jour_ % JALOUSIE_RELEVE != 0:
		return
	for aid in T.armees(monde).keys():
		var a: Dictionary = T.armee(monde, aid)
		if a.get("seconds", []).is_empty() or not joueur.call(a["camp"]):
			continue
		var chef := chef_de(monde, aid)
		for sid in a["seconds"].duplicate():
			var g := general(monde, sid)
			if g["promu"]:
				continue
			var j := float(g["jalousie"])
			var st := etoiles(g)
			if st >= 2:
				j += 1.0 + (1.0 if a_trait(g, "fouge") else 0.0) + (2.0 if not chef.is_empty() and st >= etoiles(chef) else 0.0)
			if a_trait(chef, "aime"):
				j -= 0.5
			g["jalousie"] = clampf(j, 0.0, 100.0)
			if g["jalousie"] >= JALOUSIE_RECLAME and not g["averti"]:
				g["averti"] = true
				_avis(monde, g, TEXTES["reclame"] % g["nom"])
			if g["jalousie"] >= JALOUSIE_DEPART and tirage(monde, sid + "p") < DEPART_CHANCE:
				T.retirer_second(monde, aid, sid)
				g["jalousie"] = 50.0
				g["averti"] = false
				_avis(monde, g, TEXTES["part"] % [g["nom"], a["nom"]])

static func _avis(monde, g: Dictionary, texte: String) -> void:
	monde.DOMAINES["troupes"]._avis(monde, g["camp"], texte)
