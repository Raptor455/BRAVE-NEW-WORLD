extends RefCounted

# Chaîne de commandement d'une armée (domaine « troupes ») : seconds, corps,
# garde, détacher, promouvoir, rejoindre, céder un régiment, réunir deux armées.
# Repris de l'ancien jeu : bloc 055 (corps, garde, répartition), bloc 056
# (splitCorps, rejoin), bloc 031 (moveUnit, mergeInto), outils/commandement150.cjs.
#
# Dans l'armée : « seconds » [ids de généraux] (corps I, II, III), « detache_de »
# (armée mère d'un corps détaché). Dans un régiment : « corps » (0 = corps du
# chef) et « garde » (un seul régiment, auprès du chef). Clés absentes = 0 / faux.
# Les actes sont appelés par commandes/etat_major.gd, qui vérifie d'abord refus().

const Generaux = preload("res://simulation/generaux.gd")
const Regles = preload("res://simulation/troupes_regles.gd")

const MAX_SECONDS := 3
const MAX_REGIMENTS := 40
const PROCHE_KM := 6.0
const PRIX_SECOND := 70
const PROMESSE_MOIS := 3
const MORAL_PROMESSE_TENUE := 4.0
const IA_RELEVE := 10              # jours entre deux revues des grandes armées de l'ordinateur
const IA_REGIMENTS := 12           # au-delà, l'ordinateur donne des seconds

const ACTES := ["second", "liberer", "corps", "repartir", "garde", "detacher", "promouvoir",
	"promettre", "rejoindre", "ceder", "reunir"]

const TEXTES := {
	"pas_au_repos": "Organisation suspendue pendant la marche, le siège ou une mutinerie",
	"trop_de_seconds": "Trois seconds au plus",
	"pas_de_corps": "Corps inconnu",
	"regiment": "Régiment inconnu",
	"tresor": "Trésor insuffisant : %d or",
	"general_absent": "Ce général n'attend pas ici",
	"corps_vide": "Ce corps n'a pas de régiment à emmener",
	"trop_loin": "Les deux armées doivent être à l'arrêt, à moins de 6 km",
	"trop_grande": "Quarante régiments au plus dans une armée",
	"deja_promis": "Promesse déjà faite",
	"pas_detache": "Ce corps n'est pas détaché de cette armée",
	"garde_chef": "La garde sert auprès du chef",
	"reunir": "L'autre armée a déjà des seconds ou est détachée",
	"seul": "Un régiment au moins doit rester",
	"blesse": "Ce second est blessé",
	"mal_formee": "Commande mal formée",
	"inconnue": "Armée inconnue",
	"nomme": "%s prend le commandement du %s de %s.",
	"detache": "%s part en mission avec le %s (%d régiments) ; il rejoindra %s sur ordre.",
	"promu": "%s est promu : il commande désormais sa propre armée (%d régiments).",
	"rejoint": "%s rejoint %s et reprend son corps.",
	"reunies": "%s devient second de %s.",
}

static func nom_corps(k: int) -> String:
	return ["Corps du chef", "Ier corps", "IIe corps", "IIIe corps"][clampi(k, 0, 3)]

static func _T(monde):
	return monde.DOMAINES["troupes"]

static func seconds(a: Dictionary) -> Array:
	return a.get("seconds", [])

# Corps de l'armée : [{k, general (id ou ""), regiments [indices]}].
static func corps(a: Dictionary) -> Array:
	var c := [{"k": 0, "general": String(a.get("chef", "")), "regiments": []}]
	for i in seconds(a).size():
		c.append({"k": i + 1, "general": seconds(a)[i], "regiments": []})
	for i in a["regiments"].size():
		var k := int(a["regiments"][i].get("corps", 0))
		c[k if k < c.size() else 0]["regiments"].append(i)
	return c

# L'armée peut se réorganiser : arrêtée dans un lieu, ni mutinée, ni en marche.
# Ni au combat ni devant une place qu'elle assiège : les pertes et le siège
# sont comptés par armée.
static func au_repos(monde, id: String) -> bool:
	var a: Dictionary = _T(monde).armee(monde, id)
	var lieu: String = monde.DOMAINES["marche"].lieu(monde, id)
	return not a.is_empty() and not a["mutinee"] and not a["place"] and lieu != "" \
		and not monde.DOMAINES["marche"].en_marche(monde, id) \
		and not monde.DOMAINES["bataille"].engagee(monde, id) \
		and monde.DOMAINES["sieges"].siege(monde, lieu).get("camp", "") != a["camp"]

# Détaché d'une armée mère qui existe encore.
static func _detache(monde, a: Dictionary) -> bool:
	return not _T(monde).armee(monde, String(a.get("detache_de", ""))).is_empty()

static func proches(monde, a: String, b: String) -> bool:
	if not (au_repos(monde, a) and au_repos(monde, b)):
		return false
	var p: Array = monde.DOMAINES["marche"].position(monde, a)
	var q: Array = monde.DOMAINES["marche"].position(monde, b)
	return not p.is_empty() and not q.is_empty() and Vector2(p[0] - q[0], p[1] - q[1]).length() <= PROCHE_KM

# Raison du refus d'un acte, "" s'il est possible. d : données de la commande.
static func refus(monde, id: String, d: Dictionary) -> String:
	var a: Dictionary = _T(monde).armee(monde, id)
	var acte: String = d.get("acte", "")
	if not acte in ACTES:
		return TEXTES["mal_formee"]
	if not au_repos(monde, id):
		return TEXTES["pas_au_repos"]
	var k := int(d.get("corps", 0))
	var i := int(d.get("regiment", -1))
	match acte:
		"second":
			if seconds(a).size() >= MAX_SECONDS:
				return TEXTES["trop_de_seconds"]
			var gid: String = d.get("general", "")
			if gid == "" and monde.DOMAINES["economie"].caisse(monde, a["camp"]) < PRIX_SECOND:
				return TEXTES["tresor"] % PRIX_SECOND
			if gid != "" and not gid in Generaux.libres(monde, a["camp"], monde.DOMAINES["marche"].lieu(monde, id)):
				return TEXTES["general_absent"]
		"liberer", "detacher", "promouvoir", "promettre":
			if k < 1 or k > seconds(a).size():
				return TEXTES["pas_de_corps"]
			var n: int = corps(a)[k]["regiments"].size()
			if acte in ["detacher", "promouvoir"] and (n == 0 or n >= a["regiments"].size()):
				return TEXTES["corps_vide"]
			var g := Generaux.general(monde, seconds(a)[k - 1])
			if acte == "promettre" and (g["engage"] or g["promu"]):
				return TEXTES["deja_promis"]
			if acte in ["detacher", "promouvoir"] and Generaux.blessure(monde, g) > 0:
				return TEXTES["blesse"]
		"corps":
			if i < 0 or i >= a["regiments"].size():
				return TEXTES["regiment"]
			if k < 0 or k > seconds(a).size():
				return TEXTES["pas_de_corps"]
		"garde":
			if i < -1 or i >= a["regiments"].size():
				return TEXTES["regiment"]
			if i >= 0 and int(a["regiments"][i].get("corps", 0)) != 0:
				return TEXTES["garde_chef"]
		"repartir":
			if not d.get("mode", "") in ["eq", "armes", "chef"]:
				return TEXTES["mal_formee"]
		"rejoindre":
			var mere: String = a.get("detache_de", "")
			var p: Dictionary = _T(monde).armee(monde, mere)
			if p.is_empty():
				return TEXTES["pas_detache"]
			if not proches(monde, id, mere):
				return TEXTES["trop_loin"]
			if p["regiments"].size() + a["regiments"].size() > MAX_REGIMENTS or seconds(p).size() >= MAX_SECONDS:
				return TEXTES["trop_grande"]
		"ceder", "reunir":
			var autre: String = d.get("vers", "")
			var b: Dictionary = _T(monde).armee(monde, autre)
			if b.is_empty() or autre == id or b["camp"] != a["camp"] or b["place"]:
				return TEXTES["inconnue"]
			if not proches(monde, id, autre):
				return TEXTES["trop_loin"]
			if acte == "ceder":
				if i < 0 or i >= a["regiments"].size():
					return TEXTES["regiment"]
				if a["regiments"].size() < 2:
					return TEXTES["seul"]
				if a["regiments"][i].get("garde", false):
					return TEXTES["garde_chef"]
				if b["regiments"].size() >= MAX_REGIMENTS:
					return TEXTES["trop_grande"]
			else:
				if a["regiments"].size() + b["regiments"].size() > MAX_REGIMENTS:
					return TEXTES["trop_grande"]
				if not seconds(b).is_empty() or seconds(a).size() >= MAX_SECONDS or _detache(monde, b) \
						or Generaux.chef_de(monde, autre).is_empty():
					return TEXTES["reunir"]
	return ""

# Exécute un acte déjà vérifié par refus(). Rend l'id de l'armée créée, s'il y en a une.
static func executer(monde, id: String, d: Dictionary) -> String:
	var a: Dictionary = _T(monde).armee(monde, id)
	var k := int(d.get("corps", 0))
	var i := int(d.get("regiment", -1))
	match d["acte"]:
		"second":
			var gid: String = d.get("general", "")
			if gid == "":
				monde.DOMAINES["economie"].payer(monde, a["camp"], PRIX_SECOND)
				gid = Generaux.creer(monde, a["camp"], Generaux.prochain_nom(monde, a["camp"]))
			ajouter_second(monde, id, gid)
			repartir(a, "eq")
		"liberer":
			_T(monde).retirer_second(monde, id, seconds(a)[k - 1])
		"corps":
			a["regiments"][i]["corps"] = k
			if k > 0:
				a["regiments"][i].erase("garde")
		"garde":
			if i == -1:
				choisir_garde(a)
				return ""
			var etait: bool = a["regiments"][i].get("garde", false)
			for u in a["regiments"]:
				u.erase("garde")
			if not etait:
				a["regiments"][i]["garde"] = true
				a["regiments"][i]["corps"] = 0
		"repartir":
			repartir(a, d["mode"])
		"detacher", "promouvoir":
			return separer(monde, id, k, d["acte"] == "promouvoir")
		"promettre":
			var g := Generaux.general(monde, seconds(a)[k - 1])
			var mois := floori(monde.DOMAINES["temps"].jour(monde) / 30.0)
			g["promesse"] = (mois + PROMESSE_MOIS) * 30
			g["engage"] = true
			g["jalousie"] = maxf(0.0, float(g["jalousie"]) - 15.0)
		"rejoindre":
			rejoindre(monde, id)
		"ceder":
			var u: Dictionary = a["regiments"][i]
			_deplacer(monde, id, d["vers"], [u])
			u["corps"] = 0
		"reunir":
			reunir(monde, id, d["vers"])
	return ""

static func ajouter_second(monde, id: String, gid: String, annoncer := true) -> void:
	var a: Dictionary = _T(monde).armee(monde, id)
	if not a.has("seconds"):
		a["seconds"] = []
	a["seconds"].append(gid)
	var g := Generaux.general(monde, gid)
	g["second_de"] = id
	g["armee"] = ""
	g["lieu"] = ""
	g["promu"] = false
	if annoncer:
		_T(monde)._avis(monde, a["camp"], TEXTES["nomme"] % [g["nom"], nom_corps(a["seconds"].size()).to_lower(), a["nom"]])

# Répartition automatique (bloc 055 autoCorps) : la garde reste au chef ;
# « eq » : la cavalerie au cavalier, le reste à force égale (en hommes) ;
# « armes » : cavalerie au Ier corps, tirailleurs au IIIe, le reste au IIe ;
# « chef » : tout au corps du chef.
static func repartir(a: Dictionary, mode: String) -> void:
	var n := seconds(a).size() + 1
	if n < 2 or mode == "chef":
		for u in a["regiments"]:
			u["corps"] = 0
		return
	var charge := []
	charge.resize(n)
	charge.fill(0.0)
	var reste := []
	for u in a["regiments"]:
		if u.get("garde", false):
			u["corps"] = 0
			charge[0] += float(u["hommes"])
		else:
			reste.append(u)
	reste.sort_custom(func(x, y): return float(x["hommes"]) > float(y["hommes"]))
	for u in reste:
		var genre: String = Regles.type_de(u["type"]).get("genre", "infanterie")
		var cav := genre.begins_with("cavalerie")
		var c := 0
		if mode == "armes":
			c = mini(n - 1, 1) if cav else (3 if n > 3 else 0) if genre == "tirailleurs" else (2 if n > 2 else 1)
		else:
			for j in range(1, n):
				if charge[j] < charge[c]:
					c = j
		u["corps"] = c
		charge[c] += float(u["hommes"])

# Le meilleur régiment du corps du chef devient sa garde (infanterie ou cavalerie
# de préférence, puis le plus fort).
static func choisir_garde(a: Dictionary) -> void:
	var liste := (a["regiments"] as Array).filter(func(u): return int(u.get("corps", 0)) == 0)
	if liste.is_empty():
		return
	var lignes := liste.filter(func(u): return Regles.type_de(u["type"]).get("genre", "") in ["infanterie", "cavalerie"])
	if not lignes.is_empty():
		liste = lignes
	liste.sort_custom(func(x, y): return float(x["hommes"]) > float(y["hommes"]))
	for u in a["regiments"]:
		u.erase("garde")
	liste[0]["garde"] = true

# Détacher le corps k (le second garde le lien et pourra rejoindre) ou le
# promouvoir (armée indépendante). Rend l'id de la nouvelle armée.
static func separer(monde, id: String, k: int, promotion: bool) -> String:
	var T = _T(monde)
	var a: Dictionary = T.armee(monde, id)
	var gid: String = seconds(a)[k - 1]
	var g := Generaux.general(monde, gid)
	var partants := []
	for u in a["regiments"]:
		if int(u.get("corps", 0)) == k:
			partants.append(u)
	T.retirer_second(monde, id, gid)
	var b: String = T.creer_armee(monde, a["camp"], g["nom"], T.ou_est(monde, id), {})
	var nb: Dictionary = T.armee(monde, b)
	nb["general"] = g["nom"]
	nb["chef"] = gid
	nb["moral"] = a["moral"]
	g["armee"] = b
	g["lieu"] = ""
	_partager_marche(monde, id, b)
	_deplacer(monde, id, b, partants)
	for u in partants:
		u["corps"] = 0
		u.erase("garde")
	if promotion:
		g["promu"] = true
		g["jalousie"] = 0.0
		if int(g["promesse"]) >= 0:
			g["promesse"] = -1
			nb["moral"] = minf(100.0, float(nb["moral"]) + MORAL_PROMESSE_TENUE)
		T._avis(monde, a["camp"], TEXTES["promu"] % [g["nom"], partants.size()])
	else:
		nb["detache_de"] = id
		T._avis(monde, a["camp"], TEXTES["detache"] % [g["nom"], nom_corps(k).to_lower(), partants.size(), a["nom"]])
	return b

# Le corps détaché revient : son chef reprend sa place de second.
static func rejoindre(monde, id: String) -> void:
	var T = _T(monde)
	var d: Dictionary = T.armee(monde, id)
	var mere: String = d["detache_de"]
	var gid: String = d.get("chef", "")
	var regs: Array = d["regiments"].duplicate()
	_deplacer(monde, id, mere, regs)
	ajouter_second(monde, mere, gid)
	var k: int = seconds(T.armee(monde, mere)).size()
	for u in regs:
		u["corps"] = k
		u.erase("garde")
	T._avis(monde, T.armee(monde, mere)["camp"], TEXTES["rejoint"] % [Generaux.general(monde, gid)["nom"], T.armee(monde, mere)["nom"]])

# Réunir b dans a : le chef de b devient second de a et garde ses régiments.
static func reunir(monde, id: String, autre: String) -> void:
	var T = _T(monde)
	var gid: String = T.armee(monde, autre)["chef"]
	var regs: Array = T.armee(monde, autre)["regiments"].duplicate()
	_deplacer(monde, autre, id, regs)
	ajouter_second(monde, id, gid)
	var k: int = seconds(T.armee(monde, id)).size()
	for u in regs:
		u["corps"] = k
		u.erase("garde")
	T._avis(monde, T.armee(monde, id)["camp"], TEXTES["reunies"] % [Generaux.general(monde, gid)["nom"], T.armee(monde, id)["nom"]])

# Fait passer des régiments d'une armée à l'autre : moral moyen pondéré par les
# hommes, vivres au prorata (bloc 031 moveUnit). L'armée vidée disparaît.
static func _deplacer(monde, de: String, vers: String, regs: Array) -> void:
	var T = _T(monde)
	var a: Dictionary = T.armee(monde, de)
	var b: Dictionary = T.armee(monde, vers)
	var rav = monde.DOMAINES["ravitaillement"]
	var fiches: Dictionary = monde.etat.get("ravitaillement", {}).get("armees", {})
	if monde.etat.has("ravitaillement"):
		rav._fiche(monde, de)
		var neuve: bool = not fiches.has(vers) and b["regiments"].is_empty()
		rav._fiche(monde, vers)
		if neuve:
			fiches[vers]["bagages"] = fiches[de]["bagages"]
			fiches[vers]["vivres"] = 0.0
	var part := float(regs.size()) / maxf(1.0, float(a["regiments"].size()))
	if fiches.has(de):
		var vivres := float(fiches[de]["vivres"]) * part
		fiches[de]["vivres"] = float(fiches[de]["vivres"]) - vivres
		fiches[vers]["vivres"] = float(fiches[vers]["vivres"]) + vivres
	for u in regs:
		var h: float = T.effectif(monde, vers)
		b["moral"] = Regles.moral_apres_renfort(float(b["moral"]), h, float(a["moral"]), float(u["hommes"])) if h > 0.0 else float(a["moral"])
		# par identité : deux régiments pareils sont des dictionnaires égaux
		for j in a["regiments"].size():
			if is_same(a["regiments"][j], u):
				a["regiments"].remove_at(j)
				break
		b["regiments"].append(u)
	if a["regiments"].is_empty():
		T._liberer_etat_major(monde, de)
		T.armees(monde).erase(de)

# La nouvelle armée part de la même place que l'armée mère, avec sa fatigue.
static func _partager_marche(monde, de: String, vers: String) -> void:
	var m: Dictionary = monde.etat.get("marche", {}).get("armees", {})
	if m.has(de):
		m[vers] = (m[de] as Dictionary).duplicate(true)
		m[vers]["etapes"] = []

# Revue des grandes armées de l'ordinateur tous les dix jours, dès douze
# régiments : un second de plus à chaque revue, jusqu'à un par six régiments
# (trois au plus), puis répartition et garde (bloc 055).
static func revue_ordinateur(monde, jour: int) -> void:
	if jour % IA_RELEVE != 0:
		return
	var T = _T(monde)
	for id in T.armees(monde).keys():
		var a: Dictionary = T.armee(monde, id)
		if a["place"] or not T.ordinateur(monde, a["camp"]) or a["regiments"].size() < IA_REGIMENTS \
				or seconds(a).size() >= mini(MAX_SECONDS, a["regiments"].size() / 6) or not au_repos(monde, id):
			continue
		ajouter_second(monde, id, Generaux.creer(monde, a["camp"], Generaux.prochain_nom(monde, a["camp"])), false)
		repartir(a, "eq")
		if not (a["regiments"] as Array).any(func(u): return u.get("garde", false)):
			choisir_garde(a)
