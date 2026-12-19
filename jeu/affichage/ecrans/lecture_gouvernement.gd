extends RefCounted

# Lecture, pour l'écran Gouvernement, de ce que décide une couronne : comptes du
# mois, impôt comparé, édits des marchés comparés à blanc, villes des marchés,
# États et train de campagne. Rien ici n'écrit l'état : les comparaisons se font
# sur un projet (Couronne.projet_des_marches) ou sur une copie légère de l'état.
# Reprend la page Trésor, Marchés, États et Intendance du Conseil de la V250
# (conseil.gd, outils/conseil.cjs, comptes.gd).

const Couronne = preload("res://simulation/couronne.gd")
const Economie = preload("res://simulation/economie.gd")
const Marches = preload("res://simulation/couronne_marches.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")

# Projets gardés tant que rien de ce qu'ils lisent ne change (un projet : ~30 ms).
static var _cle := []
static var _projets := {}
static var _monde: WeakRef = null

# Une copie qui ne partage que ce qu'on lit : budget() n'écrit rien.
class Copie:
	var etat: Dictionary
	var DOMAINES: Dictionary

static func domaine_present(monde) -> bool:
	return monde != null and monde.etat.has("couronne") and monde.etat.has("economie")

# Projet de la prochaine clôture pour cet édit ("" : la politique en vigueur).
static func projet(monde, p: String, edit := "") -> Dictionary:
	var R := Couronne.marches(monde)
	# Copies et empreintes : la diplomatie et la carte changent leurs dictionnaires sur place.
	var cle := [Couronne.mois(monde), R.get("jour", -1), R.get("villes", {}).hash(), R.get("choix", {}).hash(),
		R.get("chantiers", {}).hash(), monde.etat.get("sieges", {}).get("places", {}).keys(),
		monde.etat.get("carte", {}).get("proprietaires", {}).hash(),
		monde.etat.get("diplomatie", {}).get("relations", {}).hash(),
		monde.etat.get("diplomatie", {}).get("cours", {}).get("embargos", {}).hash()]
	if cle != _cle or _monde == null or _monde.get_ref() != monde:
		_monde = weakref(monde)
		_cle = cle
		_projets = {}
	var k := p + ":" + edit
	if not _projets.has(k):
		var ordre := {} if edit == "" or edit == Couronne.choix_des_marches(monde, p).edit else {"action": "edit", "valeur": edit}
		_projets[k] = Couronne.projet_des_marches(monde, p, ordre)
	return _projets[k]

# ---- Trésor ----

# Solde des marchés au prochain règlement (droits et redevances moins aides et ateliers).
static func net_marches(R: Dictionary, p: String) -> int:
	var b = R.get("pays", {}).get(p)
	if not b is Dictionary:
		return 0
	var c := Marches.comptes(b)
	return c.recettes - c.charges

# {or, solde, stabilite, autorite, legitimite, visee} : l'en-tête du Conseil.
static func entete(monde, p: String) -> Dictionary:
	var x := Couronne.royaume(monde, p)
	return {"or": int(Economie.caisse(monde, p)), "solde": solde_prevu(monde, p),
		"stabilite": int(x.get("stabilite", 0)), "autorite": int(x.get("autorite", 0)),
		"legitimite": int(x.get("legitimite", 0)), "visee": Couronne.stabilite_visee(x) if not x.is_empty() else 0}

# Solde du prochain mois : villes et armées, États, marchés.
static func solde_prevu(monde, p: String) -> int:
	var e := Economie.budget(monde, p)
	var x := Couronne.royaume(monde, p)
	var etats: int = Couronne.budget(x).net if not x.is_empty() else 0
	return int(e.solde) + etats + net_marches(projet(monde, p), p)

# {jour, jours} : date de la prochaine clôture et jours d'ici là.
static func prochaine_cloture(monde) -> Dictionary:
	var j := (Couronne.mois(monde) + 1) * Temps.JOURS_PAR_MOIS
	return {"texte": Temps.texte_date(j), "jours": maxi(0, ceili(j - Temps.jour(monde)))}

# Comptes du prochain mois : [[poste, montant]] (recettes positives, charges négatives).
static func comptes(monde, p: String) -> Array:
	var e := Economie.budget(monde, p)
	var x := Couronne.royaume(monde, p)
	var b = projet(monde, p).get("pays", {}).get(p, {})
	var lignes := [["villes", int(e.recettes)], ["armees", -int(e.depenses)]]
	if not x.is_empty():
		lignes.append(["etats", int(Couronne.budget(x).net)])
	if b is Dictionary and not b.is_empty():
		lignes.append(["douanes", int(b.droits)])
		lignes.append(["ateliers", int(b.redevances) - int(b.entretien)])
		lignes.append(["aides", -int(b.aide)])
	return lignes

# Les trois régimes d'impôt : [{cle, solde, en_vigueur}] (solde des villes et armées).
static func impots(monde, p: String) -> Array:
	var liste := []
	var actuel := Economie.impot(monde, p)
	for k in ["bas", "norm", "haut"]:
		var c := Copie.new()
		c.etat = monde.etat.duplicate()
		c.DOMAINES = monde.DOMAINES
		var eco: Dictionary = monde.etat.economie.duplicate()
		var taux: Dictionary = eco.impots.duplicate()
		taux[p] = k
		eco.impots = taux
		c.etat.economie = eco
		liste.append({"cle": k, "solde": int(Economie.budget(c, p).solde), "en_vigueur": k == actuel})
	return liste

# ---- Marchés ----

# Jours de grains d'une ville du registre (réserve sur besoin du mois).
static func jours_de_grains(v: Dictionary) -> int:
	return roundi(30.0 * v.stock[0] / v.besoin[0]) if v.besoin[0] else 0

# Les trois édits comparés : [{cle, net, grains (jours), or_90, en_vigueur}].
static func edits(monde, p: String) -> Array:
	var liste := []
	var vigueur: String = Couronne.choix_des_marches(monde, p).edit
	var base := solde_prevu(monde, p) - net_marches(projet(monde, p), p)
	for k in Marches.EDITS:
		var R := projet(monde, p, k)
		var b: Dictionary = R.get("pays", {}).get(p, {})
		var net := net_marches(R, p)
		var grains := roundi(30.0 * b.stock[0] / b.besoin[0]) if not b.is_empty() and b.besoin[0] else 0
		liste.append({"cle": k, "net": net, "grains": grains, "or_90": int(Economie.caisse(monde, p)) + 3 * (base + net),
			"crises": int(b.get("crises", 0)), "en_vigueur": k == vigueur})
	return liste

# Les trois biens au prochain règlement : [{cours, prod, besoin, stock, manque}].
static func lots(monde, p: String) -> Array:
	var b: Dictionary = projet(monde, p).get("pays", {}).get(p, {})
	var liste := []
	for i in 3:
		liste.append({} if b.is_empty() else {"cours": b.cours[i], "prod": b.prod[i], "besoin": b.besoin[i],
			"stock": b.stock[i], "manque": b.manque[i]})
	return liste

# Villes des marchés de la couronne : [{id, nom, jours, prix, manque, siege, port,
# priorite, chantier}] ; critere : tous, reserve (sous 30 jours), ports, atelier.
static func villes(monde, p: String, critere := "tous", par_nom := false) -> Array:
	var R := projet(monde, p)
	var c := Couronne.choix_des_marches(monde, p)
	var chantiers: Dictionary = Couronne.marches(monde).get("chantiers", {})
	var liste := []
	for v in R.get("villes", {}).values():
		if v.side != p:
			continue
		var l := Carte.lieu(v.id)
		var f := {"id": v.id, "nom": String(l.get("nom", v.id)), "jours": jours_de_grains(v), "prix": v.prix,
			"stock": v.stock, "besoin": v.besoin, "prod": v.prod, "manque": v.manque,
			"siege": v.sousSiege, "port": bool(l.get("port", false)), "priorite": c.priorite == v.id,
			"chantier": chantiers.get(v.id, {})}
		if (critere == "reserve" and f.jours >= 30) or (critere == "ports" and not (f.port and not f.siege)) \
				or (critere == "atelier" and (not f.chantier.is_empty() or f.siege)):
			continue
		liste.append(f)
	if par_nom:
		liste.sort_custom(func(a, b): return a.nom < b.nom)
	else:
		liste.sort_custom(func(a, b): return [not a.priorite, a.jours, a.nom] < [not b.priorite, b.jours, b.nom])
	return liste

# ---- États et intendance ----

# Refus de chaque train de campagne pour ce mois ("" s'il se signe).
static func trains(monde, p: String) -> Array:
	var x := Couronne.royaume(monde, p)
	var liste := []
	for k in Couronne.TRAINS:
		var r: String = Couronne.signer(x, "train_" + k, Couronne.mois(monde), Economie.caisse(monde, p)).refus \
			if not x.is_empty() else ""
		liste.append({"cle": k, "frais": int(Couronne.TRAINS[k].frais), "vivres": float(Couronne.TRAINS[k].vivres),
			"en_vigueur": x.get("train", "") == k, "refus": r})
	return liste

# Ce qui attend le joueur, onglet par onglet (losange d'alerte, bouton du blason).
static func alertes(monde, p: String) -> Dictionary:
	var x := Couronne.royaume(monde, p)
	var a := {"tresor": false, "marches": false, "etats": false, "royaume": false}
	if x.is_empty():
		return a
	var solde := solde_prevu(monde, p)
	a.tresor = solde < 0 and Economie.caisse(monde, p) + 3 * solde < 0
	a.marches = int(projet(monde, p).get("pays", {}).get(p, {}).get("crises", 0)) > 0
	a.etats = int(x.stabilite) < 40 or (x.ordres as Array).min() < 30 or x.regence > 0
	for id in Couronne.Economie._lieux_de(monde, p):
		var o := Economie.ordre(monde, id)
		if o >= 0 and o < Economie.SEUIL_TROUBLES:
			a.royaume = true
			break
	return a

# ---- Royaume ----

# Villes de la couronne : [{id, nom, ordre, cible, revenu, port, taille}], par revenu.
static func villes_du_royaume(monde, p: String) -> Array:
	var liste := []
	var garnies := Economie._villes_garnies(monde)
	for id in Economie._lieux_de(monde, p):
		var l := Carte.lieu(id)
		var s := Economie._situation_ordre(monde, id, garnies)
		var r: int = Economie.revenu_de_ville(Economie._situation_revenu(monde, id, p))
		r = Marches.revenu_apres_penurie(r, Economie._penurie(monde, id, p), p)
		liste.append({"id": id, "nom": String(l.get("nom", id)), "ordre": Economie.ordre(monde, id),
			"cible": Economie.ordre_cible(s), "revenu": roundi(r * Economie.part_versee(id)),
			"port": bool(l.get("port", false)), "taille": int(l.get("taille", 0)),
			"lon": float(l.lon), "lat": float(l.lat)})
	liste.sort_custom(func(a, b): return [-a.revenu, a.nom] < [-b.revenu, b.nom])
	return liste

# ---- Registres du Conseil (V250 : conseil.gd 697-700 et 1342-1360, comptes.gd 63-70) ----

const Commerce = preload("res://simulation/commerce.gd")

# Encaissements du commerce, mois par mois : les mois clos puis le mois en cours.
static func encaissements(monde, p: String, combien := 6) -> Array:
	var e: Dictionary = monde.etat.get("commerce", {})
	var mois: Array = e.get("annee", {}).get(p, []).duplicate()
	mois.append(float(e.get("recettes", {}).get(p, 0.0)))
	return mois.slice(-combien).map(func(x): return roundi(float(x)))

# Or que rapporteront les convois en route, à leur arrivée : [[jours d'ici là, or]].
# Comme commerce.gd (_arriver) : les ventes en Europe au cours du jour, le retour
# vers une colonie à la marge des produits d'Europe ; canots et caravanes
# remplissent les stocks sans payer le trésor.
static func arrivees(monde, p: String) -> Array:
	var prix := Commerce.marche(monde)
	var m := Commerce.Donnees.lire("marchandises")
	var j := Temps.jour(monde)
	var r := []
	for c in Commerce.convois(monde):
		if c.camp != p or not c.genre in ["mer", "flota"]:
			continue
		var v := 0.0
		if c.get("retour", false):
			v = float(c.cargaison.get("manuf", 0.0)) * float(m.marchandises.manuf.prix) * Commerce.MARGE_PRODUITS
		else:
			for g in c.cargaison:
				v += float(c.cargaison[g]) * (float(prix[g].prix) if prix.has(g) else 0.0)
		r.append([maxf(0.0, float(c.arrivee) - j), v])
	return r

# Le même or, cumulé aux relevés de la courbe : [0, J+30, J+60, J+90].
static func convois_attendus(monde, p: String) -> Array:
	var r := [0.0, 0.0, 0.0, 0.0]
	for a in arrivees(monde, p):
		for k in range(1, 4):
			if a[0] <= 30.0 * k:
				r[k] += a[1]
	return r.map(func(x): return roundi(x))

# La trajectoire du trésor, convois inclus ou non (bascule de la V250).
static func trajectoire(monde, p: String, avec_convois: bool) -> Dictionary:
	const Caisse = preload("res://affichage/lecture_caisse.gd")
	var e := entete(monde, p)
	var par_jour: float = e.solde / 30.0
	var t := Caisse.trajectoire(float(e.or), par_jour)
	var liste := arrivees(monde, p) if avec_convois else []
	if liste.is_empty():
		return t
	var plus := convois_attendus(monde, p)
	for k in 4:
		t.points[k] += plus[k]
	# Jour exact du passage sous zéro, chaque convoi payé à son arrivée.
	t.sous_zero = -1
	for d in 91:
		var caisse: float = float(e.or) + par_jour * d
		for a in liste:
			if a[0] <= d:
				caisse += a[1]
		if caisse < 0.0:
			t.sous_zero = d
			break
	return t

# Échanges des marchés : [{de, vers, bien, lots, valeur, sens}] du dernier
# règlement ou du prochain (prévision) ; sens : interieur, entree, sortie.
static func echanges(monde, p: String, prevision: bool, filtre := "tous") -> Array:
	var R: Dictionary = projet(monde, p) if prevision else Couronne.marches(monde)
	var V: Dictionary = R.get("villes", {})
	var liste := []
	for l in R.get("liens", []):
		var a = V.get(l[0])
		var b = V.get(l[1])
		if a == null or b == null or (a.side != p and b.side != p):
			continue
		var sens := "interieur" if a.side == b.side else ("sortie" if a.side == p else "entree")
		if filtre != "tous" and filtre != sens:
			continue
		liste.append({"de": String(Carte.lieu(l[0]).get("nom", l[0])), "vers": String(Carte.lieu(l[1]).get("nom", l[1])),
			"bien": int(l[2]), "lots": float(l[3]) / 10.0, "valeur": float(l[3]) * float(l[4]) / 1000.0, "sens": sens})
	liste.sort_custom(func(x, y): return x.valeur > y.valeur)
	return liste
