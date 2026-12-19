extends "res://affichage/ecrans/fenetre.gd"

# Écran État-major (F10) : le chef d'une armée avec son portrait, ses étoiles et
# ses traits ; ses corps et seconds (nommer, répartir, garde, détacher,
# promouvoir, promettre, libérer) ; ses régiments ; les armées voisines (céder,
# réunir, rejoindre) ; la mission confiée au général (W). Repris de
# commandement150.gd, volet160.gd et missions200.gd (V250). ‹ › passent d'un chef
# à l'autre. Chaque ordre passe par pilote.essayer (commandes etat_major,
# confier_mission, reprendre_commandement).

const E = preload("res://affichage/ecrans/textes_etat_major.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Generaux = preload("res://simulation/generaux.gd")
const EtatMajor = preload("res://simulation/etat_major.gd")
const Missions = preload("res://simulation/missions.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Marche = preload("res://simulation/marche.gd")
const Service = preload("res://simulation/service.gd")
const Garnison = preload("res://simulation/garnison.gd")
const Genie = preload("res://simulation/genie.gd")
const Intendance = preload("res://simulation/intendance.gd")
const Couronne = preload("res://simulation/couronne.gd")
const LF = preload("res://affichage/lecture_fronts.gd")
const LL = preload("res://affichage/lecture_lieu.gd")

var armee := ""      # armée montrée ; la première du joueur par défaut
var onglet := "regiments"
var cibles_visibles := false   # pendant qu'on glisse un régiment
const ONGLETS := ["regiments", "officiers", "transferts", "recruter", "missions", "service"]

func construire() -> void:
	agrandissable = true   # F11 comme le volet de la V250
	# Deux rangées de trois onglets, comme les rubriques de la V250.
	var grille := GridContainer.new()
	grille.columns = 3
	grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grille.add_theme_constant_override("h_separation", 6)
	grille.add_theme_constant_override("v_separation", 6)
	onglets.add_child(grille)
	for o in ONGLETS:
		var b := bouton(o, E["onglet_" + o], E["onglet_" + o + "_aide"], Vector2(0, 30), choisir.bind(o))
		b.add_theme_font_size_override("font_size", 14)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = o == onglet
		grille.add_child(b)
	actes.add_child(bouton("precedent", E.precedent, E.precedent_aide, Vector2(48, 36), _changer.bind(-1)))
	actes.add_child(bouton("suivant", E.suivant, E.suivant_aide, Vector2(48, 36), _changer.bind(1)))

func _camp() -> String:
	return Lecture.camp_du_joueur(monde(), joueur(), mode())

func _miennes() -> Array:
	return Lecture.armees_du_camp(monde(), _camp()).filter(func(a): return not a.place).map(func(a): return a.id)

func choisir(o: String) -> void:
	onglet = o
	for k in ONGLETS:
		boutons[k].button_pressed = k == o
	fermer_detail()

# ← → changent de rubrique (commandement150.gd, entree).
func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		choisir(ONGLETS[posmod(ONGLETS.find(onglet) + (1 if e.keycode == KEY_RIGHT else -1), ONGLETS.size())])
		get_viewport().set_input_as_handled()
		return
	super(e)

func _changer(pas: int) -> void:
	var l := _miennes()
	if l.is_empty():
		return
	armee = l[posmod(l.find(armee) + pas, l.size())]
	fermer_detail()

func montrer_liste() -> void:
	titre.text = E.titre
	var m = monde()
	var l := _miennes()
	if not armee in l:
		armee = l[0] if not l.is_empty() else ""
	griser("precedent", "" if l.size() > 1 else E.precedent_aide)
	griser("suivant", "" if l.size() > 1 else E.suivant_aide)
	if armee == "":
		ajouter(E.vide)
		return
	var a := Troupes.armee(m, armee)
	titre.text = "%s · %s" % [a.nom, Lecture.lieu(Troupes.ou_est(m, armee)).get("nom", "")]
	_tete(m, a)
	match onglet:
		"regiments": _regiments(m, a)
		"officiers": _corps(m, a)
		"transferts": _liaisons(m, a)
		"recruter": _recruter(m, a)
		"missions": _mission(m)
		"service": _service(m, a)

func _tete(m, a: Dictionary) -> void:
	var g := Generaux.chef_de(m, armee)
	var b := Generaux.blessure(m, g) if not g.is_empty() else 0
	var etat: String = E.blesse % b if b > 0 else E.disponible
	var r := Generaux.rival_proche(m, armee)
	if not r.is_empty():
		etat = E.rival % [Troupes.armee(m, r.armee).get("general", ""), int(round((1.0 - r.k) * 100))]
	var traits: Array = g.get("traits", []).map(func(k): return Generaux.trait_nom(k))
	ajouter([{"dessin": "res://affichage/ecrans/portrait_chef.gd", "valeurs": {
		"nom": g.get("nom", E.sans_chef), "pays": _pays(m, a.camp), "etoiles": Generaux.etoiles(g) if not g.is_empty() else 0,
		"traits": traits if not traits.is_empty() else [E.traits_aucun], "etat": etat, "alerte": b > 0 or not r.is_empty()}}])
	ajouter([E.armee % [Interface.nombre(int(Troupes.effectif(m, armee))), int(Troupes.moral(m, armee)),
		m.DOMAINES["ravitaillement"].jours(m, armee), int(m.DOMAINES["economie"].caisse(m, a.camp))],
		"\n".join(g.get("traits", []).map(func(k): return Generaux.trait_nom(k) + " : " + Generaux.trait_effet(k))), null, OR, 16])
	if not EtatMajor.au_repos(m, armee):
		ajouter([E.au_repos, "", null, ROUGE, 15])

static func _pays(m, camp: String) -> String:
	var c: Dictionary = m.DOMAINES["compagnie"].fiche(m, camp)
	return camp if c.is_empty() else String(c.contrat.get("pays", "franc"))

func _corps(m, a: Dictionary) -> void:
	intertitre(E.corps_titre)
	var corps := EtatMajor.corps(a)
	ajouter(E.corps_chef % corps[0].regiments.size())
	for c in corps.slice(1):
		var g := Generaux.general(m, c.general)
		ajouter([E.corps_ligne % [EtatMajor.nom_corps(c.k), g.nom, "★".repeat(Generaux.etoiles(g)),
			c.regiments.size(), _humeur(g)], E.jalousie_aide, _ouvrir.bind("corps", c.k)])
	if corps.size() <= EtatMajor.MAX_SECONDS:
		for gid in Generaux.libres(m, a.camp, Marche.lieu(m, armee)):
			var g := Generaux.general(m, gid)
			ajouter([E.second_nommer % [g.nom, ", ".join(g.traits.map(func(k): return Generaux.trait_nom(k)))], "",
				_ordre.bind("etat_major", {"armee": armee, "acte": "second", "general": gid})])
		ajouter([E.second_recruter % EtatMajor.PRIX_SECOND, "", _ordre.bind("etat_major", {"armee": armee, "acte": "second", "general": ""})])
	if corps.size() > 1:
		for mode_ in ["eq", "armes", "chef"]:
			ajouter([E["repartir_" + mode_], E.repartir_aide, _ordre.bind("etat_major", {"armee": armee, "acte": "repartir", "mode": mode_})])
	ajouter([E.garde_choisir, "", _ordre.bind("etat_major", {"armee": armee, "acte": "garde", "regiment": -1})])

static func _humeur(g: Dictionary) -> String:
	var j := float(g.jalousie)
	var h: String = E.jaloux if j >= 70 else E.impatient if j >= 40 else E.loyal
	if int(g.promesse) >= 0:
		h += " · " + E.promis % Lecture.Temps.texte_date(float(g.promesse))
	return h

# Détail préparé au clic. La signature de l'armée (régiments, seconds) est gardée :
# si elle change avant l'ordre, les indices ne valent plus et l'ordre n'est pas envoyé.
var _signature_armee := ""

func _sig() -> String:
	var a := Troupes.armee(monde(), armee)
	return "%s|%d|%s" % [armee, a.get("regiments", []).size(), str(a.get("seconds", []))]

func _ouvrir(genre: String, n: int) -> void:
	_signature_armee = _sig()
	ouvrir_detail(_detail_corps(monde(), n) if genre == "corps" else _detail_regiment(monde(), n))

func _detail_corps(m, k: int) -> Array:
	var a := Troupes.armee(m, armee)
	var g := Generaux.general(m, a.seconds[k - 1])
	var lignes := [[EtatMajor.nom_corps(k) + " · " + g.nom, "", null, OR, 20],
		", ".join(g.traits.map(func(t): return Generaux.trait_nom(t))),
		E.jalousie % [100 - int(g.jalousie), int(g.jalousie), int(g.combats)]]
	for acte in ["detacher", "promouvoir", "promettre", "liberer"]:
		lignes.append([E[acte], "", _ordre.bind("etat_major", {"armee": armee, "acte": acte, "corps": k})])
	return lignes

func _regiments(m, a: Dictionary) -> void:
	intertitre(E.regiments_titre)
	for i in a.regiments.size():
		var u: Dictionary = a.regiments[i]
		ajouter([E.regiment_ligne_xp % [E.garde if u.get("garde", false) else "", str(u.get("tradition", Regles.type_de(u.type).get("nom", u.type))),
			Interface.nombre(int(u.hommes)), EtatMajor.nom_corps(int(u.get("corps", 0))), E.chevrons[Service.chevrons(u)]], "",
			_ouvrir.bind("regiment", i), ENCRE, 17, {"glisser": {"armee": armee, "regiment": i}}])
	# Où déposer un régiment glissé, montré pendant le glisser : un autre corps, une
	# armée voisine (commandement150.gd:69-107).
	if not cibles_visibles:
		return
	var cibles := []
	for k in EtatMajor.seconds(a).size() + 1:
		cibles.append([E.deposer % EtatMajor.nom_corps(k),
			func(d): _ordre("etat_major", {"armee": armee, "acte": "corps", "regiment": d.regiment, "corps": k}),
			func(d): return _glisse(d) and int(Troupes.armee(monde(), armee).regiments[d.regiment].get("corps", 0)) != k])
	for b in _voisines(m):
		cibles.append([E.deposer % Troupes.armee(m, b).nom,
			func(d): _ordre("etat_major", {"armee": armee, "acte": "ceder", "vers": b, "regiment": d.regiment}), _glisse])
	intertitre(E.glisser_titre)
	for c in cibles:
		ajouter([c[0], E.glisser_aide, null, Color(ENCRE, 0.8), 16, {"deposer": c[1], "accepte": c[2]}])

# Un régiment de l'armée montrée, pris dans sa liste.
func _glisse(d: Dictionary) -> bool:
	return d.get("armee", "") == armee and int(d.get("regiment", -1)) in range(Troupes.armee(monde(), armee).get("regiments", []).size())

func _notification(quoi: int) -> void:
	if quoi in [NOTIFICATION_DRAG_BEGIN, NOTIFICATION_DRAG_END]:
		cibles_visibles = quoi == NOTIFICATION_DRAG_BEGIN and get_viewport().gui_get_drag_data() is Dictionary
		rafraichir()

func _detail_regiment(m, i: int) -> Array:
	var a := Troupes.armee(m, armee)
	var u: Dictionary = a.regiments[i]
	var l: Dictionary = u.get("livret", {})
	var nom: String = str(u.get("tradition", Regles.type_de(u.type).get("nom", u.type)))
	var lignes := [[E.livret_titre % [nom, int(l.numero)] if l.has("numero") else nom, "", null, OR, 20],
		[E.livret_etat % [int(u.get("xp", 0)), int(u.get("victoires", 0)), int(u.get("batailles", 0)),
			E.prioritaire if l.get("priorite", false) else "", E.cite if l.has("citation") else ""], E.livret_aide]]
	var origine: String = l.get("origine", "")
	lignes.append(E.livret_origine % (Lecture.lieu(origine).get("nom", origine) + " · " + Service.TEXTES[Service.ecole(a.camp, origine)]) if origine != "" else E.livret_sans_origine)
	for ligne in l.get("journal", []).slice(0, 4):
		lignes.append([ligne, "", null, Color(ENCRE, 0.75), 14])
	if float(u.get("xp", 0)) < Service.XP_EXERCICE_MAX:
		lignes.append([E.exercer % Service.PRIX_EXERCICE, "", _ordre.bind("service", {"armee": armee, "acte": "exercer", "regiment": i})])
	if Service.chevrons(u) >= 1 and int(u.get("victoires", 0)) >= 1 and not l.has("citation"):
		lignes.append([E.citer, "", _ordre.bind("service", {"armee": armee, "acte": "citer", "regiment": i})])
	lignes.append([E.deprioriser if l.get("priorite", false) else E.prioriser, "",
		_ordre.bind("service", {"armee": armee, "acte": "prioriser", "regiment": i})])
	for k in EtatMajor.seconds(a).size() + 1:
		if k != int(u.get("corps", 0)):
			lignes.append([E.vers_corps % EtatMajor.nom_corps(k).to_lower(), "",
				_ordre.bind("etat_major", {"armee": armee, "acte": "corps", "regiment": i, "corps": k})])
	if int(u.get("corps", 0)) == 0:
		lignes.append([E.retirer_garde if u.get("garde", false) else E.nommer_garde, "",
			_ordre.bind("etat_major", {"armee": armee, "acte": "garde", "regiment": i})])
	for b in _voisines(m):
		lignes.append([E.ceder % Troupes.armee(m, b).nom, "",
			_ordre.bind("etat_major", {"armee": armee, "acte": "ceder", "vers": b, "regiment": i})])
	return lignes

func _voisines(m) -> Array:
	return _miennes().filter(func(b): return b != armee and EtatMajor.proches(m, armee, b))

func _liaisons(m, a: Dictionary) -> void:
	var voisines := _voisines(m)
	var mere := String(a.get("detache_de", ""))
	intertitre(E.liaisons_titre)
	if voisines.is_empty():
		ajouter([E.liaisons_vide, "", null, Color(ENCRE, 0.75), 15])
	for b in voisines:
		var nom: String = Troupes.armee(m, b).nom
		if b == mere:
			ajouter([E.rejoindre % nom, "", _ordre.bind("etat_major", {"armee": armee, "acte": "rejoindre"})])
		else:
			ajouter([E.reunir % nom, "", _ordre.bind("etat_major", {"armee": armee, "acte": "reunir", "vers": b})])

# Lever un régiment dans une ville que le camp tient, la ville de l'armée d'abord.
func _recruter(m, a: Dictionary) -> void:
	intertitre(E.recruter_titre)
	var ici := Troupes.ou_est(m, armee)
	var villes: Array = Lecture.Carte.lieux_de(m, a.camp).filter(func(l): return Lecture.Carte.lieu(l).get("genre", "") == "v")
	villes.sort_custom(func(x, y): return (x == ici and y != ici) or ((x == ici) == (y == ici) and x < y))
	for v in villes.slice(0, 6):
		var nom: String = Lecture.Carte.lieu(v).get("nom", v)
		var q: Dictionary = Troupes.levee(m, v)
		if not q.is_empty():
			ajouter(E.levee_en_cours % [nom, Regles.type_de(q.type).get("nom", q.type), int(q.jours)])
			continue
		ajouter([E.recruter_ville % nom, E.recruter_aide, ouvrir_detail.bind(_detail_levee(v, nom))])
	ajouter([E.recruter_atelier, "", null, Color(ENCRE, 0.75), 15])

func _detail_levee(ville: String, nom: String) -> Array:
	var lignes := [[nom, "", null, OR, 20]]
	var unites: Dictionary = Regles.effectifs().get("unites", {})
	for t in unites:
		var u := Regles.type_de(t)
		if u.is_empty() or u.garnison:
			continue
		lignes.append([E.lever % [u.nom, u.prix, u.jours_de_levee], "",
			_ordre.bind("lever_regiment", {"camp": Troupes.armee(monde(), armee).camp, "lieu": ville, "type": t})])
	return lignes

func _mission(m) -> void:
	var mi := Missions.mission(m, armee)
	_fronts(m, mi.is_empty())
	intertitre(E.mission_titre)
	if not mi.is_empty():
		ajouter(E.mission_en_cours % [Missions.NOMS.get(mi.action, mi.action), mi.region])
		ajouter([E.mission_etat % [mi.etat, Lecture.lieu(mi.cible).get("nom", mi.raison)], "", null, OR, 17])
		ajouter([E.mission_reprendre, E.mission_manuel, _ordre.bind("reprendre_commandement", {"armee": armee})])
		return
	ajouter([E.mission_aucune, E.mission_manuel, null, Color(ENCRE, 0.75), 15])
	for region in _regions_proches(m, 3):
		for action in Missions.ACTIONS_JOUEUR:
			ajouter([E.region % [Missions.NOMS[action], region], "",
				_ordre.bind("confier_mission", {"armee": armee, "action": action, "region": region})])

# Volet Fronts (V250 fronts220) : en conflit, les lieux perdus ou assiégés par priorité ;
# au calme, les relais dont la prise isolerait le plus de lieux. Un clic centre la carte.
func _fronts(m, libre: bool) -> void:
	var pays := LF.pays_du_joueur(m, joueur(), mode())
	var r := LF.resume(m, pays)
	var infos := LF.reseau(m, pays)
	if infos.is_empty():
		return
	var calme: bool = r.alertes.is_empty()
	intertitre(E.fronts_calmes if calme else E.fronts_actifs)
	ajouter([E.fronts_comptes % [r.relies, r.isoles, r.alertes.size()], E.fronts_aide, null, VERT_FRONT if calme else ROUGE, 15])
	for id in (r.sensibles if calme else r.alertes).slice(0, 4):
		var d: Dictionary = infos[id]
		var l := Lecture.Carte.lieu(id)
		var etat: String = E.front_aval % d.impact if calme else (E.front_reconnecter % d.priorite if d.priorite > 0
			else (E.front_siege if d.attaque != "" else E.front_occupe))
		ajouter([E.front_ligne % [l.get("nom", id), l.get("province", ""), etat], "", _voir.bind(id)])
	for id in r.alertes if libre else []:
		var region := Missions.region_de(id)
		if infos[id].priorite > 0 and region != "":
			ajouter([E.front_reouvrir % region, "", _ordre.bind("confier_mission", {"armee": armee, "action": "rouvrir", "region": region})])
			break

const VERT_FRONT := Color("83e4cb")

func _voir(id: String) -> void:
	var sc = get_tree().current_scene if is_inside_tree() else null
	var q := LL.position(id)
	if sc != null and sc.get("terrain") != null and q != Vector2.INF:
		sc.terrain.situer(q, maxf(sc.terrain.zoom, 6.0))

# Les régions les plus proches de l'armée (la sienne d'abord).
func _regions_proches(m, n: int) -> Array:
	var p: Array = Marche.position(m, armee)
	if p.is_empty():
		return []
	var noms := []
	for r in Lecture.Donnees.lire("lieux")["regions"]:
		var c: Array = Lecture.Carte.km(float(r.lon), float(r.lat))
		noms.append([Vector2(p[0] - c[0], p[1] - c[1]).length(), r.nom])
	noms.sort()
	return noms.slice(0, n).map(func(x): return x[1])

# Mission de service, congés, réserve et renforts, doctrine du royaume.
func _service(m, a: Dictionary) -> void:
	var o := func(d: Dictionary) -> Callable:
		d["armee"] = armee
		return _ordre.bind("service", d)
	intertitre(E.service_titre)
	var actuel: String = a.get("service", "direct")
	ajouter([E.service_en_vigueur % E.service_noms[actuel], String(a.get("rapport", "")), null, OR, 16])
	for k in Service.MISSIONS:
		if k != actuel:
			ajouter([E["service_" + k], "", o.call({"acte": "mission", "valeur": k})])
	ajouter([E.discipline % [int(Marche.fatigue(m, armee)), int(a.moral)], ""])
	ajouter([E.conges % Regles.COUT_CONGES, "", o.call({"acte": "conges"})])
	_garnison(m, a)
	intertitre(E.genie_titre)
	ajouter([E.genie_etat % [Genie.materiel(m, armee), Genie.capacite(m, armee)], E.genie_aide, null, OR, 15])
	if Genie.materiel(m, armee) < Genie.capacite(m, armee):
		ajouter([E.genie_acheter % [Genie.PRIX, Genie.achat(m, armee)], E.genie_aide, _ordre.bind("genie", {"armee": armee})])
	_intendance(m, a)
	intertitre(E.reserve_titre)
	var manque := 0
	for u in a.regiments:
		manque += Service.manque(u)
	ajouter([E.reserve % [int(Service.politique(m, a.camp).get("reserve", 0)), Service.plafond(m), manque],
		E.reserve_aide % (Service.RENFORT_PAR_RANG * Service.rang(m))])
	ajouter([E.mobiliser % Service.PRIX_MOBILISER, "", o.call({"acte": "mobiliser"})])
	ajouter([E.suspendre if a.get("renforts", false) else E.deleguer, "", o.call({"acte": "deleguer"})])
	if a.get("renforts", false):
		ajouter([E.retirer_premiere if a.get("prioritaire", false) else E.premiere, "", o.call({"acte": "premiere"})])
	intertitre(E.doctrine_titre)
	var d := Service.doctrine(m, a.camp)
	for k in Service.doctrines_de(a.camp):
		var nom: String = Service.TRADITIONS.get(a.camp, "") if k == "pays" else E.doctrine_noms[k]
		var effet: String = E.doctrine_effets[a.camp if k == "pays" else k]
		ajouter([E.doctrine_ligne % [E.en_vigueur if k == d else "", nom, effet], E.doctrine_aide % Service.PRIX_DOCTRINE,
			null if k == d else o.call({"acte": "doctrine", "valeur": k})])

# Garnison et patrouilles (volet « place » du service de la V250).
func _garnison(m, a: Dictionary) -> void:
	var g := func(acte: String) -> Callable: return _ordre.bind("garnison", {"armee": armee, "acte": acte})
	intertitre(E.garnison_titre)
	var lieu: String = Marche.lieu(m, armee)
	if not Service.base(m, armee) and not Garnison.en_garnison(m, armee):
		ajouter([E.garnison_campagne, E.garnison_aide])
		return
	var p := Garnison.patrouilles(m, lieu)
	var n := int(p.get("n", 0)) if String(p.get("camp", "")) == a.camp else 0
	var dedans := Garnison.en_garnison(m, armee)
	ajouter([E.garnison_etat % [Lecture.lieu(lieu).get("nom", lieu), E.garnison_dedans if dedans else E.garnison_dehors,
		n, Garnison.patrouilles_max(lieu)], E.garnison_aide, null, OR, 15])
	if dedans:
		ajouter([E.garnison_sortir, "", g.call("sortir")])
	else:
		ajouter([E.garnison_entrer % Lecture.lieu(lieu).get("nom", lieu), E.garnison_aide, g.call("entrer")])
	if n < Garnison.patrouilles_max(lieu) and Service.base(m, armee):
		ajouter([E.patrouille_lever % [Garnison.PRIX_PATROUILLE, Garnison.PRIX_PATROUILLE], E.patrouille_aide, g.call("patrouille")])
	if n > 0:
		ajouter([E.patrouille_rappeler, "", g.call("rappeler")])

# Intendance d'une couronne (rubrique du Conseil de la V250) : train, frais, autonomie, livraison.
func _intendance(m, a: Dictionary) -> void:
	var x := Couronne.royaume(m, a.camp)
	if x.is_empty():
		return
	intertitre(E.intendance_titre)
	var d := Intendance.dehors(m, a.camp)
	ajouter([E.intendance_train % [Couronne.TEXTES.trains[x.train], Couronne.frais_de_campagne(x, d[0], d[1])],
		E.intendance_aide, null, OR, 15])
	var jours: int = m.DOMAINES["ravitaillement"].jours(m, armee)
	ajouter([E.intendance_vivres % [jours, floori(jours / Couronne.vivres(x.train, Intendance.en_hiver(m, armee)))], E.intendance_aide])
	var l := Intendance.livraison(m, a.camp)
	if not l.is_empty():
		ajouter([E.intendance_livraison % Troupes.armee(m, String(l.armee)).get("nom", "?"), E.intendance_preparer_aide])
	else:
		ajouter([E.intendance_preparer % Intendance.cout_livraison(m, armee), E.intendance_preparer_aide,
			_ordre.bind("livraison", {"armee": armee})])

func _ordre(type: String, d: Dictionary) -> void:
	if _detail and _signature_armee != "" and _signature_armee != _sig():
		fermer_detail()
		return
	_signature_armee = ""
	var r: String = pilote.essayer(type, d) if pilote != null else ""
	if r != "":
		ouvrir_detail([[E.refuse % r, "", null, ROUGE]])
	else:
		fermer_detail()
