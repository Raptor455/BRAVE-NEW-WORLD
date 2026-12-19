extends RefCounted

# Domaine « ia » : le cerveau des couronnes de l'ordinateur (bloc 161 de
# l'ancien jeu) et les missions confiées aux généraux (ia_missions.gd).
# Règles pures : chaque fonction lit une « vue » du monde et rend une décision.
# Elle n'écrit jamais l'état des autres domaines : l'IA agit en envoyant les
# mêmes commandes que le joueur (branchement au temps 2).
# Cahier : docs/regles/ia.md. Références : tests/references/ia.json.
#
# vue = {jour, difficulte, humains: [p], puissances: [p],
#        villes: [{id, x, y, taille, maitre, port}], capitales: {p: id},
#        relations: {"a|b": "guerre" | "allie"}, depuis: {"a|b": jours},
#        treves: {"a|b": jour de fin}, forces: {p: n},
#        armees: [{id, puissance, x, y, force, campagne, morte}],
#        or: {p: n}, crises: {p: n}}

const REVENDICATIONS := "res://donnees/ia/revendications.json"
# Contre le joueur : délai avant toute guerre (jours), part de ses villes et
# nombre de villes qu'une guerre peut viser, selon la difficulté.
const DIFFICULTE := {
	"facile": {"g": 1440, "q": 0.1, "m": 2},
	"normal": {"g": 720, "q": 0.2, "m": 4},
	"difficile": {"g": 360, "q": 0.3, "m": 6},
}
const ENTRE_ORDINATEURS := {"q": 0.25, "m": 4}
const TREVE := 1800      # jours de trêve après une paix
const AVIS := 90         # jours entre la revendication et la guerre
const CIRCONSTANCE := 0.04   # chance mensuelle d'une revendication de circonstance
const JOURNAL_MAX := 300

const Missions = preload("res://simulation/missions.gd")

static func preparer(monde) -> void:
	# obj : objectif de chaque puissance ; g : buts de chaque guerre (clé "a|b") ;
	# tr : fin des trêves ; j : villes prises [jour, ville, de, à] ;
	# missions : mission de chaque armée confiée à un général.
	monde.etat["ia"] = {"obj": {}, "g": {}, "tr": {}, "j": [], "missions": {}}

# Les missions confiées aux généraux jouent au relevé quotidien (missions.gd).
# Le reste de l'IA des couronnes sera branché au temps 2.
static func pas(monde) -> void:
	if monde.DOMAINES["temps"].nouveau_jour(monde):
		monde.DOMAINES["ia"].Missions.jour(monde)

static var _table = null

# Table lue une fois ; une table illisible est signalée, jamais ignorée en silence.
static func revendications() -> Dictionary:
	if _table == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string(REVENDICATIONS))
		if not (d is Dictionary and d.get("revendications") is Dictionary):
			push_error("IA : %s illisible" % REVENDICATIONS)
			return {}
		_table = d.revendications
		_table.make_read_only()
	return _table

# ---- Outils de lecture de la vue ----
# La vue doit lister toutes les relations autres que la paix : une paire absente
# vaut la paix (l'ancien jeu la tenait pour une guerre, voir le cahier).

static func cle(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func relation(vue: Dictionary, a: String, b: String) -> String:
	return vue.get("relations", {}).get(cle(a, b), "paix")

static func en_guerre(vue: Dictionary, a: String, b: String) -> bool:
	return relation(vue, a, b) == "guerre"

static func humain(vue: Dictionary, p: String) -> bool:
	return p in vue.get("humains", [])

static func villes_de(vue: Dictionary, p: String) -> Array:
	return vue.villes.filter(func(v): return v.get("maitre", "") == p)

static func tient(vue: Dictionary, p: String, id: String) -> bool:
	for v in vue.villes:
		if v.id == id:
			return v.get("maitre", "") == p
	return false

static func _ville(vue: Dictionary, id: String):
	for v in vue.villes:
		if v.id == id:
			return v
	return null

static func _distance(a: Dictionary, b: Dictionary) -> float:
	var dx := float(a.x) - float(b.x)
	var dy := float(a.y) - float(b.y)
	return sqrt(dx * dx + dy * dy)

static func _difficulte(vue: Dictionary) -> Dictionary:
	return DIFFICULTE.get(vue.get("difficulte", "normal"), DIFFICULTE.normal)

# ---- Buts de guerre ----

# Nombre de villes de o qu'une guerre peut viser.
static func nb_villes_visees(nb_villes: int, contre_joueur: bool, difficulte: String) -> int:
	var d: Dictionary = DIFFICULTE.get(difficulte, DIFFICULTE.normal) if contre_joueur else ENTRE_ORDINATEURS
	return maxi(1, mini(int(d.m), int(floor(nb_villes * float(d.q) + 0.5))))

static func _nb(vue: Dictionary, o: String) -> int:
	return nb_villes_visees(villes_de(vue, o).size(), humain(vue, o), vue.get("difficulte", "normal"))

# Les k villes de o (hors capitale) les plus proches des terres de s, à moins de km.
# Une grande ville compte comme plus proche (15 par point de taille).
static func frontiere(vue: Dictionary, s: String, o: String, k: int, km: float) -> Array:
	var miennes := villes_de(vue, s)
	if miennes.is_empty() or k < 1:
		return []
	var capitale: String = vue.get("capitales", {}).get(o, "")
	var liste := []
	var rang := 0
	for n in villes_de(vue, o):
		rang += 1
		if n.id == capitale:
			continue
		var d := 1e9
		for m in miennes:
			d = minf(d, _distance(m, n))
		if d <= km:
			liste.append([d - float(n.taille) * 15.0, rang, n.id])
	liste.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	return liste.slice(0, k).map(func(x): return x[2])

# Buts de s dans une guerre contre o : son objectif s'il vise o, sinon les villes frontière.
static func buts(vue: Dictionary, s: String, o: String, objectif, maxi_ := 0) -> Array:
	var k := mini(maxi_ if maxi_ > 0 else 9, _nb(vue, o))
	var liste := []
	if objectif is Dictionary and objectif.f == o:
		liste = objectif.c.filter(func(id): return tient(vue, o, id))
	if liste.is_empty():
		liste = frontiere(vue, s, o, mini(k, 2), 600.0)
	return liste.slice(0, k)

# ---- Préparer la guerre ----

static func _force(vue: Dictionary, p: String, centre: Dictionary, rayon: float, campagne_seule: bool) -> float:
	var total := 0.0
	for a in vue.get("armees", []):
		if a.puissance == p and not a.get("morte", false) and (a.get("campagne", true) or not campagne_seule) \
				and _distance(a, centre) < rayon:
			total += float(a.force)
	return total

# Les armées de s suffisent-elles pour son objectif ? acces = {k: terre|mer|chantier,
# armee: id de sa plus forte armée de campagne} ou null.
static func pret(vue: Dictionary, s: String, objectif: Dictionary, acces) -> bool:
	var f: String = objectif.f
	var cibles := []
	for id in objectif.c:
		if tient(vue, f, id):
			cibles.append(_ville(vue, id))
	if cibles.is_empty() or not acces is Dictionary or acces.k == "chantier":
		return false
	var garde := 1e9
	for n in cibles:
		if acces.k == "mer" and not n.get("port", false):
			continue
		garde = minf(garde, _force(vue, f, n, 6.0, false))
	var n0: Dictionary = cibles[0]
	var camp := _force(vue, f, n0, 500.0, true)
	var top := 0.0
	for a in vue.get("armees", []):
		if a.id == acces.armee:
			top = float(a.force)
	var miennes := _force(vue, s, n0, 1500.0, true)
	return top >= garde * 1.25 and maxf(miennes, top) >= (garde + camp * 0.5) * 1.1

static func paix_possible(vue: Dictionary, s: String, o: String) -> bool:
	var k := cle(s, o)
	return relation(vue, s, o) == "paix" and not float(vue.get("treves", {}).get(k, 0)) > float(vue.jour) \
		and float(vue.get("depuis", {}).get(k, 0)) >= 360.0

static func delai(vue: Dictionary, o: String) -> int:
	return int(_difficulte(vue).g) if humain(vue, o) else 360

# L'objectif de s : garder le sien, sinon une revendication historique ouverte,
# sinon (rarement) une revendication de circonstance. tirages : nombres de [0, 1)
# tirés par le hasard de la partie, consommés dans l'ordre.
static func objectif(vue: Dictionary, s: String, actuel, tirages: Array, table: Dictionary):
	var jour := int(vue.jour)
	var o = actuel
	if o is Dictionary:
		var reste: Array = o.c.filter(func(id): return tient(vue, o.f, id))
		var perime: bool = o.get("k", "") == "circ" and (jour - int(o.d) > 1800 or int(o.get("na", 0)) >= 24)
		if reste.is_empty() or not o.f in vue.puissances or (perime and not en_guerre(vue, s, o.f)):
			o = null
	if o is Dictionary:
		return o
	var annee := 1607 + int(floor(jour / 360.0))
	for r in table.get(s, []):
		if annee < int(r.an) or not r.f in vue.puissances or relation(vue, s, r.f) == "allie":
			continue
		var c: Array = r.c.filter(func(id): return tient(vue, r.f, id))
		if not c.is_empty():
			return {"f": r.f, "c": c, "d": jour, "k": "hist", "n": r.n}
	if jour < 360 or tirages.is_empty() or float(tirages.pop_front()) >= CIRCONSTANCE:
		return null
	var fs := float(vue.forces.get(s, 0))
	var choix := []
	for p in vue.puissances:
		if p == s or not paix_possible(vue, s, p) or jour < delai(vue, p) or fs < float(vue.forces.get(p, 0)) * 1.4:
			continue
		var c := frontiere(vue, s, p, mini(2, _nb(vue, p)), 350.0)
		if not c.is_empty():
			choix.append({"f": p, "c": c, "d": jour, "k": "circ"})
	if choix.is_empty() or tirages.is_empty():
		return null
	return choix[int(floor(float(tirages.pop_front()) * choix.size()))]

# Chaque mois : un objectif de circonstance sans accès (ni par terre, ni par mer)
# vieillit d'un mois ; il tombe après 24 mois (voir objectif()).
static func compter_acces(obj: Dictionary, acces) -> void:
	obj.na = 0 if acces is Dictionary and acces.k != "chantier" else int(obj.get("na", 0)) + 1

# Une guerre qui commence : a attaque b. Ses buts, ceux du défenseur (deux villes
# au plus), les prises (pr : ville -> premier maître), le jour de la dernière prise
# (dp) et la prochaine offre de paix possible (off).
static func guerre_nouvelle(vue: Dictionary, a: String, b: String, objectifs: Dictionary) -> Dictionary:
	return {"a": a, "b": b, "d0": int(vue.jour), "ba": buts(vue, a, b, objectifs.get(a)),
		"bb": buts(vue, b, a, objectifs.get(b), 2), "pr": {}, "dp": int(vue.jour), "off": 0}

# Une guerre trouvée sans buts (déclarée par un autre domaine) : le plus fort attaque.
static func attaquant(vue: Dictionary, a: String, b: String) -> String:
	return a if float(vue.forces.get(a, 0)) >= float(vue.forces.get(b, 0)) else b

# Une armée de p peut-elle assiéger la ville id tenue par l'adversaire de la guerre g ?
# Seulement ses buts et les villes qu'on lui a prises.
static func cible_permise(g: Dictionary, p: String, id: String) -> bool:
	return id in (g.ba if p == g.a else g.bb) or g.pr.get(id, "") == p

# s déclare-t-elle la guerre ce mois-ci ? pret vient de pret(), prudent et chance
# de la diplomatie (cours des couronnes), tirage du hasard de la partie.
static func declarer(vue: Dictionary, s: String, obj: Dictionary, pret_: bool, prudent: bool,
		chance: float, tirage: float) -> bool:
	var o: String = obj.f
	if villes_de(vue, s).is_empty():
		return false
	for p in vue.puissances:
		if p != s and en_guerre(vue, s, p):
			return false
	if not paix_possible(vue, s, o) or int(vue.jour) - int(obj.d) < AVIS or int(vue.jour) < delai(vue, o):
		return false
	for p in vue.puissances:
		if p != s and en_guerre(vue, p, o):
			return false  # pas de curée : une puissance déjà en guerre n'est pas attaquée
	return not prudent and pret_ and tirage <= chance

# ---- Paix ----

static func _perdu(vue: Dictionary, g: Dictionary, p: String, autre: String) -> bool:
	for id in g.pr:
		if g.pr[id] == p and tient(vue, autre, id):
			return true
	return false

static func _tout_pris(vue: Dictionary, liste: Array, adversaire: String) -> bool:
	return not liste.is_empty() and liste.all(func(id): return not tient(vue, adversaire, id))

static func _calme(g: Dictionary) -> int:
	var dp := int(g.get("dp", 0))
	return dp if dp != 0 else int(g.d0)

# Revue mensuelle d'une guerre g = {a, b, d0, ba, bb, pr, dp, off}.
# issue : "treve" (la guerre est finie), "paix" (entre ordinateurs, à signer),
# "offre" (paix proposée au joueur pour 30 jours) ou "". off : prochaine offre possible.
static func revue_guerre(vue: Dictionary, g: Dictionary) -> Dictionary:
	var jour := int(vue.jour)
	var off := int(g.get("off", 0))
	var a: String = g.a
	var b: String = g.b
	if not en_guerre(vue, a, b):
		return {"issue": "treve", "off": off}
	var duree := jour - int(g.d0)
	var calme := jour - _calme(g)
	var crise := false
	for p in [a, b]:
		if not humain(vue, p) and vue.get("or", {}).has(p) and float(vue.or[p]) < 30.0 \
				and int(vue.get("crises", {}).get(p, 0)) > 0:
			crise = true
	var fin: bool = (duree >= 360 and crise) \
		or (_tout_pris(vue, g.ba, b) and not _perdu(vue, g, a, b) and duree >= 60 and calme >= 30) \
		or (duree >= 720 and calme >= 360) or duree >= 1800 \
		or (g.ba.is_empty() and duree >= 360 and calme >= 180)
	if not fin or (humain(vue, a) and humain(vue, b)):
		return {"issue": "", "off": off}
	if not humain(vue, a) and not humain(vue, b):
		return {"issue": "paix", "off": off}
	if jour < off:
		return {"issue": "", "off": off}
	return {"issue": "offre", "off": jour + 120}

# L'ordinateur s accepte-t-il la paix proposée par de ? Oui s'il a ce qu'il voulait,
# ou si la guerre s'enlise (un an de guerre, six mois sans prise).
static func paix_acceptee(vue: Dictionary, g: Dictionary, s: String, de: String) -> bool:
	var jour := int(vue.jour)
	return _tout_pris(vue, g.ba if s == g.a else g.bb, de) \
		or (jour - int(g.d0) >= 360 and jour - _calme(g) >= 180)

# Relevé des prises (tous les cinq jours) : ancien = {ville: maître au relevé
# précédent}. Met à jour le journal [jour, ville, de, à] et les prises de chaque guerre.
static func suivre(vue: Dictionary, ancien: Dictionary, guerres: Dictionary, journal: Array) -> void:
	for v in vue.villes:
		var de: String = ancien.get(v.id, "")
		var a: String = v.get("maitre", "")
		if de == "" or a == "" or de == a or not de in vue.puissances or not a in vue.puissances:
			continue
		journal.append([int(vue.jour), v.id, de, a])
		if journal.size() > JOURNAL_MAX:
			journal.pop_front()
		var g = guerres.get(cle(de, a))
		if g is Dictionary:
			if g.pr.get(v.id, "") == a:
				g.pr.erase(v.id)
			elif g.pr.get(v.id, "") == "":
				g.pr[v.id] = de
			g.dp = int(vue.jour)
