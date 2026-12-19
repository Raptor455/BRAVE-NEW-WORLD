extends RefCounted

# Lecture de l'état pour le calque des armées (calques/40_armees.gd).
# Rien ici n'écrit dans le monde : ces fonctions rendent des copies prêtes à dessiner.

const Lecture = preload("res://affichage/lecture.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Carte = preload("res://simulation/carte.gd")

# Planches de figurines (art_militaire/) : préfixe par couronne, ivoire pour les autres camps.
const PREFIXES := {"fra": "", "esp": "esp-", "ang": "ang-"}
# Planche et allure de chaque genre d'unité ; l'artillerie suit sans figurine.
const PLANCHES := {"cavalerie": "cuirassiers", "cavalerie légère": "legers", "infanterie": "infanterie", "tirailleurs": "infanterie"}
const RANGS_MAX := 40         # comme l'ancien jeu : 3 rangs de loin, 6 de près, 40 de très près

# Armées de campagne et compagnies, celles du joueur en dernier (dessinées par-dessus) :
# les pions de Lecture, plus { marche, vers (prochain point de route), lieu (id, "" en route),
# taille (de la ville où elle se tient), rangs [planche…], prefixe, siege, bataille, compagnie (une compagnie libre, pas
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
		p.rangs = rangs(Lecture.Troupes.armee(monde, p.id).get("regiments", [])) if p.genre == "armee" else ["infanterie"]
		p.prefixe = PREFIXES.get(p.camp, "emp-")
		var s: Dictionary = Lecture.Sieges.siege(monde, p.lieu) if p.lieu != "" else {}
		p.siege = str(s.get("camp", "")) == p.camp
		p.bataille = au_combat.has(p.id)
		p.compagnie = compagnies.has(p.camp) and p.camp != camp_du_joueur
		p.recrue = p.compagnie and camp_du_joueur != "" \
			and str(compagnies[p.camp].get("contrat", {}).get("pays", "")) == camp_du_joueur
		(miennes if p.camp == camp_du_joueur else autres).append(p)
	return autres + miennes

# Ordre de marche d'une armée : la cavalerie en tête, puis les gens de pied,
# une planche par régiment, RANGS_MAX au plus.
static func rangs(regiments: Array) -> Array:
	var tete := []
	var pied := []
	for u in regiments:
		var type := str(u.get("type", ""))
		var planche: String = "piquiers" if type in ["piquiers", "tercio"] else str(PLANCHES.get(Regles.type_de(type).get("genre", "infanterie"), ""))
		if planche in ["cuirassiers", "legers"]:
			tete.append(planche)
		elif planche != "":
			pied.append(planche)
	var r := (tete + pied).slice(0, RANGS_MAX)
	return r if not r.is_empty() else ["infanterie"]

# Flottes : celles de Lecture, plus « charge » (des troupes à bord, navire ventru).
static func flottes(monde) -> Array:
	var liste := Lecture.flottes(monde)
	for f in liste:
		f.charge = int(f.troupes) > 0
	return liste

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
