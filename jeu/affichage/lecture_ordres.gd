extends RefCounted

# Ce que lisent le calque des ordres et le panneau des armées : la liste des
# armées et flottes du joueur, la route en cours, et le projet de trajet
# montré avant confirmation. Lecture seule : rien ici ne change l'état.

const Lecture = preload("res://affichage/lecture.gd")
const Marche = preload("res://simulation/marche.gd")
const Mer = preload("res://simulation/mer.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Temps = preload("res://simulation/temps.gd")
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
# {id, flotte, ordre, donnees, nom, points, jalons, km, jours, arrivee, fatigue, vivres, ferme, forcee}
# ou {refus}. Une flotte vise le port proche ou le point en mer. « allure_forcee » : l'allure voulue pour ce trajet.
static func projet(monde, joueur: String, id: String, p: Vector2, rayon: float, allure_forcee: bool, rayon_lieu := -1.0) -> Dictionary:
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
		for q in Mer.Grille.trajet(f.x, f.y, cible[0], cible[1]):
			points.append(Lecture.depuis_km(q[0], q[1]))
	else:
		# Une ville sous le clic est visée ; sinon le point libre de la carte (km).
		var lieu := Lecture.lieu_proche(p, rayon_lieu)
		var vers = lieu if lieu != "" else Lecture.en_km(p)
		var refus := Marche.refus_marcher(monde, joueur, id, vers)
		if refus != "":
			return {"refus": refus}
		var a := Marche.apercu(monde, id, vers)
		if a.has("refus"):
			return a
		r.ordre = "marcher"
		r.donnees = {"armee": id, "vers": lieu} if lieu != "" else {"armee": id, "x": vers[0], "y": vers[1]}
		r.nom = str(Lecture.lieu(lieu).nom) if lieu != "" else T.point_libre % Lecture.lieu(_proche(p)).get("nom", "?")
		r.km = float(a.km)
		# L'aperçu est à l'allure du moment : on le ramène à l'allure voulue
		# (durée ×1,25 ou ÷1,25, fatigue par jour de marche normale ou forcée).
		var actuelle := forcee(monde, id)
		var k := 1.0
		if allure_forcee != actuelle:
			k = 1.0 / Marche.MARCHE_FORCEE if allure_forcee else Marche.MARCHE_FORCEE
		r.jours = float(a.jours) * k
		var depart := Marche.fatigue(monde, id)
		var ecart: float = (Marche.FATIGUE_FORCEE if allure_forcee else Marche.FATIGUE_MARCHE) \
			- (Marche.FATIGUE_FORCEE if actuelle else Marche.FATIGUE_MARCHE)
		r.fatigue = clampi(roundi(depart + (float(a.fatigue) - depart) * k + r.jours * ecart), 0, 100)
		r.vivres = int(a.vivres) - ceili(r.jours)
		r.ferme = bool(a.ferme)
		points = a.points.map(func(q): return Lecture.depuis_km(q[0], q[1]))
	r.points = points
	r.arrivee = Temps.texte_date(Temps.jour(monde) + r.jours)
	r.jalons = jalons(points, r.jours)
	return r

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
