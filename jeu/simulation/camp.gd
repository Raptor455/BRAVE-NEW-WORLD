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
}

static func preparer(monde) -> void:
	monde.etat["camp"] = {}

static func pas(_monde) -> void:
	pass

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
