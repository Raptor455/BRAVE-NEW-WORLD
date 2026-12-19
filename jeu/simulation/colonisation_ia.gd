extends RefCounted

# IA de colonisation des couronnes jouées par l'ordinateur (V250, blocs 125 et 160) :
# chaque mois, ses colons fondent, rejoignent ou marchent vers un site libre ; ses
# explorateurs explorent ; elle lève dans son plus grand port d'Amérique ; elle secourt
# son village affamé et bâtit un blockhaus près de ses établissements. Sans hasard.

const Colonisation = preload("res://simulation/colonisation.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Regles = preload("res://simulation/colonisation_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")

const SITE_MAX := 120.0
const EXPLO_DELAI := 720
const FORT_PRES := 30.0
const FORT_ECART := 25.0
const SANS_SITE := 180
# Explorateurs de l'ordinateur en troupe sur la carte : coupés. Même après le correctif des
# rencontres, une troupe toujours en marche coûte encore environ 1 s de calcul par an de
# partie sans écran (marche, lignes), et le test d'un an doit tenir en 3 s. L'ordinateur
# explore à la place avec un éclaireur sans troupe (plus bas, « jour »).
const EXPLORATEURS := false

static func mois(monde) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var par_camp := {}
	for id in _tries(Troupes.armees(monde)):
		var c: String = Troupes.armee(monde, id).camp
		if Diplomatie.COURONNES.has(c) and not Diplomatie.joue_par_un_joueur(e, c):
			if not par_camp.has(c):
				par_camp[c] = []
			par_camp[c].append(id)
	var ports_amerique := Colonisation.ports_par_camp(monde, true)
	for camp in Diplomatie.COURONNES:
		if Diplomatie.joue_par_un_joueur(e, camp):
			continue
		var ports: Array = ports_amerique.get(camp, [])
		var villages := _villages(monde, camp)
		if ports.is_empty() and villages.is_empty():
			continue
		_secours(monde, camp)
		var colons := []
		var explorateurs := []
		for id in par_camp.get(camp, []):
			var a := Troupes.armee(monde, id)
			if not Colonisation.regiments(monde, id, "colons").is_empty():
				colons.append(id)
			elif not Colonisation.regiments(monde, id, "explorateurs").is_empty():
				explorateurs.append(id)
			elif not villages.is_empty() and not a.get("place", false):
				_fort(monde, camp, id, villages)
		for id in colons:
			_colons(monde, camp, id)
		for id in explorateurs:
			if not Colonisation.explore(monde, id) and not monde.DOMAINES["marche"].en_marche(monde, id) \
					and monde.DOMAINES["mer"].a_bord(monde, id) == "":
				Colonisation.explorer(monde, id, true)
		_lever(monde, camp, ports, colons.size(), explorateurs.size(), villages.size())

static func _tries(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k

static func _villages(monde, camp: String) -> Array:
	var et := Colonisation.etablissements(monde)
	return _tries(et).filter(func(id): return et[id].camp == camp)

static func _secours(monde, camp: String) -> void:
	var et := Colonisation.etablissements(monde)
	var affames := _villages(monde, camp).filter(func(id): return et[id].famine and not Colonisation.en_guerre(monde, id))
	affames.sort_custom(func(a, b): return et[a].pop > et[b].pop)
	for id in affames:
		if Economie.caisse(monde, camp) < 200 + Regles.cout_vivres(et[id].pop):
			return
		Colonisation.livrer_vivres(monde, id)

static func _colons(monde, camp: String, id: String) -> void:
	var Ma = monde.DOMAINES["marche"]
	if Ma.en_marche(monde, id) or monde.DOMAINES["mer"].a_bord(monde, id) != "":
		return
	if Colonisation.raison_fonder_colons(monde, id) == "":
		Colonisation.fonder_colons(monde, id)
		return
	if Colonisation.village_a_rejoindre(monde, id) != "":
		Colonisation.rejoindre(monde, id)
		return
	var ia: Dictionary = monde.etat.colonisation.ia
	if int(Temps.jour(monde)) < int(ia.get(camp + ":sans_site", 0)):
		return
	var s := _site(monde, camp, id)
	if s.is_empty():
		ia[camp + ":sans_site"] = int(Temps.jour(monde)) + SANS_SITE
	else:
		Ma.marcher(monde, id, [s.x, s.y])

# Le site de 1607 libre le plus proche (400 km), où la couronne peut fonder.
# Le site libre le plus proche où fonder (lu aussi par l'écran des colonies), {} au-delà de SITE_MAX.
static func meilleur_site(monde, camp: String, armee: String) -> Dictionary:
	return _site(monde, camp, armee)

static func _site(monde, camp: String, armee: String, p: Array = []) -> Dictionary:
	if armee != "":
		p = monde.DOMAINES["marche"].position(monde, armee)
	if p.is_empty():
		return {}
	var pris := {}
	for v in Colonisation.etablissements(monde).values():
		pris[v.site] = true
	# du plus proche au plus loin : on ne juge (chemin compris) que jusqu'au premier possible
	var proches := []
	for i in _sites().size():
		var sid: String = _sites()[i]
		if pris.has(sid):
			continue
		var l := Carte.lieu(sid)
		var d := Vector2(l.x - p[0], l.y - p[1]).length()
		if d < SITE_MAX:
			proches.append([d, i, sid])
	proches.sort()
	for c in proches:
		var l := Carte.lieu(c[2])
		if Colonisation.raison_fonder(monde, camp, c[2]) == "" \
				and (armee == "" or not monde.DOMAINES["marche"].apercu(monde, armee, [l.x, l.y]).has("refus")):
			return {"id": c[2], "x": l.x, "y": l.y}
	return {}

# Sites de 1607 (la carte ne change pas en cours de partie).
static var _liste_sites: Array = []

static func _sites() -> Array:
	if _liste_sites.is_empty():
		_liste_sites = Carte.ids().filter(func(id): return Carte.lieu(id).origine == "sites")
	return _liste_sites

static func _lever(monde, camp: String, ports: Array, n_colons: int, n_explo: int, n_villages: int) -> void:
	if ports.is_empty():
		return
	var ia: Dictionary = monde.etat.colonisation.ia
	var g := Economie.caisse(monde, camp)
	var jour := int(Temps.jour(monde))
	var annees := jour / 360
	var d := {"lieu": ports[0].id, "type": "colons"}
	var sans_site := jour < int(ia.get(camp + ":sans_site", 0))
	if not sans_site and g >= 200 and n_colons < (2 if g > 700 else 1) and n_villages < 3 + 3 * annees:
		var l := Carte.lieu(d.lieu)
		if _site(monde, camp, "", [l.x, l.y]).is_empty():
			ia[camp + ":sans_site"] = jour + SANS_SITE
		elif Colonisation.refus_lever(monde, camp, d) == "":
			Colonisation.lever(monde, camp, d)
		return
	d.type = "explorateurs"
	if g >= 350 and n_explo == 0 and not ia.has(camp + ":eclaireur") and jour >= int(ia.get(camp + ":explo", 0)) \
			and Colonisation.refus_lever(monde, camp, d) == "":
		if EXPLORATEURS:
			Colonisation.lever(monde, camp, d)
			ia[camp + ":explo"] = jour + EXPLO_DELAI
		elif Economie.payer(monde, camp, float(Troupes.Regles.type_de("explorateurs").prix)):
			ia[camp + ":explo"] = jour + EXPLO_DELAI
			var l := Carte.lieu(d.lieu)
			ia[camp + ":eclaireur"] = {"x": float(l.x), "y": float(l.y), "pret": jour}

# ---- Explorateurs de l'ordinateur, sans troupe sur la carte (V250, bloc 125) ----
# Une troupe toujours en marche coûte cher à suivre ; l'ordinateur explore donc par sauts :
# tous les cinq jours, son éclaireur va vers l'inconnu le plus proche (60 ou 110 km, sinon
# 170 ou 230 km), par terre seulement, au pas des civils (20 km par jour), et voit à 60 km
# au milieu et au bout du saut. Plus d'inconnu à sa portée : il rentre ; un autre part au
# plus tôt deux ans après le premier. Sans hasard.
const ECLAIREUR_PAS := 5
const ECLAIREUR_KM_JOUR := 20.0

static func jour(monde) -> void:
	var jour_ := int(Temps.jour(monde))
	if jour_ % ECLAIREUR_PAS != 0:
		return
	var ia: Dictionary = monde.etat.colonisation.ia
	for camp in Diplomatie.COURONNES:
		var cle: String = camp + ":eclaireur"
		if not ia.has(cle) or jour_ < int(ia[cle].pret):
			continue
		if Diplomatie.joue_par_un_joueur(monde.etat.diplomatie, camp):
			ia.erase(cle)
			continue
		var e: Dictionary = ia[cle]
		var but := saut_d_eclaireur(monde, camp, e.x, e.y, jour_)
		if but.is_empty():
			ia.erase(cle)
			continue
		var Ex = monde.DOMAINES["exploration"]
		var vue: float = Ex.PORTEE.explorateurs
		Ex.decouvrir(monde, camp, (e.x + but[0]) * 0.5, (e.y + but[1]) * 0.5, vue)
		Ex.decouvrir(monde, camp, but[0], but[1], vue)
		var km := Vector2(but[0] - e.x, but[1] - e.y).length()
		ia[cle] = {"x": but[0], "y": but[1], "pret": jour_ + maxi(ECLAIREUR_PAS, ceili(km / ECLAIREUR_KM_JOUR))}

# Le point inconnu le plus proche que l'éclaireur atteint par terre, [x, y], ou [].
static func saut_d_eclaireur(monde, camp: String, x: float, y: float, jour_: int) -> Array:
	var Ex = monde.DOMAINES["exploration"]
	var Ma = monde.DOMAINES["marche"]
	for r in Colonisation.PAS_EXPLORATION:
		for q in 24:
			var an := (q + float((jour_ * 7 + camp.hash()) % 24) * 0.9 / 24.0) / 24.0 * TAU
			var bx: float = x + cos(an) * r
			var by: float = y + sin(an) * r
			if Ex.connue(monde, camp, bx, by) or not Colonisation.en_amerique(bx, by) or Grille.en_mer(bx, by):
				continue
			if not Ma.mer_entre(x, y, bx, by, true, false):
				return [bx, by]
	return []

# Une armée de campagne arrêtée à 30 km d'un établissement sans fort à 25 km bâtit un blockhaus.
static func _fort(monde, camp: String, armee: String, villages: Array) -> void:
	var p: Array = monde.DOMAINES["marche"].position(monde, armee)
	if p.is_empty() or monde.DOMAINES["marche"].en_marche(monde, armee) or not Colonisation.en_amerique(p[0], p[1]):
		return
	if not Colonisation.chantier(monde, armee).is_empty() or Colonisation.raison_chantier(monde, armee) != "":
		return
	var et := Colonisation.etablissements(monde)
	var pres := ""
	for id in villages:
		if Vector2(et[id].x - p[0], et[id].y - p[1]).length() < FORT_PRES:
			pres = id
			break
	if pres == "":
		return
	for f in Colonisation.forts(monde).values():
		if f.camp == camp and Vector2(f.x - et[pres].x, f.y - et[pres].y).length() < FORT_ECART:
			return
	var c := Colonisation.chantier_possible(monde, armee)
	if c.is_empty() or c.depuis != "":
		return
	var cout := Colonisation.cout_chantier(monde, armee, c.niveau, c.depuis)
	if Economie.caisse(monde, camp) >= float(cout.or) + 40.0:
		Colonisation.commencer_fort(monde, armee, c.niveau, c.depuis)
