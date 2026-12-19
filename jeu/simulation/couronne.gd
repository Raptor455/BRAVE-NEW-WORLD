extends RefCounted

# Domaine « couronne » : le mode pays, où l'on joue directement une grande puissance.
# Ce fichier appartient au chantier du même nom (voir STUDIO/CHANTIERS.md).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Règles pures (plus bas), prouvées par jeu/tests/references/couronne.json
# (cahier docs/regles/couronne.md). Un royaume a trois ordres (noblesse, clergé,
# bourgeoisie) dont l'appui va de 0 à 100, une autorité, une stabilité et une
# légitimité. Trois privilèges s'accordent ou se révoquent ; on peut aussi lever une
# contribution ou réunir les États. Une fois par mois, les États se rapprochent de
# leur équilibre. S'y ajoutent les charges d'empire, le train de campagne, les buts
# nationaux et le score (données : donnees/1607/buts.json).
#
# monde.etat["couronne"] (textes, nombres, booléens, listes seulement) :
#   royaumes  puissance -> royaume (forme de creer()), pour les sept couronnes
#   budgets   puissance -> budget() du dernier mois clos {fisc, accord, frais, crise, net}
#   marches   registre des marchés de 1607 (couronne_marches.calcul), {} avant la
#             première clôture ; ses choix (édit, priorité) et chantiers y restent.
#   villes    lieu -> fiche civile (couronne_provinces.gd) : habitants, faim, fièvre,
#             soupes, lazaret (villes d'Europe)
#   faim      lieu -> faim de la ville (1 à 6) ; disettes : puissance -> villes qui ont faim
#   avis      [{jour, camp, texte}] : refuge, succession, fronde, impayés (Journal, Affaires)
#   tresor    puissance -> {dette, local} (couronne_tresor.gd) : emprunt, fiscalité locale
# Le trésor est celui de l'économie (Economie.caisse, payer, encaisser).
# Le joueur qui prend une couronne est noté dans monde.etat.diplomatie.maitres.
#
# Branché : clôture des États le jour où le temps ouvre un mois, après celle de
# l'économie ; le solde fiscal entre au trésor (ou en sort) ; commandes
# prendre_couronne et signer_acte. Marchés (couronne_marches.gd) réglés à la même
# clôture : droits, aides et ateliers au trésor ; la pénurie de chaque ville est lue
# par l'économie à la clôture suivante (ordre public, revenu) ; la faim des villes
# compte les disettes ; commande decider_marche. Habitants des villes (disette, fièvre,
# refuge, soupes, lazaret) clos après les marchés ; commande acte_de_ville. Frais de
# campagne des régiments hors du royaume selon le train (Intendance.dehors). Pas encore
# lus : charges d'empire et buts.

const Intendance = preload("res://simulation/intendance.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const Marches = preload("res://simulation/couronne_marches.gd")
const Carte = preload("res://simulation/carte.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Provinces = preload("res://simulation/couronne_provinces.gd")
const Batiments = preload("res://simulation/couronne_batiments.gd")
const Maison = preload("res://simulation/couronne_maison.gd")
const Tresor = preload("res://simulation/couronne_tresor.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

const AVIS_MAX := 18   # le registre du Conseil de la V250 gardait 18 décisions
const IA := "ia"   # maître d'une couronne sans joueur, comme dans la diplomatie

static func preparer(monde) -> void:
	var royaumes := {}
	for p in ROYAUMES:
		royaumes[p] = creer(p, 0)
	monde.etat["couronne"] = {"royaumes": royaumes, "budgets": {}, "marches": {}, "faim": {}, "disettes": {},
		"villes": {}, "avis": [], "tresor": {}, "batiments": {}, "travaux": {}}

# Une sauvegarde faite avant le branchement (état vide) repart des royaumes de 1607 :
# aucun joueur n'avait encore pris de couronne.
static func verifier_donnees(monde) -> String:
	var e = monde.etat.get("couronne")
	if not (e is Dictionary and e.get("royaumes") is Dictionary and e.get("budgets") is Dictionary
			and ROYAUMES.keys().all(func(p): return e.royaumes.get(p) is Dictionary)):
		preparer(monde)
	else:
		for cle in ["marches", "faim", "disettes", "villes", "tresor", "batiments", "travaux"]:
			if not e.get(cle) is Dictionary:
				e[cle] = {}
		if not e.get("avis") is Array:
			e["avis"] = []
		# Champs ajoutés aux royaumes depuis : valeurs de départ. Une relève déjà passée
		# (elle n'avançait pas avant la règle de succession) est reportée d'un an.
		for p in ROYAUMES:
			var neuf := creer(p, 0)
			for k in neuf:
				if not e.royaumes[p].has(k):
					e.royaumes[p][k] = neuf[k]
			if int(e.royaumes[p].releve) <= mois(monde):
				e.royaumes[p].releve = mois(monde) + 12
	return ""

static func pas(monde) -> void:
	if Temps.nouveau_mois(monde):
		cloture_du_mois(monde)

# ---- Fonctions lues par les autres domaines et par l'affichage ----

# Mois de la partie, mars 1607 = 0 (celui que le temps vient d'ouvrir à la clôture).
static func mois(monde) -> int:
	return floori(Temps.jour(monde) / Temps.JOURS_PAR_MOIS)

static func royaume(monde, puissance: String) -> Dictionary:
	return monde.etat["couronne"]["royaumes"].get(puissance, {})

static func tresor(monde, puissance: String) -> int:
	return int(Economie.caisse(monde, puissance))

# Les décisions de ce mois pour une couronne (lignes de l'écran Gouvernement).
static func decisions_du_mois(monde, puissance: String) -> Array:
	var x := royaume(monde, puissance)
	return [] if x.is_empty() else decisions(x, mois(monde), Economie.caisse(monde, puissance))

static func maitre(monde, puissance: String) -> String:
	return String(monde.etat["diplomatie"]["maitres"].get(puissance, IA))

# Couronne que joue ce joueur, ou "".
static func puissance_du_joueur(monde, joueur: String) -> String:
	if joueur == "" or joueur == IA:
		return ""
	var m: Dictionary = monde.etat["diplomatie"]["maitres"]
	for p in m:
		if m[p] == joueur and ROYAUMES.has(p):
			return p
	return ""

# Vrai si ce joueur parle au nom de cette couronne : son maître, ou l'ordinateur
# (« ia » ou « ia:<couronne> ») quand aucun joueur ne la tient.
static func commande_par(monde, joueur: String, puissance: String) -> bool:
	if not ROYAUMES.has(puissance):
		return false
	var m := maitre(monde, puissance)
	if m == IA:
		return joueur == IA or joueur == "ia:" + puissance
	return joueur == m

# ---- Branchement : actes et clôture ----

# Le joueur prend une couronne que personne ne tient (diplomatie comprise).
static func prendre(monde, joueur: String, puissance: String) -> void:
	monde.etat["diplomatie"]["maitres"][puissance] = joueur

# Signe un acte (action de decisions() ou train_*) ; le coût ou la recette passe
# par le trésor de l'économie. Rend "" ou le refus de la règle.
static func signer_acte(monde, puissance: String, action: String) -> String:
	var caisse := Economie.caisse(monde, puissance)
	var nom := String(TEXTES.trains.get(action.trim_prefix("train_"), action))
	for d in decisions(royaume(monde, puissance), mois(monde), caisse):
		if d.get("action", "") == action:
			nom = String(d.get("nom", nom))
	var r := signer(royaume(monde, puissance), action, mois(monde), caisse)
	if r.refus != "":
		return r.refus
	monde.etat["couronne"]["royaumes"][puissance] = r.royaume
	# Registre du Conseil (V250) : l'acte signé paraît dans les Affaires du Journal.
	var avis: Array = monde.etat["couronne"].get_or_add("avis", [])
	avis.push_front({"jour": Temps.jour(monde), "camp": puissance, "texte": TEXTES.acte_signe % nom})
	if avis.size() > AVIS_MAX:
		avis.resize(AVIS_MAX)
	var ecart: float = r.tresor - caisse
	if ecart > 0.0:
		Economie.encaisser(monde, puissance, ecart)
	elif ecart < 0.0:
		Economie.payer(monde, puissance, -ecart)
	return ""

# Clôture des États, couronne par couronne, dans l'ordre de l'ancien jeu : succession
# (garantie, régence, relève), solde fiscal du mois au trésor (une dette prend ce qui
# reste), cloture() des États, complot et guerre civile, puis les actes de l'ordinateur.
static func cloture_du_mois(monde) -> void:
	var e: Dictionary = monde.etat["couronne"]
	var m := mois(monde)
	_achever_batiments(monde)
	_regler_marches(monde, m)
	var commun := _fronde_commune(monde)
	var vivantes := {}
	for camp in monde.etat["carte"]["proprietaires"].values():
		vivantes[camp] = true
	for p in ROYAUMES:
		var x: Dictionary = e["royaumes"][p]
		# Une couronne sans ville n'a plus de maison ni de fronde (ancien clore()).
		var vivante: bool = vivantes.has(p)
		if vivante:
			var s := Maison.succession(x, m, p, _garantie_tenue(monde, p, x.alliance), _noms_des_couronnes())
			_suites(monde, p, s)
			if s.or > 0:
				Economie.encaisser(monde, p, s.or)
		x.disettes = int(e.get("disettes", {}).get(p, 0))
		# frais du train : régiments en campagne hors du royaume (intendance.gd)
		var d := Intendance.dehors(monde, p)
		var b := budget(x, d[0], d[1])
		if b.net > 0:
			Economie.encaisser(monde, p, b.net)
		elif b.net < 0:
			Economie.payer(monde, p, minf(-b.net, Economie.caisse(monde, p)))
		e["budgets"][p] = b
		_echeance(monde, p, m)
		e["royaumes"][p] = cloture(p, x, m, Economie.caisse(monde, p))
		if not vivante:
			continue
		var f := Maison.intrigues(e["royaumes"][p], m, _villes_de_la_fronde(monde, p, commun))
		_suites(monde, p, f)
		if f.perdue != "":
			Economie.soulever(monde, f.perdue, p)
		if maitre(monde, p) == IA:
			_ia_maison(monde, p)
			_ia_des_villes(monde, p)
			_ia_batiments(monde, p, m)

# ---- Branchement : marchés de 1607 ----

# Règlement des marchés à la clôture : le registre devient celui du mois ; droits
# et redevances entrent au trésor, aides et entretien des ateliers en sortent.
static func _regler_marches(monde, m: int) -> void:
	var e: Dictionary = monde.etat["couronne"]
	var R := Marches.calcul(m * Temps.JOURS_PAR_MOIS, villes_des_marches(monde), _liaisons(m * Temps.JOURS_PAR_MOIS),
		e.get("marches", {}), ROYAUMES.keys(), relations_des_marches(monde))
	e["marches"] = R
	# Livraisons servies ce mois au titre des traités de la cour (t.livre, bloc 171).
	# Écrit ici et non dans Cours._reglements : la diplomatie joue avant la couronne.
	var traites: Dictionary = monde.etat.get("diplomatie", {}).get("cours", {}).get("traites", {})
	for k in traites:
		if int(traites[k].get("lots", 0)) > 0 and R.jour <= int(traites[k].get("fin", 0)):
			traites[k]["livre"] = int(R.contrats.get(k, 0))
	_habitants(monde, R, m)
	for p in ROYAUMES:
		var c := Marches.comptes(R.pays[p])
		var net: int = c.recettes - c.charges
		if net > 0:
			Economie.encaisser(monde, p, net)
		elif net < 0:
			Economie.payer(monde, p, minf(-net, Economie.caisse(monde, p)))

# Registre du dernier mois clos ({} avant la première clôture).
static func marches(monde) -> Dictionary:
	return monde.etat["couronne"].get("marches", {})

# Choix en vigueur d'une couronne : {edit, priorite}.
static func choix_des_marches(monde, puissance: String) -> Dictionary:
	return Marches.choix(marches(monde), puissance)

# Registre que rendrait la prochaine clôture si l'ordre était signé maintenant
# (ordre {} : la politique en vigueur). Calcul à blanc, sans rien écrire.
static func projet_des_marches(monde, puissance: String, ordre := {}) -> Dictionary:
	var R := marches(monde)
	var jour := (mois(monde) + 1) * Temps.JOURS_PAR_MOIS
	if not ordre.is_empty():
		var d := Marches.decider(R, puissance, ordre, jour - Temps.JOURS_PAR_MOIS, INF, _lieux_des_marches(monde), ROYAUMES.keys())
		if d.refus != "":
			return {}
		R = d.registre
	return Marches.calcul(jour, villes_des_marches(monde), _liaisons(jour), R, ROYAUMES.keys(), relations_des_marches(monde))

# Refus de l'ordre ({action: edit|priorite|batir, …}), "" s'il passe.
static func refus_marche(monde, puissance: String, ordre: Dictionary) -> String:
	if ordre.get("action") == "batir" and profil_local(monde, String(ordre.get("id", ""))).get("commerce", false):
		return Tresor.TEXTES.refus_specialite
	return Marches.decider(marches(monde), puissance, ordre, mois(monde) * Temps.JOURS_PAR_MOIS,
		Economie.caisse(monde, puissance), _lieux_des_marches(monde), ROYAUMES.keys()).refus

# Signe l'ordre : nouveau registre ; un atelier se paie sur le trésor.
static func decider_marche(monde, puissance: String, ordre: Dictionary) -> String:
	if ordre.get("action") == "batir" and profil_local(monde, String(ordre.get("id", ""))).get("commerce", false):
		return Tresor.TEXTES.refus_specialite
	var caisse := Economie.caisse(monde, puissance)
	var d := Marches.decider(marches(monde), puissance, ordre, mois(monde) * Temps.JOURS_PAR_MOIS,
		caisse, _lieux_des_marches(monde), ROYAUMES.keys())
	if d.refus != "":
		return d.refus
	monde.etat["couronne"]["marches"] = d.registre
	if d.tresor < caisse:
		Economie.payer(monde, puissance, caisse - d.tresor)
	return ""

# Grain d'une ville des marchés (bloc 233, grain()) : {q (dixièmes de lot), prix de
# 7 jours de vivres} au registre du mois, ou au stock d'ouverture avant la première
# clôture ; {} hors des marchés.
static func grain(monde, lieu: String) -> Dictionary:
	var v := _ville_du_registre(monde, lieu)
	if v.is_empty():
		return {}
	return {"q": int(v.stock[0]), "prix": ceili(Marches.prix(0, v.stock[0], v.besoin[0]) / 50.0)}

# Retire des lots de grain d'une ville (un achat de vivres prend 10, soit un lot).
# Rend faux, sans rien changer, si la ville n'en a pas assez.
static func prendre_grain(monde, lieu: String, lots: int) -> bool:
	var v := _ville_du_registre(monde, lieu)
	if v.is_empty() or int(v.stock[0]) < lots:
		return false
	var R: Dictionary = monde.etat["couronne"]["marches"]
	if not R.has("villes"):
		R["villes"] = {}
	v.stock[0] = int(v.stock[0]) - lots
	if v.has("prix"):
		v.prix[0] = Marches.prix(0, v.stock[0], v.besoin[0])
	R.villes[lieu] = v
	var b = R.get("pays", {}).get(v.side)
	if b is Dictionary:
		b.stock[0] = int(b.stock[0]) - lots
	return true

static func _ville_du_registre(monde, lieu: String) -> Dictionary:
	var v = marches(monde).get("villes", {}).get(lieu)
	if v is Dictionary:
		return v
	for c in villes_des_marches(monde):
		if c.id == lieu:
			if not Marches.en_europe(c):
				return {}
			return {"id": lieu, "side": c.maitre, "besoin": Marches.besoins(c), "stock": Marches.ouverture(c)}
	return {}

# Atelier en chantier ou achevé dans une ville : {g, fin, nom, acheve} ou {}.
static func chantier(monde, lieu: String) -> Dictionary:
	var c = marches(monde).get("chantiers", {}).get(lieu)
	if not c is Dictionary:
		return {}
	return {"g": int(c.g), "fin": int(c.fin), "nom": Marches.TEXTES.travaux[int(c.g)],
		"acheve": int(c.fin) <= mois(monde) * Temps.JOURS_PAR_MOIS}

# Les villes du calcul, dans l'ordre fixe des lieux. Terrain inconnu de la carte en
# un point : plaine (comme la marche et la colonisation). Marché, port marchand et
# greniers bâtis (couronne_batiments.gd) ; blocus des flottes ennemies (mer_ordres.gd).
static func villes_des_marches(monde) -> Array:
	var MerOrdres = monde.DOMAINES["mer"].Ordres
	var amerique := float(Donnees.lire("marchandises").get("longitude_des_ameriques", -25.0))
	var liste := []
	for id in _ids_des_villes():
		var l := Carte.lieu(id)
		var maitre := Economie.maitre(monde, id)
		if not ROYAUMES.has(maitre):
			continue
		liste.append({"id": id, "maitre": maitre, "origine": String(l.get("maitre", maitre)),
			"taille": int(l.get("taille", 0)), "port": bool(l.get("port", false)), "terrain": "plaine",
			"lon": float(l.lon), "lat": float(l.lat), "x": float(l.x), "y": float(l.y),
			"col": String(l.get("genre", "")) in ["c", "m"], "amerique": float(l.lon) < amerique,
			"siege": not Sieges.siege(monde, id).is_empty(),
			"blocus": bool(l.get("port", false)) and MerOrdres.bloque(monde, id),
			"marche": Batiments.niveau(monde, id, "marche"), "port_amenage": Batiments.niveau(monde, id, "port"),
			"greniers": Batiments.niveau(monde, id, "greniers") > 0})
	return liste

static func _lieux_des_marches(monde) -> Dictionary:
	var d := {}
	for v in villes_des_marches(monde):
		d[v.id] = v
	return d

# Guerres, alliances et embargos entre les sept couronnes, lus dans la diplomatie
# (embargos de diplomatie_cours : « a>b », dans un sens ou l'autre la route est fermée).
static func relations_des_marches(monde) -> Dictionary:
	var r := {"guerres": [], "allies": [], "embargos": []}
	var rel: Dictionary = monde.etat.get("diplomatie", {}).get("relations", {})
	var embargos: Dictionary = monde.etat.get("diplomatie", {}).get("cours", {}).get("embargos", {})
	for k in embargos:
		var ab := String(k).split(">")
		if ab.size() == 2 and ROYAUMES.has(ab[0]) and ROYAUMES.has(ab[1]):
			r.embargos.append([ab[0], ab[1]])
	r.embargos.sort()
	# Traités de la cour (accord commercial, livraisons) ; le calcul écarte ceux qui sont échus.
	r["traites"] = {}
	var traites: Dictionary = monde.etat.get("diplomatie", {}).get("cours", {}).get("traites", {})
	for k in traites:
		var t: Dictionary = traites[k]
		if ROYAUMES.has(t.get("a", "")) and ROYAUMES.has(t.get("b", "")):
			r.traites[k] = {"a": t.a, "b": t.b, "commerce": bool(t.get("commerce", false)),
				"bien": int(t.get("bien", -1)), "lots": int(t.get("lots", 0)), "fin": int(t.get("fin", 0))}
	var p := ROYAUMES.keys()
	for i in p.size():
		for j in i:
			var k := String(p[j]) + "|" + String(p[i]) if p[j] < p[i] else String(p[i]) + "|" + String(p[j])
			var v := String(rel.get(k, "paix"))
			if v == "guerre":
				r.guerres.append([p[j], p[i]])
			elif v == "allie":
				r.allies.append([p[j], p[i]])
	return r

static var _villes_cache: Array = []
static var _liaisons_cache: Array = []
static var _liaisons_saison := {}     # saison -> liaisons (avec les cols fermés), à ne pas modifier

# Les lieux de lieux.json qui peuvent tenir un marché (Europe, hors villages amérindiens).
static func _ids_des_villes() -> Array:
	if _villes_cache.is_empty():
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if l.origine == "lieux" and l.get("genre", "") != "n" and Marches.en_europe(
					{"lon": l.lon, "lat": l.lat, "col": String(l.get("genre", "")) in ["c", "m"]}):
				_villes_cache.append(id)
	return _villes_cache

# Les tronçons entre deux de ces villes : [a, b, km, type, fermée]. Un col ou une
# route de montagne sous la neige ce jour-là est fermé (même règle que la marche).
static func _liaisons(jour: int) -> Array:
	if _liaisons_cache.is_empty():
		var ids := {}
		for id in _ids_des_villes():
			ids[id] = true
		for t in Donnees.lire("routes").get("troncons", []):
			if ids.has(t.a) and ids.has(t.b):
				_liaisons_cache.append([t.a, t.b, float(t.km), String(t.type), float(t.get("sommet", 0.0)),
					(float(Carte.lieu(t.a).lat) + float(Carte.lieu(t.b).lat)) / 2.0])
	var saison := Temps.saison_du_jour(jour)
	if not _liaisons_saison.has(saison):
		var liste := []
		for t in _liaisons_cache:
			liste.append([t[0], t[1], t[2], t[3], Marche.troncon_ferme(t[3], t[4], Marche.limite_des_neiges(t[5], saison))])
		_liaisons_saison[saison] = liste
	return _liaisons_saison[saison]

# ---- Branchement : trésor royal et provinces (couronne_tresor.gd) ----

static func _compte(monde, p: String) -> Dictionary:
	var t: Dictionary = monde.etat["couronne"].get_or_add("tresor", {})
	if not t.has(p):
		t[p] = {"dette": {}, "local": {}}
	return t[p]

# Échéance de l'emprunt à la clôture : prise sur le trésor, l'impayé est reporté.
static func _echeance(monde, p: String, m: int) -> void:
	var c = monde.etat["couronne"].get("tresor", {}).get(p)
	if not c is Dictionary or c.get("dette", {}).is_empty():
		return
	var r := Tresor.echeance(c.dette, m, Economie.caisse(monde, p))
	if r.verse > 0:
		Economie.payer(monde, p, r.verse)
	c.dette = r.dette
	if r.avis != "":
		_avis(monde, p, r.avis)

# Le trésor de la couronne pour l'écran : recettes et charges du mois, dette,
# emprunts proposés, projection sur douze mois.
static func comptes_du_tresor(monde, p: String) -> Dictionary:
	var b := Economie.budget(monde, p)
	var c = monde.etat["couronne"].get("tresor", {}).get(p, {})
	var dette: Dictionary = c.get("dette", {}) if c is Dictionary else {}
	var recettes := float(b.recettes)
	var charges := float(b.depenses)
	return {"recettes": recettes, "charges": charges, "dette": dette, "emprunts": Tresor.emprunts(recettes),
		"projection": Tresor.projection(Economie.caisse(monde, p), recettes, charges, dette, mois(monde))}

# Réglages d'une ville par sa couronne ({} sinon) : {taux, reforme, commerce}.
static func profil_local(monde, lieu: String) -> Dictionary:
	var p := Economie.maitre(monde, lieu)
	var c = monde.etat["couronne"].get("tresor", {}).get(p)
	return c.local.get(lieu, {}) if c is Dictionary and c.has("local") else {}

static func _ville_active(monde, lieu: String) -> bool:
	var MerOrdres = monde.DOMAINES["mer"].Ordres
	return Sieges.siege(monde, lieu).is_empty() and not MerOrdres.bloque(monde, lieu) and not MerOrdres.pille(monde, lieu)

# Actes du trésor : action court, long ou solder ; taux ou commerce avec un lieu.
static func refus_acte_du_tresor(monde, p: String, action: String, lieu := "") -> String:
	return _acte_du_tresor(monde, p, action, lieu, false)

static func signer_acte_du_tresor(monde, p: String, action: String, lieu := "") -> String:
	return _acte_du_tresor(monde, p, action, lieu, true)

static func _acte_du_tresor(monde, p: String, action: String, lieu: String, faire: bool) -> String:
	if not p in Tresor.COURONNES:
		return Tresor.TEXTES.refus_inconnue
	var caisse := Economie.caisse(monde, p)
	var m := mois(monde)
	var r: Dictionary
	var dette: Dictionary = monde.etat["couronne"].get("tresor", {}).get(p, {}).get("dette", {})
	if action == "solder":
		r = Tresor.solder(dette, caisse)
	elif action in ["court", "long"]:
		r = Tresor.emprunter(dette, action, float(Economie.budget(monde, p).recettes), m, caisse)
	elif action in ["taux", "commerce"]:
		if Economie.maitre(monde, lieu) != p or not _est_civile(lieu):
			return Tresor.TEXTES.refus_inconnue
		if action == "commerce" and (not lieu in _ids_des_villes() or marches(monde).get("chantiers", {}).has(lieu)):
			return Tresor.TEXTES.refus_specialite
		r = Tresor.signer_local(profil_local(monde, lieu), action, m, caisse, _ville_active(monde, lieu))
	else:
		return Tresor.TEXTES.refus_inconnue
	if r.refus != "" or not faire:
		return r.refus
	var c := _compte(monde, p)
	if action == "solder":
		c.dette = {}
	elif r.has("dette"):
		c.dette = r.dette
	if r.has("profil"):
		c.local[lieu] = r.profil
	var ecart: float = r.tresor - caisse
	if ecart > 0.0:
		Economie.encaisser(monde, p, ecart)
	elif ecart < 0.0:
		Economie.payer(monde, p, -ecart)
	return ""

# ---- Branchement : maison et fronde (couronne_maison.gd) ----

# La couronne garante tient encore : alliée ou liée par un traité, sans guerre, et
# toujours maîtresse de villes (ancien union()).
static func _garantie_tenue(monde, p: String, b: String) -> bool:
	if b == "" or b == p or not ROYAUMES.has(b):
		return false
	var d: Dictionary = monde.etat["diplomatie"]
	if Diplomatie.relation(d, p, b) == "guerre" or Carte.lieux_de(monde, b).is_empty():
		return false
	return Diplomatie.relation(d, p, b) == "allie" or Diplomatie.Cours.traite(d, p, b) != null

# Les couronnes qui peuvent garantir la succession de p (rubrique Succession).
static func partenaires(monde, p: String) -> Array:
	return ROYAUMES.keys().filter(func(b): return _garantie_tenue(monde, p, b))

static func _noms_des_couronnes() -> Dictionary:
	var n := {}
	var d: Dictionary = Donnees.lire("puissances").puissances
	for p in ROYAUMES:
		n[p] = String(d.get(p, {}).get("nom", p))
	return n

# Avis et souvenirs rendus par une règle de la maison.
static func _suites(monde, p: String, r: Dictionary) -> void:
	for t in r.get("notes", []):
		_avis(monde, p, t)
	for s in r.get("souvenirs", []):
		Diplomatie.Cours.souvenir(monde.etat["diplomatie"], s[0], s[1], s[2], s[3], s[4], s[5])

# Les villes d'Europe de la couronne pour la fronde : rang, siège, capitale, et
# « tenue » si une armée de campagne à l'arrêt y stationne (ancien mobilisation()).
# commun : ce que _fronde_commune rend, calculé une fois pour toutes les couronnes du mois.
static func _villes_de_la_fronde(monde, p: String, commun := {}) -> Array:
	if commun.is_empty():
		commun = _fronde_commune(monde)
	var tenues: Dictionary = commun.tenues.get(p, {})
	var capitale := String(Donnees.lire("puissances").puissances.get(p, {}).get("capitale", ""))
	var liste := []
	for v in commun.villes.get(p, []):
		liste.append({"id": v.id, "nom": v.nom, "taille": v.taille, "i": v.i, "siege": v.siege,
			"capitale": v.id == capitale, "tenue": tenues.has(v.id)})
	return liste

# Lieux où stationne une armée de campagne à l'arrêt, par camp, et villes des couronnes.
static func _fronde_commune(monde) -> Dictionary:
	var tenues := {}
	var M = monde.DOMAINES["marche"]
	for id in Troupes.armees(monde):
		var a: Dictionary = Troupes.armee(monde, id)
		if ROYAUMES.has(a.camp) and not a.get("place", false) and not M.en_marche(monde, id):
			tenues.get_or_add(a.camp, {})[M.lieu(monde, id)] = true
	return {"tenues": tenues, "villes": _villes_des_couronnes(monde, {})}

# Actes de maison et de renseignements pour la couronne de p (rubriques maison, agents).
static func actes_de_la_maison(monde, p: String, page: String, id := "") -> Array:
	return Maison.actes(royaume(monde, p), page, id, mois(monde), Economie.caisse(monde, p), p,
		_garantie_tenue(monde, p, id), _noms_des_couronnes())

static func refus_acte_de_la_maison(monde, p: String, page: String, id: String, action: String) -> String:
	if royaume(monde, p).is_empty():
		return Maison.TEXTES.refus_inconnue
	return Maison.signer(royaume(monde, p), page, id, action, mois(monde), Economie.caisse(monde, p), p,
		_garantie_tenue(monde, p, id), _noms_des_couronnes()).refus

# Signe un acte de la maison ou des renseignements : "" ou le refus.
static func signer_acte_de_la_maison(monde, p: String, page: String, id: String, action: String) -> String:
	if royaume(monde, p).is_empty():
		return Maison.TEXTES.refus_inconnue
	var caisse := Economie.caisse(monde, p)
	var r := Maison.signer(royaume(monde, p), page, id, action, mois(monde), caisse, p,
		_garantie_tenue(monde, p, id), _noms_des_couronnes())
	if r.refus != "":
		return r.refus
	monde.etat["couronne"]["royaumes"][p] = r.royaume
	Economie.payer(monde, p, caisse - r.tresor)
	_suites(monde, p, r)
	return ""

# L'ordinateur : renseignements puis maison, comme l'ancien ia().
static func _ia_maison(monde, p: String) -> void:
	for etape in 2:
		var c := Maison.choix_ia(royaume(monde, p), mois(monde), Economie.caisse(monde, p), etape)
		if not c.is_empty():
			signer_acte_de_la_maison(monde, p, c[0], c[2], c[1])

# ---- Branchement : habitants des provinces (couronne_provinces.gd) ----

# Clôture des villes de chaque couronne, après les marchés : faim (manque de grains
# au marché du mois ou siège), fièvre, décès, départs vers le refuge. Le registre
# devient monde.etat.couronne.villes ; faim et disettes en sont tirées pour les
# autres lectures. Une fiche d'une ville passée hors des couronnes reste au registre.
# Les villes d'Amérique (contestation) relèvent de possessions.gd.
static func _habitants(monde, R: Dictionary, m: int) -> void:
	var e: Dictionary = monde.etat["couronne"]
	var groupes := _villes_des_couronnes(monde, R)
	var registre: Dictionary = e.get("villes", {})
	var villes := registre.duplicate()
	var faim := {}
	var disettes := {}
	for p in ROYAUMES:
		var x: Dictionary = e["royaumes"][p]
		var h := Provinces.habitants(x, groupes.get(p, []), registre, m)
		if h.note != "":
			_avis(monde, p, h.note)
		for id in h.villes:
			villes[id] = h.villes[id]
			if h.villes[id].faim > 0:
				faim[id] = h.villes[id].faim
		disettes[p] = x.disettes
	e["villes"] = villes
	e["faim"] = faim
	e["disettes"] = disettes

# Les villes d'Europe de chaque couronne, dans l'ordre fixe des lieux : {id, nom,
# taille, port, i (rang parmi les lieux de lieux.json, comme l'ancien jeu), manque,
# siege, maitre}.
static func _villes_des_couronnes(monde, R: Dictionary) -> Dictionary:
	var groupes := {}
	for c in _ids_civils():
		var id: String = c[0]
		var p := Economie.maitre(monde, id)
		if not ROYAUMES.has(p):
			continue
		var l := Carte.lieu(id)
		var siege := not Sieges.siege(monde, id).is_empty()
		var rv = R.get("villes", {}).get(id)
		groupes.get_or_add(p, []).append({"id": id, "nom": String(l.get("nom", id)), "taille": int(l.get("taille", 0)),
			"port": bool(l.get("port", false)), "i": c[1], "siege": siege, "maitre": p,
			"manque": siege or (rv is Dictionary and rv.get("side") == p and int(rv.manque[0]) > 0)})
	return groupes

static var _civils_cache: Array = []

# Les villes d'Europe de lieux.json qui ont des habitants (ni village amérindien, ni
# colonie fondée), avec leur rang parmi tous les lieux de lieux.json : [[lieu, rang]].
static func _ids_civils() -> Array:
	if _civils_cache.is_empty():
		var amerique := float(Donnees.lire("marchandises").get("longitude_des_ameriques", -25.0))
		var rang := 0
		for id in Carte.ids():
			var l := Carte.lieu(id)
			if l.origine != "lieux":
				continue
			if not String(l.get("genre", "")) in ["n", "c", "m"] and float(l.lon) >= amerique:
				_civils_cache.append([id, rang])
			rang += 1
	return _civils_cache

static func _est_civile(lieu: String) -> bool:
	return _ids_civils().any(func(c): return c[0] == lieu)

# Fiche civile d'une ville tenue par une couronne ({} sinon), lue par l'affichage.
static func fiche_de_ville(monde, lieu: String) -> Dictionary:
	var z = monde.etat["couronne"].get("villes", {}).get(lieu)
	return z if z is Dictionary and z.get("maitre", "") == Economie.maitre(monde, lieu) else {}

# Les actes d'une ville d'Europe pour sa couronne (rubrique Provinces).
static func actes_de_ville(monde, lieu: String) -> Array:
	var v := _ville_civile(monde, lieu)
	if v.is_empty():
		return []
	var p: String = v.maitre
	return Provinces.actes(royaume(monde, p), _fiche_ou_neuve(monde, v), v, v.page, mois(monde), Economie.caisse(monde, p))

# Refus d'un acte de ville ("" s'il passe), sans rien changer.
static func refus_acte_de_ville(monde, lieu: String, action: String) -> String:
	var v := _ville_civile(monde, lieu)
	if v.is_empty():
		return Provinces.TEXTES.refus_inconnue
	var p: String = v.maitre
	return Provinces.signer(royaume(monde, p), _fiche_ou_neuve(monde, v), v, v.page, action, mois(monde),
		Economie.caisse(monde, p)).refus

# Signe un acte de ville : "" ou le refus de la règle.
static func signer_acte_de_ville(monde, lieu: String, action: String) -> String:
	var v := _ville_civile(monde, lieu)
	if v.is_empty():
		return Provinces.TEXTES.refus_inconnue
	var p: String = v.maitre
	var caisse := Economie.caisse(monde, p)
	var r := Provinces.signer(royaume(monde, p), _fiche_ou_neuve(monde, v), v, v.page, action, mois(monde), caisse)
	if r.refus != "":
		return r.refus
	var e: Dictionary = monde.etat["couronne"]
	e["royaumes"][p] = r.royaume
	e["villes"][lieu] = r.fiche
	Economie.payer(monde, p, caisse - r.tresor)
	return ""

# Une couronne de l'ordinateur (ancien ia(), bloc 173) : au-delà de 60 or, des soupes
# pour sa première ville affamée (faim 2 ou plus).
static func _ia_des_villes(monde, p: String) -> void:
	if Economie.caisse(monde, p) <= 60:
		return
	var villes: Dictionary = monde.etat["couronne"].get("villes", {})
	for c in _ids_civils():
		var z = villes.get(c[0])
		if z is Dictionary and z.get("maitre", "") == p and int(z.faim) >= 2:
			signer_acte_de_ville(monde, c[0], "ble")
			return

static func _ville_civile(monde, lieu: String) -> Dictionary:
	var p := Economie.maitre(monde, lieu)
	if not ROYAUMES.has(p) or not _est_civile(lieu):
		return {}
	return {"id": lieu, "maitre": p, "taille": int(Carte.lieu(lieu).get("taille", 0)),
		"siege": not Sieges.siege(monde, lieu).is_empty(), "page": "province"}

# ---- Branchement : bâtiments des villes (couronne_batiments.gd) ----

# Chantiers achevés rangés dans les niveaux, avec leur avis ; ceux d'une ville prise
# sont abandonnés (ancien ecoDaily).
static func _achever_batiments(monde) -> void:
	var e := Batiments._etat(monde)
	var maitres := {}
	for lieu in e.travaux:
		maitres[lieu] = Economie.maitre(monde, lieu)
	for f in Batiments.achever(e, floori(Temps.jour(monde)), maitres):
		_avis(monde, f[0], Batiments.TEXTES.acheve % [Batiments.TEXTES.noms[f[2]],
			Batiments.TEXTES.niveau % f[3] if f[3] > 1 else "", String(Carte.lieu(f[1]).get("nom", f[1]))])

static func offres_de_batiments(monde, p: String, lieu: String) -> Array:
	return Batiments.offres(monde.etat["couronne"], lieu, p, Economie.maitre(monde, lieu),
		bool(Carte.lieu(lieu).get("port", false)), Economie.caisse(monde, p), floori(Temps.jour(monde)))

static func chantier_de_batiment(monde, lieu: String) -> Dictionary:
	return Batiments.chantier(monde.etat["couronne"], lieu, floori(Temps.jour(monde)), Economie.maitre(monde, lieu))

static func refus_batir(monde, p: String, lieu: String, k: String) -> String:
	if Carte.lieu(lieu).is_empty():
		return Batiments.TEXTES.refus_lieu
	return Batiments.refus_de(monde.etat["couronne"], lieu, k, p, Economie.maitre(monde, lieu),
		bool(Carte.lieu(lieu).get("port", false)), Economie.caisse(monde, p), floori(Temps.jour(monde)))

# Ouvre un chantier payé sur la caisse : "" ou le refus.
static func batir(monde, p: String, lieu: String, k: String) -> String:
	var r := refus_batir(monde, p, lieu, k)
	if r != "":
		return r
	_achever_batiments(monde)   # un chantier achevé ce mois garde son avis
	Economie.payer(monde, p, Batiments.commencer(Batiments._etat(monde), lieu, k, p, floori(Temps.jour(monde))))
	return ""

# L'IA riche agrandit le marché d'une de ses villes, sans chantier (ancien ecoMonthly :
# quatre fois sur dix, marché ou remparts à pile ou face, la ville au hasard ; ici le
# marché un mois sur cinq, la ville par le rang, les remparts n'étant pas portés).
static func _ia_batiments(monde, p: String, m: int) -> void:
	if Economie.caisse(monde, p) <= Batiments.IA_RESERVE or (m + p.length()) % 5 != 0:
		return
	var villes := Carte.lieux_de(monde, p).filter(func(id): return _est_civile(id) and int(Carte.lieu(id).get("taille", 0)) >= 1)
	if villes.is_empty():
		return
	var id: String = villes[(m * 7) % villes.size()]
	var e := Batiments._etat(monde)
	var l := Batiments.niveau_de(e, id, "marche", floori(Temps.jour(monde)), p)
	if l >= int(Batiments.BATIMENTS.marche.max):
		return
	Economie.payer(monde, p, Batiments.BATIMENTS.marche.cout[l])
	var b: Dictionary = e.batiments.get_or_add(id, {})
	b["marche"] = int(b.get("marche", 0)) + 1

static func _fiche_ou_neuve(monde, v: Dictionary) -> Dictionary:
	return Provinces.fiche(monde.etat["couronne"].get("villes", {}).get(v.id), v.taille, v.maitre)

# Un avis au registre du Conseil (le plus récent en tête, AVIS_MAX au plus).
static func _avis(monde, camp: String, texte: String) -> void:
	var a: Array = monde.etat["couronne"].get_or_add("avis", [])
	a.push_front({"jour": int(Temps.jour(monde)), "camp": camp, "texte": texte})
	if a.size() > AVIS_MAX:
		a.resize(AVIS_MAX)

# ---- Constantes de la règle ----

# Les royaumes de 1607 : maison régnante, appui des trois ordres, autorité.
# Les valeurs de départ sont aussi l'équilibre vers lequel le royaume revient.
const ROYAUMES := {
	"fra": {"maison": "Bourbon", "ordres": [54, 51, 47], "autorite": 62},
	"ang": {"maison": "Stuart", "ordres": [47, 54, 58], "autorite": 58},
	"esp": {"maison": "Habsbourg", "ordres": [56, 63, 40], "autorite": 66},
	"por": {"maison": "Habsbourg", "ordres": [46, 57, 56], "autorite": 50},
	"hol": {"maison": "Orange-Nassau", "ordres": [42, 51, 70], "autorite": 46},
	"sue": {"maison": "Vasa", "ordres": [53, 52, 47], "autorite": 57},
	"dan": {"maison": "Oldenbourg", "ordres": [54, 49, 53], "autorite": 60},
}
const REPUBLIQUES := ["hol"]          # la relève y vient tous les 4 ans, sinon tous les 8
const STABILITE_DEPART := 62
const LEGITIMITE_DEPART := 55

# Décisions des États (rubrique « États » de l'ancien gouvernement) :
# privilege0 à privilege2, lever, convoquer. Les textes d'effet de TEXTES citent ces valeurs.
const PRIVILEGE_APPUI := 18           # appui de l'ordre favorisé ; −22 à la révocation
const PRIVILEGE_REVOCATION := -22
const PRIVILEGE_AUTORITE := 8         # −8 à l'octroi, +8 à la révocation
const PRIVILEGE_REVISION := 6         # mois avant de pouvoir revenir dessus
const PRIVILEGE_REVOQUER_COUT := 12
const AUTORITE_POUR_ACCORDER := 8
const CONTRIBUTION := 55
const CONTRIBUTION_DELAI := 4
const CONTRIBUTION_APPUI_MIN := 12
const ETATS_COUT := 30
const ETATS_AUTORITE_MIN := 3

# Train de campagne : frais par 5 régiments hors du royaume, et vivres consommés.
const TRAINS := {
	"normal": {"frais": 1, "vivres": 1.0},
	"rapide": {"frais": 0, "vivres": 1.25},
	"reserve": {"frais": 2, "vivres": 0.72},
}
const VIVRES_HIVER := 1.45

# Charges d'empire (bloc 165).
const EMPIRE_VILLES_FRANCHES := 15
const EMPIRE_PAR_VILLE := 0.0025
const EMPIRE_MAX := 0.3
const GARNISON_LOINTAINE_KM := 800.0
const GARNISON_LOINTAINE_SOLDE := 0.4  # part de la solde payée loin de la capitale
const MILICE_SOLDE := 0.2              # part payée pour la milice du royaume (bloc 058)

# Score : un but vaut 20 points au prorata ; verdict à la paix d'Utrecht.
const POINTS_PAR_BUT := 20
const SEUILS := [[85, "triomphe"], [70, "victoire"], [45, "paix"], [0, "defaite"]]

# Textes visibles du domaine, regroupés pour la traduction.
const TEXTES := {
	"ordres": ["Noblesse", "Clergé", "Bourgeoisie"],
	"privileges": ["Offices héréditaires", "Dîme des hospices", "Charte des métiers"],
	"privileges_effets": ["Réduit de moitié les frais de campagne.",
		"Divise par deux le prix des secours et des lazarets.", "Rapporte 3 or par mois aux douanes."],
	"accorder": "Accorder · %s",
	"revoquer": "Révoquer · %s",
	"accorder_effet": "Appui +18 · autorité −8 · stabilité +3 · 1 or par mois. %s",
	"revoquer_effet": "Autorité +8 · appui −22 · stabilité −5. Perte du privilège.",
	"lever": "Lever une contribution",
	"lever_effet": "+55 or · appui des trois ordres −12 · stabilité −8 · autorité +4.",
	"convoquer": "Réunir les États",
	"convoquer_effet": "Appui de chaque ordre +6 · stabilité +5 · autorité −3.",
	"trains": {"normal": "Train ordinaire", "rapide": "Alléger le train", "reserve": "Magasins mobiles"},
	"refus_deja": "Un acte déjà signé ce mois dans cette rubrique.",
	"acte_signe": "Conseil : %s, acte signé.",
	"refus_tresor": "Trésor insuffisant.",
	"refus_revision": "Révision dans %d mois.",
	"refus_autorite": "Autorité insuffisante.",
	"refus_levee": "Nouvelle levée dans %d mois.",
	"refus_ordre": "Un ordre refuse la levée.",
	"refus_inconnue": "Décision inconnue.",
	"refus_train": "Train actuel.",
	"but_compte": "%d sur %d",
	"but_garder": "%d sur %d (il en faut %d)",
	"but_commerce": "%d sur %d d’or par an",
	"but_premier": "premier, %d d’or par an",
	"but_second": "%d d’or par an, le premier en tire %d",
}

# Arrondi de l'ancien jeu (Math.round) : la moitié va vers le haut, même sous zéro.
static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func borne(v: float, bas := 0, haut := 100) -> int:
	return clampi(arrondi(v), bas, haut)

static func _privileges(x: Dictionary) -> int:
	return x.privileges.count(true)

# ---- 1. Un royaume au départ ----

# mois : numéro du mois de création (mars 1607 = 0).
static func creer(puissance: String, mois := 0) -> Dictionary:
	var r: Dictionary = ROYAUMES[puissance]
	return {
		"maison": r.maison,
		"ordres": (r.ordres as Array).duplicate(),
		"autorite": int(r.autorite),
		"stabilite": STABILITE_DEPART,
		"legitimite": LEGITIMITE_DEPART,
		"privileges": [false, false, false],
		"revision": [0, 0, 0],          # mois à partir duquel on peut revenir sur chaque privilège
		"contribution": 0,              # mois de la prochaine levée possible
		"actes": {},                    # rubrique -> mois du dernier acte signé (un par mois et par rubrique)
		"train": "normal",
		"regence": 0,                   # mois de fin de la régence, 0 sans régence
		"guerre_civile": false,
		"disettes": 0,                  # villes en disette ce mois
		"malades": 0,                   # villes en proie à la fièvre ce mois
		"accueil": "",                  # ville refuge désignée ("" : automatique)
		"flux": 0,                      # habitants déplacés vers le refuge ce mois
		"pertes": 0,                    # décès de faim et de fièvre ce mois
		"mandat": 1,                    # succession (couronne_maison.gd)
		"candidat": "",                 # "", direct, cadet
		"alliance": "",                 # couronne garante de la succession
		"dot": 0,
		"complot": 0,                   # fronde des ordres, 0 à 100
		"meneur": 0,                    # ordre le plus hostile
		"enquete": {},                  # {m, ordre, valeur} de la dernière enquête
		"guerre": {},                   # {ordre, villes, force, fin} pendant une guerre civile
		"treve": 0,                     # mois de fin de la trêve après une guerre civile
		"choc": 0,                      # mois avant qu'une sécession ébranle encore la stabilité
		"releve": mois + (48 if puissance in REPUBLIQUES else 96),
	}

# ---- 2. Stabilité visée ----

static func stabilite_visee(x: Dictionary) -> int:
	return borne(58 + floor((x.autorite - 50) / 4.0) + arrondi((x.ordres.min() - 45) / 2.0)
		+ arrondi((x.legitimite - 45) / 5.0) - mini(16, x.disettes * 2 + x.malades)
		- (17 if x.regence else 0) - (20 if x.guerre_civile else 0))

# ---- 3. Clôture mensuelle des États ----

# Rend le royaume après la clôture du mois. Les ordres et l'autorité bougent
# d'un point vers leur équilibre tous les trois mois ; la stabilité chaque mois.
# Comme dans l'ancien jeu, la clôture du temps 2 devra d'abord recompter disettes
# et malades (villes) et clore la régence échue (succession), puis appeler cloture().
static func cloture(puissance: String, royaume: Dictionary, mois: int, tresor: float) -> Dictionary:
	var x := royaume.duplicate(true)
	var r: Dictionary = ROYAUMES[puissance]
	var n := _privileges(x)
	var cible := stabilite_visee(x)
	var vide := tresor < 1
	if mois % 3 == 0:
		for i in 3:
			var but: int = r.ordres[i] + (PRIVILEGE_APPUI if x.privileges[i] else 0) \
				- 3 * (n - int(x.privileges[i])) - (10 if vide else 0)
			x.ordres[i] = borne(x.ordres[i] + signi(but - x.ordres[i]))
		x.autorite = borne(x.autorite + signi(r.autorite - 10 * n - x.autorite))
	x.stabilite = borne(x.stabilite + borne(cible - x.stabilite, -3, 2) - (1 if vide else 0))
	return x

# ---- 4. Décisions des États ----

# Les décisions possibles ce mois, chacune avec son coût et son refus ("" si permise).
# action : privilege0, privilege1, privilege2, lever, convoquer.
static func decisions(royaume: Dictionary, mois: int, tresor: float) -> Array:
	var x := royaume
	var liste := []
	for i in 3:
		var retire: bool = x.privileges[i]
		var bloc := ""
		if x.revision[i] > mois:
			bloc = TEXTES.refus_revision % (x.revision[i] - mois)
		elif not retire and x.autorite < AUTORITE_POUR_ACCORDER:
			bloc = TEXTES.refus_autorite
		var nom: String = TEXTES.privileges[i]
		liste.append(_decision(x, mois, tresor, "privilege%d" % i,
			(TEXTES.revoquer if retire else TEXTES.accorder) % nom,
			TEXTES.revoquer_effet if retire else TEXTES.accorder_effet % TEXTES.privileges_effets[i],
			PRIVILEGE_REVOQUER_COUT if retire else 0, bloc))
	var bloc_levee := ""
	if x.contribution > mois:
		bloc_levee = TEXTES.refus_levee % (x.contribution - mois)
	elif x.ordres.min() < CONTRIBUTION_APPUI_MIN:
		bloc_levee = TEXTES.refus_ordre
	liste.append(_decision(x, mois, tresor, "lever", TEXTES.lever, TEXTES.lever_effet, 0, bloc_levee))
	liste.append(_decision(x, mois, tresor, "convoquer", TEXTES.convoquer, TEXTES.convoquer_effet, ETATS_COUT,
		TEXTES.refus_autorite if x.autorite < ETATS_AUTORITE_MIN else ""))
	return liste

static func _decision(x: Dictionary, mois: int, tresor: float, action: String, nom: String,
		effet: String, cout: int, bloc: String) -> Dictionary:
	var refus := bloc
	if refus == "":
		if x.actes.get("etats", -1) == mois:
			refus = TEXTES.refus_deja
		elif not tresor >= cout:
			refus = TEXTES.refus_tresor
	return {"action": action, "nom": nom, "effet": effet, "cout": cout, "refus": refus}

# Signe une décision. Rend {refus} si elle n'est pas permise, sinon
# {refus: "", royaume, tresor} : le royaume et le trésor après la décision.
static func signer(royaume: Dictionary, action: String, mois: int, tresor: float) -> Dictionary:
	if action.begins_with("train_"):
		return _signer_train(royaume, action.trim_prefix("train_"), mois, tresor)
	var d := {}
	for k in decisions(royaume, mois, tresor):
		if k.action == action:
			d = k
	if d.is_empty():
		return {"refus": TEXTES.refus_inconnue}
	if d.refus != "":
		return {"refus": d.refus}
	var x := royaume.duplicate(true)
	tresor -= d.cout
	x.actes["etats"] = mois
	if action.begins_with("privilege"):
		var i := int(action.right(1))
		var retire: bool = x.privileges[i]
		x.privileges[i] = not retire
		x.ordres[i] = borne(x.ordres[i] + (PRIVILEGE_REVOCATION if retire else PRIVILEGE_APPUI))
		x.autorite = borne(x.autorite + (PRIVILEGE_AUTORITE if retire else -PRIVILEGE_AUTORITE))
		x.stabilite = borne(x.stabilite + (-5 if retire else 3))
		x.revision[i] = mois + PRIVILEGE_REVISION
	elif action == "lever":
		tresor += CONTRIBUTION
		for i in 3:
			x.ordres[i] = borne(x.ordres[i] - 12)
		x.stabilite = borne(x.stabilite - 8)
		x.autorite = borne(x.autorite + 4)
		x.contribution = mois + CONTRIBUTION_DELAI
	elif action == "convoquer":
		for i in 3:
			x.ordres[i] = borne(x.ordres[i] + 6)
		x.stabilite = borne(x.stabilite + 5)
		x.autorite = borne(x.autorite - 3)
	return {"refus": "", "royaume": x, "tresor": tresor}

# Train de campagne (rubrique « Campagne », un choix par mois, sans coût).
static func _signer_train(royaume: Dictionary, train: String, mois: int, tresor: float) -> Dictionary:
	if not TRAINS.has(train):
		return {"refus": TEXTES.refus_inconnue}
	if royaume.actes.get("armee", -1) == mois:
		return {"refus": TEXTES.refus_deja}
	if royaume.train == train:
		return {"refus": TEXTES.refus_train}
	var x := royaume.duplicate(true)
	x.train = train
	x.actes["armee"] = mois
	return {"refus": "", "royaume": x, "tresor": tresor}

# ---- 4 bis. Décisions d'une couronne de l'ordinateur ----

static func _hiver_au_mois(mois: int) -> bool:
	return ((mois + 2) % 12) in [11, 0, 1]

# Les ordres qu'une couronne de l'ordinateur tente à la clôture du mois, dans l'ordre
# (ancien bloc 173, ia()). Chacun est signé avant de choisir le suivant ; un ordre
# refusé reste tenté, comme dans l'ancien jeu. Rend {decisions, royaume, tresor}.
# Disettes, colonies, complots et succession viendront avec leurs règles.
static func decisions_ia(royaume: Dictionary, mois: int, tresor: float) -> Dictionary:
	var e := {"decisions": [], "royaume": royaume, "tresor": tresor}
	var x := royaume
	if tresor < 30 and x.stabilite >= 55 and x.ordres.min() >= 35:
		_tenter(e, "lever", mois)
	elif mois % 6 == 0:
		var i: int = x.ordres.find(x.ordres.min())
		if x.ordres[i] < 48 and not x.privileges[i] and x.autorite > 40:
			_tenter(e, "privilege%d" % i, mois)
		elif x.stabilite < 40 and tresor > 100:
			_tenter(e, "convoquer", mois)
	var t: float = e.tresor
	_tenter(e, "train_" + ("rapide" if t < 65 else "reserve" if _hiver_au_mois(mois + 1) and t > 250 else "normal"), mois)
	return e

static func _tenter(e: Dictionary, action: String, mois: int) -> void:
	e.decisions.append(action)
	var r := signer(e.royaume, action, mois, e.tresor)
	if r.refus == "":
		e.royaume = r.royaume
		e.tresor = r.tresor

# ---- 5. Budget de la couronne ----

# Frais de campagne : régiments en campagne hors du royaume (dehors), dont ceux qui
# hivernent comptent triple. Les offices héréditaires les divisent par deux.
static func frais_de_campagne(x: Dictionary, dehors: int, en_hiver: int) -> int:
	var brut := ceili((dehors + en_hiver * 2) / 5.0)
	return ceili(brut * TRAINS[x.train].frais * (0.5 if x.privileges[0] else 1.0))

# Solde fiscal du mois, à ajouter aux recettes des villes (économie).
static func budget(x: Dictionary, dehors := 0, en_hiver := 0) -> Dictionary:
	var accord := 2 if _privileges(x) == 3 and x.ordres.min() >= 50 else 0
	var fisc: int = accord + (3 if x.privileges[2] else 0) - _privileges(x) \
		+ (2 if x.autorite >= 74 else -2 if x.autorite < 40 else 0) \
		+ (2 if x.stabilite >= 72 else -3 if x.stabilite < 40 else 0)
	var frais := frais_de_campagne(x, dehors, en_hiver)
	var crise := (4 if x.regence else 0) + (8 if x.guerre_civile else 0)
	return {"fisc": fisc, "accord": accord, "frais": frais, "crise": crise, "net": fisc - frais - crise}

# Vivres consommés par une armée en campagne : multiplicateur du train et de l'hiver.
# train vide : puissance sans gouvernement (compagnie, IA mineure).
static func vivres(train: String, hiver: bool) -> float:
	if train == "":
		return 1.0
	return (VIVRES_HIVER if hiver else 1.0) * float(TRAINS[train].vivres)

# Points ajoutés à l'ordre public d'une ville du royaume.
static func ordre_public(x: Dictionary, ville_soulevee := false) -> int:
	return borne((x.stabilite - 60) / 5.0, -10, 7) - (20 if ville_soulevee else 0)

# ---- 6. Charges d'empire ----

static func taux_administration(villes: int) -> float:
	return minf(EMPIRE_MAX, maxi(0, villes - EMPIRE_VILLES_FRANCHES) * EMPIRE_PAR_VILLE)

static func administration(recettes: float, villes: int) -> int:
	return arrondi(recettes * taux_administration(villes))

# Supplément mensuel des milices loin de la capitale. armees : liste de
# {km, garnison, unites: [{solde, milice}]} (solde annuelle). Rend {or, troupes}.
static func garnisons_lointaines(armees: Array) -> Dictionary:
	var total := 0.0
	var troupes := 0
	for a in armees:
		if a.km <= GARNISON_LOINTAINE_KM:
			continue
		var m := 0.0
		for u in a.unites:
			if u.milice:
				m += u.solde / 12.0 * (0.5 if a.garnison else 1.0) * (GARNISON_LOINTAINE_SOLDE - MILICE_SOLDE)
		if m != 0.0:
			total += m
			troupes += 1
	return {"or": arrondi(total), "troupes": troupes}

# ---- 7. Buts nationaux et score ----

# Part accomplie d'un but (de donnees/1607/buts.json) et son texte. La mesure vient
# des autres domaines : {compte} pour etab, traites et flotte ; {tenus, existants}
# pour lieux ; {tenus, d_origine} pour garder ; {or} pour commerce ; {or, autres} pour premier.
static func part_d_un_but(but: Dictionary, mesure: Dictionary) -> Dictionary:
	var a := 0.0
	var q := 1.0
	var t := ""
	match but.sorte:
		"etab", "traites":
			a = int(mesure.compte)
			q = int(but.quantite)
			t = TEXTES.but_compte % [mini(int(a), int(q)), int(q)]
		"flotte":
			a = int(mesure.compte)
			q = int(but.quantite)
			t = TEXTES.but_compte % [int(a), int(q)]
		"lieux":
			var existants := int(mesure.get("existants", but.lieux.size()))
			a = int(mesure.tenus)
			q = mini(int(but.get("quantite", existants)), existants)
			if q == 0:
				q = 1
			t = TEXTES.but_compte % [mini(int(a), int(q)), int(q)]
		"garder":
			a = int(mesure.tenus)
			q = maxf(1, ceil(int(mesure.d_origine) * float(but.part)))
			t = TEXTES.but_garder % [int(a), int(mesure.d_origine), int(q)]
		"commerce":
			a = int(mesure.or)
			q = int(but.quantite)
			t = TEXTES.but_commerce % [int(a), int(q)]
		"premier":
			a = int(mesure.or)
			q = 1
			for v in mesure.get("autres", []):
				q = maxf(q, int(v))
			t = TEXTES.but_premier % int(a) if a > q else TEXTES.but_second % [int(a), int(q)]
			if a > q:
				q = a
			elif a == q:
				a = q * 0.95
	return {"part": clampf(a / q, 0.0, 1.0), "texte": t}

static func score(parts: Array) -> int:
	var s := 0.0
	for p in parts:
		s += POINTS_PAR_BUT * p
	return arrondi(s)

static func verdict(points: int) -> String:
	for s in SEUILS:
		if points >= s[0]:
			return s[1]
	return "defaite"
