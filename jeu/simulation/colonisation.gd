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
#   decouvertes     id -> {camp, jour} : découvertes nommées, au premier camp qui les voit
#   explorateurs    armée -> jour du dernier ordre : explorateurs partis seuls vers l'inconnu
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
const IA = preload("res://simulation/colonisation_ia.gd")
const Possessions = preload("res://simulation/possessions.gd")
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
	"promue": "%s entre sur la carte : la ville lève, commerce et se défend%s.",
	"promue_port": ", et son port s'ouvre",
	"note_promue": "bourg colonial devenu ville",
	"disette": "%s manque de vivres : des habitants partent.",
	"exode": "%s : la guerre chasse %d habitants.",
	"fort": "%s achevé : %s.",
	"brule": "%s est pris et brûlé.",
	"pris": "%s capitule.",
	"chantier_arrete": "Le chantier du fort est abandonné.",
	"colons_prets": "%s prêts à %s.",
	"fonde_colons": "Vos colons fondent %s%s, près de %s : %d habitants.",
	"site_favorable": " (site favorable)",
	"fonde_poste": "Poste de %s fondé : %d habitants.",
	"rejoint": "%d colons s'installent à %s (%d habitants).",
	"disperses": "%s, surpris par l'ennemi, se dispersent : %d hommes perdus.",
	"refus_mandat_guerre": "Aucun mandat pendant un conflit local",
	"chantier_abandonne": "Chantier du fort abandonné.",
	"refus_chantier": "Aucun chantier en cours",
	"mal_formee": "Commande mal formée",
	"decouverte": "Découverte : %s. %s (+%d or)",
	"plus_d_inconnu": "%s ne trouvent plus de chemin vers l'inconnu : ils attendent vos ordres.",
	"refus_port": "Seul un port de votre couronne lève des colons",
	"refus_amerique_explo": "Les explorateurs se lèvent dans un port d'Amérique",
	"refus_type": "Type inconnu (colons ou explorateurs)",
	"refus_or": "Il faut %d or",
	"refus_colons": "Il faut des colons dans cette troupe",
	"refus_explorateurs": "Il faut des explorateurs dans cette troupe",
	"refus_village": "Aucun village de votre couronne à moins de 3 km",
	"refus_ici": "On ne peut pas fonder ici : %s",
	"nom_fort": "Fort %s",
}
const NIVEAU_NOM := {"blockhaus": "blockhaus", "palissade": "fort à palissade", "bastion": "fort bastionné"}

const ETAT_DE_DEPART := {"etablissements": {}, "forts": {}, "chantiers": {}, "avis": [], "decouvertes": {}, "explorateurs": {}, "mandats": {}, "ia": {}, "possessions": {}}

static func preparer(monde) -> void:
	monde.etat["colonisation"] = ETAT_DE_DEPART.duplicate(true)

static func _complet(monde) -> Dictionary:
	var e: Dictionary = monde.etat["colonisation"]
	for k in ["decouvertes", "explorateurs", "mandats", "ia", "possessions"]:
		if not e.has(k):
			e[k] = {}
	return e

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
static var _generation_carte := 0

# Un lieu né en cours de partie (bourg promu ville) refait les listes gardées.
static func _carte_a_change() -> void:
	if _generation_carte != Carte.generation():
		_generation_carte = Carte.generation()
		_lieux_amerique = []
		_ports = []
		_ports_amerique = []

static func lieux_amerique() -> Array:
	_carte_a_change()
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
# releve : positions déjà relevées par _releve_armees (pour une boucle où les armées ne bougent pas).
static func _armees_pres(monde, x: float, y: float, d: float, arretees := false, releve = null) -> Array:
	var r := []
	for q in (releve if releve != null else _releve_armees(monde)):
		if arretees and q[3]:
			continue
		if _dist(q[1], q[2], x, y) < d:
			r.append({"id": q[0], "camp": q[4]})
	return r

# [id, x, y, en marche, camp] des armées qui ont une position, triées par id.
static func _releve_armees(monde) -> Array:
	var l := []
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for id in ids:
		var p := _position(monde, id)
		if not p.is_empty():
			l.append([id, p[0], p[1], _en_marche(monde, id), Troupes.armee(monde, id).camp])
	return l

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
		_explorer(monde)
		IA.jour(monde)
		if int(Temps.jour(monde)) % 5 == 0:
			_decouvertes(monde)
		_depots(monde)
		_chantiers(monde)
		_forts(monde)
		_croissance(monde)
	if Temps.nouveau_mois(monde):
		_mois(monde)
		_mandats(monde)
		IA.mois(monde)
		Possessions.mois(monde)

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
		if k == "ville":
			_promouvoir(monde, v)

# Bourg devenu ville (V250, bloc 122 coPromote) : un vrai lieu naît sur la carte, « co_<id> »,
# tenu par la couronne, avec ses pistes vers les deux ou trois lieux les plus proches que
# l'on rejoint par terre (600 km pour la première, 300 pour les autres). Il lève, se prend,
# rapporte et se rejoint comme une ville de 1607. Pas de lieu si une ville ou un bourg de
# la carte est à moins de 15 km (ni le site de fondation ni un village amérindien ne comptent).
const PISTES_MAX := 3
const PISTE_KM := [600.0, 300.0]
const PISTE_DETOUR := 1.12
const PISTE_TF := 0.75

static func _promouvoir(monde, v: Dictionary) -> void:
	if v.has("lieu"):
		return
	var et := etablissements(monde)
	var id := ""
	for u in et:
		if is_same(et[u], v):
			id = u
	if id == "":
		return
	var proches := []
	for lid in Carte.ids():
		var l := Carte.lieu(lid)
		if l.origine == "sites":
			continue
		var d := _dist(l.x, l.y, v.x, v.y)
		if d < Regles.DISTANCE_MIN and l.get("genre", "") != "n":
			v.lieu = ""
			return
		if d <= PISTE_KM[0] and not Carte.voisins(lid).is_empty():
			proches.append([d, lid])
	proches.sort()
	var lieu := "co_" + id
	var troncons := []
	for p in proches:
		if troncons.size() >= PISTES_MAX or p[0] > PISTE_KM[mini(troncons.size(), 1)]:
			break
		var l := Carte.lieu(p[1])
		if not monde.DOMAINES["marche"].mer_entre(v.x, v.y, l.x, l.y, true, true):
			troncons.append({"a": p[1], "b": lieu, "km": snappedf(p[0] * PISTE_DETOUR, 0.001), "type": "piste",
				"tf": PISTE_TF, "reseau": "colonie"})
	var ll := Carte.lon_lat(v.x, v.y)
	var fiche := {"id": lieu, "nom": v.nom, "lon": ll[0], "lat": ll[1], "maitre": v.camp, "taille": 1,
		"port": bool(v.get("port", false)) and monde.DOMAINES["mer"].Grille.mer_proche(v.x, v.y, 12.0) >= 0, "genre": "v", "fondation": 1607 + int(Temps.jour(monde) / 360.0),
		"note": TEXTES.note_promue}
	v.lieu = ""
	if Carte.ajouter_lieu(monde, fiche, troncons) == "":
		v.lieu = lieu
		_noter(monde, v.camp, TEXTES.promue % [v.nom, TEXTES.promue_port if fiche.port else ""])

static func _croissance(monde) -> void:
	var et := etablissements(monde)
	var releve := _releve_armees(monde)   # les armées ne bougent pas pendant la croissance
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
		for a in _armees_pres(monde, v.x, v.y, MENACE, false, releve):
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
	var releve := _releve_armees(monde)   # les armées ne bougent pas pendant le relevé des forts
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
		for a in _armees_pres(monde, f.x, f.y, Regles.FORT_ECARTS.secours, true, releve):
			if a.camp == f.camp:
				secours = true
		for a in _armees_pres(monde, f.x, f.y, Regles.FORT_ECARTS.siege, true, releve):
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
		elif not v.has("lieu"):   # ville d'une partie d'avant les lieux nés en cours de partie
			_promouvoir(monde, v)
		if str(v.get("lieu", "")) == "":   # une ville promue rapporte comme un lieu de la carte (économie)
			revenus[v.camp] = float(revenus.get(v.camp, 0.0)) + revenu_de(v)
	for camp in _tries(revenus):
		Economie.encaisser(monde, camp, revenus[camp])

# ---- Colons et explorateurs (V250, blocs 120, 121 et 124) ----
# Troupes sans combat levées dans un port (troupes_regles.SANS_COMBAT) : les colons fondent
# un village n'importe où (règle des 15 km, zones) ou rejoignent un village à 3 km ; les
# explorateurs voient plus loin et peuvent partir seuls vers l'inconnu. Surpris par une armée
# ennemie à moins de 5 km, ils se dispersent, avant toute bataille.

const TYPES_SANS_COMBAT := ["colons", "explorateurs"]
const REJOINDRE := 3.0
const PAS_EXPLORATION := [60.0, 110.0, 170.0, 230.0]
const DONNEES := "res://donnees/colonisation/colonisation.json"
static var _donnees := {}

static func donnees() -> Dictionary:
	if _donnees.is_empty():
		var lu = JSON.parse_string(FileAccess.get_file_as_string(DONNEES))
		_donnees = lu if lu is Dictionary else {"noms": {}, "decouvertes": [], "prime_decouverte": 25}
		for d in _donnees.decouvertes:
			var p := Carte.km(float(d.lon), float(d.lat))
			d["x"] = p[0]
			d["y"] = p[1]
	return _donnees

static func regiments(monde, armee: String, type: String) -> Array:
	return Troupes.armee(monde, armee).get("regiments", []).filter(func(r): return r.type == type)

static func sans_combat(monde, armee: String) -> bool:
	var r: Array = Troupes.armee(monde, armee).get("regiments", [])
	return not r.is_empty() and r.all(func(u): return u.type in TYPES_SANS_COMBAT)

static func refus_lever(monde, camp: String, d: Dictionary) -> String:
	var lieu = d.get("lieu")
	var type = d.get("type")
	if not (lieu is String and type is String) or Carte.lieu(lieu).is_empty():
		return TEXTES.mal_formee
	if not type in TYPES_SANS_COMBAT:
		return TEXTES.refus_type
	var l := Carte.lieu(lieu)
	if not Diplomatie.COURONNES.has(camp) or Troupes.maitre(monde, lieu) != camp or not bool(l.get("port", false)) \
			or Possessions.fiche(monde, lieu).independante:
		return TEXTES.refus_port
	if type == "explorateurs" and not en_amerique(l.x, l.y):
		return TEXTES.refus_amerique_explo
	var prix := int(Troupes.Regles.type_de(type).prix)
	if Economie.caisse(monde, camp) < prix:
		return TEXTES.refus_or % prix
	return ""

static func lever(monde, camp: String, d: Dictionary) -> String:
	var t := Troupes.Regles.type_de(d.type)
	if not Economie.payer(monde, camp, float(t.prix)):
		return ""
	var nom: String = "%s de %s" % [t.nom, Carte.lieu(d.lieu).nom]
	var id := Troupes.creer_armee(monde, camp, nom, d.lieu, {d.type: 1})
	_noter(monde, camp, TEXTES.colons_prets % [t.nom, Carte.lieu(d.lieu).nom])
	return id

# Où fonder avec des colons : le site libre le plus proche à 4 km, sinon là où ils sont.
static func _ou_fonder(monde, armee: String) -> Dictionary:
	var p := _position(monde, armee)
	if p.is_empty():
		return {}
	for s in sites_a_portee(monde, armee):
		if s.km <= 4.0:
			var l := Carte.lieu(s.id)
			return {"x": l.x, "y": l.y, "site": s.id}
	return {"x": p[0], "y": p[1], "site": ""}

static func raison_fonder_colons(monde, armee: String) -> String:
	if regiments(monde, armee, "colons").is_empty():
		return TEXTES.refus_colons
	var o := _ou_fonder(monde, armee)
	if o.is_empty():
		return TEXTES.refus_colons
	var camp: String = Troupes.armee(monde, armee).camp
	if o.site != "":
		var r := raison_fonder(monde, camp, o.site)
		return "" if r == "" else TEXTES.refus_ici % r
	var r := raison_ici(monde, camp, o.x, o.y)
	return "" if r == "" else TEXTES.refus_ici % r

# Raison du refus de fonder en un point hors des sites (distances, zones), "" si c'est possible.
static func raison_ici(monde, camp: String, x: float, y: float) -> String:
	var lieux := []
	for id in lieux_amerique():
		var l := Carte.lieu(id)
		lieux.append({"id": id, "nom": l.nom, "km": _dist(l.x, l.y, x, y)})
	var villages := []
	for id in _tries(etablissements(monde)):
		var v: Dictionary = etablissements(monde)[id]
		villages.append({"nom": v.nom, "km": _dist(v.x, v.y, x, y)})
	var r := Regles.raison_terrain(lieux, villages, "", false, "plaine", 0.0)
	if r == "":
		r = Regles.fondation_en_zone(x, y, camp, sources(monde)).raison
	return r

# Poste fondé par une armée en un point hors des sites (etFound du bloc 160) : 60 habitants.
# L'or est payé par l'appelant. Rend l'id de l'établissement.
static func fonder_poste(monde, camp: String, x: float, y: float, nom: String) -> String:
	var z := Regles.fondation_en_zone(x, y, camp, sources(monde))
	var id: String = monde.nouvel_id("cv")
	var pop: float = Regles.POSTE.pop
	etablissements(monde)[id] = {"nom": nom, "x": x, "y": y, "camp": camp, "ville": z.ville if z.ville != "" else id,
		"site": "", "port": false, "pop": pop, "palier": Regles.palier(pop),
		"grain": 2.0 * ceili(pop / 25.0), "famine": false, "exode": false, "jour": Temps.jour(monde)}
	_noter(monde, camp, TEXTES.fonde_poste % [nom, int(pop)])
	monde.DOMAINES["nations"].signaler_fondation(monde, camp, x, y)
	return id

static func _nom_colonie(monde, camp: String, ville: String) -> String:
	var pris := {}
	for id in etablissements(monde):
		pris[etablissements(monde)[id].nom] = true
	for id in Carte.ids():
		pris[str(Carte.lieu(id).get("nom", ""))] = true
	for n in donnees().noms.get(camp, []):
		if not pris.has(n):
			return n
	var b := str(Carte.lieu(ville).get("nom", "Colonie"))
	for pre in ["Nouveau-", "Petit-", "Haut-", "Bas-", "Port-"]:
		if not pris.has(pre + b):
			return pre + b
	return "%s %d" % [b, etablissements(monde).size() + 1]

# Un régiment de colons devient une ferme (ses hommes, +150 sur un site favorable).
static func fonder_colons(monde, armee: String) -> String:
	var a := Troupes.armee(monde, armee)
	var u: Dictionary = regiments(monde, armee, "colons")[0]
	var o := _ou_fonder(monde, armee)
	var camp: String = a.camp
	var z := Regles.fondation_en_zone(o.x, o.y, camp, sources(monde))
	var ville: String = z.ville
	var nom := str(Carte.lieu(o.site).nom) if o.site != "" else _nom_colonie(monde, camp, ville)
	var pop: float = roundf(float(u.hommes)) + (Regles.BONUS_SITE if o.site != "" else 0)
	var id: String = monde.nouvel_id("cv")
	etablissements(monde)[id] = {"nom": nom, "x": o.x, "y": o.y, "camp": camp, "ville": ville if ville != "" else id,
		"site": o.site, "port": bool(Carte.lieu(o.site).get("port", false)) if o.site != "" else false, "pop": pop,
		"palier": Regles.palier(pop), "grain": 2.0 * ceili(pop / 25.0), "famine": false, "exode": false, "jour": Temps.jour(monde)}
	_retirer_regiment(monde, armee, u)
	_noter(monde, camp, TEXTES.fonde_colons % [nom, TEXTES.site_favorable if o.site != "" else "",
		str(Carte.lieu(ville).get("nom", nom)), int(pop)])
	monde.DOMAINES["nations"].signaler_fondation(monde, camp, o.x, o.y)
	return id

static func village_a_rejoindre(monde, armee: String) -> String:
	var p := _position(monde, armee)
	if p.is_empty() or regiments(monde, armee, "colons").is_empty():
		return ""
	var camp: String = Troupes.armee(monde, armee).camp
	for id in _tries(etablissements(monde)):
		var v: Dictionary = etablissements(monde)[id]
		if v.camp == camp and v.palier != "ville" and _dist(v.x, v.y, p[0], p[1]) < REJOINDRE:
			return id
	return ""

static func rejoindre(monde, armee: String) -> void:
	var id := village_a_rejoindre(monde, armee)
	var u: Dictionary = regiments(monde, armee, "colons")[0]
	var v := etablissement(monde, id)
	v.pop += roundf(float(u.hommes))
	_palier(monde, v)
	_retirer_regiment(monde, armee, u)
	_noter(monde, v.camp, TEXTES.rejoint % [int(u.hommes), v.nom, int(v.pop)])

static func _retirer_regiment(monde, armee: String, u: Dictionary) -> void:
	var a := Troupes.armee(monde, armee)
	a.regiments.erase(u)
	if a.regiments.is_empty():
		_supprimer(monde, armee)

static func _supprimer(monde, armee: String) -> void:
	Troupes.armees(monde).erase(armee)
	_complet(monde).explorateurs.erase(armee)

# Rencontre signalée par la marche (bataille.gd) : une troupe sans combat n'en livre
# jamais ; face à une vraie troupe ennemie elle se disperse, deux troupes sans combat
# s'ignorent. Rend vrai si la rencontre est réglée ainsi (pas de bataille).
static func rencontre_sans_combat(monde, a: String, b: String) -> bool:
	var ca := sans_combat(monde, a)
	var cb := sans_combat(monde, b)
	if not ca and not cb:
		return false
	if ca != cb:
		var civ := a if ca else b
		var x := Troupes.armee(monde, civ)
		_noter(monde, x.camp, TEXTES.disperses % [x.nom, roundi(Troupes.effectif(monde, civ))])
		_supprimer(monde, civ)
	return true

# Ordre « Explorer » : la troupe part seule vers l'inconnu le plus proche, par étapes.
static func refus_explorer(monde, armee: String) -> String:
	return TEXTES.refus_explorateurs if regiments(monde, armee, "explorateurs").is_empty() else ""

static func explorer(monde, armee: String, oui: bool) -> void:
	if oui:
		_complet(monde).explorateurs[armee] = -1
		_etape_exploration(monde, armee)
	else:
		_complet(monde).explorateurs.erase(armee)

static func explore(monde, armee: String) -> bool:
	return _complet(monde).explorateurs.has(armee)

static func _explorer(monde) -> void:
	var e := _complet(monde)
	for id in _tries(e.explorateurs):
		if not Troupes.armees(monde).has(id):
			e.explorateurs.erase(id)
		elif not _en_marche(monde, id):
			_etape_exploration(monde, id)

static func _etape_exploration(monde, armee: String) -> void:
	var p := _position(monde, armee)
	var a := Troupes.armee(monde, armee)
	if p.is_empty():
		return
	var Ex = monde.DOMAINES["exploration"]
	var Ma = monde.DOMAINES["marche"]
	var jour := int(Temps.jour(monde))
	# D'abord un lieu inconnu par les routes (la marche libre coûte bien plus cher à suivre).
	var lieux := []
	for id in lieux_amerique():
		var l := Carte.lieu(id)
		var d := _dist(l.x, l.y, p[0], p[1])
		if d > 2.0 and d <= PAS_EXPLORATION[-1] and not Ex.connue(monde, a.camp, l.x, l.y):
			lieux.append([d, id])
	lieux.sort()
	for e in lieux.slice(0, 6):
		if not Ma.apercu(monde, armee, e[1]).has("refus"):
			Ma.marcher(monde, armee, e[1])
			_complet(monde).explorateurs[armee] = jour
			return
	for r in PAS_EXPLORATION:
		for q in 24:
			var an := (q + float((jour * 7 + armee.hash()) % 24) * 0.9 / 24.0) / 24.0 * TAU
			var x: float = p[0] + cos(an) * r
			var y: float = p[1] + sin(an) * r
			if Ex.connue(monde, a.camp, x, y) or not en_amerique(x, y):
				continue
			if not Ma.apercu(monde, armee, [x, y]).has("refus"):
				Ma.marcher(monde, armee, [x, y])
				_complet(monde).explorateurs[armee] = jour
				return
	_complet(monde).explorateurs.erase(armee)
	_noter(monde, a.camp, TEXTES.plus_d_inconnu % a.nom)

# Découvertes nommées (CO_DECOUV) : au premier camp qui voit le lieu, 25 or et l'avis.
static func _decouvertes(monde) -> void:
	var e := _complet(monde)
	var Ex = monde.DOMAINES["exploration"]
	var camps := Diplomatie.COURONNES.duplicate()
	for d in donnees().decouvertes:
		if e.decouvertes.has(d.id):
			continue
		for c in camps:
			if Ex.connue(monde, c, d.x, d.y):
				e.decouvertes[d.id] = {"camp": c, "jour": int(Temps.jour(monde))}
				var prime := int(donnees().get("prime_decouverte", 25))
				Economie.encaisser(monde, c, float(prime))
				_noter(monde, c, TEXTES.decouverte % [d.nom, d.texte, prime])
				break

# Découvertes faites : [{id, nom, x, y, camp, jour}], pour l'écran et la carte.
static func decouvertes(monde) -> Array:
	var e := _complet(monde)
	var o := []
	for d in donnees().decouvertes:
		if e.decouvertes.has(d.id):
			o.append({"id": d.id, "nom": d.nom, "x": d.x, "y": d.y, "texte": d.texte,
				"camp": e.decouvertes[d.id].camp, "jour": e.decouvertes[d.id].jour})
	return o

# Ports où la couronne peut lever : [{id, nom, amerique, taille}], ceux d'Amérique
# d'abord, les plus grands en tête.
static var _ports: Array = []
static var _ports_amerique: Array = []
static func ports_de_levee(monde, camp: String, amerique_seule := false) -> Array:
	return ports_par_camp(monde, amerique_seule).get(camp, [])

# Les mêmes listes pour toutes les couronnes, en un seul passage sur les ports.
static func ports_par_camp(monde, amerique_seule := false) -> Dictionary:
	_carte_a_change()
	if _ports.is_empty():
		_ports = Carte.ids().filter(func(id): return bool(Carte.lieu(id).get("port", false)))
		_ports_amerique = _ports.filter(func(id): return en_amerique(Carte.lieu(id).x, Carte.lieu(id).y))
	var par := {}
	for id in (_ports_amerique if amerique_seule else _ports):
		var camp: String = Troupes.maitre(monde, id)
		if camp == "":
			continue
		var l := Carte.lieu(id)
		if not par.has(camp):
			par[camp] = []
		par[camp].append({"id": id, "nom": str(l.nom), "amerique": en_amerique(l.x, l.y), "taille": int(l.get("taille", 0))})
	for camp in par:
		par[camp].sort_custom(func(a, b):
			if a.amerique != b.amerique:
				return a.amerique
			return a.taille > b.taille if a.taille != b.taille else a.nom < b.nom)
	return par

# ---- Mandats du gouverneur, effets des forts, abandon de chantier (V250, chantier X1) ----

const MANDATS := ["libre", "secours", "export"]
const MANDAT_RESERVE := 100.0
const DEPOT := 4.0

# Mandat d'un établissement : {mode, ventes, depenses}. « libre » : gestion directe.
static func mandat(monde, id: String) -> Dictionary:
	return _complet(monde).mandats.get(id, {"mode": "libre", "ventes": 0, "depenses": 0}).duplicate()

static func raison_mandat(monde, id: String, mode: String) -> String:
	if not mode in MANDATS:
		return "Commande mal formée"
	if mode != "libre" and en_guerre(monde, id):
		return TEXTES.refus_mandat_guerre
	return ""

static func donner_mandat(monde, id: String, mode: String) -> void:
	var m := mandat(monde, id)
	m.mode = mode
	_complet(monde).mandats[id] = m

# Au mois : « secours » achète des vivres sous deux mois de réserve en gardant 100 or ;
# « export » vend un mois de vivres dès trois en réserve, sans déficit. Rien pendant un conflit.
static func _mandats(monde) -> void:
	var ms: Dictionary = _complet(monde).mandats
	for id in _tries(ms):
		var v := etablissement(monde, id)
		var m: Dictionary = ms[id]
		if v.is_empty() or v.palier == "ville":
			ms.erase(id)
			continue
		if m.mode == "libre" or en_guerre(monde, id):
			continue
		var b := budget(monde, id)
		if m.mode == "secours" and b.stock < b.besoin * 2:
			var cout := float(Regles.cout_vivres(v.pop))
			if Economie.caisse(monde, v.camp) >= MANDAT_RESERVE + cout and livrer_vivres(monde, id):
				m.depenses = int(m.depenses) + int(cout)
		elif m.mode == "export" and not v.famine and b.stock >= 3 * b.besoin and b.solde >= 0:
			v.grain = b.stock - b.besoin
			var gain := maxi(1, b.besoin / 2)
			Economie.encaisser(monde, v.camp, float(gain))
			m.ventes = int(m.ventes) + gain

# Chaque jour, un fort voit autour de lui et ravitaille les armées amies à 4 km (dépôt).
static func _depots(monde) -> void:
	var fo := forts(monde)
	var Ex = monde.DOMAINES["exploration"]
	var Rv = monde.DOMAINES["ravitaillement"]
	for id in _tries(fo):
		var f: Dictionary = fo[id]
		if int(Temps.jour(monde)) % 10 == 0:   # le fort ne bouge pas : sa vue se refait tous les dix jours
			Ex.decouvrir(monde, f.camp, f.x, f.y, float(Regles.FORTS[f.niveau].vue))
		for a in _armees_pres(monde, f.x, f.y, DEPOT):
			if f.vivres <= 1.0 or a.camp != f.camp or sans_combat(monde, a.id):
				continue
			var n: int = Troupes.armee(monde, a.id).get("regiments", []).size()
			var pris: float = Rv.recevoir(monde, a.id, minf(f.vivres * 4.0, n * 4.0))
			f.vivres -= pris / 4.0

# Fort hostile qui tient les abords (8 km) d'un point pour ce camp : son id, ou "".
# Lu par la marche quand elle voudra ralentir l'ennemi (V250 : vitesse × 0,6).
static func fort_qui_controle(monde, x: float, y: float, camp: String) -> String:
	var fo := forts(monde)
	for id in _tries(fo):
		var f: Dictionary = fo[id]
		if f.garnison > 0 and _hostiles(monde, f.camp, camp) and _dist(f.x, f.y, x, y) < Regles.FORT_ECARTS.controle:
			return id
	return ""

# Défense d'un camp qui livre bataille à 3 km de son fort (V250 : × 1,25 à × 2). 1 sinon.
static func defense_fort(monde, x: float, y: float, camp: String) -> float:
	var id := _fort_pres(monde, x, y, Regles.FORT_ECARTS.secours, camp)
	return float(Regles.FORTS[forts(monde)[id].niveau].defense) if id != "" else 1.0

static func abandonner_chantier(monde, armee: String) -> void:
	var ch: Dictionary = _e(monde)["chantiers"]
	if ch.has(armee):
		_noter(monde, Troupes.armee(monde, armee).camp, TEXTES.chantier_abandonne)
		ch.erase(armee)
