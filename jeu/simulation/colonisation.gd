extends RefCounted

# Domaine « colonisation » de la simulation (chantier COL, voir STUDIO/CHANTIERS.md).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
# Les règles pures sont dans colonisation_regles.gd (cahier docs/regles/colonisation.md).
#
# monde.etat["colonisation"] (textes, nombres, booléens, listes seulement) :
#   etablissements  id -> {nom, x, y, camp, ville, site, port, pop, palier, grain, famine, exode, jour,
#                   accueil {mois, n} : réfugiés reçus ce mois-là, s'il en a reçu}
#   forts           id -> {nom, x, y, camp, niveau, garnison, vivres, jour}
#   chantiers       armée -> {niveau, depuis (id du fort élevé ou ""), x, y, reste, total, arret}
#   avis            [{jour, camp, texte}] derniers messages
#
# Branché : croissance, forts et chantiers au relevé quotidien ; grenier, disette et
# revenu au premier du mois (versé après la clôture de l'économie, qui passe avant :
# il compte dans les mouvements du mois qui s'ouvre). Les zones de contrôle viennent des lieux tenus en Amérique
# (données de 1607, maîtres tenus par les sièges), des établissements et des forts.
# Les nations (domaine « nations ») disent pour chaque établissement s'il est sur leurs
# terres, en guerre, cédé ou en traité : croissance, grenier, exode et refuges en tiennent compte.
# Pas encore lus : terrain et côte en un point (carte), traversée (fil MER : une armée
# doit déjà être en Amérique).

const Regles = preload("res://simulation/colonisation_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

const AMERIQUE_LON := -25.0       # à l'ouest : l'Amérique (bloc 120, coAmer)
const PORTEE := 40.0              # une armée fonde sur un site à 40 km au plus
const VOISINS := 40.0             # villages voisins qui aident la croissance
const MENACE := 15.0
const POP_TAILLE := [300, 1000, 4000, 10000]   # habitants supposés d'un lieu de 1607, par taille
const AVIS_MAX := 50
const TEXTES := {
	"fonde": "%s fondé sur le site de %s : %d habitants.",
	"palier": "%s est maintenant un %s (%d habitants).",
	"ville": "%s compte %d habitants : c'est une ville.",
	"disette": "%s manque de vivres : des habitants partent.",
	"exode": "%s : la guerre chasse %d habitants.",
	"fort": "%s achevé : %s.",
	"brule": "%s est pris et brûlé.",
	"pris": "%s capitule.",
	"chantier_arrete": "Le chantier du fort est abandonné.",
	"nom_fort": "Fort %s",
}
const NIVEAU_NOM := {"blockhaus": "blockhaus", "palissade": "fort à palissade", "bastion": "fort bastionné"}

const ETAT_DE_DEPART := {"etablissements": {}, "forts": {}, "chantiers": {}, "avis": []}

static func preparer(monde) -> void:
	monde.etat["colonisation"] = ETAT_DE_DEPART.duplicate(true)

# Une sauvegarde d'avant le branchement n'a que {etablissements, forts} (ou rien) :
# on complète les clés manquantes, vides, au rechargement.
static func verifier_donnees(monde) -> String:
	var e = monde.etat.get("colonisation", {})
	if not e is Dictionary:
		return "Sauvegarde sans état lisible de la colonisation"
	for k in ETAT_DE_DEPART:
		if not e.has(k):
			e[k] = ETAT_DE_DEPART[k].duplicate(true)
		elif typeof(e[k]) != typeof(ETAT_DE_DEPART[k]):
			return "Sauvegarde sans état lisible de la colonisation"
	monde.etat["colonisation"] = e
	return ""

static func _e(monde) -> Dictionary:
	return monde.etat["colonisation"]

# ---- Lecture (autres domaines, affichage) ----

static func etablissements(monde) -> Dictionary:
	return _e(monde)["etablissements"]

# Or rapporté chaque mois par un établissement (palier, +2 pour une ville portuaire).
static func revenu_de(v: Dictionary) -> float:
	return Regles.REVENU[v.palier] + (2.0 if v.palier == "ville" and v.port else 0.0)

static func etablissement(monde, id: String) -> Dictionary:
	return etablissements(monde).get(id, {})

static func forts(monde) -> Dictionary:
	return _e(monde)["forts"]

static func chantier(monde, armee: String) -> Dictionary:
	return _e(monde)["chantiers"].get(armee, {})

static func avis(monde) -> Array:
	return _e(monde)["avis"]

static func en_amerique(x: float, y: float) -> bool:
	return float(Carte.lon_lat(x, y)[0]) < AMERIQUE_LON

# Lieux de 1607 en Amérique (sans les sites à fonder ni les villages amérindiens), triés.
static var _lieux_amerique: Array = []
static func lieux_amerique() -> Array:
	if _lieux_amerique.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if l.origine != "sites" and l.get("genre", "") != "n" and float(l.lon) < AMERIQUE_LON:
				_lieux_amerique.append(id)
		_lieux_amerique.sort()
	return _lieux_amerique

# Sources des zones de contrôle, dans un ordre fixe : lieux tenus, établissements, forts.
static func sources(monde) -> Array:
	var s := []
	for id in lieux_amerique():
		var m: String = monde.DOMAINES["sieges"].maitre(monde, id)
		if m == "":
			continue
		var l := Carte.lieu(id)
		s.append({"id": id, "x": l.x, "y": l.y, "puissance": m, "ville": id,
			"pop": POP_TAILLE[clampi(int(l.get("taille", 0)), 0, 3)]})
	var et := etablissements(monde)
	for id in _tries(et):
		var v: Dictionary = et[id]
		s.append({"id": id, "x": v.x, "y": v.y, "puissance": v.camp, "ville": v.ville, "pop": v.pop})
	var fo := forts(monde)
	for id in _tries(fo):
		var f: Dictionary = fo[id]
		s.append({"id": id, "x": f.x, "y": f.y, "puissance": f.camp, "ville": id, "fort": f.niveau})
	return s

static func zone(monde, x: float, y: float) -> Dictionary:
	return Regles.maitre(x, y, sources(monde))

# Ce que la nation dont l'établissement occupe les terres en pense : null hors de leurs terres,
# sinon {guerre, fort, cession, commerce, pression} (domaine « nations », lu par le monde
# pour éviter une boucle de préchargement).
static func nation(monde, id: String):
	var v := etablissement(monde, id)
	var fort := _fort_pres(monde, v.x, v.y, Regles.ABRI, v.camp) != ""
	return monde.DOMAINES["nations"].nation_pour_colonie(monde, v.camp, v.x, v.y, fort)

static func en_guerre(monde, id: String) -> bool:
	var n = nation(monde, id)
	return n is Dictionary and n.guerre

static func _tries(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k

static func _position(monde, armee: String) -> Array:
	return monde.DOMAINES["marche"].position(monde, armee)

static func _en_marche(monde, armee: String) -> bool:
	return monde.DOMAINES["marche"].en_marche(monde, armee)

static func _dist(ax: float, ay: float, bx: float, by: float) -> float:
	return Vector2(ax - bx, ay - by).length()

static func _hostiles(monde, a: String, b: String) -> bool:
	return a != b and Diplomatie.en_guerre_de(monde, a, b)

# Armées (id, camp, position) à moins de d km de (x, y), arrêtées seulement si arretees.
static func _armees_pres(monde, x: float, y: float, d: float, arretees := false) -> Array:
	var r := []
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for id in ids:
		var p := _position(monde, id)
		if p.is_empty() or (arretees and _en_marche(monde, id)):
			continue
		if _dist(p[0], p[1], x, y) < d:
			r.append({"id": id, "camp": Troupes.armee(monde, id).camp})
	return r

static func _fort_pres(monde, x: float, y: float, d: float, camp := "") -> String:
	var meilleur := ""
	var bd := d
	for id in _tries(forts(monde)):
		var f: Dictionary = forts(monde)[id]
		if camp != "" and (f.camp != camp or f.garnison <= 0):
			continue
		var q := _dist(f.x, f.y, x, y)
		if q < bd:
			bd = q
			meilleur = id
	return meilleur

static func _noter(monde, camp: String, texte: String) -> void:
	var a: Array = avis(monde)
	a.append({"jour": Temps.jour(monde), "camp": camp, "texte": texte})
	while a.size() > AVIS_MAX:
		a.pop_front()

# ---- Gestes (appelés par les commandes, après leur refus) ----

# Sites de 1607 encore libres à portée d'une armée arrêtée : [{id, nom, km}], du plus proche.
static func sites_a_portee(monde, armee: String) -> Array:
	var p := _position(monde, armee)
	var r := []
	if p.is_empty():
		return r
	var pris := {}
	for id in etablissements(monde):
		pris[etablissements(monde)[id].site] = true
	for id in Carte.ids():
		var l := Carte.lieu(id)
		if l.origine != "sites" or pris.has(id):
			continue
		var d := _dist(l.x, l.y, p[0], p[1])
		if d <= PORTEE:
			r.append({"id": id, "nom": l.nom, "km": d})
	r.sort_custom(func(a, b): return a.km < b.km or (a.km == b.km and a.id < b.id))
	return r

# Raison du refus de fonder sur le site, "" si c'est possible (terrain, distances, zones).
static func raison_fonder(monde, camp: String, site: String) -> String:
	var s := Carte.lieu(site)
	var lieux := []
	for id in lieux_amerique():
		var l := Carte.lieu(id)
		lieux.append({"id": id, "nom": l.nom, "km": _dist(l.x, l.y, s.x, s.y)})
	var villages := []
	for id in _tries(etablissements(monde)):
		var v: Dictionary = etablissements(monde)[id]
		villages.append({"nom": v.nom, "km": _dist(v.x, v.y, s.x, s.y)})
	var r := Regles.raison_terrain(lieux, villages, String(s.get("pres", "")), false, "plaine", 0.0)
	if r != "":
		return r
	return Regles.fondation_en_zone(s.x, s.y, camp, sources(monde)).raison

static func fonder(monde, camp: String, site: String) -> String:
	var s := Carte.lieu(site)
	var z := Regles.fondation_en_zone(s.x, s.y, camp, sources(monde))
	var id: String = monde.nouvel_id("cv")
	var pop: float = Regles.POSTE.pop + Regles.BONUS_SITE
	etablissements(monde)[id] = {"nom": s.nom, "x": s.x, "y": s.y, "camp": camp, "ville": z.ville if z.ville != "" else id,
		"site": site, "port": bool(s.get("port", false)), "pop": pop, "palier": Regles.palier(pop),
		"grain": 2.0 * ceili(pop / 25.0), "famine": false, "exode": false, "jour": Temps.jour(monde)}
	_noter(monde, camp, TEXTES.fonde % [s.nom, s.nom, int(pop)])
	monde.DOMAINES["nations"].signaler_fondation(monde, camp, s.x, s.y)
	return id

static func budget(monde, id: String) -> Dictionary:
	var v := etablissement(monde, id)
	return Regles.grenier({"pop": v.pop, "grain": v.grain, "terrain": "plaine"}, _contexte_grenier(monde, id))

static func _contexte_grenier(monde, id: String) -> Dictionary:
	var v := etablissement(monde, id)
	var lat: float = Carte.lon_lat(v.x, v.y)[1]
	var voisin := false
	for u in _tries(etablissements(monde)):
		var w: Dictionary = etablissements(monde)[u]
		if u != id and w.camp == v.camp and w.palier != "ville" and w.pop >= 100 and _dist(w.x, w.y, v.x, v.y) < Regles.VOISIN \
				and not en_guerre(monde, u):
			voisin = true
	var n = nation(monde, id)
	var commerce: bool = n is Dictionary and n.commerce and not n.guerre
	return {"hiver": Temps.saison_locale(Temps.saison(monde), lat) == "Hiver", "commerce": commerce, "voisin": voisin}

static func livrer_vivres(monde, id: String) -> bool:
	var v := etablissement(monde, id)
	var r := Regles.livrer_vivres(v, budget(monde, id), en_guerre(monde, id), Economie.caisse(monde, v.camp))
	if not r.ok or not Economie.payer(monde, v.camp, Regles.cout_vivres(v.pop)):
		return false
	v.grain = r.grain
	v.famine = r.famine
	return true

static func accueillir(monde, id: String) -> bool:
	var v := etablissement(monde, id)
	if not Regles.peut_accueillir(v, en_guerre(monde, id), Economie.caisse(monde, v.camp)) or not Economie.payer(monde, v.camp, Regles.ACCUEIL.or):
		return false
	v.pop += Regles.ACCUEIL.pop
	_palier(monde, v)
	return true

static func raison_palissade(monde, id: String) -> String:
	var v := etablissement(monde, id)
	var fort_voisin := _fort_pres(monde, v.x, v.y, Regles.FORT_ECARTS.chantier) != "" or _chantier_pres(monde, v.x, v.y)
	return Regles.raison_palissade(v, en_guerre(monde, id), fort_voisin, Economie.caisse(monde, v.camp))

static func palissade(monde, id: String) -> String:
	var v := etablissement(monde, id)
	if raison_palissade(monde, id) != "" or not Economie.payer(monde, v.camp, Regles.PALISSADE.or):
		return ""
	return _nouveau_fort(monde, v.camp, v.x, v.y, "palissade", v.nom)

static func _nouveau_fort(monde, camp: String, x: float, y: float, niveau: String, pres_de: String) -> String:
	var id: String = monde.nouvel_id("ft")
	var k: Dictionary = Regles.FORTS[niveau]
	forts(monde)[id] = {"nom": TEXTES.nom_fort % pres_de, "x": x, "y": y, "camp": camp, "niveau": niveau,
		"garnison": float(k.garnison), "vivres": k.vivres * 0.5, "jour": Temps.jour(monde)}
	_noter(monde, camp, TEXTES.fort % [forts(monde)[id].nom, NIVEAU_NOM[niveau]])
	return id

# Chantier possible pour une armée arrêtée en Amérique : {niveau, depuis} ou {} (bloc 123, ftSite).
static func chantier_possible(monde, armee: String) -> Dictionary:
	var p := _position(monde, armee)
	if p.is_empty() or _en_marche(monde, armee) or not en_amerique(p[0], p[1]):
		return {}
	var camp: String = Troupes.armee(monde, armee).camp
	var sien := _fort_pres(monde, p[0], p[1], Regles.FORT_ECARTS.sur_place, camp)
	if sien != "":
		var j: int = Regles.NIVEAUX.find(forts(monde)[sien].niveau)
		return {} if j >= Regles.NIVEAUX.size() - 1 else {"niveau": Regles.NIVEAUX[j + 1], "depuis": sien}
	if _fort_pres(monde, p[0], p[1], Regles.FORT_ECARTS.chantier) != "" or _chantier_pres(monde, p[0], p[1], armee):
		return {}
	return {"niveau": "blockhaus", "depuis": ""}

# Un chantier de fort neuf (d'une autre armée) à moins de 6 km.
static func _chantier_pres(monde, x: float, y: float, sauf := "") -> bool:
	var ch: Dictionary = _e(monde)["chantiers"]
	for a in ch:
		if a != sauf and ch[a].depuis == "" and _dist(ch[a].x, ch[a].y, x, y) < Regles.FORT_ECARTS.chantier:
			return true
	return false

# Coût du chantier : le matériel manquant est abattu sur place, un jour de plus par unité.
static func cout_chantier(monde, armee: String, niveau: String, depuis: String) -> Dictionary:
	var n: int = Troupes.armee(monde, armee).get("regiments", []).size()
	var c := Regles.cout_chantier(niveau, forts(monde)[depuis].niveau if depuis != "" else "", n, false)
	return {"or": c.or, "jours": c.jours + c.materiel}

static func commencer_fort(monde, armee: String, niveau: String, depuis: String) -> void:
	var p := _position(monde, armee)
	var c := cout_chantier(monde, armee, niveau, depuis)
	if not Economie.payer(monde, Troupes.armee(monde, armee).camp, c.or):
		return
	var x: float = forts(monde)[depuis].x if depuis != "" else p[0]
	var y: float = forts(monde)[depuis].y if depuis != "" else p[1]
	_e(monde)["chantiers"][armee] = {"niveau": niveau, "depuis": depuis, "x": x, "y": y,
		"reste": c.jours, "total": c.jours, "arret": false}

# Raison du refus d'un chantier, "" s'il est possible.
static func raison_chantier(monde, armee: String) -> String:
	if not chantier(monde, armee).is_empty():
		return "Un chantier est déjà en cours"
	if not chantier_possible(monde, armee).is_empty():
		return ""
	var p := _position(monde, armee)
	var sien := _fort_pres(monde, p[0], p[1], Regles.FORT_ECARTS.sur_place, Troupes.armee(monde, armee).camp)
	return "Ce fort est déjà au plus haut niveau" if sien != "" else "Un fort se dresse déjà à moins de 6 km"

# ---- Un pas ----

static func pas(monde) -> void:
	if Temps.nouveau_jour(monde):
		_chantiers(monde)
		_forts(monde)
		_croissance(monde)
	if Temps.nouveau_mois(monde):
		_mois(monde)

static func _palier(monde, v: Dictionary) -> void:
	if v.palier == "ville":
		return
	var k := Regles.palier(v.pop)
	if k == "bourg" and v.pop >= Regles.PROMOTION:
		k = "ville"
	if k != v.palier:
		var monte: bool = ["ferme", "village", "bourg", "ville"].find(k) > ["ferme", "village", "bourg", "ville"].find(v.palier)
		v.palier = k
		if monte:
			_noter(monde, v.camp, TEXTES.ville % [v.nom, int(v.pop)] if k == "ville" else TEXTES.palier % [v.nom, k, int(v.pop)])

static func _croissance(monde) -> void:
	var et := etablissements(monde)
	for id in _tries(et):
		var v: Dictionary = et[id]
		if v.palier == "ville":
			continue
		var voisins := 0
		for u in et:
			if u != id and et[u].palier != "ville" and _dist(et[u].x, et[u].y, v.x, v.y) < VOISINS:
				voisins += 1
		var taux := Regles.taux_croissance({"terrain": "plaine", "latitude": Carte.lon_lat(v.x, v.y)[1],
			"site": v.site != "", "cote": v.port, "voisins": voisins, "famine": v.famine, "atelier": _atelier(monde, v), "nation": nation(monde, id)})
		var menace := false
		for a in _armees_pres(monde, v.x, v.y, MENACE):
			menace = menace or _hostiles(monde, a.camp, v.camp)
		var r := Regles.croissance_jour(v.pop, v.palier, taux, menace, false)
		v.pop = r.pop
		_palier(monde, v)

# Outils livrés par un convoi de l'Atlantique (mission Ateliers) : +12 points tant qu'ils durent.
static func _atelier(monde, v: Dictionary) -> bool:
	var a: Dictionary = v.get("atelier", {})
	return not a.is_empty() and a.camp == v.camp and Temps.jour(monde) < float(a.fin)

static func _forts(monde) -> void:
	var fo := forts(monde)
	for id in _tries(fo):
		var f: Dictionary = fo[id]
		var villages := []
		for u in _tries(etablissements(monde)):
			var w: Dictionary = etablissements(monde)[u]
			if w.camp == f.camp and _dist(w.x, w.y, f.x, f.y) < Regles.FORT_ECARTS.vivres:
				villages.append("bourg" if w.palier == "ville" else w.palier)
		var assiegeants := 0.0
		var ennemi := ""
		var secours := false
		for a in _armees_pres(monde, f.x, f.y, Regles.FORT_ECARTS.secours, true):
			if a.camp == f.camp:
				secours = true
		for a in _armees_pres(monde, f.x, f.y, Regles.FORT_ECARTS.siege, true):
			if _hostiles(monde, a.camp, f.camp):
				assiegeants += Troupes.effectif(monde, a.id)
				if ennemi == "":
					ennemi = a.camp
		var r := Regles.jour_fort({"niveau": f.niveau, "garnison": f.garnison, "vivres": f.vivres},
			Regles.apport_fort(villages, []), ennemi != "", assiegeants, secours, Economie.puissance(ennemi))
		if r.sort == "brûlé":
			_noter(monde, f.camp, TEXTES.brule % f.nom)
			fo.erase(id)
			continue
		if r.sort == "pris":
			_noter(monde, f.camp, TEXTES.pris % f.nom)
			f.camp = ennemi
		f.garnison = r.garnison
		f.vivres = r.vivres

static func _chantiers(monde) -> void:
	var ch: Dictionary = _e(monde)["chantiers"]
	for armee in _tries(ch):
		var c: Dictionary = ch[armee]
		var a := Troupes.armee(monde, armee)
		var p := _position(monde, armee)
		if a.is_empty() or p.is_empty() or _en_marche(monde, armee) or _dist(p[0], p[1], c.x, c.y) > 3.0:
			ch.erase(armee)
			if not a.is_empty():
				_noter(monde, a.camp, TEXTES.chantier_arrete)
			continue
		c.arret = false
		for o in _armees_pres(monde, c.x, c.y, Regles.FORT_ECARTS.controle):
			c.arret = c.arret or _hostiles(monde, o.camp, a.camp)
		if c.arret:
			continue
		c.reste -= 1
		if c.reste > 0:
			continue
		ch.erase(armee)
		if c.depuis != "":
			# le fort élevé a été pris ou brûlé pendant les travaux : le chantier est perdu
			if not forts(monde).has(c.depuis) or forts(monde)[c.depuis].camp != a.camp:
				_noter(monde, a.camp, TEXTES.chantier_arrete)
				continue
			var f: Dictionary = forts(monde)[c.depuis]
			f.niveau = c.niveau
			f.garnison = maxf(f.garnison, Regles.FORTS[c.niveau].garnison)
			_noter(monde, a.camp, TEXTES.fort % [f.nom, NIVEAU_NOM[c.niveau]])
		elif _fort_pres(monde, c.x, c.y, Regles.FORT_ECARTS.chantier) != "":
			_noter(monde, a.camp, TEXTES.chantier_arrete)
		else:
			_nouveau_fort(monde, a.camp, c.x, c.y, c.niveau, a.get("nom", armee))

# Village gardé de la même puissance, à 45 km au plus, qui a encore des places ce mois-ci.
static func _refuge(monde, id: String, guerres: Dictionary, mois: int) -> Dictionary:
	var et := etablissements(monde)
	var v: Dictionary = et[id]
	var candidats := []
	for u in _tries(et):
		var w: Dictionary = et[u]
		if u == id or w.camp != v.camp or w.palier == "ville" or guerres.get(u, false):
			continue
		var f := _fort_pres(monde, w.x, w.y, Regles.ABRI, v.camp)
		var acc: Dictionary = w.get("accueil", {})
		candidats.append({"id": u, "km": _dist(w.x, w.y, v.x, v.y), "fort": forts(monde)[f].niveau if f != "" else "",
			"deja": float(acc.get("n", 0.0)) if acc.get("mois", -1) == mois else 0.0})
	return Regles.choisir_refuge(candidats)

static func _mois(monde) -> void:
	var et := etablissements(monde)
	var ids := _tries(et)
	var budgets := {}
	var guerres := {}
	for id in ids:
		budgets[id] = budget(monde, id)
		guerres[id] = en_guerre(monde, id)
	var mois := int(Temps.jour(monde) / 30.0)
	var revenus := {}
	for id in ids:
		var v: Dictionary = et[id]
		if v.palier != "ville":
			var fort := _fort_pres(monde, v.x, v.y, Regles.ABRI, v.camp) != ""
			var abri := {"id": "", "places": -1.0}
			if guerres[id] and not fort:
				abri = _refuge(monde, id, guerres, mois)
			var r := Regles.bilan_mois(v, budgets[id], guerres[id], fort, abri.places)
			if r.exode and r.accueillis > 0:
				var u: Dictionary = et[abri.id]
				u.pop += r.accueillis
				var acc: Dictionary = u.get("accueil", {})
				var deja: float = float(acc.get("n", 0.0)) if acc.get("mois", -1) == mois else 0.0
				u.accueil = {"mois": mois, "n": deja + r.accueillis}
				_palier(monde, u)
			if r.exode and not v.exode:
				_noter(monde, v.camp, TEXTES.exode % [v.nom, int(v.pop - r.pop)])
			if r.famine and not v.famine:
				_noter(monde, v.camp, TEXTES.disette % v.nom)
			v.pop = r.pop
			v.grain = r.grain
			v.famine = r.famine
			v.exode = r.exode
			_palier(monde, v)
		revenus[v.camp] = float(revenus.get(v.camp, 0.0)) + revenu_de(v)
	for camp in _tries(revenus):
		Economie.encaisser(monde, camp, revenus[camp])
