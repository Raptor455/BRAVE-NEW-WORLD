extends RefCounted

# Domaine « camp » de la simulation : camp de base de la compagnie, famille du chef
# et héritier. Son état vivra dans monde.etat["camp"] (sauvegardé avec la partie).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES
#
# Temps 1 : règles pures, sans ancienne règle à reprendre (cahier docs/regles/camp.md).
# Chaque fonction prend des données et rend un résultat neuf, sans rien écrire ailleurs.
# Les tirages viennent de monde.hasard (réel entre 0 et 1), passés en paramètre.
# Un camp et une famille ne contiennent que des nombres, des textes, des listes et
# des dictionnaires.

const INSTALLATION := 40          # or, aussi le prix d'un déménagement
const DEMENAGEMENT_JOURS := 7     # jours sans effet après un déménagement
const SEMAINES_AVANT_PERTE := 4   # semaines impayées avant de perdre un bâtiment
const PILLAGE := 0.08             # par semaine, camp sans garde dans une province en guerre
const PILLAGE_PALISSADE := 0.02
const GRENIER_JOURS := 60
const GUERIS := 0.1               # part des pertes qui revient guérie, sans infirmerie
const GUERIS_INFIRMERIE := 1.0 / 3.0
const GUERISON_JOURS := 14
const EXERCICE_MAX := 3           # expérience au-delà de laquelle le camp n'apprend plus rien

# Cinq bâtiments, un niveau chacun. Prix et entretien en or, durée en jours.
const BATIMENTS := {
	"grenier": {"prix": 30, "jours": 6, "entretien": 1},
	"infirmerie": {"prix": 35, "jours": 8, "entretien": 1},
	"exercice": {"prix": 40, "jours": 10, "entretien": 2},
	"palissade": {"prix": 25, "jours": 5, "entretien": 0},
	"logis": {"prix": 50, "jours": 12, "entretien": 2},
}

# Famille. Taux de mort par an, par tranche d'âge : [âge minimal, taux].
const MORTALITE := [[70, 0.15], [60, 0.07], [50, 0.03], [40, 0.01], [0, 0.005]]
const JOURS_PAR_AN := 360
const MORT_DEFAITE := 0.01
const MORT_VICTOIRE := 0.002
const NAISSANCE := 0.25           # par an, tant que l'épouse a moins de 40 ans
const AGE_FECOND_MAX := 40
const MAJORITE := 16
const ANNEES_LOGIS := 8           # années au logis du camp pour gagner un talent
const TALENT_MAX := 5
const TALENTS := ["gestion", "cour", "commandement"]
const RENOM_SUCCESSION := 0.8
const RENOM_REGENCE := 0.6
const MORAL_SUCCESSION := 10
const MORAL_REGENCE := 20
const FIDELITE_SUCCESSION := 10
# Âges au départ : chef, épouse, fils, frère cadet.
# Ordre de succession après le désigné : [lien, majeur]. Un mineur règne sous régence.
const ORDRE := [["enfant", true], ["fratrie", true], ["neveu", true], ["oncle", true],
	["enfant", false], ["fratrie", false], ["neveu", false]]
# Liens de chacun vus du nouveau chef, selon le lien qu'avait le nouveau chef.
# L'épouse du défunt ne donne plus d'enfants à la maison ; « parent » sort de la succession.
const LIENS := {
	"enfant": {"enfant": "fratrie", "fratrie": "oncle", "epouse": "mere", "neveu": "parent", "oncle": "parent"},
	"fratrie": {"enfant": "neveu", "fratrie": "fratrie", "epouse": "veuve", "neveu": "neveu", "oncle": "oncle"},
	"neveu": {"enfant": "parent", "fratrie": "oncle", "epouse": "veuve", "neveu": "fratrie", "oncle": "parent"},
	"oncle": {"enfant": "neveu", "fratrie": "neveu", "epouse": "veuve", "neveu": "neveu", "oncle": "fratrie"},
}
const FAMILLE_DEPART := {"chef": 30, "epouse": 22, "enfant": 6, "fratrie": 25}

const TEXTES := {
	"batiment": {"grenier": "Grenier", "infirmerie": "Infirmerie", "exercice": "Terrain d'exercice",
		"palissade": "Palissade", "logis": "Logis du capitaine"},
	"grenier_plein": "Grenier · %d jours de vivres",
	"deja": "La compagnie a déjà un camp.",
	"ville": "On n'installe pas un camp dans une ville.",
	"guerre": "La province est disputée par une guerre.",
	"or": "Il faut %d or.",
	"inconnu": "Bâtiment inconnu.",
	"bati": "Ce bâtiment est déjà construit.",
	"chantier": "Un chantier est déjà en cours.",
	"demenage": "Le camp est en cours de déménagement.",
	"pille": "Le camp a été pillé.",
	"perdu": "Faute d'entretien, le bâtiment « %s » est perdu.",
	"mort": "%s est mort.",
	"naissance": "Un enfant est né au camp.",
	"succession": "%s prend la tête de la compagnie.",
	"regence": "%s prend la tête de la compagnie, sous régence jusqu'à ses %d ans.",
	"dissoute": "Sans héritier, la compagnie est dissoute.",
	"fini": "Au camp, le chantier « %s » est achevé.",
	"installe": "Camp installé à %s.",
	"inconnu_membre": "Membre inconnu de la maison.",
	"pas_de_sang": "Seul un parent par le sang peut hériter.",
	"mineur": "L'héritier désigné doit avoir %d ans.",
	"designe": "%s est désigné héritier.",
	"personne": "Personne",
	"sous_regence": " (sous régence)",
	"sans_camp": "Aucun camp",
	"en_chantier": "%s, encore %d jours",
}

# ---- Dans la partie (temps 2) ------------------------------------------------
# monde.etat["camp"][id de compagnie] = {camp: {} sans camp, sinon camp_neuf(...),
#   famille: famille_depart(...), graine: entier tiré une fois}. Les tirages du jour
#   viennent d'un hachage (graine, jour, membre) : ils ne prennent rien au hasard
#   commun, donc n'altèrent pas les autres domaines.

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Marche = preload("res://simulation/marche.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/compagnie_regles.gd")
const DISPUTE_KM := 150.0         # une armée ennemie du maître à moins de 150 km : province disputée

const NOMS_DEPART := {"epouse": "Anne", "enfant": "Henri", "fratrie": "Charles"}
const PRENOMS := {"h": ["Louis", "François", "Jacques", "Antoine", "Nicolas", "Pierre", "Philippe", "Claude"],
	"f": ["Marie", "Catherine", "Madeleine", "Jeanne", "Marguerite", "Françoise", "Louise", "Élisabeth"]}
# Lien vu du chef, au masculin puis au féminin.
const LIEN_TEXTE := {"chef": ["chef", "chef"], "epouse": ["époux", "épouse"], "enfant": ["fils", "fille"],
	"fratrie": ["frère", "sœur"], "neveu": ["neveu", "nièce"], "oncle": ["oncle", "tante"], "mere": ["père", "mère"],
	"veuve": ["veuf", "veuve"], "parent": ["parent", "parente"], "ancien": ["ancien chef", "ancien chef"]}

static func preparer(monde) -> void:
	monde.etat["camp"] = {}

static func _compagnies(monde) -> Dictionary:
	return monde.etat["compagnie"]["compagnies"]

static func maison(monde, id: String) -> Dictionary:
	return monde.etat["camp"].get(id, {})

static func annee(monde) -> int:
	return Temps.AN_DEPART + floori(Temps.jour(monde) / Temps.JOURS_PAR_AN)

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var jour := int(Temps.jour(monde))
	for id in _compagnies(monde):
		if not monde.etat["camp"].has(id):
			fonder(monde, id)
		_journee(monde, id, jour)

# La maison naît avec la compagnie : le chef est son capitaine, au même âge.
static func fonder(monde, id: String) -> void:
	var c: Dictionary = _compagnies(monde)[id]
	var a := annee(monde)
	var f := famille_depart(a, NOMS_DEPART.merged({"chef": str(c.get("capitaine", "Gabriel de Vaux"))}))
	var age_chef := floori((Temps.jour(monde) - float(c.get("naissance", -FAMILLE_DEPART.chef * JOURS_PAR_AN))) / JOURS_PAR_AN)
	f.membres.m1.naissance = a - age_chef
	# Situation familiale choisie à la création (bloc 199) : sans enfant, ou trois enfants.
	match int(c.get("enfants", 1)):
		0:
			f.membres.erase("m3")
		3:
			f.membres.m3.naissance = a - 16
			f.membres.m2.naissance = a - 36   # l'épouse vieillit avec la famille
			f = naitre(naitre(f, a - 13, "f", "Madeleine"), a - 9, "h", "Louis")
	# La maison compte en années entières : l'écran Compagnie lit le même âge.
	c.naissance = (a - age_chef - Temps.AN_DEPART) * JOURS_PAR_AN
	monde.etat["camp"][id] = {"camp": {}, "famille": f, "graine": monde.hasard.entier(1, 1000000)}

static func _tirage(m: Dictionary, jour: int, quoi: String) -> float:
	return float(hash([m.graine, jour, quoi]) & 0xFFFFFF) / float(0x1000000)

static func _journee(monde, id: String, j: int) -> void:
	var m: Dictionary = monde.etat["camp"][id]
	if not m.camp.is_empty():
		var avant: String = m.camp.chantier
		m.camp = jour(m.camp)
		if avant != "" and m.camp.chantier == "":
			_noter(monde, id, TEXTES.fini % TEXTES.batiment[avant])
		_au_camp(monde, id, j)
		if j % 7 == 0:
			_semaine(monde, id, j)
	_famille(monde, id, j)

# La compagnie fait halte à son camp : elle mange au grenier avant ses vivres portés et y
# dépose ce qu'elle porte au-delà de 7 jours ; une semaine complète au camp avec un terrain
# d'exercice donne 1 d'expérience à ses régiments, jusqu'à 3.
const PORTES_GARDES := 7.0

static func _au_camp(monde, id: String, j: int) -> void:
	var m: Dictionary = monde.etat["camp"][id]
	var aid: String = _compagnies(monde)[id].get("armee", "")
	var a := Troupes.armee(monde, aid)
	if a.is_empty() or Compagnie.ici(monde, id) != m.camp.lieu:
		m.camp["presence"] = 0
		return
	m.camp["presence"] = int(m.camp.get("presence", 0)) + 1
	var R = monde.DOMAINES["ravitaillement"]
	var n := float(a.regiments.size())
	if actif(m.camp, "grenier"):
		var r := manger_au_camp(m.camp, 1.0)   # un jour de vivres, en jours
		m.camp = r.camp
		R.recevoir(monde, aid, (1.0 - r.a_prendre) * n)   # rations : jours × régiments
		var surplus: float = R.vivres(monde, aid) - PORTES_GARDES * n
		if surplus > 0.0:
			var d := deposer_vivres(m.camp, surplus / n)
			m.camp = d.camp
			R.retirer(monde, aid, (surplus / n - d.portes) * n)
	if int(m.camp.presence) % 7 == 0:
		for u in a.regiments:
			var x := exercice(int(u.get("xp", 0)), m.camp)
			if x > int(u.get("xp", 0)):
				u["xp"] = float(x)

static func _semaine(monde, id: String, jour: int) -> void:
	var m: Dictionary = monde.etat["camp"][id]
	var avant := Economie.caisse(monde, id)
	var r := semaine(m.camp, {"or": avant, "garde": Compagnie.ici(monde, id) == m.camp.lieu,
		"guerre": disputee(monde, m.camp.lieu), "tirage": _tirage(m, jour, "pillage")})
	Economie.payer(monde, id, avant - r.or)
	m.camp = r.camp
	if r.pille:
		_noter(monde, id, TEXTES.pille)
	if r.perdu != "":
		_noter(monde, id, TEXTES.perdu % TEXTES.batiment[r.perdu])

static func _famille(monde, id: String, jour: int) -> void:
	var m: Dictionary = monde.etat["camp"][id]
	var f: Dictionary = m.famille
	var a := annee(monde)
	if f.regence > 0 and a >= f.regence:
		f.regence = 0
		f.regent = ""
	for mid in f.membres.keys():
		var p: Dictionary = f.membres[mid]
		if p.vivant != 1 or not mort_du_jour(age(p, a), _tirage(m, jour, mid)):
			continue
		_noter(monde, id, TEXTES.mort % p.nom)
		if mid == f.chef:
			_succession(monde, id)
		else:
			p.vivant = 0
		f = m.famille
	for mid in f.membres:
		var p: Dictionary = f.membres[mid]
		if p.vivant == 1 and p.lien == "epouse" and naissance_du_jour(age(p, a), _tirage(m, jour, "naissance")):
			var sexe := "h" if _tirage(m, jour, "sexe") < 0.5 else "f"
			var noms: Array = PRENOMS[sexe]
			m.famille = naitre(f, a, sexe, noms[f.suivant % noms.size()])
			_noter(monde, id, TEXTES.naissance)
			break

static func _succession(monde, id: String) -> void:
	var m: Dictionary = monde.etat["camp"][id]
	var c: Dictionary = _compagnies(monde)[id]
	var armee := Troupes.armee(monde, str(c.get("armee", "")))
	var r := succession(m.famille, annee(monde), {"renom": c.renom,
		"moral": float(armee.get("moral", 0.0)), "officiers": c.officiers})
	m.famille = r.famille
	c.renom = r.renom
	# Un officier dont la fidélité tombe à zéro s'en va, comme après un impayé.
	Compagnie._officiers(monde, id, r.officiers.filter(func(o): return o[1] > 0), int(Temps.jour(monde)))
	if not armee.is_empty():
		armee.moral = r.moral
	_noter(monde, id, r.texte)
	if r.dissoute:
		for mid in m.famille.membres:
			if m.famille.membres[mid].lien == "epouse":
				m.famille.membres[mid].lien = "veuve"   # plus de naissances dans une maison éteinte
	else:
		var chef: Dictionary = r.famille.membres[r.famille.chef]
		c.capitaine = chef.nom
		c.naissance = (int(chef.naissance) - Temps.AN_DEPART) * JOURS_PAR_AN

static func _noter(monde, id: String, texte: String) -> void:
	var j: Array = _compagnies(monde)[id].journal
	j.push_front([int(Temps.jour(monde)), texte])

# Lieu où l'on peut installer le camp : la halte de la compagnie, hors des villes et places fortes.
static func type_lieu(lieu: String) -> String:
	var l := Carte.lieu(lieu)
	if l.is_empty():
		return "campagne"
	var g := str(l.get("genre", ""))
	return "ville" if g in ["ville", "f"] or (g == "v" and int(l.get("taille", 0)) >= 1) else "village"

# Province disputée : le maître du lieu est en guerre et une armée ennemie se tient
# à moins de DISPUTE_KM du lieu.
static func disputee(monde, lieu: String) -> bool:
	var maitre := Troupes.maitre(monde, lieu) if lieu != "" else ""
	var l := Carte.lieu(lieu)
	if maitre == "" or l.is_empty():
		return false
	var ennemis: Array = Diplomatie.ennemis(monde.etat["diplomatie"], maitre)
	if ennemis.is_empty():
		return false
	for aid in Troupes.armees(monde):
		if not (Troupes.armee(monde, aid).camp in ennemis):
			continue
		var p := Marche.position(monde, aid)
		if not p.is_empty() and Vector2(p[0] - l.x, p[1] - l.y).length() < DISPUTE_KM:
			return true
	return false

static func contexte(monde, id: String, lieu: String) -> Dictionary:
	return {"a_camp": not maison(monde, id).get("camp", {}).is_empty(), "type_lieu": type_lieu(lieu),
		"guerre": disputee(monde, lieu),
		"or": Economie.caisse(monde, id)}

# ---- Ordres (commandes/camp/*.gd) ----

static func installer(monde, id: String, lieu: String) -> void:
	Economie.payer(monde, id, INSTALLATION)
	maison(monde, id).camp = camp_neuf(lieu)
	_noter(monde, id, TEXTES.installe % Carte.lieu(lieu).get("nom", lieu))

static func deplacer(monde, id: String, lieu: String) -> void:
	Economie.payer(monde, id, INSTALLATION)
	maison(monde, id).camp = demenager(maison(monde, id).camp, lieu)
	_noter(monde, id, TEXTES.installe % Carte.lieu(lieu).get("nom", lieu))

static func construire(monde, id: String, cle: String) -> void:
	Economie.payer(monde, id, BATIMENTS[cle].prix)
	maison(monde, id).camp = lancer_chantier(maison(monde, id).camp, cle)

# Désigne l'héritier : un parent majeur de la maison (heritier() le préfère aux autres).
static func refus_designation(monde, id: String, membre: String) -> String:
	var f: Dictionary = maison(monde, id).get("famille", {})
	var p: Dictionary = f.get("membres", {}).get(membre, {})
	if p.is_empty() or p.vivant != 1 or membre == f.chef:
		return TEXTES.inconnu_membre
	if not (p.lien in ["enfant", "fratrie", "neveu", "oncle"]):
		return TEXTES.pas_de_sang
	if age(p, annee(monde)) < MAJORITE:
		return TEXTES.mineur % MAJORITE
	return ""

static func designer(monde, id: String, membre: String) -> void:
	maison(monde, id).famille.designe = membre
	_noter(monde, id, TEXTES.designe % maison(monde, id).famille.membres[membre].nom)

# ---- Écran Compagnie, rubrique Maison ----

static func vue_compagnie(monde, id: String) -> Dictionary:
	var m := maison(monde, id)
	if m.is_empty():
		return {}
	var a := annee(monde)
	var f: Dictionary = m.famille
	var membres := []
	for mid in f.membres:
		var p: Dictionary = f.membres[mid]
		if p.vivant == 1 and mid != f.chef:
			var lien: Array = LIEN_TEXTE.get(p.lien, [p.lien, p.lien])
			membres.append("%s, %s, %d ans" % [p.nom, lien[1 if p.sexe == "f" else 0], age(p, a)])
	var h := heritier(f, a)
	var k: Dictionary = m.camp
	var bat := []
	for b in BATIMENTS:
		if not k.is_empty() and k.batiments.has(b):
			bat.append(TEXTES.grenier_plein % int(k.vivres) if b == "grenier" else TEXTES.batiment[b])
	return {
		"famille": membres,
		"heritier": TEXTES.personne if h.id == "" else ("%s%s" % [f.membres[h.id].nom, TEXTES.sous_regence if h.regence else ""]),
		"camp": TEXTES.sans_camp if k.is_empty() else Carte.lieu(k.lieu).get("nom", k.lieu),
		"batiments": bat,
		"chantier": null if k.is_empty() or k.chantier == "" else TEXTES.en_chantier % [TEXTES.batiment[k.chantier], k.reste],
		"entretien": 0 if k.is_empty() else entretien(k),
	}

# --- Camp ---------------------------------------------------------------------

static func camp_neuf(lieu: String) -> Dictionary:
	return {"lieu": lieu, "batiments": {}, "chantier": "", "reste": 0, "vivres": 0.0,
		"impaye": 0, "demenagement": 0}

# c : {a_camp, type_lieu ("ville", "village", "campagne"), guerre, or}. "" si possible.
static func refus_installation(c: Dictionary) -> String:
	if c.a_camp:
		return TEXTES.deja
	if c.type_lieu == "ville":
		return TEXTES.ville
	if c.guerre:
		return TEXTES.guerre
	if c.or < INSTALLATION:
		return TEXTES.or % INSTALLATION
	return ""

# c : {en_route, type_lieu, guerre, or}. Mêmes conditions que l'installation.
static func refus_demenagement(camp: Dictionary, c: Dictionary) -> String:
	if camp.demenagement > 0:
		return TEXTES.demenage
	return refus_installation(c.merged({"a_camp": false}, true))

# Déménagement payé : on démonte et on emporte tout, sauf la palissade, laissée
# sur place, et les vivres du grenier. Le chantier en cours est perdu.
static func demenager(camp: Dictionary, lieu: String) -> Dictionary:
	var r := camp.duplicate(true)
	r.lieu = lieu
	r.batiments.erase("palissade")
	r.vivres = 0.0
	r.chantier = ""
	r.reste = 0
	r.demenagement = DEMENAGEMENT_JOURS
	return r

static func refus_construction(camp: Dictionary, cle: String, or_: float) -> String:
	if not BATIMENTS.has(cle):
		return TEXTES.inconnu
	if camp.batiments.has(cle):
		return TEXTES.bati
	if camp.chantier != "":
		return TEXTES.chantier
	if camp.demenagement > 0:
		return TEXTES.demenage
	if or_ < BATIMENTS[cle].prix:
		return TEXTES.or % BATIMENTS[cle].prix
	return ""

# Lance un chantier déjà payé (prix : BATIMENTS[cle].prix).
static func lancer_chantier(camp: Dictionary, cle: String) -> Dictionary:
	var r := camp.duplicate(true)
	r.chantier = cle
	r.reste = BATIMENTS[cle].jours
	return r

# Un jour passe : le chantier avance, le déménagement s'achève.
static func jour(camp: Dictionary) -> Dictionary:
	var r := camp.duplicate(true)
	if r.demenagement > 0:
		r.demenagement -= 1
	elif r.chantier != "":
		r.reste -= 1
		if r.reste <= 0:
			r.batiments[r.chantier] = 1
			r.chantier = ""
			r.reste = 0
	return r

# Un bâtiment fait effet s'il est construit, payé et que le camp n'est pas en route.
static func actif(camp: Dictionary, cle: String) -> bool:
	return camp.batiments.has(cle) and camp.impaye == 0 and camp.demenagement == 0

static func entretien(camp: Dictionary) -> int:
	var total := 0
	for cle in camp.batiments:
		total += BATIMENTS[cle].entretien
	return total

# Une semaine : entretien puis pillage. c : {or, garde, guerre, tirage}.
# Rend {camp, or, pille, perdu} (perdu : clé du bâtiment perdu, ou "").
static func semaine(camp: Dictionary, c: Dictionary) -> Dictionary:
	var r := {"camp": camp.duplicate(true), "or": c.or, "pille": false, "perdu": ""}
	var prix := entretien(camp)
	var paye: bool = c.or >= prix
	if paye:
		r.or = c.or - prix
		r.camp.impaye = 0
	else:
		r.camp.impaye += 1
	# Semaine impayée : aucun bâtiment ne fait effet, même la palissade.
	var palissade: bool = paye and camp.demenagement == 0 and camp.batiments.has("palissade")
	if c.guerre and not c.garde:
		var risque := PILLAGE_PALISSADE if palissade else PILLAGE
		if c.tirage < risque:
			r.pille = true
			r.camp.vivres = 0.0
			r.camp.chantier = ""
			r.camp.reste = 0
	if r.camp.impaye >= SEMAINES_AVANT_PERTE:
		r.perdu = _plus_cher(r.camp.batiments)
		r.camp.batiments.erase(r.perdu)
		r.camp.impaye = 0
		if r.perdu == "grenier":
			r.camp.vivres = 0.0
	return r

static func _plus_cher(batiments: Dictionary) -> String:
	var choix := ""
	for cle in BATIMENTS:  # ordre fixe : à prix égal, le premier de la table
		if batiments.has(cle) and (choix == "" or BATIMENTS[cle].prix > BATIMENTS[choix].prix):
			choix = cle
	return choix

static func capacite_grenier(camp: Dictionary) -> float:
	return float(GRENIER_JOURS) if actif(camp, "grenier") else 0.0

# Dépose des vivres portés (en jours) au grenier. Rend {camp, portes} (ce qui reste porté).
static func deposer_vivres(camp: Dictionary, portes: float) -> Dictionary:
	var r := camp.duplicate(true)
	var mis := clampf(capacite_grenier(camp) - camp.vivres, 0.0, portes)
	r.vivres = camp.vivres + mis
	return {"camp": r, "portes": portes - mis}

# Un jour au camp : la troupe mange au grenier, puis dans ses vivres portés.
# besoin en jours de vivres (1 pour un jour). Rend {camp, a_prendre} (part à tirer des vivres portés).
static func manger_au_camp(camp: Dictionary, besoin: float) -> Dictionary:
	var r := camp.duplicate(true)
	var pris := minf(besoin, camp.vivres) if actif(camp, "grenier") else 0.0
	r.vivres = camp.vivres - pris
	return {"camp": r, "a_prendre": besoin - pris}

# Hommes tombés en bataille qui reviennent guéris au bout de GUERISON_JOURS.
static func gueris(pertes: float, camp: Dictionary) -> float:
	return pertes * (GUERIS_INFIRMERIE if actif(camp, "infirmerie") else GUERIS)

# Expérience d'une unité après une semaine complète passée au camp.
static func exercice(experience: int, camp: Dictionary) -> int:
	if actif(camp, "exercice") and experience < EXERCICE_MAX:
		return experience + 1
	return experience

# --- Famille ------------------------------------------------------------------

static func membre(nom: String, lien: String, sexe: String, naissance: int, talents: Dictionary) -> Dictionary:
	return {"nom": nom, "lien": lien, "sexe": sexe, "naissance": naissance, "vivant": 1,
		"talents": talents.duplicate(), "logis": 0}

# noms : {chef, epouse, enfant, fratrie}. Membres m1 à m4, le chef est m1.
static func famille_depart(annee: int, noms: Dictionary) -> Dictionary:
	var t := {"gestion": 1, "cour": 1, "commandement": 1}
	var zero := {"gestion": 0, "cour": 0, "commandement": 0}
	return {"chef": "m1", "designe": "", "regence": 0, "regent": "", "suivant": 5, "membres": {
		"m1": membre(noms.chef, "chef", "h", annee - FAMILLE_DEPART.chef, t),
		"m2": membre(noms.epouse, "epouse", "f", annee - FAMILLE_DEPART.epouse, zero),
		"m3": membre(noms.enfant, "enfant", "h", annee - FAMILLE_DEPART.enfant, zero),
		"m4": membre(noms.fratrie, "fratrie", "h", annee - FAMILLE_DEPART.fratrie, t),
	}}

static func age(m: Dictionary, annee: int) -> int:
	return annee - int(m.naissance)

static func mortalite_annuelle(age_: int) -> float:
	for t in MORTALITE:
		if age_ >= t[0]:
			return t[1]
	return MORTALITE[-1][1]

static func mort_du_jour(age_: int, tirage: float) -> bool:
	return tirage < mortalite_annuelle(age_) / JOURS_PAR_AN

static func mort_en_bataille(victoire: bool, tirage: float) -> bool:
	return tirage < (MORT_VICTOIRE if victoire else MORT_DEFAITE)

static func naissance_du_jour(age_epouse: int, tirage: float) -> bool:
	return age_epouse < AGE_FECOND_MAX and tirage < NAISSANCE / JOURS_PAR_AN

# Ajoute un enfant né cette année. sexe tiré à pile ou face par l'appelant.
static func naitre(famille: Dictionary, annee: int, sexe: String, nom: String) -> Dictionary:
	var r := famille.duplicate(true)
	var id := "m%d" % r.suivant
	r.suivant += 1
	r.membres[id] = membre(nom, "enfant", sexe, annee, {"gestion": 0, "cour": 0, "commandement": 0})
	return r

# Talents d'un enfant à sa majorité : moitié de ceux du chef, +1 s'il a grandi au logis.
static func talents_a_majorite(talents_chef: Dictionary, annees_logis: int) -> Dictionary:
	var bonus := 1 if annees_logis >= ANNEES_LOGIS else 0
	var t := {}
	for k in TALENTS:
		t[k] = mini(TALENT_MAX, int(talents_chef.get(k, 0)) / 2 + bonus)
	return t

# Qui succède au chef. Rend {id, regence} ; id "" si personne.
static func heritier(famille: Dictionary, annee: int) -> Dictionary:
	var m: Dictionary = famille.membres
	var d: String = famille.designe
	if d != "" and m.has(d) and m[d].vivant == 1 and d != famille.chef and age(m[d], annee) >= MAJORITE \
			and m[d].lien in ["enfant", "fratrie", "neveu", "oncle"]:
		return {"id": d, "regence": false}
	for rang in ORDRE:
		var id := _aine(famille, annee, rang[0], rang[1])
		if id != "":
			return {"id": id, "regence": not rang[1]}
	return {"id": "", "regence": false}

# L'aîné des fils du rang, sinon l'aînée des filles (décision de Baptiste, 17 décembre).
static func _aine(famille: Dictionary, annee: int, lien: String, majeur: bool) -> String:
	for sexe in ["h", "f"]:
		var choix := ""
		for id in famille.membres:
			var m: Dictionary = famille.membres[id]
			if id == famille.chef or m.vivant != 1 or m.lien != lien or m.sexe != sexe:
				continue
			if (age(m, annee) >= MAJORITE) != majeur:
				continue
			if choix == "" or int(m.naissance) < int(famille.membres[choix].naissance):
				choix = id
		if choix != "":
			return choix
	return ""

# Mort du chef. c : {renom, moral, officiers: [[clé, fidélité]…]}.
# Rend {famille, renom, moral, officiers, dissoute, texte}.
static func succession(famille: Dictionary, annee: int, c: Dictionary) -> Dictionary:
	var f := famille.duplicate(true)
	f.membres[f.chef].vivant = 0
	var h := heritier(f, annee)
	if h.id == "":
		return {"famille": f, "renom": c.renom, "moral": c.moral, "officiers": c.officiers,
			"dissoute": true, "texte": TEXTES.dissoute}
	var ancien: Dictionary = f.membres[f.chef]
	var nouveau: Dictionary = f.membres[h.id]
	# Les liens se lisent depuis le nouveau chef (table LIENS).
	var liens: Dictionary = LIENS[nouveau.lien]
	for id in f.membres:
		if id != h.id:
			f.membres[id].lien = liens.get(f.membres[id].lien, "parent")
	var regent := ""
	if h.regence:
		for id in f.membres:
			if f.membres[id].vivant == 1 and f.membres[id].lien == "mere" and regent == "":
				regent = id
	ancien.lien = "ancien"
	nouveau.lien = "chef"
	f.chef = h.id
	f.designe = ""
	f.regence = (int(nouveau.naissance) + MAJORITE) if h.regence else 0
	f.regent = regent  # id de la mère, ou "" : le plus fidèle officier
	var k := RENOM_REGENCE if h.regence else RENOM_SUCCESSION
	var perte := MORAL_REGENCE if h.regence else MORAL_SUCCESSION
	var officiers: Array = c.officiers.map(func(o): return [o[0], o[1] - FIDELITE_SUCCESSION])
	var texte: String = TEXTES.regence % [nouveau.nom, MAJORITE] if h.regence else TEXTES.succession % nouveau.nom
	return {"famille": f, "renom": floori(c.renom * k), "moral": maxf(0.0, c.moral - perte),
		"officiers": officiers, "dissoute": false, "texte": texte}
