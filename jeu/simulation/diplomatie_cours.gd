extends RefCounted

# Cours d'Europe : traités (commerce, ports, neutralité, livraisons, don,
# subsides, crédit), embargos, ligues défensives, ambassades, souvenirs des
# cours, et propositions de l'ordinateur à une couronne jouée (paix, alliance,
# appel d'un allié). Partie du domaine « diplomatie » : l'état vit dans
# monde.etat.diplomatie.cours. Cahier : docs/regles/diplomatie.md (« Cours d'Europe »).
# Références : tests/references/cours.json (bloc 171), propositions des blocs 021 et 166,
# ambassade de couronnes120.cjs.
# État (nombres et textes seulement) :
#   traites    {"a|b": {a, b, mois, emprunt, commerce, ports, neutre, bien, lots, don, aide, pret, fin, reste, retards}}
#   embargos   {"a>b": jour}               a interdit les échanges avec b
#   memoire    {"a>b": [{nom, op, foi, jour, duree}]}   souvenirs de a envers b (12 au plus)
#   ligues     {b: [membres]}              ligue défensive contre b
#   offres     [{id, a, b, c, fin}]        traité proposé à une couronne jouée
#   delais     {"a|b": jour}               audience suivante pour un traité
#   defauts    {s: jour}                   crédit suspendu jusqu'à ce jour
#   temperament {s: −5..5}                 humeur de chaque cour, tirée une fois
#   ambassades {"a>b": jour de retour}
#   propositions [{id, de, a, k (paix|allie|appel), vs, ligue, fin}]  à une couronne jouée
#   attente_ia {"s|o": jour}               l'ordinateur ne repropose pas avant
#   numero     dernier numéro d'offre      dernier  dernier mois traité

const T = preload("res://simulation/diplomatie_textes.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Regles = preload("res://simulation/troupes_regles.gd")

# Profil de chaque cour (bloc 171) : nom, but, rival, goût du commerce (0 à 2), audace.
const PROFILS := {
	"esp": ["Impériale", "Préserver les liaisons de l'empire et ses réserves", "fra", 0, 14],
	"fra": ["Continentale", "Contenir la puissance espagnole en Flandre", "esp", 2, 19],
	"ang": ["Maritime", "Garder les ports ouverts et diversifier les fournisseurs", "esp", 1, 7],
	"hol": ["Marchande", "Défendre les débouchés de l'Escaut", "esp", 2, 4],
	"por": ["Coloniale", "Assurer les échanges avec les possessions atlantiques", "hol", 2, 3],
	"sue": ["Expansionniste", "Prendre l'avantage en Baltique", "dan", 1, 21],
	"dan": ["Défensive", "Surveiller les détroits et contenir la Suède", "sue", 0, 12],
}
const DUREES := [6, 12, 24, 60]
const PLAFONDS := {"don": 1000, "aide": 30, "pret": 500, "lots": 20, "bien": 2}
const BIENS := ["grain", "drap", "armes"]
const OFFRE := 30               # jours pour répondre à une offre
const AUDIENCE_REFUS := 30      # après un refus ou un retrait
const AUDIENCE_RUPTURE := 90    # après une dénonciation
const DEFAUT := 1800            # crédit suspendu cinq ans
const AMBASSADE_COUT := 60
const AMBASSADE_MOIS := 3
const LIGUE_MENACE := 45
const SOUVENIRS_GARDES := 12
const REPUTATION_REFUS_APPEL := 5
const RELANCE_IA := 120         # l'ordinateur ne repropose pas avant quatre mois
const IA_LIBRE := 3240          # 1er janvier 1616 : avant, l'histoire seule mène les couronnes

static func etat_de_depart() -> Dictionary:
	return {"traites": {}, "embargos": {}, "memoire": {}, "ligues": {}, "offres": [], "delais": {},
		"defauts": {}, "temperament": {}, "ambassades": {}, "propositions": [], "attente_ia": {},
		"numero": 0, "dernier": -1}

static func profil(s: String) -> Array:
	return PROFILS.get(s, ["Prudente", "Défendre ses frontières", "", 0, 10])

static func _rond(x: float) -> int:
	return int(floorf(x + 0.5))   # Math.round de l'ancien jeu

static func _entier(v) -> bool:
	return (v is int) or (v is float and v == floorf(v))

# ---------- règles pures (références : cours.json) ----------

static func base() -> Dictionary:
	return {"mois": 12, "emprunt": false, "commerce": true, "ports": false, "neutre": false,
		"bien": -1, "lots": 0, "don": 0, "aide": 0, "pret": 0}

# Clauses lisibles d'une proposition, ou null.
static func clauses(x):
	if not (x is Dictionary) or not _entier(x.get("mois")) or not int(x.mois) in DUREES:
		return null
	for k in ["commerce", "ports", "neutre", "emprunt"]:
		if not (x.get(k) is bool):
			return null
	for k in PLAFONDS:
		var v = x.get(k)
		if not _entier(v) or int(v) < (-1 if k == "bien" else 0) or int(v) > PLAFONDS[k]:
			return null
	if (int(x.bien) < 0) != (int(x.lots) == 0):
		return null
	if not (x.commerce or x.ports or x.neutre or int(x.lots) or int(x.don) or int(x.aide) or int(x.pret)):
		return null
	var c := {}
	for k in base():
		c[k] = int(x[k]) if base()[k] is int else x[k]
	return c

static func cout(c: Dictionary) -> int:
	return int(c.don) + (0 if c.emprunt else int(c.pret))

static func dette(c: Dictionary) -> int:
	return ceili(int(c.pret) * 11 / 10.0)

static func debiteur(t: Dictionary) -> String:
	return t.a if t.emprunt else t.b

static func preteur(t: Dictionary) -> String:
	return t.b if t.emprunt else t.a

# Pourquoi a ne peut pas proposer ces clauses à b ("" sinon).
# x : {a, b, c, jour, guerre, allie, union, embargo, traite, or {pays: n}, debiteurs [pays], defauts {pays: jour}}
static func impossible(x: Dictionary) -> String:
	var c = x.c
	if c == null:
		return T.TR_CLAUSES
	if x.guerre:
		return T.TR_GUERRE
	if x.embargo:
		return T.TR_EMBARGO
	if x.traite:
		return T.TR_DEJA
	var a: String = x.a
	var b: String = x.b
	var or_a: float = x.or.get(a, 0)
	if not or_a >= cout(c):
		return T.TR_TRESOR
	if c.neutre and (x.union or x.allie):
		return T.TR_NEUTRE_ALLIE
	if c.aide and or_a - cout(c) < c.aide * 3:
		return T.TR_SUBSIDES
	if c.emprunt and c.pret > x.or.get(b, 0):
		return T.TR_CAPITAL
	var qui: String = a if c.emprunt else b
	if c.pret and x.debiteurs.has(qui):
		return T.TR_EMPRUNT
	if c.pret and x.defauts.get(qui, -1) > x.jour:
		return T.TR_DEFAUT
	return ""

# Jugement par la cour b d'une proposition de a. x : entrée d'impossible() plus
# regard {opinion, confiance, exposition, rival} de b sur a, marche {stock, besoin} de b
# ou null, temperament de b. Rend {erreur, raisons} ou {score, raisons, ok, plus}.
static func evaluer(x: Dictionary) -> Dictionary:
	var erreur := impossible(x)
	if erreur != "":
		return {"erreur": erreur}
	var c: Dictionary = x.c
	var v: Dictionary = x.regard
	var p := profil(x.b)
	var m = x.get("marche")
	var tendu: bool = m != null and c.lots and float(m.stock[c.bien]) < float(m.besoin[c.bien])
	var L := [
		[T.TR_RELATIONS, _rond(v.opinion * 0.34 + (v.confiance - 50) * 0.5)],
		[T.TR_INTERET, ((18 if p[3] == 2 else 12) + _rond(v.exposition * 0.2)) if c.commerce else 0],
		[T.TR_PORTS, (4 if p[3] == 1 else -6) if c.ports else 0],
		[T.TR_LIBERTE, -_rond((24 if v.rival else 12) + c.mois * 0.27) if c.neutre else 0],
		[T.TR_LIVRAISONS, -_rond(c.lots * (4 if tendu else 2)) if c.lots else 0],
		[T.TR_DON, floori(c.don / 5.0) + mini(24, c.aide * 2)],
		[T.TR_RISQUE if c.emprunt else T.TR_CHARGE, -ceili(c.pret / (16.0 if c.emprunt else 22.0)) if c.pret else 0],
		[T.TR_DISPOSITION, int(x.get("temperament", 0))],
	].filter(func(r): return r[1] != 0)
	var score := 0
	for r in L:
		score += r[1]
	var or_b: float = x.or.get(x.b, 0)
	if c.pret and c.emprunt and (or_b - c.pret < 150 or v.confiance < 45 or c.pret > or_b * 0.4):
		return {"erreur": T.TR_CREDIT, "raisons": L}
	if c.pret and not c.emprunt and c.pret > or_b * 0.6:
		return {"erreur": T.TR_ENDETTEMENT, "raisons": L}
	if c.neutre and v.confiance < 24:
		return {"erreur": T.TR_PROMESSES, "raisons": L}
	var plus := -score * 5 if score < 0 else 0
	return {"score": score, "raisons": L, "ok": score >= 0, "plus": plus if plus <= 350 and plus + c.don <= 1000 else 0}

# Ce qu'un traité règle chaque mois : {aide, du} (subsides de a, remboursement du débiteur).
static func reglement(t: Dictionary) -> Dictionary:
	return {"aide": int(t.aide), "du": mini(int(t.reste), ceili(float(dette(t)) / int(t.mois)))}

# ---------- outils sur l'état ----------

static func cle(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func co(e: Dictionary) -> Dictionary:
	if not e.has("cours"):
		e["cours"] = etat_de_depart()
	return e.cours

static func traite(e: Dictionary, a: String, b: String):
	var t = co(e).traites.get(cle(a, b))
	return t if t != null and e.jour <= int(t.fin) else null

static func embargo(e: Dictionary, a: String, b: String) -> bool:
	return co(e).embargos.has(a + ">" + b)

static func ferme(e: Dictionary, a: String, b: String) -> bool:
	return embargo(e, a, b) or embargo(e, b, a)

static func neutre(e: Dictionary, a: String, b: String) -> bool:
	var t = traite(e, a, b)
	return t != null and t.neutre

static func souvenir(e: Dictionary, a: String, b: String, nom: String, op: float, foi: float, duree := 1800) -> void:
	var m: Dictionary = co(e).memoire
	var k := a + ">" + b
	var l: Array = m.get(k, [])
	l.push_front({"nom": nom, "op": op, "foi": foi, "jour": e.jour, "duree": duree})
	m[k] = l.slice(0, SOUVENIRS_GARDES)

# Souvenirs encore vifs de a envers b, au format de regard_cour (âge en jours).
static func souvenirs(e: Dictionary, a: String, b: String) -> Array:
	return co(e).memoire.get(a + ">" + b, []).filter(func(s): return e.jour < s.jour + s.duree) \
		.map(func(s): return {"nom": s.nom, "op": s.op, "foi": s.foi, "age": e.jour - s.jour, "duree": s.duree})

static func ligue_contre(e: Dictionary, b: String) -> Array:
	return co(e).ligues.get(b, [])

static func eligible(e: Dictionary, D, a: String, b: String) -> bool:
	return a != b and D.relation(e, a, b) == "paix" and not neutre(e, a, b) \
		and not e.unions.has(cle(a, b)) and not D.treve(e, a, b)

# Membres de la ligue contre a qui défendraient b (defendre du bloc 171).
static func defendre(e: Dictionary, D, a: String, b: String) -> Array:
	var l := ligue_contre(e, a)
	if not l.has(b):
		return []
	return l.filter(func(x): return x != b and eligible(e, D, x, a) and not D.en_guerre(e, x, b) \
		and D.ennemis(e, x).filter(func(y): return D.COURONNES.has(y)).is_empty())

static func _retirer(e: Dictionary, a: String, b: String) -> void:
	var l: Dictionary = co(e).ligues
	if l.has(b):
		l[b] = l[b].filter(func(x): return x != a)
		if l[b].is_empty():
			l.erase(b)

# ---------- monde : or, forces, regard ----------

static func _eco(monde):
	return monde.DOMAINES.get("economie") if monde.etat.has("economie") else null

static func or_de(monde, s: String) -> float:
	var x = _eco(monde)
	return float(x.caisse(monde, s)) if x else 0.0

# Verse au plus val de a vers b, dans la limite de sa caisse ; rend ce qui a passé.
static func transfert(monde, a: String, b: String, val: int) -> int:
	var x = _eco(monde)
	var q := mini(floori(maxf(0.0, or_de(monde, a))), val)
	if x == null or q <= 0 or not x.payer(monde, a, q):
		return 0
	x.encaisser(monde, b, q)
	return q

# Force d'une couronne (pwForce) : ses régiments au prix de leur type, au prorata
# des hommes présents, et 60 × (1 + taille) par ville tenue.
# Pendant mois() seulement, les forces sont calculées une fois (rien ne bouge alors).
static var _forces = null

static func force(monde, s: String) -> float:
	if _forces == null:
		return _force(monde, s)
	if not _forces.has(s):
		_forces[s] = _force(monde, s)
	return _forces[s]

static func _force(monde, s: String) -> float:
	var f := 0.0
	if monde.etat.has("troupes"):
		for id in Troupes.armees(monde):
			var a: Dictionary = Troupes.armee(monde, id)
			if a.camp != s:
				continue
			for u in a.regiments:
				var t := Regles.type_de(u.type)
				if not t.is_empty():
					f += float(u.hommes) / t.hommes * t.prix
	if monde.etat.has("carte"):
		for id in Carte.lieux_de(monde, s):
			var l := Carte.lieu(id)
			if l.get("origine", "lieux") == "lieux" and l.get("genre", "") != "n":
				f += 60.0 * (1 + int(l.get("taille", 0)))
	return maxf(1.0, f)   # sans troupes ni carte (essais) : forces égales

static func regard(monde, D, a: String, b: String) -> Dictionary:
	var e: Dictionary = monde.etat.diplomatie
	var t = traite(e, a, b)
	return D.regard_cour(a, b, {"relation": D.relation(e, a, b), "forces": {a: force(monde, a), b: force(monde, b)},
		"objectifs": monde.etat.get("ia", {}).get("obj", {}), "traite": "" if t == null else ("neutre" if t.neutre else "simple"),
		"ferme": ferme(e, a, b), "expansion": 0.0, "flux": co(e).get("flux", {}).get(a, {}),
		"besoins": _pays_du_marche(monde, a).get("besoin", []), "souvenirs": souvenirs(e, a, b)})

# Registre des marchés du dernier mois clos (couronne.marches), {} avant le premier.
static func _marches(monde) -> Dictionary:
	return monde.etat.get("couronne", {}).get("marches", {})

static func _pays_du_marche(monde, s: String) -> Dictionary:
	return _marches(monde).get("pays", {}).get(s, {})

# Flux entre pays (variations du bloc 171) : dixièmes de lots reçus de chaque pays,
# lissés (×0,67 par mois), lus une fois par registre des marchés.
static func _variations(monde) -> void:
	var c := co(monde.etat.diplomatie)
	var R := _marches(monde)
	if not R.has("jour") or int(c.get("flux_jour", -1)) == int(R.jour):
		return
	c["flux_jour"] = int(R.jour)
	var flux: Dictionary = c.get("flux", {})
	for a in flux.keys():
		for b in flux[a].keys():
			flux[a][b] = float(flux[a][b]) * 0.67
			if flux[a][b] < 0.05:
				flux[a].erase(b)
		if flux[a].is_empty():
			flux.erase(a)
	for l in R.get("liens", []):
		var a: String = R.get("villes", {}).get(l[1], {}).get("side", "")
		var b: String = R.get("villes", {}).get(l[0], {}).get("side", "")
		if a == "" or b == "" or a == b:
			continue
		if not flux.has(a):
			flux[a] = {}
		flux[a][b] = float(flux[a].get(b, 0.0)) + float(l[3])
	c["flux"] = flux

# Entrée d'impossible() et d'evaluer() pour a qui propose c à b.
static func contexte(monde, D, a: String, b: String, c) -> Dictionary:
	var e: Dictionary = monde.etat.diplomatie
	var deb := []
	for t in co(e).traites.values():
		if int(t.reste) > 0:
			deb.append(debiteur(t))
	var r := regard(monde, D, b, a)
	return {"a": a, "b": b, "c": c, "jour": e.jour, "guerre": D.en_guerre(e, a, b), "allie": D.relation(e, a, b) == "allie",
		"union": e.unions.has(cle(a, b)), "embargo": ferme(e, a, b), "traite": traite(e, a, b) != null,
		"or": {a: or_de(monde, a), b: or_de(monde, b)}, "debiteurs": deb, "defauts": co(e).defauts,
		"regard": r, "marche": _marche_de(monde, b), "temperament": co(e).temperament.get(b, 0)}

# Bien dont une couronne demande des livraisons (strategie du bloc 171) : le grain si
# ses réserves manquent, sinon la priorité de son profil. Joueur et ordinateur.
static func bien_a_demander(monde, s: String) -> int:
	var m = _marche_de(monde, s)
	return 0 if m == null or float(m.stock[0]) / maxf(1.0, float(m.besoin[0])) < 1 else int(profil(s)[3])

const LOTS_DEMANDES := 10   # dixièmes : un lot par mois quand le joueur demande des livraisons

static func _marche_de(monde, s: String):
	var m := _pays_du_marche(monde, s)
	return null if m.is_empty() else {"stock": m.stock, "besoin": m.besoin, "manque": m.get("manque", [0, 0, 0])}

# ---------- traités ----------

static func signer(monde, D, a: String, b: String, c: Dictionary) -> String:
	var e: Dictionary = monde.etat.diplomatie
	var raison := impossible(contexte(monde, D, a, b, c))
	if raison != "":
		return raison
	transfert(monde, a, b, cout(c))
	if c.emprunt:
		transfert(monde, b, a, c.pret)
	var k := cle(a, b)
	var t := c.duplicate()
	t.merge({"a": a, "b": b, "fin": floori(e.jour / 30.0) * 30 + c.mois * 30, "reste": dette(c), "retards": 0})
	co(e).traites[k] = t
	co(e).offres = co(e).offres.filter(func(x): return cle(x.a, x.b) != k)
	if c.neutre:
		_retirer(e, a, b)
		_retirer(e, b, a)
	souvenir(e, b, a, T.SV_DON if c.don else T.SV_RATIFIE, 4 + minf(14.0, c.don / 10.0), 4)
	if D.joue_par_un_joueur(e, a) or D.joue_par_un_joueur(e, b):
		D._noter(e, T.TR_SIGNE % [T.le(a), T.le(b), c.mois])
	return ""

# Fin d'un traité ; « faute » : par la faute de a (souvenir amer, défaut du débiteur).
# Le remboursement d'un débiteur fautif se fait au prochain pas (a_regler).
static func rompre(e: Dictionary, D, a: String, b: String, motif: String, faute := true) -> void:
	var k := cle(a, b)
	var t = co(e).traites.get(k)
	if t == null:
		return
	co(e).traites.erase(k)
	if faute:
		souvenir(e, b, a, motif, -30, -36, 3600)
		if int(t.reste) and a == debiteur(t):
			var r: Array = co(e).get("a_regler", [])
			r.append({"de": a, "a": b, "n": int(t.reste)})
			co(e)["a_regler"] = r
	if D.joue_par_un_joueur(e, a) or D.joue_par_un_joueur(e, b):
		D._noter(e, "%s : %s et %s" % [motif, T.le(a), T.le(b)])

# a propose c à b. Rend "" (offre faite ou traité signé) ou la raison du refus.
static func proposer(monde, D, a: String, b: String, c) -> String:
	var e: Dictionary = monde.etat.diplomatie
	var k := cle(a, b)
	var x := contexte(monde, D, a, b, c)
	var raison := impossible(x)
	if raison != "":
		return raison
	if co(e).delais.get(k, -1) > e.jour:
		return T.TR_AUDIENCE
	if co(e).offres.any(func(o): return cle(o.a, o.b) == k):
		return T.TR_OFFRE_EN_COURS
	if D.joue_par_un_joueur(e, b):
		co(e).numero += 1
		co(e).offres.append({"id": co(e).numero, "a": a, "b": b, "c": c, "fin": e.jour + OFFRE})
		return ""
	var j := evaluer(x)
	if j.has("erreur"):
		return j.erreur
	if not j.ok:
		return T.TR_REFUSE
	return signer(monde, D, a, b, c)

# Réponse de a à une offre de traité (accepter, refuser) ou retrait de la sienne.
static func repondre(monde, D, a: String, id: int, action: String) -> String:
	var e: Dictionary = monde.etat.diplomatie
	for o in co(e).offres:
		if int(o.id) != id or o.fin <= e.jour:
			continue
		if action == "retirer" and o.a != a or action != "retirer" and o.b != a:
			continue
		if action == "accepter":
			return signer(monde, D, o.a, o.b, o.c)
		co(e).offres.erase(o)
		co(e).delais[cle(o.a, o.b)] = e.jour + AUDIENCE_REFUS
		return ""
	return T.TR_OFFRE_ABSENTE

# a dénonce son traité avec b : un débiteur rembourse tout de suite le solde.
static func denoncer(monde, D, a: String, b: String) -> String:
	var e: Dictionary = monde.etat.diplomatie
	var t = traite(e, a, b)
	if t == null:
		return T.TR_AUCUN
	if int(t.reste) and a == debiteur(t):
		if or_de(monde, a) < int(t.reste):
			return T.TR_REMBOURSEMENT
		transfert(monde, a, b, int(t.reste))
		t.reste = 0
	rompre(e, D, a, b, T.TR_DENONCE)
	co(e).delais[cle(a, b)] = e.jour + AUDIENCE_RUPTURE
	return ""

static func decreter_embargo(e: Dictionary, D, a: String, b: String) -> String:
	if D.en_guerre(e, a, b) or e.unions.has(cle(a, b)) or traite(e, a, b) != null or embargo(e, a, b):
		return T.TR_EMBARGO_IMPOSSIBLE
	co(e).embargos[a + ">" + b] = e.jour + 1
	souvenir(e, b, a, T.SV_EMBARGO, -14, -9)
	co(e).offres = co(e).offres.filter(func(x): return cle(x.a, x.b) != cle(a, b))
	return ""

static func lever_embargo(e: Dictionary, a: String, b: String) -> String:
	if not embargo(e, a, b):
		return T.TR_PAS_EMBARGO
	co(e).embargos.erase(a + ">" + b)
	return ""

static func rejoindre(monde, D, a: String, b: String) -> String:
	var e: Dictionary = monde.etat.diplomatie
	if not eligible(e, D, a, b):
		return T.LG_IMPOSSIBLE
	if regard(monde, D, a, b).danger < LIGUE_MENACE:
		return T.LG_MENACE
	var l: Dictionary = co(e).ligues
	var m: Array = l.get(b, [])
	if m.has(a):
		return T.LG_DEJA
	m.append(a)
	l[b] = m
	if m.size() == 2:
		D._noter(e, T.LG_FORMEE % [T.le(b), ", ".join(m.map(func(x): return T.NOMS_COURTS.get(x, x)))])
	return ""

static func quitter(e: Dictionary, a: String, b: String) -> void:
	_retirer(e, a, b)

static func ambassade(monde, D, a: String, b: String) -> String:
	var e: Dictionary = monde.etat.diplomatie
	var k := a + ">" + b
	if D.en_guerre(e, a, b):
		return T.AM_GUERRE
	if co(e).ambassades.has(k):
		return T.AM_EN_COURS
	var x = _eco(monde)
	if x == null or not x.payer(monde, a, AMBASSADE_COUT):
		return T.AM_OR
	co(e).ambassades[k] = 30 * (floori(e.jour / 30.0) + AMBASSADE_MOIS)
	return ""

# ---------- changements de relation (appelé par diplomatie._changer) ----------

static func changement(e: Dictionary, D, a: String, b: String, v: String, avant: String, lie: bool) -> void:
	var k := cle(a, b)
	if v == "guerre":
		co(e).offres = co(e).offres.filter(func(x): return cle(x.a, x.b) != k)
		if traite(e, a, b) != null:
			rompre(e, D, a, b, T.TR_ROMPU_GUERRE, not lie)
		souvenir(e, b, a, T.SV_INTERVENTION if lie else T.SV_DECLARATION, -22, -15, 3600)
		if not lie:
			for x in D.COURONNES:
				if x != a and x != b and not D.en_guerre(e, x, b):
					souvenir(e, x, a, T.SV_OFFENSIVE % T.le(b), -6, -5)
	elif v == "allie":
		_retirer(e, a, b)
		_retirer(e, b, a)
		souvenir(e, a, b, T.SV_ALLIANCE, 7, 8)
		souvenir(e, b, a, T.SV_ALLIANCE, 7, 8)
	elif avant == "allie":
		souvenir(e, b, a, T.SV_RUPTURE, -22, -20, 3600)
	elif avant == "guerre":
		souvenir(e, a, b, T.SV_PAIX, 5, 3)
		souvenir(e, b, a, T.SV_PAIX, 5, 3)
	co(e).propositions = co(e).propositions.filter(func(p): return p.k == "appel" or cle(p.de, p.a) != k)

# ---------- propositions de l'ordinateur à une couronne jouée ----------

static func proposer_au_joueur(e: Dictionary, de: String, a: String, k: String, vs := "", ligue := false, termes := {}) -> void:
	var l: Array = co(e).propositions.filter(func(p): return not (p.a == a and p.k == k and p.get("vs", "") == vs \
		and (k == "appel" or p.de == de)))
	co(e).numero += 1
	l.append({"id": co(e).numero, "de": de, "a": a, "k": k, "vs": vs, "ligue": ligue, "termes": termes, "fin": e.jour + OFFRE})
	co(e).propositions = l

static func propositions_pour(e: Dictionary, a: String) -> Array:
	return co(e).propositions.filter(func(p): return p.a == a and p.fin > e.jour)

# Réponse de a à la proposition id : "" ou la raison du refus.
static func repondre_proposition(monde, D, a: String, id: int, oui: bool) -> String:
	var e: Dictionary = monde.etat.diplomatie
	var p = null
	for x in propositions_pour(e, a):
		if int(x.id) == id:
			p = x
	if p == null:
		return T.TR_OFFRE_ABSENTE
	co(e).propositions.erase(p)
	var de: String = p.de
	match p.k:
		"paix":
			if oui and D.en_guerre(e, de, a):
				D.signer_paix(monde, de, a, p.get("termes", {}))
		"allie":
			if oui and D.relation(e, de, a) == "paix" and not neutre(e, de, a):
				D.allier(e, de, a)
		"appel":
			var vs: String = p.vs
			if oui:
				var lie: bool = D.relation(e, a, de) == "allie" or (p.ligue and defendre(e, D, vs, de).has(a))
				if lie and not neutre(e, a, vs) and D.en_guerre(e, de, vs) and not D.en_guerre(e, a, vs) \
						and not e.unions.has(cle(a, vs)):
					D.declarer(e, a, vs, T.SECOURIR % T.le(de), false, cle(de, vs))
					souvenir(e, de, a, T.SV_SECOURS, 20, 20, 3600)
					return ""
				return T.AP_IMPOSSIBLE
			if p.ligue:
				_retirer(e, a, vs)
			souvenir(e, de, a, T.SV_SECOURS_REFUSE, -22, -30, 3600)
			D.rompre(e, a, de)
			e.reputation[a] = maxi(0, int(e.reputation.get(a, D.REPUTATION)) - REPUTATION_REFUS_APPEL)
	return ""

# ---------- mois ----------

# Un mois clos : offres échues, souvenirs effacés, ligues, règlements des
# traités, retours d'ambassade, puis les cours de l'ordinateur agissent.
static func mois(monde, D) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var c := co(e)
	var d: int = e.jour
	if c.dernier >= d:
		return
	c.dernier = d
	_forces = {}
	var P: Array = D.COURONNES.filter(func(s): return not monde.etat.has("carte") or Carte.tient_un_lieu(monde, s))
	c.offres = c.offres.filter(func(x): return x.fin > d and not D.en_guerre(e, x.a, x.b))
	c.propositions = c.propositions.filter(func(x): return x.fin > d)
	for k in c.memoire.keys():
		c.memoire[k] = c.memoire[k].filter(func(s): return d < s.jour + s.duree)
		if c.memoire[k].is_empty():
			c.memoire.erase(k)
	for k in c.ligues.keys():
		c.ligues[k] = c.ligues[k].filter(func(s): return P.has(s) and not neutre(e, s, k) and D.relation(e, s, k) != "allie")
		if c.ligues[k].is_empty() or not P.has(k):
			c.ligues.erase(k)
	_variations(monde)
	_reglements(monde, D, d)
	for k in c.ambassades.keys():
		if d < int(c.ambassades[k]):
			continue
		c.ambassades.erase(k)
		var p: PackedStringArray = k.split(">")
		if not D.en_guerre(e, p[0], p[1]):
			souvenir(e, p[1], p[0], T.SV_AMBASSADE, 12, 8, 1080)
			D._noter(e, T.AM_RETOUR % T.le(p[1]))
		else:
			D._noter(e, T.AM_INTERROMPUE)
	for s in D.COURONNES:
		if not c.temperament.has(s):
			c.temperament[s] = monde.hasard.entier(-5, 5)
	for s in P:
		if not D.joue_par_un_joueur(e, s):
			_strategie(monde, D, s, d, P)
			_ordinateur(monde, D, s, d)
	_forces = null

# Remboursements dus par un débiteur fautif, puis règlement de chaque traité.
static func regler_dettes(monde) -> void:
	var c := co(monde.etat.diplomatie)
	if not c.has("a_regler"):   # le plus souvent : rien à régler (appelé à chaque pas)
		return
	for r in c.get("a_regler", []):
		if transfert(monde, r.de, r.a, int(r.n)) < int(r.n):
			c.defauts[r.de] = int(monde.etat.diplomatie.jour) + DEFAUT
	c.erase("a_regler")

static func _reglements(monde, D, d: int) -> void:
	var e: Dictionary = monde.etat.diplomatie
	for k in co(e).traites.keys():
		var t: Dictionary = co(e).traites[k]
		if d > int(t.fin) or D.en_guerre(e, t.a, t.b):
			rompre(e, D, t.a, t.b, T.TR_TERMINE, false)
			continue
		var r := reglement(t)
		var sub := transfert(monde, t.a, t.b, r.aide)
		var pay := transfert(monde, debiteur(t), preteur(t), r.du)
		t.reste = int(t.reste) - pay
		if sub < r.aide:
			rompre(e, D, t.a, t.b, T.TR_SUBSIDES_IMPAYES)
			continue
		if pay < r.du:
			t.retards = int(t.retards) + 1
		if int(t.retards) >= 3 or (d == int(t.fin) and int(t.reste)):
			rompre(e, D, debiteur(t), preteur(t), T.TR_DEFAUT_PAIEMENT)
			continue
		if d == int(t.fin):
			souvenir(e, t.a, t.b, T.SV_TERME, 9, 10, 3600)
			souvenir(e, t.b, t.a, T.SV_TERME, 9, 10, 3600)
			rompre(e, D, t.a, t.b, T.TR_ECHEANCE, false)

# Ligues, embargos et audiences d'une cour de l'ordinateur (strategie du bloc 171).
# Dépendance et exposition viennent des flux des marchés ; une pénurie fait demander
# des livraisons au pays qui a du surplus.
static func _strategie(monde, D, a: String, d: int, P: Array) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var cotes := {}
	for b in P:
		if b != a:
			cotes[b] = regard(monde, D, a, b)
	for b in cotes:
		var v: Dictionary = cotes[b]
		if v.danger >= 55 and v.confiance < 70 and eligible(e, D, a, b):
			rejoindre(monde, D, a, b)
		if not D.en_guerre(e, a, b) and (v.danger < 35 or not eligible(e, D, a, b)):
			_retirer(e, a, b)
		if traite(e, a, b) == null and not D.en_guerre(e, a, b) and v.danger > 70 and v.opinion < -30 \
				and v.exposition < 20 and not embargo(e, a, b):
			decreter_embargo(e, D, a, b)
		if embargo(e, a, b) and v.danger < 45:
			lever_embargo(e, a, b)
	if d % 90 != 0:
		return
	var p := profil(a)
	var charge := func(s): return co(e).traites.values().filter(func(t): return t.a == s or t.b == s).size()
	var plafond := func(s): return 3 if profil(s)[3] == 2 else 2
	if charge.call(a) >= plafond.call(a):
		return
	var candidats := []
	var Ma = _marche_de(monde, a)
	var g := bien_a_demander(monde, a)
	for b in cotes:
		var v: Dictionary = cotes[b]
		var humain: bool = D.joue_par_un_joueur(e, b)
		if not humain and charge.call(b) >= plafond.call(b):
			continue
		if traite(e, a, b) != null or D.en_guerre(e, a, b) or ferme(e, a, b) or v.opinion < -22 \
				or co(e).delais.get(cle(a, b), -1) > d:
			continue
		if humain and (co(e).offres.any(func(x): return x.b == b) or co(e).delais.get("cour" + b, -1) > d):
			continue
		var rival: String = p[2]
		var secours: bool = rival != "" and b != rival and D.en_guerre(e, b, rival) and not D.en_guerre(e, a, rival) \
			and or_de(monde, a) > 500
		var Mb = _marche_de(monde, b)
		if Mb == null and not _marches(monde).is_empty():
			continue
		var dispo: float = 0.0 if Mb == null else float(Mb.stock[g]) / maxf(1.0, float(Mb.besoin[g]))
		var penurie: bool = Ma != null and (int(Ma.manque[g]) > 0 or float(Ma.stock[g]) < float(Ma.besoin[g]) * 0.8)
		var c := base()
		if secours:
			c.aide = 4
		if penurie and dispo > 1:
			c.bien = g
			c.lots = 2
		if p[3] == 1 and v.confiance > 48:
			c.ports = true
		if not secours and not c.lots and v.dependance < 12 and not c.ports:
			continue
		if not secours and not penurie:
			c.mois = 24
		if not secours and not c.lots and v.exposition < 2 and v.opinion < 5:
			continue
		var note: int = v.opinion + (75 if secours else 0) + (35 if c.lots else 0) + mini(25, v.exposition) \
			+ (20 if c.lots and not v.dependance else 0)
		candidats.append({"note": note, "b": b, "c": c})
	candidats.sort_custom(func(x, y): return x.note > y.note)
	for x in candidats:
		if proposer(monde, D, a, x.b, x.c) == "":
			if D.joue_par_un_joueur(e, x.b):
				co(e).delais["cour" + x.b] = d + 180
			break

# Paix quand la guerre tourne mal, alliance contre un ennemi commun (aiPowers,
# bloc 021). Vers une couronne jouée : une proposition. Entre ordinateurs :
# seulement après 1615, l'histoire menant seule les couronnes avant.
static func _ordinateur(monde, D, s: String, d: int) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var fs := force(monde, s)
	var ennemis: Array = D.ennemis(e, s).filter(func(x): return D.COURONNES.has(x))
	for o in D.COURONNES:
		if o == s:
			continue
		var humain: bool = D.joue_par_un_joueur(e, o)
		if not humain and d < IA_LIBRE:
			continue
		var r: String = D.relation(e, s, o)
		var depuis: int = d - int(e.depuis.get(cle(s, o), -100000))
		var fo := force(monde, o)
		var k := ""
		if r == "guerre" and depuis >= 180 and (fs < fo * 0.6 or ennemis.size() > 2 and monde.hasard.reel() < 0.3):
			k = "paix"
		elif r == "paix" and depuis >= 180 and not neutre(e, s, o) and ennemis.any(func(x): return x != o and D.en_guerre(e, o, x)) \
				and monde.hasard.reel() < 0.1:
			k = "allie"
		if k == "":
			continue
		if humain:
			var ck := cle(s, o)
			if co(e).attente_ia.get(ck, -1) > d or co(e).propositions.any(func(p): return p.de == s and p.a == o):
				continue
			co(e).attente_ia[ck] = d + RELANCE_IA
			proposer_au_joueur(e, s, o, k)
			return
		if k == "paix" and (fo < fs * 1.3 or D.ennemis(e, o).size() > 1 and fo < fs * 2):
			D.faire_paix(e, s, o)
			return
		if k == "allie" and depuis >= 60:
			D.allier(e, s, o)
			return
