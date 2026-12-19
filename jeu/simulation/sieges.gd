extends RefCounted

# Domaine « sièges » branché dans la partie (temps 2) : maîtres des places,
# garnisons, sièges des villes avec leurs quatre choix (attendre, assaut, travaux,
# lever) et le sort de la ville. Règles pures : sieges_regles.gd. Cahier :
# docs/regles/sieges.md.
#
# monde.etat["sieges"] (nombres, textes, listes et dictionnaires seulement) :
#   maitres    lieu -> pays qui le tient, seulement s'il a changé depuis 1607
#   garnisons  lieu -> hommes de la garnison de place (compagnies soldées ou guerriers)
#   places     lieu -> siège en cours {camp, jours, besoin, travaux: {chantier: jour prêt},
#                      breche, bombardement, negocie (dernier jour), sort}
#   a_refaire  lieu -> vrai, garnisons entamées qui se refont jour après jour
#   leves      armée -> lieu dont elle a levé le siège (oublié quand elle repart)
#   butins     camp -> or pris au pillage, à verser par l'économie
#   avis       [{jour, camps, texte}] dernières nouvelles
#
# Un siège s'ouvre seul quand une armée s'arrête dans une place tenue par un ennemi
# en guerre, sans armée de campagne ennemie sur place (la bataille passe d'abord).
# Tout se joue au relevé quotidien.

const R = preload("res://simulation/sieges_regles.gd")
const Troupes = preload("res://simulation/troupes.gd")
const TRegles = preload("res://simulation/troupes_regles.gd")
const Marche = preload("res://simulation/marche.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")

const AVIS_MAX := 30
const RECOUVRE := 0.012       # part de la garnison pleine regagnée par jour sans siège (bloc 020)
const NEGOCIER_DELAI := 10
const CHANTIERS := ["contrevallation", "echelles", "gabions", "approches", "batteries", "mine"]
const SORTS := ["piller", "epargner"]

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"pas_de_siege": "Aucun siège devant ce lieu",
	"pas_a_vous": "Ce siège n'est pas le vôtre",
	"chantier_inconnu": "Chantier inconnu",
	"chantier_deja": "Ce chantier est déjà lancé",
	"approches_bourgade": "Pas de travaux d'approche contre une bourgade",
	"mine_impossible": "Une mine est déjà creusée, ou la brèche est ouverte",
	"negocier_tot": "La garnison a refusé il y a moins de dix jours",
	"sort_inconnu": "Choisir piller ou épargner",
	"sans_assiegeants": "Plus aucune armée devant la place",
	"secours": "Une armée ennemie tient la campagne devant la place",
	"ouvert": "%s met le siège devant %s.",
	"leve": "Le siège de %s est levé.",
	"pris": "%s tombe aux mains de %s.",
	"pille": "%s est mise à sac : %d or de butin.",
	"negocie": "%s accepte de se rendre : la garnison sort libre.",
	"refuse": "La garnison de %s refuse de se rendre.",
	"assaut_repousse": "L'assaut sur %s est repoussé.",
	"assaut": "L'assaut est donné aux murs de %s !",
	"aux_prises": "La garnison est déjà aux prises hors de ses murs",
	"breche": "Une brèche est ouverte dans les murs de %s.",
	"mine_perdue": "Les assiégés de %s ont trouvé la mine.",
	"sortie": "La garnison de %s tente une sortie contre les assiégeants !",
	"sortie_nom": "Garnison de %s",
	"sortie_rentree": "La garnison de %s rentre dans ses murs.",
	"pas_garnison": "La place n'a plus de garnison",
	"pas_votre_place": "Cette place n'est pas la vôtre",
	"deja_sortie": "La garnison est déjà sortie",
}

static func preparer(monde) -> void:
	var garnisons := {}
	for id in Carte.ids():
		var h := garnison_pleine(id, String(Carte.lieu(id).get("maitre", "")))
		if h > 0.0:
			garnisons[id] = h
	monde.etat["sieges"] = {"maitres": {}, "garnisons": garnisons, "places": {}, "leves": {}, "butins": {}, "avis": [], "a_refaire": {}}

# Une sauvegarde d'avant le temps 2 (état vide) repart des places de 1607.
static func _e(monde) -> Dictionary:
	if not monde.etat.get("sieges", {}).has("places"):
		preparer(monde)
	return monde.etat["sieges"]

# ---- Lu par les autres domaines et l'affichage ----

# Le pays qui tient un lieu : celui de 1607, sauf s'il a été pris depuis.
static func maitre(monde, lieu: String) -> String:
	var e = monde.etat.get("sieges")
	var m = e["maitres"].get(lieu) if e != null and e.has("maitres") else null
	return String(Carte.lieu(lieu).get("maitre", "")) if m == null else String(m)

static func garnison(monde, lieu: String) -> float:
	return float(_e(monde)["garnisons"].get(lieu, 0.0))

static func siege(monde, lieu: String) -> Dictionary:
	return _e(monde)["places"].get(lieu, {})

static func avis(monde) -> Array:
	return _e(monde)["avis"]

# Garnison d'une place au complet (bloc 101) : 4 compagnies dans une capitale,
# 2 dans une ville, 1 dans un bourg ou un fort ; des guerriers chez les nations.
static func garnison_pleine(lieu: String, pays: String) -> float:
	var l := Carte.lieu(lieu)
	var taille := int(l.get("taille", 0))
	if pays == "" or taille < 1:
		return 0.0
	var k := 4 if taille >= 3 else 2 if taille == 2 else 1
	var nation: bool = l.get("genre", "") == "n" and pays == String(l.get("maitre", ""))
	var compo := TRegles.composition("ind", k) if nation else {"cpresidio" if pays == "esp" else "cgarn": k}
	var h := 0.0
	for t in compo:
		h += float(TRegles.type_de(t).get("hommes", 0)) * int(compo[t])
	return h

# ---- Un pas de temps ----

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var e := _e(monde)
	for aid in e["leves"].keys():
		if Marche.lieu(monde, aid) != e["leves"][aid]:
			e["leves"].erase(aid)
	_ouvrir(monde)
	_rentrer(monde)
	for lieu in e["places"].keys():
		_journee(monde, lieu)
	# seules les garnisons entamées (siège, assaut, prise) se refont
	for lieu in e["a_refaire"].keys():
		if e["places"].has(lieu):
			continue
		var plein := garnison_pleine(lieu, maitre(monde, lieu))
		e["garnisons"][lieu] = minf(plein, garnison(monde, lieu) + plein * RECOUVRE)
		if e["garnisons"][lieu] >= plein:
			e["a_refaire"].erase(lieu)

# Armées à l'arrêt sur un lieu, par camp (armées de place comprises).
static func _presents(monde, lieu: String) -> Dictionary:
	var r := {}
	for aid in Troupes.armees(monde):
		if Marche.lieu(monde, aid) == lieu:
			var camp := String(Troupes.armee(monde, aid)["camp"])
			if not r.has(camp):
				r[camp] = []
			r[camp].append(aid)
	return r

# Une armée de campagne en guerre avec l'assiégeant se tient sur place : la bataille
# passe d'abord, le siège attend.
static func _secours(monde, lieu: String, camp: String) -> bool:
	for c in _presents(monde, lieu):
		if c != camp and Diplomatie.en_guerre_de(monde, c, camp):
			for aid in _presents(monde, lieu)[c]:
				if not Troupes.armee(monde, aid)["place"] and not Troupes.Garnison.en_garnison(monde, aid):
					return true
	return false

static func _hommes(monde, ids: Array) -> float:
	var h := 0.0
	for aid in ids:
		h += Troupes.effectif(monde, aid)
	return h

static func _ouvrir(monde) -> void:
	var e := _e(monde)
	for aid in Troupes.armees(monde):
		var a := Troupes.armee(monde, aid)
		if a["place"]:
			continue
		var lieu := Marche.lieu(monde, aid)
		if lieu == "" or e["places"].has(lieu) or e["leves"].get(aid, "") == lieu:
			continue
		var m := maitre(monde, lieu)
		var camp := String(a["camp"])
		if m == "" or m == camp or not Diplomatie.en_guerre_de(monde, camp, m):
			continue
		if _secours(monde, lieu, camp):
			continue
		var taille := int(Carte.lieu(lieu).get("taille", 0))
		e["a_refaire"][lieu] = true
		e["places"][lieu] = {"camp": camp, "jours": 0.0, "besoin": R.besoin_de_place(taille), "travaux": {},
			"breche": false, "bombardement": 0.0, "negocie": -NEGOCIER_DELAI, "sort": "epargner"}
		_avis(monde, [camp, m], TEXTES["ouvert"] % [a["nom"], _nom(lieu)])

static func _journee(monde, lieu: String) -> void:
	var e := _e(monde)
	var s: Dictionary = e["places"][lieu]
	var m := maitre(monde, lieu)
	var assiegeants: Array = _presents(monde, lieu).get(s["camp"], [])
	if assiegeants.is_empty() or not Diplomatie.en_guerre_de(monde, s["camp"], m):
		e["places"].erase(lieu)
		_avis(monde, [s["camp"], m], TEXTES["leve"] % _nom(lieu))
		return
	if _secours(monde, lieu, s["camp"]):
		return
	var jour := int(Temps.jour(monde))
	var l := Carte.lieu(lieu)
	var g := garnison(monde, lieu)
	# Une armée enfermée plus forte que l'assiégeant ne se laisse pas affamer (bloc 043) ;
	# sinon ses vivres s'épuisent et elle fond de 1 % par jour.
	var dedans := Troupes.Garnison.enfermees(monde, lieu)
	var gel := R.gel(g + _hommes(monde, dedans), _hommes(monde, assiegeants))
	if not gel:
		for aid in dedans:
			Troupes.pertes(monde, aid, Troupes.effectif(monde, aid) * 0.01)
	var o := {"port": bool(l.get("port", false)), "blocus": monde.DOMAINES["mer"].Ordres.bloque(monde, lieu), "garnison": g, "taille": int(l.get("taille", 0)),
		"gel": gel, "canons": _canons(monde, assiegeants),
		"contrevallation": _pret(s, "contrevallation", jour), "batteries": _pret(s, "batteries", jour),
		"bombardement": s["bombardement"], "breche": s["breche"]}
	var r := R.jour_de_place(s["jours"], s["besoin"], o)
	e["garnisons"][lieu] = r["garnison"]
	s["jours"] = r["jours"]
	s["bombardement"] = r["bombardement"]
	if r["breche"] and not s["breche"]:
		_avis(monde, [s["camp"], m], TEXTES["breche"] % _nom(lieu))
	s["breche"] = r["breche"]
	if not r["tombe"] and _pret(s, "mine", jour):
		s["travaux"].erase("mine")
		var mi := R.mine(s["jours"], s["besoin"], false, g > 0.0, monde.hasard.reel(), monde.hasard.reel())
		s["jours"] = mi["jours"]
		s["breche"] = s["breche"] or mi["breche"]
		_avis(monde, [s["camp"], m], TEXTES["breche" if mi["breche"] else "mine_perdue"] % _nom(lieu))
		r["tombe"] = s["jours"] >= s["besoin"]
	if r["tombe"]:
		_prendre(monde, lieu, s["camp"], s["sort"])

static func _pret(s: Dictionary, chantier: String, jour: int) -> bool:
	return s["travaux"].has(chantier) and int(s["travaux"][chantier]) <= jour

static func _canons(monde, ids: Array) -> float:
	var regs := []
	for aid in ids:
		for u in Troupes.armee(monde, aid)["regiments"]:
			var plein := float(TRegles.type_de(u["type"]).get("hommes", 1))
			regs.append({"type": u["type"], "part": float(u["hommes"]) / plein})
	return R.puissance_des_canons(regs)

# La place change de main. sort : « piller », « epargner » ou « negocier » (la garnison sort libre).
static func _prendre(monde, lieu: String, camp: String, sort: String) -> void:
	var e := _e(monde)
	var avant := maitre(monde, lieu)
	e["places"].erase(lieu)
	if camp == String(Carte.lieu(lieu).get("maitre", "")):
		e["maitres"].erase(lieu)
	else:
		e["maitres"][lieu] = camp
	e["garnisons"][lieu] = 0.0
	Troupes.Garnison.place_prise(monde, lieu, avant, sort == "negocier")
	monde.DOMAINES["compagnie"].noter_prise(monde, lieu, camp)  # faits d'armes d'une compagnie présente
	_avis(monde, [camp, avant], TEXTES["pris"] % [_nom(lieu), camp])
	# les peuples voisins : la clémence rassure, le sac se paie deux fois (bloc 050)
	if monde.DOMAINES.has("nations") and avant != "":
		var l := Carte.lieu(lieu)
		for k in (2 if sort == "piller" else 1):
			if sort == "piller":
				monde.DOMAINES["nations"].opinion_apres(monde, float(l.x), float(l.y), avant, camp)
			else:
				monde.DOMAINES["nations"].opinion_apres(monde, float(l.x), float(l.y), camp, avant)
	if sort == "piller":
		var b := R.butin(int(Carte.lieu(lieu).get("taille", 0)))
		e["butins"][camp] = int(e["butins"].get(camp, 0)) + int(b["or"])
		_avis(monde, [camp, avant], TEXTES["pille"] % [_nom(lieu), b["or"]])

# ---- Ordres du joueur ou de l'ordinateur (commandes/siege_*.gd) ----

static func refus_ordre(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("lieu") is String:
		return TEXTES["mal_formee"]
	var s := siege(monde, d["lieu"])
	if s.is_empty():
		return TEXTES["pas_de_siege"]
	if not Troupes.commande_par(monde, joueur, s["camp"]):
		return TEXTES["pas_a_vous"]
	if _presents(monde, d["lieu"]).get(s["camp"], []).is_empty():
		return TEXTES["sans_assiegeants"]
	if _secours(monde, d["lieu"], s["camp"]):
		return TEXTES["secours"]
	if _sortie_de(monde, d["lieu"]) != "":
		return TEXTES["aux_prises"]
	return ""

static func refus_travaux(monde, joueur: String, d: Dictionary) -> String:
	var r := refus_ordre(monde, joueur, d)
	if r != "":
		return r
	var k = d.get("chantier")
	var s := siege(monde, d["lieu"])
	if not k in CHANTIERS:
		return TEXTES["chantier_inconnu"]
	if s["travaux"].has(k):
		return TEXTES["chantier_deja"]
	if k == "approches" and int(Carte.lieu(d["lieu"]).get("taille", 0)) < 1:
		return TEXTES["approches_bourgade"]
	if k == "mine" and s["breche"]:
		return TEXTES["mine_impossible"]
	# Les machines d'un joueur se paient en matériel du génie (genie.gd, bloc 075)
	if R.MACHINES.has(k):
		return Troupes.Genie.refus_machine(monde, s["camp"], _presents(monde, d["lieu"]).get(s["camp"], []),
			int(R.MACHINES[k]["materiel"]))
	return ""

static func lancer_travaux(monde, lieu: String, chantier: String) -> void:
	var s := siege(monde, lieu)
	var regiments := 0
	for aid in _presents(monde, lieu).get(s["camp"], []):
		regiments += Troupes.armee(monde, aid)["regiments"].size()
	var jours: int
	if chantier == "mine":
		jours = R.duree_mine(int(Carte.lieu(lieu).get("taille", 0)), regiments)
	elif R.LIGNES_JOURS.has(chantier):
		jours = R.duree_lignes(chantier, regiments)
	else:
		jours = R.chantier_machine(chantier, regiments)["jours"]
		Troupes.Genie.payer_machine(monde, s["camp"], _presents(monde, lieu).get(s["camp"], []),
			int(R.MACHINES[chantier]["materiel"]))
	s["travaux"][chantier] = int(Temps.jour(monde)) + jours

static func lever(monde, lieu: String) -> void:
	var e := _e(monde)
	var s := siege(monde, lieu)
	for aid in _presents(monde, lieu).get(s["camp"], []):
		e["leves"][aid] = lieu
	e["places"].erase(lieu)
	_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["leve"] % _nom(lieu))

static func choisir_sort(monde, lieu: String, sort: String) -> void:
	siege(monde, lieu)["sort"] = sort

static func refus_negocier(monde, joueur: String, d: Dictionary) -> String:
	var r := refus_ordre(monde, joueur, d)
	if r == "" and int(Temps.jour(monde)) - int(siege(monde, d["lieu"])["negocie"]) < NEGOCIER_DELAI:
		return TEXTES["negocier_tot"]
	return r

static func negocier(monde, lieu: String) -> void:
	var s := siege(monde, lieu)
	var att := _hommes(monde, _presents(monde, lieu).get(s["camp"], []))
	var p := R.chance_de_reddition(s["jours"], s["besoin"], {"ecrasant": att > 3.0 * (garnison(monde, lieu) + _hommes(monde, Troupes.Garnison.enfermees(monde, lieu))),
		"port": bool(Carte.lieu(lieu).get("port", false)), "blocus": monde.DOMAINES["mer"].Ordres.bloque(monde, lieu),
		"breche": s["breche"],
		"contrevallation": _pret(s, "contrevallation", int(Temps.jour(monde)))})
	s["negocie"] = int(Temps.jour(monde))
	if monde.hasard.reel() < p:
		_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["negocie"] % _nom(lieu))
		_prendre(monde, lieu, s["camp"], "negocier")
	else:
		_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["refuse"] % _nom(lieu))

# Assaut aux murs. Sans garnison, la place est emportée au prix d'une perte tirée par
# régiment (bloc 043). Avec garnison, en attendant une bataille contre la garnison :
# chance de rase campagne = part des hommes de l'assaillant, corrigée par les murs ;
# l'assaillant perd la garnison × les murs (moitié s'il l'emporte), la garnison 20 %
# si elle tient (choix provisoire, voir le cahier).
static func assaut(monde, lieu: String) -> void:
	var s := siege(monde, lieu)
	var ids: Array = _presents(monde, lieu).get(s["camp"], [])
	var taille := int(Carte.lieu(lieu).get("taille", 0))
	# Les armées entrées en garnison défendent les murs avec la garnison de place (bloc 045).
	var dedans := Troupes.Garnison.enfermees(monde, lieu)
	var g := garnison(monde, lieu) + _hommes(monde, dedans)
	if g <= 0.0:
		for aid in ids:
			var perte := 0.0
			for u in Troupes.armee(monde, aid)["regiments"]:
				perte += float(u["hommes"]) * R.pertes_assaut_vide(taille, monde.hasard.reel())
			Troupes.pertes(monde, aid, perte)
		_prendre(monde, lieu, s["camp"], s["sort"])
		return
	if _assaut_sur_le_champ(monde, lieu, s, ids, taille, g):
		return
	var att := _hommes(monde, ids)
	var jour := int(Temps.jour(monde))
	var o := {"breche": s["breche"], "canons": _canons(monde, ids)}
	for k in ["echelles", "gabions", "approches"]:
		o[k] = _pret(s, k, jour)
	var gagne: bool = monde.hasard.reel() < R.chance_d_assaut(att / (att + g), taille, o)
	var perte_att: float = g * R.MURS[taille] * (0.5 if gagne else 1.0)
	for aid in ids:
		Troupes.pertes(monde, aid, perte_att * Troupes.effectif(monde, aid) / att)
	if gagne:
		_prendre(monde, lieu, s["camp"], s["sort"])
	else:
		_e(monde)["garnisons"][lieu] = garnison(monde, lieu) * 0.8
		for aid in dedans:
			Troupes.pertes(monde, aid, Troupes.effectif(monde, aid) * 0.2)
		_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["assaut_repousse"] % _nom(lieu))

# L'assaut se livre sur le champ (bataille_murs.gd, bloc 044) : la garnison sort
# en compagnies et tient ses murs ; les échelles prêtes font monter plus vite.
# Rend faux s'il n'y a pas de bataille possible (pas de domaine bataille,
# assiégeants déjà engagés, moins d'un homme) : l'assaut est alors tranché d'un coup.
static func _assaut_sur_le_champ(monde, lieu: String, s: Dictionary, ids: Array, taille: int, g: float) -> bool:
	if not monde.DOMAINES.has("bataille") or _sortie_de(monde, lieu) != "" or g < 1.0:
		return false
	var B = monde.DOMAINES["bataille"]
	var libres := ids.filter(func(aid): return not B.engagee(monde, aid))
	if libres.is_empty():
		return false
	var jour := int(Temps.jour(monde))
	# défense ×murs (wallsOf : taille, ×0,7 par la brèche) ; le rempart protège
	# moins sous le canon (×0,85) et contre les gabions et les approches prêts
	var k: float = R.MURS[taille] * (0.7 if s["breche"] else 1.0)
	var kr := k * (0.85 if _canons(monde, libres) > 0 else 1.0)
	for m in ["gabions", "approches"]:
		if _pret(s, m, jour) and taille >= int(R.MACHINES[m].get("taille_min", 0)):
			kr *= float(R.MACHINES[m]["murs"])
	# Les armées entrées en garnison tiennent les murs à côté des compagnies de la place.
	var defense: Array = Troupes.Garnison.enfermees(monde, lieu).filter(func(d): return not B.engagee(monde, d))
	if garnison(monde, lieu) >= 1.0:
		defense.push_front(_garnison_en_armes(monde, lieu, garnison(monde, lieu)))
	if defense.is_empty():
		return false
	_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["assaut"] % _nom(lieu))
	B.en_cours(monde).append(B.ouvrir(monde, [libres, defense], ["attaquer", "tenir"], {}, 1.0,
		{"lieu": lieu, "k": k, "rempart": maxf(1.0, kr), "breche": s["breche"], "echelles": _pret(s, "echelles", jour)}))
	return true

# La garnison prend les armes en compagnies de garnison ; elle rentre dans ses
# murs après la bataille (_rentrer), sauf si la place tombe.
static func _garnison_en_armes(monde, lieu: String, g: float) -> String:
	var m := maitre(monde, lieu)
	var plein := float(TRegles.type_de("cgarn").get("hommes", 240))
	var n := int(ceil(g / plein))
	var aid := Troupes._creer(monde, m, TEXTES["sortie_nom"] % _nom(lieu), "", lieu, true, TRegles.MORAL_DE_BASE, {"cgarn": n})
	for u in Troupes.armee(monde, aid)["regiments"]:
		u["hommes"] = g / n
	Troupes.armee(monde, aid)["sortie"] = lieu
	_e(monde)["garnisons"][lieu] = 0.0
	_e(monde)["a_refaire"][lieu] = true
	return aid

# Suite d'un assaut livré sur le champ : la place tombe, ou l'assaut est repoussé
# (la garnison rentre le lendemain avec ses survivants).
static func apres_assaut(monde, lieu: String, pris: bool) -> void:
	var s := siege(monde, lieu)
	if s.is_empty():
		return
	if pris:
		var aid := _sortie_de(monde, lieu)
		if aid != "":
			Troupes.armees(monde).erase(aid)
		_prendre(monde, lieu, s["camp"], s["sort"])
	else:
		_avis(monde, [s["camp"], maitre(monde, lieu)], TEXTES["assaut_repousse"] % _nom(lieu))

static func _nom(lieu: String) -> String:
	return String(Carte.lieu(lieu).get("nom", lieu))

static func _avis(monde, camps: Array, texte: String) -> void:
	var a: Array = _e(monde)["avis"]
	a.append({"jour": int(Temps.jour(monde)), "camps": camps, "texte": texte})
	if a.size() > AVIS_MAX:
		a.pop_front()

# ---- Sortie de la garnison (bloc 043, sortie) ----
# La garnison sort en armée de place (compagnies de garnison) et attaque les
# assiégeants : la bataille se livre comme une autre. Vaincue, elle se rend (la
# place n'a plus de garnison) ; victorieuse, elle rentre le lendemain avec ses survivants.

static func refus_sortie(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("lieu") is String:
		return TEXTES["mal_formee"]
	var s := siege(monde, d["lieu"])
	if s.is_empty():
		return TEXTES["pas_de_siege"]
	if not Troupes.commande_par(monde, joueur, maitre(monde, d["lieu"])):
		return TEXTES["pas_votre_place"]
	if garnison(monde, d["lieu"]) < 1.0:
		return TEXTES["pas_garnison"]
	if _presents(monde, d["lieu"]).get(s["camp"], []).is_empty():
		return TEXTES["sans_assiegeants"]
	if _sortie_de(monde, d["lieu"]) != "":
		return TEXTES["deja_sortie"]
	return ""

static func sortie(monde, lieu: String) -> void:
	var s := siege(monde, lieu)
	var m := maitre(monde, lieu)
	var g := garnison(monde, lieu)
	var assiegeants: Array = _presents(monde, lieu).get(s["camp"], []).filter(
		func(aid): return not monde.DOMAINES["bataille"].engagee(monde, aid))
	if assiegeants.is_empty() or g < 1.0:
		return
	var aid := _garnison_en_armes(monde, lieu, g)
	_avis(monde, [s["camp"], m], TEXTES["sortie"] % _nom(lieu))
	var B = monde.DOMAINES["bataille"]
	B.en_cours(monde).append(B.ouvrir(monde, [[aid], assiegeants], ["attaquer", "tenir"]))

static func _sortie_de(monde, lieu: String) -> String:
	for aid in Troupes.armees(monde):
		if String(Troupes.armee(monde, aid).get("sortie", "")) == lieu:
			return aid
	return ""

# La garnison sortie et revenue de sa bataille rentre dans ses murs.
static func _rentrer(monde) -> void:
	for aid in Troupes.armees(monde).keys():
		var a := Troupes.armee(monde, aid)
		var lieu := String(a.get("sortie", ""))
		if lieu == "" or monde.DOMAINES["bataille"].engagee(monde, aid):
			continue
		if maitre(monde, lieu) == String(a["camp"]):
			_e(monde)["garnisons"][lieu] = garnison(monde, lieu) + Troupes.effectif(monde, aid)
		Troupes.armees(monde).erase(aid)
		_avis(monde, [String(a["camp"])], TEXTES["sortie_rentree"] % _nom(lieu))
