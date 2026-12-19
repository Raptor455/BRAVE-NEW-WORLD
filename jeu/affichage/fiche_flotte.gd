extends RefCounted

# Fiche d'une flotte (écran Armées, section Flottes) : où elle est, le vent, ses réserves,
# puis les ordres de la V250 (marine.gd, fiche) : cabotage ou haute mer, halte, séparer,
# réunir, suivre, abri ; les missions (patrouille, course, blocus) ; les escales et les
# routes maritimes à établir. Chaque ligne d'ordre appelle ordre(type, donnees).
# Lecture seule : les ordres passent par le pilote.

const Mer = preload("res://simulation/mer.gd")
const Ordres = preload("res://simulation/mer_ordres.gd")
const Regles = preload("res://simulation/mer_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const TM = preload("res://affichage/textes_mer.gd").T

const BLOCUS_KM := 800.0     # ports ennemis proposés au blocus
const PROPOSES := 3
const GRAND_LARGE_KM := 2000.0

# Lignes de la fiche ([texte, aide, action, couleur, taille], comme fenetre.gd) : le titre,
# puis ENTETE lignes d'état, puis les ordres.
const ENTETE := 4

static func lignes(monde, joueur: String, id: String, ordre: Callable, couleurs := {}) -> Array:
	var f := Mer.flotte(monde, id)
	if f.is_empty():
		return []
	var titre: Color = couleurs.get("titre", Color("e9c184"))
	var r := [[f.nom, "", null, titre, 20], [{"dessin": "res://affichage/ecrans/planche_flotte.gd", "valeurs": planche(monde, id)}],
		vent(monde, f)]
	r.append(TM.cale % int(f.cale))
	r.append(TM.mode[f.mode])
	var ok := func(type: String, d: Dictionary) -> bool:
		return _refus(monde, joueur, type, d) == ""
	var bouton := func(texte: String, type: String, d: Dictionary) -> void:
		if ok.call(type, d):
			r.append([texte, "", ordre.bind(type, d)])
	r.append([TM.ordres, "", null, titre, 18])
	bouton.call(TM.cabotage if f.mode == "large" else TM.haute_mer, "mer_mode",
		{"flotte": id, "mode": "cote" if f.mode == "large" else "large"})
	if not f.chemin.is_empty() and f.get("suit", "") == "":
		bouton.call(TM.halte, "mer_halte", {"flotte": id})
	if f.get("suit", "") != "":
		bouton.call(TM.rompre, "mer_suivre", {"flotte": id, "guide": ""})
	var flutes := int(f.navires.get("flute", 0))
	if flutes > 0:
		bouton.call(TM.detacher_flutes % flutes, "mer_separer", {"flotte": id, "navires": {"flute": flutes}})
	var moitie := {}
	for k in f.navires:
		if int(f.navires[k]) >= 2:
			moitie[k] = int(f.navires[k]) / 2
	if not moitie.is_empty() and moitie.keys() != ["flute"]:
		bouton.call(TM.detacher_moitie, "mer_separer", {"flotte": id, "navires": moitie})
	var autres := Mer.flottes(monde).keys().filter(func(g): return g != id and Mer.flotte(monde, g).camp == f.camp)
	autres.sort()
	for g in autres:
		bouton.call(TM.reunir % Mer.flotte(monde, g).nom, "mer_reunir", {"flotte": id, "avec": g})
	for g in autres.slice(0, 4):
		if f.get("suit", "") != g:
			bouton.call(TM.suivre % Mer.flotte(monde, g).nom, "mer_suivre", {"flotte": id, "guide": g})
	if f.get("abri", false):
		bouton.call(TM.rearmer, "mer_abri", {"flotte": id, "abri": false})
	else:
		bouton.call(TM.abri, "mer_abri", {"flotte": id, "abri": true})
	# Missions
	var avant := r.size()
	if f.get("mission", "") != "":
		bouton.call(TM.fin_mission, "mer_mission", {"flotte": id, "mission": ""})
	if f.get("mission", "") != "patrouille":
		bouton.call(TM.patrouiller, "mer_mission", {"flotte": id, "mission": "patrouille"})
	if f.get("mission", "") != "course":
		bouton.call(TM.course, "mer_mission", {"flotte": id, "mission": "course"})
	if f.get("mission", "") != "chasse":
		bouton.call(TM.chasser, "mer_mission", {"flotte": id, "mission": "chasse"})
	for port in _ports_ennemis(monde, f):
		if not (f.get("mission", "") == "blocus" and f.get("cible", "") == port):
			bouton.call(TM.bloquer % _nom(port), "mer_mission", {"flotte": id, "mission": "blocus", "port": port})
	if r.size() > avant:
		r.insert(avant, [TM.missions_titre, "", null, titre, 18])
	# Escales et routes
	var escales := Ordres.escales(monde, id)
	if not escales.is_empty():
		r.append([TM.escales, "", null, titre, 18])
		for e in escales:
			r.append([TM.escale % [e.nom, int(e.cote), int(e.large)], "", ordre.bind("mer_naviguer", {"flotte": id, "port": e.port})])
	# Grand large (haute_mer.gd, filtre « 2 000 km et plus ») : les ports amis lointains.
	var deja := escales.map(func(e): return e.port)
	var lointaines := Ordres.escales(monde, id, GRAND_LARGE_KM, PROPOSES + deja.size()).filter(
		func(e): return not deja.has(e.port)).slice(0, PROPOSES)
	if not lointaines.is_empty():
		r.append([TM.grand_large, "", null, titre, 18])
		for e in lointaines:
			r.append([TM.escale % [e.nom, int(e.cote), int(e.large)], "", ordre.bind("mer_naviguer", {"flotte": id, "port": e.port})])
	if f.port != "":
		var routes := []
		for e in escales:
			var d := {"a": f.port, "b": e.port}
			if routes.size() < PROPOSES and ok.call("mer_etablir_route", d):
				routes.append([TM.etablir % [_nom(f.port), e.nom], "", ordre.bind("mer_etablir_route", d)])
		if not routes.is_empty():
			r.append([TM.routes, "", null, titre, 18])
			r.append_array(routes)
	return r

# Valeurs de la planche de l'amirauté (planche_flotte.gd).
static func planche(monde, id: String) -> Dictionary:
	var f := Mer.flotte(monde, id)
	var n := 0
	var parts := []
	for k in Mer.NAVIRES:
		var v := int(f.navires.get(k, 0))
		if v > 0:
			n += v
			parts.append("%d %s" % [v, TM.navires[k][0 if v == 1 else 1]])
	var cap := Vector2(1, 0)
	if not f.chemin.is_empty():
		cap = Vector2(float(f.chemin[0][0]) - f.x, float(f.chemin[0][1]) - f.y).normalized()
		if cap == Vector2.ZERO:
			cap = Vector2(1, 0)
	var mois := int(Temps.calendrier(Temps.jour(monde)).mois) - 1
	var couleur: Color = preload("res://affichage/lecture.gd").couleurs_du_camp(monde, str(f.camp))[0]
	return {"nom": f.nom, "ou": etat(monde, f), "composition": "  ·  ".join(parts), "nombre": n,
		"flutes": int(f.navires.get("flute", 0)), "couleur": couleur, "eau": int(f.eau), "vivres": int(f.vivres),
		"allure": roundi(Mer.vitesse(f, f.x, f.y, cap.x, cap.y, mois))}

static func etat(monde, f: Dictionary) -> String:
	var t: String = TM.etat_large
	if f.get("suit", "") != "" and not Mer.flotte(monde, f.suit).is_empty():
		t = TM.etat_suit % Mer.flotte(monde, f.suit).nom
	elif f.port != "":
		t = (TM.etat_abri if f.get("abri", false) else TM.etat_port) % _nom(f.port)
	elif not f.chemin.is_empty():
		t = TM.etat_route % _nom(f.vers) if f.vers != "" else TM.etat_cap
	var m := String(f.get("mission", ""))
	if m != "":
		t += " · " + (TM.missions[m] % _nom(f.get("cible", "")) if m == "blocus" else TM.missions[m])
	return t

# « Vent de nord-ouest, frais » : d'où il souffle, au point de la flotte, ce mois.
static func vent(monde, f: Dictionary) -> String:
	var mois := int(Temps.calendrier(Temps.jour(monde)).mois) - 1
	var ll := Carte.lon_lat(f.x, f.y)
	var w := Regles.vent(ll[0], ll[1], mois)
	var angle := atan2(-float(w[1]), -float(w[0]))       # d'où il vient, est = 0, nord = π/2
	var secteur := posmod(roundi(angle / (PI / 4.0)), 8)
	var force := clampi(int(float(w[2]) * 4.0), 0, 3)
	return TM.vent % [TM.vent_de[secteur], TM.vent_force[force]]

static func _ports_ennemis(monde, f: Dictionary) -> Array:
	var proches := []
	for port in Grille.ports():
		var m: String = monde.DOMAINES["sieges"].maitre(monde, port)
		if m == "" or m == f.camp or not monde.DOMAINES["diplomatie"].en_guerre_de(monde, f.camp, m):
			continue
		var p := Grille.mouillage(port)
		var d := pow(p[0] - f.x, 2) + pow(p[1] - f.y, 2)
		if d < BLOCUS_KM * BLOCUS_KM:
			proches.append([d, port])
	proches.sort()
	return proches.slice(0, PROPOSES).map(func(x): return x[1])

static func _refus(monde, joueur: String, type: String, d: Dictionary) -> String:
	match type:
		"mer_naviguer":
			return Mer.refus_naviguer(monde, joueur, d)
		"mer_etablir_route":
			return Mer.refus_route(monde, joueur, d)
	return preload("res://commandes/mer.gd").TYPES[type].refus(monde, {"joueur": joueur, "donnees": d})

static func _nom(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))
