extends RefCounted

# Ce que lisent le calque des ordres et le panneau des armées : la liste des
# armées et flottes du joueur, la route en cours, et le projet de trajet
# montré avant confirmation. Lecture seule : rien ici ne change l'état.

const Lecture = preload("res://affichage/lecture.gd")
const Marche = preload("res://simulation/marche.gd")
const Mer = preload("res://simulation/mer.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const T = preload("res://affichage/textes_ordres.gd").T
const Armees = preload("res://affichage/lecture_armees.gd")

# Armées de campagne puis flottes du camp :
# [{id, genre, nom, hommes, ou, vers, detail, vivres, fond, bord, planche, marche, chef, pays}] (vivres -1 : inconnu ;
# planche : la figurine du premier rang, préfixe compris, comme sur la carte ;
# chef : le général, ou le capitaine d'une compagnie, dont le bandeau montre le portrait).
static func liste(monde, camp: String) -> Array:
	var r := []
	if camp == "":
		return r
	var co := Lecture.couleurs_du_camp(monde, camp)
	var compagnie: Dictionary = Lecture.compagnies(monde).get(camp, {})
	for a in Lecture.armees_du_camp(monde, camp):
		if a.place or Mer.a_bord(monde, a.id) != "":
			continue
		var vers: String = a.vers if a.vers != "" or not Marche.en_marche(monde, a.id) else T.la_campagne
		r.append({"id": a.id, "genre": "armee", "nom": str(compagnie.get("nom", a.nom)),
			"hommes": a.hommes, "ou": a.ou, "vers": vers, "detail": T.regiments % a.regiments.size(),
			"vivres": Ravitaillement.jours(monde, a.id), "fond": co[0], "bord": co[1],
			"planche": str(Armees.PREFIXES.get(camp, "emp-")) + str(Armees.rangs(a.regiments)[0]),
			"marche": Marche.en_marche(monde, a.id), "pays": camp,
			"chef": str(compagnie.get("capitaine", "")) if not compagnie.is_empty() else (a.general if a.general != "" else a.nom)})
	for f in Lecture.flottes(monde):
		if f.camp == camp:
			r.append({"id": f.id, "genre": "flotte", "nom": f.nom, "hommes": f.troupes,
				"ou": f.port, "vers": f.vers, "detail": T.navires % f.navires, "vivres": -1,
				"fond": f.fond, "bord": f.bord, "planche": "", "marche": not f.get("chemin", []).is_empty()})
	return r

static func est_flotte(monde, id: String) -> bool:
	return not Mer.flotte(monde, id).is_empty()

static func forcee(monde, id: String) -> bool:
	return str(Marche.armee(monde, id).get("allure", "")) == "forcee"

# Position sur la carte d'une armée ou d'une flotte (Vector2.INF si inconnue).
static func position(monde, id: String) -> Vector2:
	var f := Mer.flotte(monde, id)
	return Lecture.depuis_km(f.x, f.y) if not f.is_empty() else Lecture.position_armee(monde, id)

# Route qui reste à parcourir, sur la carte, position actuelle comprise ([] à l'arrêt).
static func route(monde, id: String) -> Array:
	var f := Mer.flotte(monde, id)
	var points: Array = f.get("chemin", []).map(func(q): return Lecture.depuis_km(q[0], q[1])) if not f.is_empty() \
		else Marche.armee(monde, id).get("etapes", []).map(func(e): return Lecture.depuis_km(e.x, e.y))
	return [] if points.is_empty() else [position(monde, id)] + points

# Projet de trajet vers le point « p » de la carte, pour le bandeau et le tracé :
# une armée vise la ville à moins de « rayon_lieu » du point, sinon le point lui-même ;
# {id, flotte, ordre, donnees, nom, points, jalons, km, jours, arrivee, fatigue, vivres, ferme, forcee,
# via, via_nom, ligne (km à vol d'oiseau), lente, etranger, pays, hostile, comparaison?} ou {refus}.
# « via » : ville étape ; « comparaison » : le même trajet par une autre ville du pays. Une flotte vise le port proche ou le point en mer. « allure_forcee » : l'allure voulue pour ce trajet.
static func projet(monde, joueur: String, id: String, p: Vector2, rayon: float, allure_forcee: bool, rayon_lieu := -1.0,
		via := "", avec_variante := true) -> Dictionary:
	if rayon_lieu < 0.0:
		rayon_lieu = rayon
	var r := {"id": id, "flotte": est_flotte(monde, id), "forcee": allure_forcee, "ferme": false,
		"fatigue": -1, "vivres": -1}
	var points := [position(monde, id)]
	if r.flotte:
		var but := Lecture.but_en_mer(p, rayon)
		r.ordre = "mer_naviguer"
		r.donnees = but.merged({"flotte": id})
		r.forcee = false
		var refus := Mer.refus_naviguer(monde, joueur, r.donnees)
		if refus != "":
			return {"refus": refus}
		var a := Mer.apercu(monde, r.donnees)
		if a.has("refus"):
			return a
		r.nom = str(Lecture.lieu(str(but.get("port", ""))).get("nom", T.le_large))
		r.km = float(a.km)
		r.jours = float(a.jours)
		var f := Mer.flotte(monde, id)
		var cible: Array = Mer.Grille.mouillage(but.port) if but.has("port") else [but.x, but.y]
		# Marges du large seulement : en cabotage, l'eau se renouvelle le long des côtes.
		if f.mode == "large":
			r.marge = int(a.marge_cale) if a.cale else int(a.marge_eau)
			r.marge_vivres = int(a.marge_vivres)
		for q in Mer.Grille.trajet(f.x, f.y, cible[0], cible[1], f.mode == "cote"):
			points.append(Lecture.depuis_km(q[0], q[1]))
	else:
		# Une ville sous le clic est visée ; sinon le point libre de la carte (km).
		var lieu := Lecture.lieu_proche(p, rayon_lieu)
		var vers = lieu if lieu != "" else Lecture.en_km(p)
		var plan := _plan(monde, joueur, id, vers, via, allure_forcee)
		if plan.has("refus"):
			return {"refus": plan.refus}
		r.merge(plan, true)
		r.ordre = "marcher"
		r.donnees = {"armee": id, "vers": lieu} if lieu != "" else {"armee": id, "x": vers[0], "y": vers[1]}
		if via != "":
			r.donnees["via"] = via
		r.nom = str(Lecture.lieu(lieu).nom) if lieu != "" else T.point_libre % Lecture.lieu(_proche(p)).get("nom", "?")
		points = plan.points
		# À vol d'oiseau, et la frontière (outils/itineraires.cjs:163-166) : hors de ses
		# terres, la marche demande une seconde confirmation.
		var de := Marche.position(monde, id)
		var xy: Array = [float(Carte.lieu(lieu).x), float(Carte.lieu(lieu).y)] if lieu != "" else vers
		r.ligne = Vector2(de[0], de[1]).distance_to(Vector2(xy[0], xy[1])) if de.size() == 2 else r.km
		r.lente = r.fatigue > Marche.SEUIL_FATIGUE_LENTE
		# Une compagnie se rapporte à la couronne de son contrat ; sans contrat, rien n'est étranger.
		var camp := str(Lecture.Troupes.armee(monde, id).get("camp", ""))
		var pour := camp
		if not Lecture.Compagnie.fiche(monde, camp).is_empty():
			pour = str(Lecture.Compagnie.fiche(monde, camp).get("contrat", {}).get("pays", ""))
		var maitre := Lecture.Troupes.maitre(monde, lieu) if lieu != "" else ""
		r.etranger = maitre != "" and pour != "" and maitre != pour
		r.pays = Lecture.nom_du_camp(monde, maitre) if r.etranger else ""
		r.hostile = r.etranger and Diplomatie.COURONNES.has(pour) and Diplomatie.en_guerre_de(monde, pour, maitre)
		# Un autre axe par une ville de son pays, pour comparer (itineraires.cjs:216-230).
		if not avec_variante:
			pass
		elif via != "":
			var direct := _plan(monde, joueur, id, vers, "", allure_forcee)
			if not direct.has("refus"):
				direct.arrivee = Temps.texte_date(Temps.jour(monde) + direct.jours)
				r.comparaison = direct
		elif lieu != "" and not r.etranger:
			var autre := variante(monde, joueur, id, lieu, pour, plan.lieux, allure_forcee)
			if not autre.is_empty():
				autre.arrivee = Temps.texte_date(Temps.jour(monde) + autre.jours)
				r.comparaison = autre
	r.points = points
	r.arrivee = Temps.texte_date(Temps.jour(monde) + r.jours)
	r.jalons = jalons(points, r.jours)
	return r

# Trajet d'une armée vers « vers », par « via » s'il y en a une, ramené à l'allure voulue :
# {via, via_nom, km, jours, fatigue, vivres, ferme, points, lieux} ou {refus}.
static func _plan(monde, joueur: String, id: String, vers, via: String, allure_forcee: bool) -> Dictionary:
	var refus := Marche.refus_marcher(monde, joueur, id, vers, via)
	if refus != "":
		return {"refus": refus}
	var a := Marche.apercu(monde, id, vers, via)
	if a.has("refus"):
		return a
	# L'aperçu est à l'allure du moment : on le ramène à l'allure voulue
	# (durée ×1,25 ou ÷1,25, fatigue par jour de marche normale ou forcée).
	var actuelle := forcee(monde, id)
	var k := 1.0
	if allure_forcee != actuelle:
		k = 1.0 / Marche.MARCHE_FORCEE if allure_forcee else Marche.MARCHE_FORCEE
	var jours := float(a.jours) * k
	var depart := Marche.fatigue(monde, id)
	var ecart: float = (Marche.FATIGUE_FORCEE if allure_forcee else Marche.FATIGUE_MARCHE) \
		- (Marche.FATIGUE_FORCEE if actuelle else Marche.FATIGUE_MARCHE)
	return {"via": via, "via_nom": str(Lecture.lieu(via).get("nom", via)) if via != "" else "",
		"km": float(a.km), "jours": jours, "lieux": a.lieux, "ferme": bool(a.ferme),
		"fatigue": clampi(roundi(depart + (float(a.fatigue) - depart) * k + jours * ecart), 0, 100),
		"vivres": int(a.vivres) - ceili(jours), "points": a.points.map(func(q): return Lecture.depuis_km(q[0], q[1]))}

# Le même trajet par la ville de son pays la plus proche de l'axe, hors des villes
# déjà traversées ; {} si aucune des quatre premières ne mène au but.
static func variante(monde, joueur: String, id: String, vers: String, camp: String, traversees: Array, allure_forcee: bool) -> Dictionary:
	var de := Marche.position(monde, id)
	var b := Carte.lieu(vers)
	if de.size() != 2 or b.is_empty():
		return {}
	var candidats := []
	for l in Carte.ids():
		var f := Carte.lieu(l)
		if int(f.get("taille", 0)) < 1 or l == vers or l in traversees or Lecture.Troupes.maitre(monde, l) != camp:
			continue
		candidats.append([Vector2(de[0], de[1]).distance_to(Vector2(f.x, f.y)) + Vector2(b.x, b.y).distance_to(Vector2(f.x, f.y)), l])
	candidats.sort()
	for c in candidats.slice(0, 4):
		var plan := _plan(monde, joueur, id, vers, c[1], allure_forcee)
		if not plan.has("refus"):
			return plan
	return {}

# Un point par jour de trajet le long du tracé, à allure supposée régulière.
static func jalons(points: Array, jours: float) -> Array:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	var r := []
	if total <= 0.0 or jours < 1.0:
		return r
	for n in range(1, floori(jours) + 1):
		var reste := total * n / jours
		for i in range(1, points.size()):
			var d: float = points[i - 1].distance_to(points[i])
			if reste <= d or i == points.size() - 1:
				r.append(points[i - 1].lerp(points[i], clampf(reste / maxf(d, 1e-9), 0.0, 1.0)))
				break
			reste -= d
	return r

# Lieu le plus proche d'un point, sans limite (pour nommer un point de campagne).
static func _proche(p: Vector2) -> String:
	return Lecture.lieu_proche(p, INF)
