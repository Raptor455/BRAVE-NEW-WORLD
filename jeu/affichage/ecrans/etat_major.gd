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

var armee := ""      # armée montrée ; la première du joueur par défaut
var onglet := "regiments"
const ONGLETS := ["regiments", "officiers", "transferts", "recruter", "missions"]

func construire() -> void:
	for o in ONGLETS:
		var b := bouton(o, E["onglet_" + o], E["onglet_" + o + "_aide"], Vector2(0, 34), choisir.bind(o))
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = o == onglet
		onglets.add_child(b)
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
		ajouter([E.regiment_ligne % [E.garde if u.get("garde", false) else "", Regles.type_de(u.type).get("nom", u.type),
			Interface.nombre(int(u.hommes)), EtatMajor.nom_corps(int(u.get("corps", 0)))], "",
			_ouvrir.bind("regiment", i)])

func _detail_regiment(m, i: int) -> Array:
	var a := Troupes.armee(m, armee)
	var u: Dictionary = a.regiments[i]
	var lignes := [[Regles.type_de(u.type).get("nom", u.type), "", null, OR, 20]]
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
	intertitre(E.mission_titre)
	var mi := Missions.mission(m, armee)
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
