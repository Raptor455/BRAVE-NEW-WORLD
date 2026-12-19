extends RefCounted

# Lecture de l'état pour le calque des armées (calques/40_armees.gd).
# Rien ici n'écrit dans le monde : ces fonctions rendent des copies prêtes à dessiner.

const Lecture = preload("res://affichage/lecture.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Ambiance = preload("res://affichage/lecture_ambiance.gd")

# Planches de figurines (art_militaire/) : préfixe par couronne, ivoire pour les autres camps.
const PREFIXES := {"fra": "", "esp": "esp-", "ang": "ang-"}
# Planche et allure de chaque genre d'unité ; l'artillerie suit sans figurine.
const PLANCHES := {"cavalerie": "cuirassiers", "cavalerie légère": "legers", "infanterie": "infanterie", "tirailleurs": "infanterie"}
const RANGS_MAX := 40         # comme l'ancien jeu : 3 rangs de loin, 6 de près, 40 de très près

# Armées de campagne et compagnies, celles du joueur en dernier (dessinées par-dessus) :
# les pions de Lecture, plus { marche, vers (prochain point de route), lieu (id, "" en route),
# taille (de la ville où elle se tient), rangs [planche…], tenues [tenue de l'atelier ou {}, alignées sur rangs],
# enseigne (tenue du premier régiment sur modèle, ou {}), prefixe, siege, bataille, compagnie (une compagnie libre, pas
# celle du joueur : pastille « C »), recrue (sous contrat avec le camp du joueur) }.
static func armees(monde, camp_du_joueur := "") -> Array:
	var compagnies := Lecture.compagnies(monde)
	var au_combat := {}
	for inst in Lecture.Bataille.en_cours(monde):
		for cote in inst.ids:
			for aid in cote:
				au_combat[str(aid)] = true
	var autres := []
	var miennes := []
	for p in Lecture.pions(monde):
		var etapes: Array = Lecture.Marche.armee(monde, p.id).get("etapes", []) if p.genre == "armee" else []
		p.marche = not etapes.is_empty() and not Lecture.Troupes.arretee(monde, p.id)
		p.vers = Lecture.depuis_km(etapes[0].x, etapes[0].y) if p.marche else p.p
		p.lieu = Lecture.Marche.lieu(monde, p.id) if p.genre == "armee" else ""
		p.taille = maxi(0, int(Carte.lieu(p.lieu).get("taille", 0))) if p.lieu != "" else 0
		var regs: Array = Lecture.Troupes.armee(monde, p.id).get("regiments", []) if p.genre == "armee" else []
		p.rangs = rangs(regs) if p.genre == "armee" else ["infanterie"]
		p.tenues = tenues(monde, regs)
		p.enseigne = enseigne(monde, regs)
		p.prefixe = PREFIXES.get(p.camp, "emp-")
		var s: Dictionary = Lecture.Sieges.siege(monde, p.lieu) if p.lieu != "" else {}
		p.siege = str(s.get("camp", "")) == p.camp
		p.bataille = au_combat.has(p.id)
		p.compagnie = compagnies.has(p.camp) and p.camp != camp_du_joueur
		p.recrue = p.compagnie and camp_du_joueur != "" \
			and str(compagnies[p.camp].get("contrat", {}).get("pays", "")) == camp_du_joueur
		(miennes if p.camp == camp_du_joueur else autres).append(p)
	return autres + miennes

# Champ de vision du joueur (bloc 018, visOfArmy) : 2 vue, 1 aperçue au loin (dans la
# bande au-delà de la portée), 0 cachée. Distances en km, comme l'ancien jeu.
# sources : [{k (Vector2 km), r, R}], voir en_km().
static func niveau_vu(k: Vector2, sources: Array) -> int:
	var n := 0
	for s in sources:
		var d: float = k.distance_to(s.k)
		if d <= float(s.r):
			return 2
		if d < float(s.R):
			n = 1
	return n

# Sources de vision de lecture_ambiance.gd ({p carte, r, R}) ramenées en km.
static func en_km(sources: Array) -> Array:
	return sources.map(func(s): return {"k": _km(s.p), "r": s.r, "R": s.R})

static func _km(p: Vector2) -> Vector2:
	var q := Lecture.en_km(p)
	return Vector2(q[0], q[1])

# Armées que le joueur voit : les siennes et celles de ses alliés de vue (camps_amis) et les
# compagnies libres toujours ; les autres seulement dans son champ de vision, marquées
# « incertain » quand elles ne sont qu'aperçues (un « ? » sur la carte, etat_major.gd:363).
# Sans camp (spectateur), toutes. sources : en km (en_km).
static func vues(liste: Array, amis: Array, sources: Array) -> Array:
	if amis.is_empty():
		return liste
	var r := []
	for a in liste:
		if not (amis.has(a.camp) or a.compagnie):
			var n := niveau_vu(_km(a.p), sources)
			if n == 0:
				continue
			a.incertain = n == 1
		r.append(a)
	return r

# Ordre de marche d'une armée : la cavalerie en tête, puis les gens de pied,
# une planche par régiment, RANGS_MAX au plus.
static func rangs(regiments: Array) -> Array:
	var r := _ordre(regiments).map(func(x): return x[0])
	return r if not r.is_empty() else ["infanterie"]

# [planche, régiment] dans l'ordre de marche.
static func _ordre(regiments: Array) -> Array:
	var tete := []
	var pied := []
	for u in regiments:
		var type := str(u.get("type", ""))
		var planche: String = "piquiers" if type in ["piquiers", "tercio"] else str(PLANCHES.get(Regles.type_de(type).get("genre", "infanterie"), ""))
		if planche in ["cuirassiers", "legers"]:
			tete.append([planche, u])
		elif planche != "":
			pied.append([planche, u])
	return (tete + pied).slice(0, RANGS_MAX)

# Tenue de l'atelier de chaque rang ({} : celle de la couronne), alignée sur rangs().
static func tenues(monde, regiments: Array) -> Array:
	return _ordre(regiments).map(func(x): return Atelier.tenue_du_regiment(monde, x[1]))

# Enseigne portée en tête de colonne : celle du premier régiment levé sur modèle, ou {}.
static func enseigne(monde, regiments: Array) -> Dictionary:
	for x in _ordre(regiments):
		var t := Atelier.tenue_du_regiment(monde, x[1])
		if not t.is_empty():
			return t
	return {}

# Flottes : celles de Lecture, plus « charge » (des troupes à bord, navire ventru).
static func flottes(monde) -> Array:
	var liste := Lecture.flottes(monde)
	for f in liste:
		f.charge = int(f.troupes) > 0
	return liste

# Flottes des autres camps (V250, marine.cjs) : nommées seulement à portée de vue d'une
# flotte, d'une armée ou d'un port du camp (« voiles inconnues » sinon) ; hostiles si leur
# pavillon est en guerre avec le camp. Ajoute « vue » et « hostile » à chaque flotte.
const VUE_KM := 120.0

static var _yeux := []
static var _yeux_cle := []

static func identifier(monde, camp: String, flottes_: Array) -> void:
	var Mer = monde.DOMAINES["mer"]
	if camp == "" or flottes_.all(func(f): return f.camp == camp):
		for f in flottes_:
			f.hostile = false
			f.vue = true
		return
	var cle := [monde.tick, camp]
	if cle != _yeux_cle:
		_yeux_cle = cle
		_yeux = _points_de_vue(monde, camp)
	var yeux := _yeux
	for f in flottes_:
		var e: Dictionary = Mer.flotte(monde, f.id)
		f.hostile = f.camp != camp and monde.DOMAINES["diplomatie"].en_guerre_de(monde, camp, f.camp)
		f.vue = f.camp == camp
		var q := Vector2(e.get("x", 0.0), e.get("y", 0.0))
		for y in yeux:
			if not f.vue and q.distance_squared_to(y) < VUE_KM * VUE_KM:
				f.vue = true

static func _points_de_vue(monde, camp: String) -> Array:
	var Mer = monde.DOMAINES["mer"]
	var yeux := []
	for id in Mer.flottes(monde):
		var f: Dictionary = Mer.flotte(monde, id)
		if f.camp == camp:
			yeux.append(Vector2(f.x, f.y))
	var Marche = monde.DOMAINES["marche"]
	for id in monde.DOMAINES["troupes"].armees(monde):
		if monde.DOMAINES["troupes"].armee(monde, id).camp == camp:
			var p: Array = Marche.position(monde, id)
			if p.size() == 2:
				yeux.append(Vector2(p[0], p[1]))
	for port in Mer.Grille.ports():
		if monde.DOMAINES["sieges"].maitre(monde, port) == camp:
			var m: Array = Mer.Grille.mouillage(port)
			yeux.append(Vector2(m[0], m[1]))
	return yeux

# Déplacement sans à-coup (position_dessinee de l'ancien jeu) : le point dessiné
# part de là où il était à la dernière lecture et rejoint le point de la simulation
# en « duree » secondes, l'intervalle observé entre deux pas. Il ne s'arrête donc
# plus entre deux pas. Un saut (embarquement, repli) est immédiat.
static func entre(de: Vector2, cible: Vector2, ecoule: float, duree: float, saut := 40.0) -> Vector2:
	if de == Vector2.INF or de.distance_to(cible) > saut:
		return cible
	return de.lerp(cible, clampf(ecoule / maxf(duree, 0.001), 0.0, 1.0))

# Intervalle prévu jusqu'au prochain pas : moyenne glissante des intervalles observés.
# Après une pause ou une halte (intervalle bien plus long), on repart de la mesure.
static func duree_suivante(avant: float, observe: float) -> float:
	if avant <= 0.0 or observe > 2.0 * avant:
		return clampf(observe, 0.05, 0.6) if observe <= 0.6 else 0.3
	return clampf(lerpf(avant, observe, 0.5), 0.05, 0.6)
