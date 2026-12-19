extends RefCounted

# Domaine « diplomatie » : relations entre couronnes (paix, alliance, trêve,
# guerre), motifs et déclarations, paix négociée, guerres historiques de 1607
# à 1615 et faveur de chaque compagnie auprès de chaque royaume.
# Cahier : docs/regles/diplomatie.md. Références : tests/references/diplomatie.json
# (blocs 166 et 171 de l'ancien jeu).
# État dans monde.etat["diplomatie"], seulement des nombres et des textes :
#   relations   {"a|b": "allie" | "guerre"}   (absente : paix)
#   depuis      {"a|b": jour du dernier changement}
#   treves      {"a|b": jour de fin}           noms_treves {"a|b": nom}
#   unions      {"a|b": {chef, fin, nom}}      même roi : guerres et paix communes
#   guerres     {"a|b": {par, motif, debut, liee, theatre}}
#   mefiance    {couronne: jour}               pas d'alliance avant ce jour
#   motifs      [{s, o, texte, fin}]           motifs datés (Restauration…)
#   reputation  {couronne: 0 à 100}
#   maitres     {couronne: joueur}             absente : l'ordinateur (« ia »)
#   delais      {"a|b": jour}                  une démarche par mois
#   faveur      {compagnie: {couronne: {n, j}}}
#   traites     [[jour, texte]]                les 12 derniers
#   reponses    {couronne: texte}              dernière réponse reçue à une démarche
#   joues       {id d'événement: jour}         événements historiques passés
#   cours       traités, embargos, ligues, ambassades, souvenirs, propositions (diplomatie_cours.gd)
#   jour        dernier jour traité (0 au départ, le 1er mars 1607)

const Donnees = preload("res://simulation/donnees.gd")
const Temps = preload("res://simulation/temps.gd")
const T = preload("res://simulation/diplomatie_textes.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")

const COURONNES := ["fra", "esp", "ang", "hol", "por", "sue", "dan"]
const IA := "ia"
const TREVE := 1800              # trêve qui suit toute paix (5 ans, IA_TREVE)
const INDEMNITE_MAX := 1000       # table des termes du bloc 166 : de −1 000 à 1 000
const DELAI := 30                # une démarche par mois entre deux couronnes
const REPUTATION := 50
const ANCIENNETE_ALLIANCE := 90
const ANCIENNETE_ENNEMI_COMMUN := 60
const TRAITES_GARDES := 12
const DEPUIS_TOUJOURS := 100000   # jours : relation inchangée depuis le départ
const RESTAURATION_MOTIF := 3600
# Rival désigné par le profil de chaque cour (bloc 171).
const RIVAUX := {"esp": "fra", "fra": "esp", "ang": "esp", "hol": "esp", "por": "hol", "sue": "dan", "dan": "sue"}
# Faveur d'une compagnie : bornes, érosion d'un point par an sans service.
const FAVEUR_MIN := -10
const FAVEUR_MAX := 10
const FAVEUR_EROSION := 360
const FAVEUR_ACTION := 1
const FAVEUR_CONTRE := -2

# ---------- contrat du domaine ----------

static func preparer(monde) -> void:
	monde.etat["diplomatie"] = etat_de_depart()

# Chaque jour entier franchi par le domaine « temps » (qui joue avant) passe
# par quotidien() : guerres historiques, fin des trêves et de l'union, faveur.
static func pas(monde) -> void:
	var e: Dictionary = monde.etat["diplomatie"]
	var j := floori(Temps.jour(monde))
	e.jour = int(e.jour)
	Cours.co(e)
	Cours.regler_dettes(monde)
	while e.jour < j:
		quotidien(e, e.jour + 1)
		if e.jour % 30 == 0:
			Cours.mois(monde, _moi())
			Cours.regler_dettes(monde)

static func _moi() -> Script:
	return load("res://simulation/diplomatie.gd")

# Refuse une sauvegarde dont l'état de la diplomatie est incomplet.
static func verifier_donnees(monde) -> String:
	var e = monde.etat.get("diplomatie")
	if not (e is Dictionary and (e.get("jour") is int or e.get("jour") is float)):
		return "Sauvegarde sans diplomatie lisible"
	for k in etat_de_depart():
		if not e.has(k) and k != "cours":   # absente des parties d'avant les traités : refaite au pas
			return "Sauvegarde sans diplomatie lisible (%s)" % k
	return ""

# ---------- lecture par les autres domaines et par l'affichage ----------

static func relation_de(monde, a: String, b: String) -> String:
	return relation(monde.etat["diplomatie"], a, b)

# Une compagnie libre en service partage les guerres de son employeur (rapports, bloc 186).
static func en_guerre_de(monde, a: String, b: String) -> bool:
	if a.begins_with("bande") or b.begins_with("bande"):
		var L = monde.DOMAINES["libres"]
		a = L.camp_de_guerre(monde, a)
		b = L.camp_de_guerre(monde, b)
		if a == "" or b == "" or a == b:
			return false
	return en_guerre(monde.etat["diplomatie"], a, b)

# Ce que l'IA lit (voir la vue de ia.gd) : relations autres que la paix, jours
# écoulés depuis le dernier changement de chaque paire de couronnes (une paire
# jamais changée depuis 1607 vaut « depuis toujours »), fin des trêves en cours,
# couronnes jouées.
static func vue(monde) -> Dictionary:
	var e: Dictionary = monde.etat["diplomatie"]
	var tr := {}
	for k in e.treves:
		if e.treves[k] > e.jour:
			tr[k] = e.treves[k]
	var depuis := {}
	for i in COURONNES.size():
		for k2 in range(i + 1, COURONNES.size()):
			var k := cle(COURONNES[i], COURONNES[k2])
			depuis[k] = e.jour - e.depuis[k] if e.depuis.has(k) else DEPUIS_TOUJOURS
	return {"jour": e.jour, "relations": e.relations.duplicate(), "depuis": depuis,
		"treves": tr, "humains": e.maitres.keys().filter(func(p): return e.maitres[p] != IA),
		"unions": e.unions.duplicate(true)}

# Guerres en cours, pour les écrans : [{a, b, nom_a, nom_b, motif, debut, theatre}].
static func guerres_en_cours(monde) -> Array:
	var e: Dictionary = monde.etat["diplomatie"]
	var r := []
	for k in e.guerres:
		var g: Dictionary = e.guerres[k]
		var p: PackedStringArray = k.split("|")
		var b: String = p[1] if p[0] == g.par else p[0]
		r.append({"a": g.par, "b": b, "nom_a": T.le(g.par), "nom_b": T.le(b), "motif": g.motif,
			"debut": g.debut, "theatre": g.theatre.duplicate()})
	return r

# Faveur d'une compagnie auprès de chaque couronne : {couronne: {n, niveau, texte}}.
static func faveurs_de(monde, compagnie: String) -> Dictionary:
	var e: Dictionary = monde.etat["diplomatie"]
	var r := {}
	for c in COURONNES:
		var n := faveur(e, compagnie, c)
		r[c] = {"n": n, "niveau": niveau_faveur(n), "texte": T.NIVEAUX_FAVEUR[niveau_faveur(n)]}
	return r

# Motifs de guerre de s contre o connus du domaine : motifs datés (Restauration…)
# et secours d'un allié en guerre contre o. Les revendications, villes perdues
# et frontières viendront de l'IA et des sièges.
static func motifs(e: Dictionary, s: String, o: String) -> Array:
	var L := []
	for m in e.motifs:
		if m.s == s and m.o == o and m.fin > e.jour:
			L.append({"fort": true, "texte": m.texte})
	for x in allies(e, s):
		if x != o and en_guerre(e, x, o):
			L.append({"fort": true, "texte": T.SECOURIR % T.le(x)})
	return L

# Ce que coûterait à a une déclaration de guerre à b : {reputation, mefiance, texte}.
# Lu par la commande declarer_guerre et par l'écran de diplomatie.
static func cout_guerre_de(monde, a: String, b: String) -> Dictionary:
	var e: Dictionary = monde.etat["diplomatie"]
	return cout_guerre(relation(e, a, b), treve(e, a, b), e.noms_treves.get(cle(a, b), ""), motifs_de(monde, a, b))

# Motifs de s contre o avec la carte (deMotifs, bloc 166) : revendications de la
# table de l'IA (année échue), villes de 1607 à reprendre, motifs du domaine,
# puis le motif faible d'une frontière commune (villes d'Europe à 350 km au plus).
static func motifs_de(monde, s: String, o: String) -> Array:
	var e: Dictionary = monde.etat.diplomatie
	if not monde.etat.has("carte"):
		return motifs(e, s, o)
	var L := []
	var an := 1607 + floori(e.jour / 360.0)
	var tenues := _villes_d_europe(monde, o)
	for r in load(IA_SCRIPT).revendications().get(s, []):
		if r.f == o and an >= int(r.an) and r.c.any(func(id): return tenues.has(id)):
			L.append({"fort": true, "texte": T.REVENDICATION % r.n})
	var perdues := tenues.filter(func(id): return Cours.Carte.lieu(id).get("maitre", "") == s)
	if not perdues.is_empty():
		L.append({"fort": true, "texte": T.REPRENDRE % ", ".join(perdues.slice(0, 3).map(func(id): return Cours.Carte.lieu(id).nom))})
	L.append_array(motifs(e, s, o))
	if _voisins(monde, s, o, tenues):
		L.append({"fort": false, "texte": T.FRONTIERE})
	return L

static func _villes_d_europe(monde, s: String) -> Array:
	return Cours.Carte.lieux_de(monde, s).filter(func(id):
		var l := Cours.Carte.lieu(id)
		return l.get("origine", "") == "lieux" and l.get("genre", "") != "n" \
			and float(l.lon) > -25.0 and float(l.lon) < 45.0 and float(l.lat) > 34.0 and float(l.lat) < 72.0)

static func _voisins(monde, s: String, o: String, de_o: Array) -> bool:
	var p: Dictionary = Donnees.lire("puissances").get("puissances", {})
	var de_s := _villes_d_europe(monde, s)
	for x in [[de_s, de_o, o], [de_o, de_s, s]]:
		var cap: String = p.get(x[2], {}).get("capitale", "")
		for n in x[1]:
			if n != cap and x[0].any(func(m): return Cours.Carte.distance(m, n) <= 350.0):
				return true
	return false

# Pour l'écran Compagnie (contrat de compagnie_table.gd) : faveur auprès de
# chaque couronne, par nom de pays.
static func vue_compagnie(monde, id: String) -> Dictionary:
	var noms: Dictionary = Donnees.lire("puissances").get("puissances", {})
	var f := {}
	for c in COURONNES:
		f[noms[c].nom if noms.has(c) else c] = faveur(monde.etat["diplomatie"], id, c)
	return {"faveur": f}

# Derniers traités et faits marqués : [[texte de la date, texte]].
static func chronique(monde) -> Array:
	return monde.etat["diplomatie"].traites.map(func(x): return [Temps.texte_date(x[0]), x[1]])

# Appels des autres domaines (compagnie, bataille, sièges) : la règle de la
# faveur reste ici, l'appelant ne fait que signaler ce qui s'est passé.
static func signaler_contrat(monde, compagnie: String, couronne: String, gain: int) -> void:
	contrat_regle(monde.etat["diplomatie"], compagnie, couronne, gain)

static func signaler_action(monde, compagnie: String, contre: String) -> void:
	action(monde.etat["diplomatie"], compagnie, contre)

static func etat_de_depart() -> Dictionary:
	var e := {"relations": {}, "depuis": {}, "treves": {}, "noms_treves": {}, "unions": {}, "guerres": {},
		"mefiance": {}, "motifs": [], "reputation": {}, "maitres": {}, "delais": {}, "faveur": {},
		"traites": [], "reponses": {}, "joues": {}, "jour": 0, "cours": Cours.etat_de_depart()}
	for p in Donnees.lire("puissances").get("relations", []):
		if p.etat == "alliance":
			e.relations[cle(p.a, p.b)] = "allie"
	var g: Dictionary = Donnees.lire("guerres").get("depart", {})
	for t in g.get("treves", []):
		e.treves[cle(t.a, t.b)] = jour_de(t.fin)
		e.noms_treves[cle(t.a, t.b)] = t.nom
	for u in g.get("unions", []):
		e.unions[cle(u.chef, u.cadet)] = {"chef": u.chef, "fin": jour_de(u.fin), "nom": u.nom}
	for c in COURONNES:
		e.reputation[c] = REPUTATION
	return e

# ---------- outils ----------

static func cle(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

# « 1609-04-09 » → jour de campagne (0 = 1er mars 1607, mois de 30 jours).
static func jour_de(date: String) -> int:
	var p := date.split("-")
	return ((int(p[0]) - 1607) * 12 + int(p[1]) - 3) * 30 + mini(int(p[2]), 30) - 1

# « au printemps 1609 » (deQuand).
static func date_echeance(jour: int) -> String:
	var s := floori(float(posmod(jour, 360)) / 90.0)
	return "%s %d" % [T.SAISONS[s], 1607 + floori(float(jour) / 360.0)]

static func relation(e: Dictionary, a: String, b: String) -> String:
	return e.relations.get(cle(a, b), "paix")

static func en_guerre(e: Dictionary, a: String, b: String) -> bool:
	return relation(e, a, b) == "guerre"

static func allies(e: Dictionary, s: String, parmi: Array = COURONNES) -> Array:
	return parmi.filter(func(x): return x != s and relation(e, s, x) == "allie")

static func ennemis(e: Dictionary, s: String) -> Array:
	var r := []
	for k in e.relations:
		if e.relations[k] == "guerre":
			var p: PackedStringArray = k.split("|")
			if p[0] == s: r.append(p[1])
			elif p[1] == s: r.append(p[0])
	return r

# Échéance d'une trêve en cours entre a et b, 0 sinon (deTreve).
static func treve(e: Dictionary, a: String, b: String) -> int:
	var t: int = e.treves.get(cle(a, b), 0)
	return t if t > e.jour and not en_guerre(e, a, b) else 0

# Couronne qui partage le roi de s, ou "" (dePart).
static func partenaire(e: Dictionary, s: String) -> String:
	for k in e.unions:
		var p: PackedStringArray = k.split("|")
		if p[0] == s: return p[1]
		if p[1] == s: return p[0]
	return ""

static func joue_par_un_joueur(e: Dictionary, s: String) -> bool:
	return e.maitres.get(s, IA) != IA

# ---------- règles portées (références) ----------

# Coût d'une déclaration de guerre (deCout). motifs : [{fort, texte}], dans l'ordre.
static func cout_guerre(rel: String, fin_treve: int, nom_treve: String, motifs: Array) -> Dictionary:
	if rel == "allie":
		return {"reputation": 30, "mefiance": 1800, "texte": T.ATTAQUE_ALLIE}
	if fin_treve:
		return {"reputation": 25, "mefiance": 1800,
			"texte": T.TREVE_ROMPUE % [nom_treve if nom_treve != "" else T.TREVE, date_echeance(fin_treve)]}
	for m in motifs:
		if m.fort:
			return {"reputation": 0, "mefiance": 0, "texte": T.MOTIF_RECONNU + m.texte}
	if not motifs.is_empty():
		return {"reputation": 5, "mefiance": 0, "texte": T.MOTIF_FAIBLE + motifs[0].texte}
	return {"reputation": 15, "mefiance": 1080, "texte": T.SANS_MOTIF}

# Couronnes de l'ordinateur qui entreraient en guerre aux côtés de o si s
# l'attaquait (deRenforts) : la couronne qui partage son roi, puis ses alliés
# libres (sans trêve avec s, non alliés de s, sans autre guerre contre une couronne).
static func renforts(e: Dictionary, s: String, o: String, parmi: Array = COURONNES) -> Array:
	var p := partenaire(e, o)
	var r := [p] if p != "" and p != s else []
	for x in allies(e, o, parmi):
		if x == s or x == p or not parmi.has(x) or joue_par_un_joueur(e, x) or en_guerre(e, x, s) \
				or relation(e, x, s) == "allie" or treve(e, x, s) \
				or ennemis(e, x).any(func(y): return parmi.has(y)):
			continue
		r.append(x)
	return r

# Jugement par l'ordinateur s des termes proposés par « de » (deJuge).
# c : {jour, depuis, forces {pays: n}, villes [{id, nom, h, o0, taille}],
#      termes {c {ville: pays}, or}, guerre {a, b, d0, ba, bb} ou null, ennemis_de_s [pays], union [pays]}
static func juge_paix(s: String, de: String, c: Dictionary) -> Dictionary:
	var L := []
	var villes := {}
	for v in c.get("villes", []):
		villes[v.id] = v
	var termes: Dictionary = c.get("termes", {})
	var cessions: Dictionary = termes.get("c", {})
	for id in cessions:
		if not villes.has(id):
			continue
		var v: Dictionary = villes[id]
		var to: String = cessions[id]
		if to == v.h:
			continue
		var val: float = (10.0 + 8.0 * v.taille) * (1.5 if v.o0 == s else 1.0)
		if to == s:
			L.append([T.VILLE_RENDUE % v.nom, val])
		elif v.h == s:
			L.append([T.VILLE_CEDEE % v.nom, -val * 1.2])
	var gold: float = termes.get("or", 0)
	if gold != 0:
		L.append([(T.OR_VERSE if gold > 0 else T.OR_RECU) % _nombre(absf(gold)), gold / 15.0])
	var W = c.get("guerre")
	var duree: float = (c.jour - W.d0) if W else c.get("depuis", 0)
	L.append([T.LASSITUDE, minf(30.0, duree / 360.0 * 8.0)])
	var ratio: float = float(c.forces.get(s, 0)) / maxf(1.0, c.forces.get(de, 0))
	if ratio < 1.0:
		L.append([T.PLUS_FORTS_QUE_EUX, (1.0 - ratio) * 45.0])
	else:
		L.append([T.SE_CROIENT_FORTS, -minf(30.0, (ratio - 1.0) * 20.0)])
	var union: Array = c.get("union", [])
	var autres: int = c.get("ennemis_de_s", []).filter(func(x):
		return x != de and not (union.has(de) and union.has(x) and x != de)).size()
	if autres:
		L.append([T.AUTRES_ENNEMIS, autres * 10.0])
	var buts: Array = ((W.ba if s == W.a else W.bb) if W else [])
	var reste := buts.filter(func(id): return villes.has(id) and villes[id].h == de and cessions.get(id, "") != s)
	if not buts.is_empty() and reste.is_empty():
		L.append([T.BUTS_ATTEINTS, 15.0])
	elif not reste.is_empty():
		L.append([T.VEULENT_ENCORE % ", ".join(reste.map(func(id): return villes[id].nom)), -8.0 * reste.size()])
	L.append([T.SANS_RAISON, -12.0])
	var score := 0.0
	for x in L:
		score += x[1]
	return {"accepte": score >= 0.0, "score": score, "raisons": L}

static func _nombre(x: float) -> String:
	return str(int(x)) if x == floorf(x) else str(x)

# Arrondi de JavaScript (Math.round : moitié vers le haut), borné (bloc 171).
static func _borne(v: float, bas := 0.0) -> int:
	return int(maxf(bas, minf(100.0, floorf(v + 0.5))))

# Regard de la cour a sur la cour b (relation du bloc 171).
# c : {relation, forces, objectifs {pays: {f}}, traite ("", "simple", "neutre"), ferme,
#      expansion, flux {pays: n}, besoins [n], souvenirs [{op, foi, age, duree}]}
static func regard_cour(a: String, b: String, c: Dictionary) -> Dictionary:
	var allie: bool = c.relation == "allie"
	var guerre: bool = c.relation == "guerre"
	var obj: Dictionary = c.get("objectifs", {})
	var revendique: bool = obj.has(b) and obj[b].f == a
	var cible: bool = obj.has(a) and obj[a].f == b
	var rival: bool = RIVAUX.get(a, "") == b or cible
	var flux: Dictionary = c.get("flux", {})
	var part: float = flux.get(b, 0)
	var total := 0.0
	for x in flux.values():
		total += x
	var dep := _borne(100.0 * part / total) if total else 0
	var besoins := 0.0
	for x in c.get("besoins", []):
		besoins += x
	if besoins == 0.0:
		besoins = 1.0
	var exposition := mini(dep, _borne(400.0 * part / besoins))
	var traite: String = c.get("traite", "")
	var ferme: bool = c.get("ferme", false)
	var pression := minf(30.0, 12.0 * c.forces.get(b, 0) / maxf(1.0, c.forces.get(a, 0)))
	var danger := _borne(pression + c.get("expansion", 0.0) * 17.0 + (14.0 if rival else 0.0) + (22.0 if revendique else 0.0)
		+ (36.0 if guerre else 0.0) - (25.0 if allie else 0.0) - (22.0 if traite == "neutre" else 0.0))
	var op: float = (45.0 if allie else -55.0 if guerre else 4.0) - (23.0 if rival else 0.0) - (13.0 if revendique else 0.0) \
		- danger * 0.35 + minf(15.0, exposition * 0.4) + (12.0 if traite != "" else 0.0) - (22.0 if ferme else 0.0)
	var foi := 52.0 + (20.0 if allie else 0.0) - (22.0 if guerre else 0.0) - (8.0 if rival else 0.0) - (9.0 if ferme else 0.0)
	for m in c.get("souvenirs", []):
		var w := maxf(0.0, 1.0 - float(m.age) / m.duree)
		op += w * m.op
		foi += w * m.foi
	var confiance := _borne(foi)
	var opinion := _borne(op, -100.0)
	var attitude: String = T.EN_GUERRE if guerre else T.ALLIEE if allie else T.ALARMEE if danger >= 65 \
		else T.HOSTILE if opinion < -25 else T.FAVORABLE if opinion >= 22 else T.MEFIANTE if opinion < 0 else T.OUVERTE
	return {"opinion": opinion, "confiance": confiance, "danger": danger, "dependance": dep,
		"exposition": exposition, "rival": rival, "attitude": attitude}

# ---------- changements d'état (appelés par les commandes et le calendrier) ----------

# a déclare la guerre à b. Rend "" ou la raison du refus. Avec « suivre », la
# couronne qui partage le roi et les alliés libres de chaque camp suivent.
static func declarer(e: Dictionary, a: String, b: String, motif: String, suivre := true, liee := "", theatre: Array = []) -> String:
	if a == b or en_guerre(e, a, b):
		return T.DEJA_EN_GUERRE
	if e.unions.has(cle(a, b)):
		return T.MEME_ROI
	var k := cle(a, b)
	_changer(e, a, b, "guerre", liee != "")
	e.treves.erase(k)
	e.noms_treves.erase(k)
	e.guerres[k] = {"par": a, "motif": motif, "debut": e.jour, "liee": liee, "theatre": theatre.duplicate()}
	if not suivre:
		return ""
	var pa := partenaire(e, a)
	var amis := renforts(e, a, b)
	if pa != "" and pa != b and not en_guerre(e, pa, b):
		declarer(e, pa, b, T.MEME_COURONNE % [T.le(pa), T.de(a)], false, k)
	for x in amis:
		if not en_guerre(e, x, a):
			declarer(e, x, a, T.SECOURIR % T.le(b), false, k)
	_appels(e, a, b, pa, k)
	return ""

# Les alliés joués de l'attaqué reçoivent un appel (30 jours pour répondre) ;
# les membres d'une ligue contre l'agresseur le secourent aussi (bloc 166).
static func _appels(e: Dictionary, a: String, b: String, pa: String, k: String) -> void:
	var ligue := Cours.defendre(e, _moi(), a, b)
	var pb := partenaire(e, b)
	for x in COURONNES:
		var pacte: bool = ligue.has(x) and relation(e, x, b) != "allie"
		if not (relation(e, x, b) == "allie" or pacte) or x in [a, pa, pb] or en_guerre(e, x, a) \
				or relation(e, x, a) == "allie" or Cours.neutre(e, x, a):
			continue
		if joue_par_un_joueur(e, x):
			Cours.proposer_au_joueur(e, b, x, "appel", a, pacte)
		elif pacte and not treve(e, x, a) and ennemis(e, x).filter(func(y): return COURONNES.has(y)).is_empty():
			if declarer(e, x, a, T.SECOURIR % T.le(b), false, k) == "":
				Cours.souvenir(e, b, x, T.SV_SECOURS, 20, 20, 3600)

# Paix entre a et b : trêve de cinq ans, et paix générale des guerres liées
# entre couronnes de l'ordinateur (dePaixLiee).
static func faire_paix(e: Dictionary, a: String, b: String, texte := "") -> void:
	if not en_guerre(e, a, b):
		return
	var k := cle(a, b)
	_changer(e, a, b, "paix")
	e.guerres.erase(k)
	e.treves[k] = maxi(e.treves.get(k, 0), e.jour + TREVE)
	_noter(e, T.PAIX_ENTRE % [T.le(a), T.le(b)] + (" : " + texte if texte != "" else ""))
	for q in e.guerres.keys():
		if e.guerres.has(q) and e.guerres[q].liee == k:
			var p: PackedStringArray = q.split("|")
			# Un joueur entré en guerre pour un allié traite lui-même ; pas s'il
			# n'a fait que suivre la couronne qui partage son roi.
			var uni := [p[0], p[1]].any(func(z): return partenaire(e, z) in [a, b])
			if uni or not (joue_par_un_joueur(e, p[0]) or joue_par_un_joueur(e, p[1])):
				faire_paix(e, p[0], p[1])

# ---------- paix négociée (bloc 166 : deVilles, deSigner) ----------

const IA_SCRIPT := "res://simulation/ia.gd"

# Villes dont on peut parler entre a et b : celles que l'un tient et que l'autre
# tenait en 1607, celles qu'il revendique (table de l'IA, année échue) et les
# buts de guerre de l'IA ; jamais une capitale. [{id, nom, h, o0, taille, pourquoi}]
static func villes_en_jeu(monde, a: String, b: String) -> Array:
	var e: Dictionary = monde.etat.diplomatie
	if not monde.etat.has("carte"):
		return []
	var caps := {}
	var p: Dictionary = Donnees.lire("puissances").get("puissances", {})
	for s in [a, b]:
		caps[str(p.get(s, {}).get("capitale", ""))] = true
	var an := 1607 + floori(e.jour / 360.0)
	var rev: Dictionary = load(IA_SCRIPT).revendications()
	var g: Dictionary = monde.etat.get("ia", {}).get("g", {}).get(cle(a, b), {})
	var L := {}
	for s in [a, b]:
		var o: String = b if s == a else a
		for id in Cours.Carte.lieux_de(monde, o):
			var l := Cours.Carte.lieu(id)
			if l.get("maitre", "") == s and not caps.has(id):
				L[id] = "prise"
		for r in rev.get(s, []):
			if r.f == o and an >= int(r.an):
				for id in r.c:
					if Cours.Carte.proprietaire(monde, id) == o and not caps.has(id) and not L.has(id):
						L[id] = "revendication"
		for id in (g.get("ba", []) if g.get("a", "") == s else g.get("bb", [])):
			if Cours.Carte.proprietaire(monde, id) == o and not caps.has(id) and not L.has(id):
				L[id] = "but"
	var r := []
	for id in L:
		var l := Cours.Carte.lieu(id)
		r.append({"id": id, "nom": l.get("nom", id), "h": Cours.Carte.proprietaire(monde, id), "o0": l.get("maitre", ""),
			"taille": int(l.get("taille", 0)), "pourquoi": L[id]})
	r.sort_custom(func(x, y): return x.nom < y.nom)
	return r

# Entrée de juge_paix pour l'ordinateur s qui reçoit les termes de « de ».
static func contexte_paix(monde, s: String, de: String, termes: Dictionary) -> Dictionary:
	var e: Dictionary = monde.etat.diplomatie
	var k := cle(s, de)
	var g: Dictionary = e.guerres.get(k, {})
	var ig: Dictionary = monde.etat.get("ia", {}).get("g", {}).get(k, {})
	var par: String = g.get("par", de)
	var autre: String = s if par == de else de
	var pa := partenaire(e, de)
	return {"jour": e.jour, "depuis": e.jour - e.depuis.get(k, e.jour),
		"forces": {s: Cours.force(monde, s), de: Cours.force(monde, de)}, "villes": villes_en_jeu(monde, s, de),
		"termes": {"c": termes.get("c", {}), "or": termes.get("or", 0)},
		"guerre": {"a": par, "b": autre, "d0": g.get("debut", e.jour),
			"ba": ig.get("ba", []) if ig.get("a", par) == par else ig.get("bb", []),
			"bb": ig.get("bb", []) if ig.get("a", par) == par else ig.get("ba", [])},
		"ennemis_de_s": ennemis(e, s).filter(func(x): return COURONNES.has(x)), "union": [de, pa] if pa != "" else []}

# Indemnité qu'une couronne peut verser : par centaines, de 0 à 1 000, dans sa caisse.
static func plafond_indemnite(monde, s: String) -> int:
	return clampi(floori(Cours.or_de(monde, s) / 100.0) * 100, 0, INDEMNITE_MAX)

# Applique une paix : villes cédées, indemnité versée (bornée par la caisse), trêve.
# termes {c {ville: couronne qui la reçoit}, or (> 0 : a verse)}. Rend le texte des termes.
static func signer_paix(monde, a: String, b: String, termes: Dictionary) -> String:
	var e: Dictionary = monde.etat.diplomatie
	if not en_guerre(e, a, b):
		return ""
	var ok := {}
	for v in villes_en_jeu(monde, a, b):
		ok[v.id] = v
	var morceaux := []
	var c: Dictionary = termes.get("c", {})
	for id in c:
		if ok.has(id) and c[id] in [a, b] and c[id] != ok[id].h and Cours.Carte.ceder(monde, id, c[id]) == "":
			morceaux.append(T.CEDEE % [ok[id].nom, T.le(c[id])])
	var gold := int(termes.get("or", 0))
	if gold != 0:
		var payeur: String = a if gold > 0 else b
		var verse := Cours.transfert(monde, payeur, b if gold > 0 else a, absi(gold))
		if verse:
			morceaux.append(T.INDEMNITE_VERSEE % [T.le(payeur), verse])
	var texte := ", ".join(morceaux) if not morceaux.is_empty() else T.CHACUN_GARDE
	faire_paix(e, a, b, texte)
	return texte

static func allier(e: Dictionary, a: String, b: String) -> void:
	_changer(e, a, b, "allie")

static func rompre(e: Dictionary, a: String, b: String) -> void:
	if relation(e, a, b) == "allie" and not e.unions.has(cle(a, b)):
		_changer(e, a, b, "paix")

static func _changer(e: Dictionary, a: String, b: String, v: String, lie := false) -> void:
	var k := cle(a, b)
	var avant := relation(e, a, b)
	if v == "paix":
		e.relations.erase(k)
	else:
		e.relations[k] = v
	e.depuis[k] = e.jour
	if avant != v:
		Cours.changement(e, _moi(), a, b, v, avant, lie)

static func _noter(e: Dictionary, texte: String) -> void:
	e.traites.push_front([e.jour, texte])
	if e.traites.size() > TRAITES_GARDES:
		e.traites.resize(TRAITES_GARDES)

# L'ordinateur b accepte-t-il l'alliance de a ? (pwAccepts des blocs 166 et 021)
# Refus si les cours se méfient de a, si b n'a pas confiance ou se sent menacé ;
# oui si son regard est favorable ; sinon oui seulement contre un ennemi commun,
# après 60 jours de paix.
static func accepte_alliance(e: Dictionary, b: String, a: String, regard: Dictionary) -> bool:
	if e.mefiance.get(a, -1) > e.jour or regard.confiance < 30 or regard.danger >= 75:
		return false
	var depuis: int = e.jour - e.depuis.get(cle(a, b), -100000)
	if regard.opinion >= 22 and regard.confiance >= 56 and depuis >= ANCIENNETE_ALLIANCE:
		return true
	var commun := ennemis(e, b).any(func(x): return x != a and en_guerre(e, a, x))
	return commun and depuis >= ANCIENNETE_ENNEMI_COMMUN

# ---------- calendrier ----------

# Un jour franchi : événements historiques échus, puis, au premier du mois,
# fin des trêves, de l'Union ibérique, des méfiances et érosion de la faveur.
static func quotidien(e: Dictionary, jour: int) -> void:
	e.jour = jour
	for ev in Donnees.lire("guerres").get("evenements", []):
		if not e.joues.has(ev.id) and jour_de(ev.date) <= jour:
			e.joues[ev.id] = jour
			appliquer_evenement(e, ev)
	if jour % 30 == 0:
		_mois(e)

# Une couronne jouée décide elle-même : l'histoire ne la jette ni en guerre ni en paix.
static func appliquer_evenement(e: Dictionary, ev: Dictionary) -> void:
	match ev.type:
		"treve":
			var k := cle(ev.a, ev.b)
			if not en_guerre(e, ev.a, ev.b):
				e.treves[k] = jour_de(ev.fin)
				e.noms_treves[k] = ev.nom
		"guerre":
			var lien := ""
			for a in ev.camp_a:
				for b in ev.camp_b:
					if joue_par_un_joueur(e, a) or joue_par_un_joueur(e, b):
						continue
					if declarer(e, a, b, ev.motif, false, lien, ev.get("theatre", [])) == "" and lien == "":
						lien = cle(a, b)
		"paix":
			for a in ev.camp_a:
				for b in ev.camp_b:
					if not (joue_par_un_joueur(e, a) or joue_par_un_joueur(e, b)):
						faire_paix(e, a, b)
	_noter(e, ev.texte)

static func _mois(e: Dictionary) -> void:
	for k in e.noms_treves.keys():
		if e.treves.get(k, 0) <= e.jour:
			e.noms_treves.erase(k)
	for k in e.treves.keys():
		if e.treves[k] <= e.jour:
			e.treves.erase(k)
	for k in e.unions.keys():
		var u: Dictionary = e.unions[k]
		var p: PackedStringArray = k.split("|")
		var cadet: String = p[1] if p[0] == u.chef else p[0]
		if e.jour >= u.fin and not joue_par_un_joueur(e, cadet):
			restauration(e, k)
	e.motifs = e.motifs.filter(func(m): return m.fin > e.jour)
	for s in e.mefiance.keys():
		if e.mefiance[s] <= e.jour:
			e.mefiance.erase(s)
	for comp in e.faveur:
		for r in e.faveur[comp]:
			var f: Dictionary = e.faveur[comp][r]
			if f.n != 0 and e.jour - f.j >= FAVEUR_EROSION:
				f.n -= signi(f.n)
				f.j = e.jour

# Fin d'une union : le cadet reprend son roi, le chef reçoit un motif daté.
static func restauration(e: Dictionary, k: String) -> void:
	var u: Dictionary = e.unions[k]
	var p: PackedStringArray = k.split("|")
	var cadet: String = p[1] if p[0] == u.chef else p[0]
	e.unions.erase(k)
	rompre(e, u.chef, cadet)
	# Les guerres où le cadet n'avait fait que suivre finissent entre ordinateurs.
	for q in e.guerres.keys():
		var g: PackedStringArray = q.split("|")
		if cadet in g and not u.chef in g and e.guerres[q].liee != "" \
				and not (joue_par_un_joueur(e, g[0]) or joue_par_un_joueur(e, g[1])):
			faire_paix(e, g[0], g[1])
	e.motifs.append({"s": u.chef, "o": cadet, "texte": T.RAMENER % T.le(cadet), "fin": e.jour + RESTAURATION_MOTIF})
	_noter(e, T.FIN_UNION % [u.nom, T.le(cadet)])

# ---------- faveur des compagnies ----------

static func faveur(e: Dictionary, compagnie: String, couronne: String) -> int:
	return e.faveur.get(compagnie, {}).get(couronne, {}).get("n", 0)

static func niveau_faveur(n: int) -> String:
	if n <= -5: return "hostile"
	if n < 0: return "mefiante"
	if n < 2: return "neutre"
	if n < 5: return "estimee"
	return "favorite"

static func changer_faveur(e: Dictionary, compagnie: String, couronne: String, delta: int) -> void:
	if not e.faveur.has(compagnie):
		e.faveur[compagnie] = {}
	var f: Dictionary = e.faveur[compagnie].get(couronne, {"n": 0, "j": e.jour})
	f.n = clampi(f.n + delta, FAVEUR_MIN, FAVEUR_MAX)
	f.j = e.jour
	e.faveur[compagnie][couronne] = f

# Contrat réglé : gain donné par le domaine compagnie (+1 local, +2 ou +3 pour
# une commission, négatif en cas d'échec ou de rupture).
static func contrat_regle(e: Dictionary, compagnie: String, couronne: String, gain: int) -> void:
	changer_faveur(e, compagnie, couronne, gain)

# Action faite sans contrat : une victoire ou une place prise contre « contre ».
# « pour » est chaque couronne en guerre contre « contre » ; elle gagne 1.
static func action(e: Dictionary, compagnie: String, contre: String) -> void:
	changer_faveur(e, compagnie, contre, FAVEUR_CONTRE)
	for x in ennemis(e, contre):
		if COURONNES.has(x):
			changer_faveur(e, compagnie, x, FAVEUR_ACTION)
