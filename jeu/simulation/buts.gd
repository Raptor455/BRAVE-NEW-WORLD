extends RefCounted

# Domaine « buts » : buts nationaux, score, fin de partie à la paix d'Utrecht et
# règle de la capitale, portés du bloc 162 de l'ancien jeu (src/campagne/162-buts-et-fin.part).
# Les règles pures (part d'un but, score, verdict) sont dans couronne.gd et ses
# références ; ce fichier mesure les buts dans les autres domaines et tient le calendrier.
#
# Contrat appelé par monde.gd : preparer(monde), pas(monde).
# monde.etat["buts"] :
#   ok     puissance -> {but: jour où il a été atteint}
#   h      [{an, s: {puissance: score}}] un relevé par an (120 au plus)
#   cap    puissance -> jour de la chute de sa capitale, tant qu'elle n'est pas reprise
#   out    puissance -> {jour, raison, par} couronne d'un joueur hors de combat
#   fin    {} ou {jour, raison, par, s: {puissance: {score, verdict}}} : la partie est jugée
#   avis   [{jour, camp, texte}] derniers messages
#   off    puissance -> jour où ses cinq buts tenus lui ont offert de conclure sur un triomphe
#   suite  puissance -> jour où elle a choisi de poursuivre jusqu'en 1713
#   libre  -1, ou le jour où le joueur a choisi de continuer sans échéance après la fin
# Une fois jugée, la partie continue sans limite de date ; « libre » note seulement que le
# joueur l'a choisi (l'écran de fin ne se rouvre plus), comme « continuer » de l'ancien jeu.

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Colonisation = preload("res://simulation/colonisation.gd")

const FIN := 38200               # 11 avril 1713 (jour 0 = 1er mars 1607)
const NAVIRES_DE_GUERRE := ["vaisseau", "galion", "fregate"]
const AVIS_MAX := 30
const TEXTES := {
	"atteint": "But atteint : %s. Score %d sur 100.",
	"chute": "%s est aux mains de %s. La cour s'est repliée : si la capitale n'est pas reprise dans l'année, il faudra signer la paix du vainqueur.",
	"reprise": "%s est reprise : la capitale est rendue à sa couronne.",
	"hors": "%s est hors de combat : %s.",
	"plus": "plus aucune ville",
	"capitale": "capitale restée un an à l'ennemi",
	"fin": "La paix d'Utrecht est signée : %d points sur 100.",
	"offre": "Vos cinq buts sont atteints : vous pouvez conclure sur un triomphe ou poursuivre jusqu'en 1713.",
	"triomphe": "La campagne est conclue sur un triomphe : %d points sur 100.",
	"suite": "Vous poursuivez jusqu'à la paix d'Utrecht.",
	"libre": "La partie continue au-delà de la paix, sans nouvelle échéance.",
}

static func preparer(monde) -> void:
	monde.etat["buts"] = _neuf()

static func _neuf() -> Dictionary:
	return {"ok": {}, "h": [], "cap": {}, "out": {}, "fin": {}, "avis": [], "off": {}, "suite": {}, "libre": -1}

# Une sauvegarde d'avant les buts n'a pas cet état : il naît au premier pas.
static func _e(monde) -> Dictionary:
	if not monde.etat.has("buts"):
		monde.etat["buts"] = _neuf()
	return monde.etat["buts"]

# Même état pour une simple lecture, sans rien écrire (écrans).
static func _lu(monde) -> Dictionary:
	return monde.etat.get("buts", _neuf())

static func pas(monde) -> void:
	if Temps.nouveau_mois(monde):
		mensuel(monde, floori(Temps.jour(monde)))
	elif Temps.nouveau_jour(monde):
		# La chute d'une capitale se note le jour même (l'ancien jeu la notait à la prise).
		capitales(monde, floori(Temps.jour(monde)))
		# Le 11 avril 1713 tombe en cours de mois : la paix se signe le jour même.
		if Temps.jour(monde) >= FIN and _e(monde).fin.is_empty():
			finir(monde, floori(Temps.jour(monde)), "1713")

# ---- Lectures (pour l'écran Buts et les autres domaines) ----

static func donnees() -> Dictionary:
	return Donnees.lire("buts")

static func puissances() -> Array:
	return donnees().puissances.keys()

static func jouee(monde, p: String) -> bool:
	return Couronne.maitre(monde, p) != Couronne.IA

# État des buts d'une puissance : {buts: [{id, nom, texte, part, mesure, points, jour}], score, faits}.
static var _cache := {}
static func etat(monde, p: String) -> Dictionary:
	# Clé : la partie et son pas (une sauvegarde rechargée change le pas ou l'objet).
	var cle := "%d|%d|%s" % [monde.get_instance_id(), monde.tick, p]
	if _cache.has(cle):
		return _cache[cle]
	if _cache.size() > 40:
		_cache.clear()
	var x: Dictionary = donnees().puissances.get(p, {})
	if x.is_empty():
		return {}
	var ok: Dictionary = _lu(monde).ok.get(p, {})
	var liste := []
	var parts := []
	for b in x.buts:
		var r := Couronne.part_d_un_but(b, mesure(monde, p, b))
		parts.append(r.part)
		liste.append({"id": b.id, "nom": b.nom, "texte": b.texte, "part": r.part, "mesure": r.texte,
			"points": Couronne.arrondi(Couronne.POINTS_PAR_BUT * r.part), "jour": int(ok.get(b.id, -1))})
	var faits := parts.filter(func(v): return v >= 1.0).size()
	_cache[cle] = {"buts": liste, "score": Couronne.score(parts), "faits": faits}
	return _cache[cle]

static func score(monde, p: String) -> int:
	return int(etat(monde, p).get("score", 0))

# Classement : [{p, score, faits}] du meilleur au moins bon.
static func rang(monde) -> Array:
	var r := []
	for p in puissances():
		var e := etat(monde, p)
		r.append({"p": p, "score": e.score, "faits": e.faits})
	r.sort_custom(func(a, b): return a.score > b.score or (a.score == b.score and a.p < b.p))
	return r

static func fin(monde) -> Dictionary:
	return _lu(monde).fin

static func historique(monde) -> Array:
	return _lu(monde).h

static func chute(monde, p: String) -> int:
	return int(_lu(monde).cap.get(p, -1))

# Couronne hors de combat : {jour, raison, par}, vide sinon.
static func hors(monde, p: String) -> Dictionary:
	return _lu(monde).out.get(p, {})

static func avis(monde) -> Array:
	return _lu(monde).avis

static func jours_restants(monde) -> int:
	return maxi(0, FIN - floori(Temps.jour(monde)))

# Prochain relevé mensuel des buts (le jour 0 de chaque mois de 30 jours), borné par 1713.
static func prochain_releve(monde) -> int:
	return mini(FIN, (floori(Temps.jour(monde)) / 30 + 1) * 30)

# Offre de triomphe en attente pour p : cinq buts tenus à un relevé, ni conclue ni refusée.
static func offre(monde, p: String) -> bool:
	var e := _lu(monde)
	return e.get("off", {}).has(p) and not e.get("suite", {}).has(p) and e.fin.is_empty()

# Le joueur a choisi de continuer sans échéance après la fin (jour, ou -1).
static func libre(monde) -> int:
	return int(_lu(monde).get("libre", -1))

# Repère historique de 1713 pour p (texte de buts.json).
static func repere(p: String) -> String:
	return str(donnees().puissances.get(p, {}).get("fin", ""))

# Bilan de la puissance, comme l'ancien écran : lieux tenus (et en 1607), établissements
# en Amérique, trésor, commerce sur douze mois, navires de guerre, nations liées.
static func bilan(monde, p: String) -> Dictionary:
	var origine := 0
	for id in Carte.ids():
		if maitre_1607(Carte.lieu(id)) == p:
			origine += 1
	return {"lieux": Carte.lieux_de(monde, p).size(), "origine": origine,
		"amerique": etablissements(monde, p, "amerique"),
		"or": roundi(float(Couronne.Economie.caisse(monde, p))) if Couronne.ROYAUMES.has(p) else 0,
		"commerce": roundi(commerce(monde, p, false)), "navires": navires(monde, p), "traites": traites(monde, p)}

# ---- Choix du joueur (commandes/buts.gd) ----

# Refus du choix pour la couronne p : "" si possible.
static func refus_choix(monde, p: String, choix: String) -> String:
	var e := _lu(monde)
	match choix:
		"conclure", "poursuivre":
			if not offre(monde, p):
				return "Aucune offre de triomphe en attente"
			# Un but perdu depuis l'offre : on ne conclut plus sur un triomphe.
			return "" if choix == "poursuivre" or int(etat(monde, p).get("faits", 0)) == 5 else "Vos cinq buts ne sont plus tous tenus"
		"libre":
			# Comme l'ancien jeu : seulement après la paix ou un triomphe, pas après une défaite.
			return "" if str(e.fin.get("raison", "")) in ["1713", "triomphe"] and libre(monde) < 0 else "La partie n'est pas jugée"
	return "Choix inconnu : %s" % choix

static func choisir(monde, p: String, choix: String) -> void:
	var e := _e(monde)
	var d := floori(Temps.jour(monde))
	match choix:
		"conclure":
			finir(monde, d, "triomphe")
		"poursuivre":
			e.get_or_add("suite", {})[p] = d
			_avis(monde, p, TEXTES.suite)
		"libre":
			e["libre"] = d
			_avis(monde, p, TEXTES.libre)

# ---- Mesures dans les autres domaines ----

# Mesure d'un but, dans la forme attendue par Couronne.part_d_un_but.
static func mesure(monde, p: String, b: Dictionary) -> Dictionary:
	match b.sorte:
		"etab":
			return {"compte": etablissements(monde, p, b.zone, bool(b.get("neuf", false)))}
		"lieux":
			var existants: Array = b.lieux.filter(func(id): return not Carte.lieu(id).is_empty())
			return {"tenus": existants.filter(func(id): return Carte.proprietaire(monde, id) == p).size(), "existants": existants.size()}
		"garder":
			var d_origine := _lieux_d_origine(p, b.zone)
			return {"tenus": d_origine.filter(func(id): return Carte.proprietaire(monde, id) == p).size(), "d_origine": d_origine.size()}
		"commerce":
			return {"or": roundi(commerce(monde, p, false))}
		"premier":
			var autres := []
			for q in Donnees.lire("puissances").puissances:
				if q != p:
					autres.append(roundi(commerce(monde, q, true)))
			return {"or": roundi(commerce(monde, p, true)), "autres": autres}
		"traites":
			return {"compte": traites(monde, p)}
		"flotte":
			return {"compte": navires(monde, p)}
	return {}

static func dans_zone(zone: String, lon: float, lat: float) -> bool:
	for b in donnees().zones.get(zone, []):
		if lon >= b[0] and lon <= b[1] and lat >= b[2] and lat <= b[3]:
			return true
	return false

# Maître d'un lieu au printemps 1607 (comme Carte.preparer).
static func maitre_1607(f: Dictionary) -> String:
	if f.get("nouveau", false):   # lieu né en cours de partie (carte.gd)
		return ""
	return str(f.get("maitre", "")) if f.get("origine") == "lieux" else (str(f.get("pays", "")) if f.get("origine") == "localites" else "")

# Établissements d'une puissance dans une zone : lieux tenus (hors ceux de 1607 si « neuf »)
# et établissements fondés dont le site n'est pas déjà compté.
static func etablissements(monde, p: String, zone: String, neuf := false) -> int:
	var k := 0
	var comptes := {}
	var proprietaires: Dictionary = monde.etat["carte"]["proprietaires"]
	for id in proprietaires:   # un compte : l'ordre des lieux n'importe pas, pas besoin de trier
		if proprietaires[id] != p:
			continue
		var f := Carte.lieu(id)
		if neuf and maitre_1607(f) == p:
			continue
		if dans_zone(zone, float(f.lon), float(f.lat)):
			k += 1
			comptes[id] = true
	var etabs: Dictionary = monde.etat.get("colonisation", {}).get("etablissements", {})
	for id in etabs:
		var v: Dictionary = etabs[id]
		if v.camp != p or comptes.has(str(v.get("site", ""))):
			continue
		var ll := Carte.lon_lat(float(v.x), float(v.y))
		if dans_zone(zone, float(ll[0]), float(ll[1])):
			k += 1
	return k

static var _origine := {}
static func _lieux_d_origine(p: String, zone: String) -> Array:
	var cle := p + "|" + zone
	if not _origine.has(cle):
		var l := []
		for id in Carte.ids():
			var f := Carte.lieu(id)
			if maitre_1607(f) == p and dans_zone(zone, float(f.lon), float(f.lat)):
				l.append(id)
		_origine[cle] = l
	return _origine[cle]

# Or de commerce des douze derniers mois ; « sans_argent » retire les flottes de l'argent.
static func commerce(monde, p: String, sans_argent: bool) -> float:
	if not monde.etat.has("commerce"):
		return 0.0
	var or_an := float(Commerce.vue(monde, p).recettes_an)
	return maxf(0.0, or_an - Commerce.argent_an(monde, p)) if sans_argent else or_an

# Nations amérindiennes liées par un traité, quel qu'il soit.
static func traites(monde, p: String) -> int:
	var n := {}
	var t: Dictionary = monde.etat.get("nations", {}).get("traites", {})
	for k in t:
		var morceaux: PackedStringArray = str(k).split("|")
		if morceaux.size() == 2 and morceaux[1] == p and not (t[k] as Dictionary).is_empty():
			n[morceaux[0]] = true
	return n.size()

# Vaisseaux, galions et frégates à flot.
static func navires(monde, p: String) -> int:
	var k := 0
	for f in monde.etat.get("mer", {}).get("flottes", {}).values():
		if f.camp != p:
			continue
		for n in NAVIRES_DE_GUERRE:
			k += int(f.navires.get(n, 0))
	return k

# ---- Mois : buts atteints, capitale, relevé de l'année, paix de 1713 ----

static func mensuel(monde, d: int) -> void:
	var e := _e(monde)
	for p in puissances():
		var x := etat(monde, p)
		var ok: Dictionary = e.ok.get_or_add(p, {})
		for b in x.buts:
			if b.part >= 1.0 and not ok.has(b.id):
				ok[b.id] = d
				if d > 0 and jouee(monde, p):
					_avis(monde, p, TEXTES.atteint % [b.nom, x.score])
		# Cinq buts tenus avant la paix : la couronne d'un joueur peut conclure (une fois).
		var off: Dictionary = e.get_or_add("off", {})
		if x.faits == 5 and d > 0 and jouee(monde, p) and e.fin.is_empty() and not off.has(p) and _seul(monde):
			off[p] = d
			_avis(monde, p, TEXTES.offre)
	capitales(monde, d)
	if d > 0 and d % Temps.JOURS_PAR_AN == 0:
		releve(monde, d)
	if d >= FIN and e.fin.is_empty():
		finir(monde, d, "1713")

# Capitale d'une couronne jouée par un joueur : prise par une puissance en guerre avec
# elle, un an pour la reprendre ; sans plus aucune ville, la couronne est hors de combat.
static func capitales(monde, d: int) -> void:
	var e := _e(monde)
	for p in Couronne.ROYAUMES:
		if not jouee(monde, p) or e.out.has(p):
			continue
		var cap := str(Donnees.lire("puissances").puissances.get(p, {}).get("capitale", ""))
		if cap == "":
			continue
		var m := Carte.proprietaire(monde, cap)
		if m == p:
			if e.cap.has(p):
				e.cap.erase(p)
				_avis(monde, p, TEXTES.reprise % Carte.lieu(cap).nom)
		elif not e.cap.has(p) and Couronne.ROYAUMES.has(m) and Diplomatie.en_guerre_de(monde, m, p):
			e.cap[p] = d
			_avis(monde, p, TEXTES.chute % [Carte.lieu(cap).nom, Donnees.lire("puissances").puissances.get(m, {}).get("nom", m)])
		var plus := Carte.lieux_de(monde, p).filter(func(id): return int(Carte.lieu(id).get("taille", 0)) >= 1).is_empty()
		if plus or (e.cap.has(p) and d - int(e.cap[p]) >= Temps.JOURS_PAR_AN):
			var raison := "plus" if plus else "capitale"
			e.out[p] = {"jour": d, "raison": raison, "par": m}
			_avis(monde, p, TEXTES.hors % [Donnees.lire("puissances").puissances[p].nom, TEXTES[raison]])
			# Plus aucune couronne de joueur debout : la partie est jugée (en solo, comme l'ancien jeu).
			if e.fin.is_empty() and Couronne.ROYAUMES.keys().all(func(q): return not jouee(monde, q) or e.out.has(q)):
				finir(monde, d, raison, m)

# Un seul joueur tient une couronne : l'offre de triomphe est réservée au jeu seul (ancien jeu).
static func _seul(monde) -> bool:
	return Couronne.ROYAUMES.keys().filter(func(q): return jouee(monde, q)).size() <= 1

static func releve(monde, d: int) -> void:
	var e := _e(monde)
	var an := int(Temps.calendrier(d).annee)
	var s := {}
	for p in puissances():
		s[p] = score(monde, p)
	if not e.h.is_empty() and int(e.h[-1].an) == an:
		e.h[-1].s = s
		return
	e.h.append({"an": an, "s": s})
	while e.h.size() > 120:
		e.h.pop_front()

static func finir(monde, d: int, raison: String, par := "") -> void:
	var e := _e(monde)
	var s := {}
	for p in puissances():
		var sc := score(monde, p)
		s[p] = {"score": sc, "verdict": "defaite" if e.out.has(p) else Couronne.verdict(sc)}
	e.fin = {"jour": d, "raison": raison, "par": par, "s": s}
	releve(monde, d)
	if raison in ["1713", "triomphe"]:
		for p in puissances():
			if jouee(monde, p):
				_avis(monde, p, (TEXTES.fin if raison == "1713" else TEXTES.triomphe) % s[p].score)

static func _avis(monde, camp: String, texte: String) -> void:
	var a: Array = _e(monde).avis
	a.append({"jour": floor(Temps.jour(monde)), "camp": camp, "texte": texte})
	while a.size() > AVIS_MAX:
		a.pop_front()
