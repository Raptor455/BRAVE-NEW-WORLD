extends RefCounted

# Lecture, pour les écrans Gouvernement et Diplomatie, de ce que savent
# les couronnes : cours, relations, guerres, faveur, trésor, provinces.
# Rien ici n'écrit l'état. Chaque fonction demande d'abord au domaine
# qui fait foi (diplomatie, economie, couronne) s'il fournit la réponse ;
# sinon elle lit la situation de départ de 1607 (donnees/1607), en lecture seule.
# Fonctions lues, toutes statiques :
#   Diplomatie : relation_de, guerres_en_cours, faveurs_de, chronique, cout_guerre,
#     treve, date_echeance ; état monde.etat.diplomatie (maitres, reponses).
#   Economie : caisse(monde, camp) -> écus, budget(monde, camp) -> {recettes,
#     depenses, solde} du mois en cours, impot(monde, camp) -> "bas" | "norm" | "haut".
#   Couronne.puissance_du_joueur(monde, joueur) -> "" ou id (mode couronne)


const Lecture = preload("res://affichage/lecture.gd")
const DOSSIER := "res://donnees/1607/"
# Europe pour le classement « Royaume » ou « Outre-mer » : regroupement
# d'affichage, que remplacera le domaine de la colonisation (zones de contrôle).
const EUROPE := Rect2(-25.0, 34.0, 70.0, 38.0)   # lon, lat, largeur, hauteur

static var _json := {}

static func _fichier(nom: String) -> Dictionary:
	if not _json.has(nom):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + nom))
		_json[nom] = d if d is Dictionary else {}
	return _json[nom]

# Script d'un domaine s'il fournit la fonction, sinon null.
static func _domaine(monde, nom: String, fonction: String) -> Script:
	var s = monde.DOMAINES.get(nom) if monde != null else null
	if s == null:
		return null
	for m in (s as Script).get_script_method_list():
		if m.name == fonction:
			return s
	return null

static func cours() -> Dictionary:
	return _fichier("puissances.json").get("puissances", {})

static func cour(id: String) -> Dictionary:
	return cours().get(id, {})

static func nations() -> Dictionary:
	return _fichier("nations.json").get("nations", {})

# Domaine de la diplomatie s'il est branché (fonctions du temps 2), sinon null.
static func _dip(monde) -> Script:
	return _domaine(monde, "diplomatie", "relation_de")

static func relation(monde, a: String, b: String) -> String:
	var d := _dip(monde)
	if d:
		var r := str(d.relation_de(monde, a, b))
		if r == "paix" and int(d.treve(monde.etat.diplomatie, a, b)) > 0:
			return "treve"
		return "alliance" if r == "allie" else r
	for r in _fichier("puissances.json").get("relations", []):
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return str(r.etat)
	return "paix"

# [{attaquant, defenseur, debut}] : debut en texte (« au printemps 1609 »).
static func guerres(monde) -> Array:
	var d := _dip(monde)
	if d == null:
		return []
	return d.guerres_en_cours(monde).map(func(g): return {"attaquant": g.a, "defenseur": g.b, "debut": d.date_echeance(int(g.debut))})

# {n, texte} ou null tant que le domaine de la diplomatie ne la calcule pas.
static func faveur(monde, compagnie: String, puissance: String):
	var d := _dip(monde)
	return d.faveurs_de(monde, compagnie).get(puissance) if d else null

# Derniers traités et faits : [[date, texte]], les plus récents d'abord.
static func chronique(monde, combien := 3) -> Array:
	var d := _dip(monde)
	var c: Array = d.chronique(monde) if d else []
	c.reverse()
	return c.slice(0, combien)

# Couronne dont le joueur tient la diplomatie (monde.etat.diplomatie.maitres), ou "".
static func couronne_du_joueur(monde, joueur: String) -> String:
	if _dip(monde) == null:
		return ""
	var m: Dictionary = monde.etat.diplomatie.get("maitres", {})
	for p in m:
		if m[p] == joueur:
			return p
	return ""

# Dernière réponse à une démarche de « par » : null (aucune), "" (acceptée) ou ses raisons.
static func reponse(monde, par: String):
	if _dip(monde) == null:
		return null
	return monde.etat.diplomatie.get("reponses", {}).get(par)

# {reputation, mefiance, texte} : ce que coûterait une déclaration de guerre.
# Lu dans le domaine (cout_guerre_de), comme declarer_guerre.executer.
static func cout_guerre(monde, a: String, b: String) -> Dictionary:
	return _dip(monde).cout_guerre_de(monde, a, b)

# {or, depart} : depart vaut true quand c'est le trésor de 1607 des données.
static func tresor(monde, puissance: String) -> Dictionary:
	var d := _domaine(monde, "economie", "caisse")
	if d and monde.etat.has("economie"):
		return {"or": int(d.call("caisse", monde, puissance)), "depart": false}
	return {"or": int(cour(puissance).get("tresor", 0)), "depart": true}

# {recettes, depenses, solde} du mois en cours, ou {} sans le domaine de l'économie.
static func budget(monde, puissance: String) -> Dictionary:
	var d := _domaine(monde, "economie", "budget")
	return d.call("budget", monde, puissance) if d and monde.etat.has("economie") else {}

static func impot(monde, puissance: String) -> String:
	var d := _domaine(monde, "economie", "impot")
	return str(d.call("impot", monde, puissance)) if d and monde.etat.has("economie") else ""

# Lieux tenus par une puissance, triés par taille puis par nom.
static func provinces(puissance: String, outre_mer: bool) -> Array:
	var liste := []
	for l in _fichier("lieux.json").get("lieux", []):
		if l.maitre == puissance and EUROPE.has_point(Vector2(l.lon, l.lat)) != outre_mer:
			liste.append(l)
	liste.sort_custom(func(x, y): return x.nom < y.nom if x.taille == y.taille else x.taille > y.taille)
	return liste

# « ville », « fort », « comptoir »… selon les données de 1607.
static func nature(l: Dictionary) -> String:
	var f := _fichier("lieux.json")
	var g := str(f.get("genres", {}).get(l.get("genre", ""), ""))
	return g if g != "" else str(f.get("tailles", {}).get(str(int(l.get("taille", 0))), ""))

static func nom_lieu(id: String) -> String:
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == id:
			return l.nom
	return id

static func flottes(puissance: String) -> Array:
	return _fichier("puissances.json").get("flottes", []).filter(func(f): return f.puissance == puissance)

static func compagnie_du_joueur(monde, joueur: String) -> Dictionary:
	return Lecture.compagnie_du_joueur(monde, joueur)

# Couronne montrée : celle que joue le joueur en mode couronne ; en mode
# compagnie, celle du lieu où se tient sa compagnie (lecture seule).
# Sans domaine de la couronne, le mode couronne montre ce même royaume.
static func couronne_montree(monde, joueur: String, mode := "compagnie") -> Dictionary:
	var d := _domaine(monde, "couronne", "puissance_du_joueur")
	var p := str(d.call("puissance_du_joueur", monde, joueur)) if d and mode == "couronne" else ""
	if p == "" and mode == "couronne":
		p = couronne_du_joueur(monde, joueur)
	if p != "":
		return {"id": p, "joueur": true}
	var a_moi := mode == "couronne"
	var lieu := str(compagnie_du_joueur(monde, joueur).get("lieu", ""))
	for l in _fichier("lieux.json").get("lieux", []):
		if l.id == lieu and cours().has(l.maitre):
			return {"id": l.maitre, "joueur": a_moi}
	return {"id": "fra", "joueur": a_moi}   # aucune compagnie placée : la France de 1607

# ---------- Cours d'Europe (fiche d'une cour vue par la couronne jouée) ----------

const Dip = preload("res://simulation/diplomatie.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")
const Temps = preload("res://simulation/temps.gd")
const TC = preload("res://affichage/ecrans/textes_couronnes.gd").C

static func date(jour: int) -> String:
	return Temps.texte_date(jour)

static func _signe(n: float) -> String:
	return ("+%d" if n > 0 else "%d") % roundi(n)

# Fiche de la cour b pour la couronne f : {titre, sous, lignes [[libellé, valeur, alerte]], note}.
static func fiche_cour(monde, f: String, b: String) -> Dictionary:
	var e: Dictionary = monde.etat.diplomatie
	var r := Cours.regard(monde, Dip, b, f)
	var p := Cours.profil(b)
	var t = Cours.traite(e, f, b)
	var guerre := Dip.en_guerre(e, f, b)
	var rep := int(e.reputation.get(f, Dip.REPUTATION))
	var etat: String = TC.etats_cour[relation(monde, f, b)]
	var L := [
		[TC.relation, etat, guerre],
		[TC.confiance, "%d / 100" % r.confiance, r.confiance < 35],
		[TC.menace, "%d / 100" % r.danger, r.danger >= 55],
		[TC.opinion, _signe(r.opinion), r.opinion < 0],
		[TC.reputation, "%d / 100" % rep, rep < 30],
		[TC.forces, "%s / %s" % [_nombre(Cours.force(monde, f)), _nombre(Cours.force(monde, b))], false],
		[TC.treve, TC.jusqu_au % date(Dip.treve(e, f, b)) if Dip.treve(e, f, b) else TC.aucune, false],
		[TC.traite_en_cours, TC.jusqu_au % date(t.fin) if t != null else TC.aucun, false],
		[TC.echanges, TC.embargo if Cours.ferme(e, f, b) else TC.guerre if guerre else TC.ouverts, Cours.ferme(e, f, b) or guerre],
	]
	if t != null:
		var rg := Cours.reglement(t)
		var net: int = (1 if t.a == f else -1) * ((-1 if t.emprunt else 1) * rg.du - rg.aide)
		L.append([TC.reglement, "%s or" % _signe(net), net < 0])
		if int(t.get("lots", 0)) > 0:
			var vers: String = TC.livraison_recue if t.a == f else TC.livraison_due
			L.append([vers % TC.biens[int(t.bien)], TC.livraison % [_lot(int(t.get("livre", 0))), _lot(int(t.lots))],
				int(t.get("livre", 0)) < int(t.lots)])
	if not guerre:
		var ren: Array = Dip.renforts(e, f, b)
		L.append([TC.renforts, ", ".join(ren.map(func(x): return cour(x).get("nom", x))) if not ren.is_empty() else TC.aucun, not ren.is_empty()])
	else:
		var v := Dip.villes_en_jeu(monde, f, b)
		L.append([TC.nos_villes, ", ".join(v.filter(func(x): return x.h == b).map(func(x): return x.nom)) if v.any(func(x): return x.h == b) else TC.aucune, false])
		L.append([TC.leurs_villes, ", ".join(v.filter(func(x): return x.h == f).map(func(x): return x.nom)) if v.any(func(x): return x.h == f) else TC.aucune, false])
	var notes := []
	var mef: int = e.mefiance.get(f, 0)
	if mef > e.jour:
		notes.append(TC.mefiance % date(mef))
	if Cours.ligue_contre(e, b).has(f):
		notes.append(TC.dans_ligue % Cours.ligue_contre(e, b).size())
	if Cours.co(e).ambassades.has(f + ">" + b):
		notes.append(TC.ambassade_route % date(Cours.co(e).ambassades[f + ">" + b]))
	for s in Cours.souvenirs(e, b, f).slice(0, 2):
		notes.append(TC.souvenir % [s.nom, _signe(s.op)])
	if guerre and e.guerres.has(Dip.cle(f, b)):
		notes.append(TC.origine % e.guerres[Dip.cle(f, b)].motif)
	elif not guerre:
		var c := Dip.cout_guerre_de(monde, f, b)
		notes.append(TC.si_guerre % c.texte)
	return {"titre": "%s · %s" % [r.attitude, p[0]], "sous": p[1] + ".", "lignes": L, "notes": notes}

static func _nombre(x: float) -> String:
	var s := str(roundi(x))
	var r := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			r += " "
		r += s[i]
	return r

# Propositions reçues de b (paix, alliance, appel) : [{id, texte}].
static func propositions(monde, f: String, b: String) -> Array:
	var e: Dictionary = monde.etat.diplomatie
	return Cours.propositions_pour(e, f).filter(func(p): return p.de == b).map(func(p):
		var x: String = TC["prop_" + p.k] % ([Dip.T.le(p.vs)] if p.k == "appel" else [])
		return {"id": int(p.id), "texte": x + " " + TC.repondre_avant % date(p.fin)})

# Table des paix possibles avec l'avis de la cour avant signature : [{or, villes, texte, accepte}].
static func paix_possibles(monde, f: String, b: String) -> Array:
	var r := []
	var humain: bool = Dip.joue_par_un_joueur(monde.etat.diplomatie, b)
	var gold := -Dip.plafond_indemnite(monde, b)
	while gold <= Dip.plafond_indemnite(monde, f):
		r.append(_paix(monde, f, b, gold, {}, humain))
		gold += 100
	for v in Dip.villes_en_jeu(monde, f, b):
		var c := {v.id: f if v.h == b else b}
		var o := _paix(monde, f, b, 0, c, humain)
		o.texte = (TC.reclamer if v.h == b else TC.rendre) % v.nom + " · " + o.avis
		r.append(o)
	return r

static func _paix(monde, f: String, b: String, gold: int, villes: Dictionary, humain: bool) -> Dictionary:
	var j := Dip.juge_paix(b, f, Dip.contexte_paix(monde, b, f, {"c": villes, "or": gold}))
	var avis: String = TC.avis_joueur if humain else (TC.accepterait if j.accepte else TC.refuserait)
	var montant: String = TC.nous_versons % gold if gold > 0 else TC.nous_recevons % -gold if gold < 0 else TC.sans_indemnite
	return {"or": gold, "villes": villes, "accepte": j.accepte or humain, "avis": avis, "texte": montant + " · " + avis}

# Traités proposables à b pour une durée : [{nom, clauses, texte, raison}] ; le don
# qui ferait accepter l'ordinateur est ajouté comme dans la V250.
static func traites_possibles(monde, f: String, b: String, mois: int) -> Array:
	var r := []
	var humain: bool = Dip.joue_par_un_joueur(monde.etat.diplomatie, b)
	for k in ["commerce", "ports", "neutre"]:
		var c := Cours.base()
		c.mois = mois
		if k != "commerce":
			c[k] = true
		var j := Cours.evaluer(Cours.contexte(monde, Dip, f, b, c))
		if not humain and int(j.get("plus", 0)) > 0:
			c.don = int(j.plus)
			j = Cours.evaluer(Cours.contexte(monde, Dip, f, b, c))
		var raison: String = j.get("erreur", "") if not humain else Cours.impossible(Cours.contexte(monde, Dip, f, b, c))
		if raison == "" and not humain and not j.ok:
			raison = Dip.T.TR_REFUSE
		var cout := TC.don % c.don if c.don else TC.sans_frais
		r.append({"clauses": c, "texte": TC["traite_" + k] % mois + " · " + cout, "aide": TC["traite_" + k + "_aide"], "raison": raison})
	# Livraisons prioritaires (bloc 172) : un lot par mois, bien choisi par la même règle que l'ordinateur.
	if Cours._marche_de(monde, f) != null:
		var g := Cours.bien_a_demander(monde, f)
		var c := Cours.base()
		c.mois = mois
		c.bien = g
		c.lots = Cours.LOTS_DEMANDES
		var j := Cours.evaluer(Cours.contexte(monde, Dip, f, b, c))
		if not humain and int(j.get("plus", 0)) > 0:
			c.don = int(j.plus)
			j = Cours.evaluer(Cours.contexte(monde, Dip, f, b, c))
		var raison: String = j.get("erreur", "") if not humain else Cours.impossible(Cours.contexte(monde, Dip, f, b, c))
		if raison == "" and not humain and not j.ok:
			raison = Dip.T.TR_REFUSE
		var cout := TC.don % c.don if c.don else TC.sans_frais
		r.append({"clauses": c, "texte": TC.traite_lots % [TC.biens[g], mois] + " · " + cout, "aide": TC.traite_lots_aide, "raison": raison})
	return r

static func _lot(n: int) -> String:
	return str(n / 10) if n % 10 == 0 else ("%.1f" % (n / 10.0)).replace(".", ",")

# Offre de traité en attente entre f et b : {id, recue, texte} ou {}.
static func offre_traite(monde, f: String, b: String) -> Dictionary:
	var e: Dictionary = monde.etat.diplomatie
	for o in Cours.co(e).offres:
		if Dip.cle(o.a, o.b) == Dip.cle(f, b) and o.fin > e.jour:
			var c: Dictionary = o.c
			var termes := [TC.mois % c.mois]
			for k in ["commerce", "ports", "neutre"]:
				if c[k]:
					termes.append(TC["clause_" + k])
			if c.lots: termes.append(TC.clause_lots % [_lot(int(c.lots)), TC.biens[int(c.bien)]])
			if c.don: termes.append(TC.don % c.don)
			if c.aide: termes.append(TC.aide_mois % c.aide)
			if c.pret: termes.append((TC.emprunt if c.emprunt else TC.pret) % c.pret)
			return {"id": int(o.id), "recue": o.b == f, "texte": " · ".join(termes) + " · " + TC.repondre_avant % date(o.fin)}
	return {}
