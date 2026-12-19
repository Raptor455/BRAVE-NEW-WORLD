extends RefCounted

# Règles pures de la maison régnante et de la fronde des ordres (mode pays), reprises
# du gouvernement de 1607 (ancien bloc 173) : succession, garantie familiale, régence ;
# complot, guerre civile et trêve ; renseignements (rumeurs, enquête) ; actes des
# rubriques Succession et Renseignements. Ce n'est pas la couche « agents et ruses »
# retirée : c'est la fronde des trois ordres. Aucune lecture de la partie ici :
# couronne.gd fournit les villes et la diplomatie, et applique ce qui en sort.
# Prouvé par jeu/tests/references/royaume.json, cahier docs/regles/royaume.md.
#
# Champs du royaume (couronne.gd, creer()) lus et écrits ici :
#   legitimite, regence (mois de fin, 0), releve (mois de la relève), mandat,
#   candidat ("", direct, cadet), alliance (couronne garante, ""), dot (or hérité),
#   complot (0 à 100), meneur (ordre le plus hostile), enquete ({m, ordre, valeur} ou {}),
#   guerre ({ordre, villes, force, fin} ou {}) et guerre_civile (vrai pendant une guerre),
#   treve (mois de fin), choc (mois avant qu'une sécession ébranle encore la stabilité).
# Les fonctions modifient le royaume qu'on leur donne : couronne.gd leur passe le sien.

const Temps = preload("res://simulation/temps.gd")

const SOUTIEN_REQUIS := 105
const GARANTIE := 12
const DOT := 75
const RELEVE_MONARCHIE := 180
const RELEVE_REPUBLIQUE := 48
const REGENCE_MOIS := 12
const COMPLOT_GUERRE := 90
const COMPLOT_ALERTE := 60
const FORCE_REBELLE := 72
const GUERRE_MOIS := 6
const TREVE_MOIS := 12

const COUTS := {"direct": 25, "cadet": 25, "noces": 60, "serment": 20, "regence": 50,
	"espion": 10, "parler": 18, "forcer": 8, "paix": 80}

const TEXTES := {
	"ordres": ["Noblesse", "Clergé", "Bourgeoisie"],
	"direct": "Investir la ligne directe", "cadet": "Investir la branche cadette",
	"direct_rep": "Candidat de la maison", "cadet_rep": "Candidat des villes",
	"direct_effet": "Appui de la noblesse · autorité +6 si la relève réussit. Légitimité +8.",
	"cadet_effet": "Appui de la bourgeoisie · autorité −6 si la relève réussit. Légitimité +8.",
	"noces": "Mariage · %s", "noces_rep": "Pacte de famille · %s",
	"noces_effet": "Garantie +12 et héritage de 75 or si l’accord tient jusqu’à la relève. Une rupture coûte 15 de légitimité.",
	"serment": "Recueillir les serments", "serment_effet": "Légitimité +12 · autorité −2.",
	"regence": "Négocier la fin de la régence", "regence_effet": "Rétablit le gouvernement · stabilité +12 · autorité −8.",
	"espion": "Recouper les dépêches", "espion_effet": "Identifie l’ordre le plus hostile et donne une mesure datée pour trois mois.",
	"parler": "Parlementer · %s", "parler_effet": "Appui +10. Si le meneur est le bon, complot −30 et force rebelle −24.",
	"forcer": "Écarter les chefs · %s", "forcer_effet": "Appui −12. Complot −45 si la cible est juste, sinon +25 et stabilité −10.",
	"paix": "Accorder une paix générale", "paix_effet": "Fin du conflit · autorité −12 · douze mois de trêve.",
	"refus_candidat": "Candidature déclarée.", "refus_famille": "Famille déjà liée.",
	"refus_serments": "Serments indisponibles.", "refus_conflit": "Le conflit exige un règlement.",
	"refus_deja": "Un acte déjà signé ce mois dans cette rubrique.", "refus_tresor": "Trésor insuffisant.",
	"refus_inconnue": "Décision inconnue.",
	"rupture": "Rupture avec %s · la dot reste à la cour partenaire.",
	"compromis": "La régence a imposé un compromis.",
	"annee": "Une année pour préparer la relève du pouvoir.",
	"releve": "Relève reconnue · %s%s.", "ligne_directe": "ligne directe", "branche_cadette": "branche cadette",
	"heritage": " · héritage de %d or",
	"contestee": "Succession contestée · un an de régence, sauf accord des États.",
	"assemblees": "Des assemblées clandestines se réunissent. Consultez les renseignements.",
	"guerre": "Guerre civile · %s refusent l’impôt. Six mois pour rétablir la paix.",
	"fin_conflit": "Le conflit intérieur prend fin. Douze mois de trêve.",
	"secession": "%s proclame son indépendance. Le trésor et la garnison perdent la place.",
	"delegation": "La délégation reçue ne menait pas la fronde.",
	"enquete": "Enquête · %s %d", "enquete_texte": "%s · %d/100",
	"guerre_source": "Guerre civile", "guerre_texte": "Soulèvement déclaré · %s",
	"rumeurs": "Rumeurs · estimation", "rumeurs_texte": "%d à %d/100",
	"souvenir_succession": "Succession garantie", "souvenir_famille": "Lien de famille",
}

static func arrondi(x: float) -> int:
	return int(floor(x + 0.5))

static func borne(v: float, bas := 0, haut := 100) -> int:
	return clampi(arrondi(v), bas, haut)

# Ordre le plus hostile : celui qui soutient le moins (le premier à égalité).
static func faible(x: Dictionary) -> int:
	return x.ordres.find(x.ordres.min())

static func en_guerre(x: Dictionary) -> bool:
	return x.get("guerre", {}) is Dictionary and not x.get("guerre", {}).is_empty()

# ---- 1. Succession ----

# Clôture de la maison. alliance_tenue : la couronne garante est encore alliée ou liée
# par un traité, sans guerre. noms : couronne -> nom affiché. Rend {notes, or (héritage
# versé), souvenirs: [[a, b, nom, opinion, confiance, durée]]}.
static func succession(x: Dictionary, m: int, puissance: String, alliance_tenue: bool, noms := {}) -> Dictionary:
	var r := {"notes": [], "or": 0, "souvenirs": []}
	if x.alliance != "" and not alliance_tenue:
		r.notes.append(TEXTES.rupture % noms.get(x.alliance, x.alliance))
		x.alliance = ""
		x.dot = 0
		x.legitimite = borne(x.legitimite - 15)
	if x.regence and m >= x.regence:
		x.regence = 0
		x.legitimite = 45
		r.notes.append(TEXTES.compromis)
	if m == x.releve - 12:
		r.notes.append(TEXTES.annee)
	if m < x.releve:
		return r
	var cadet: bool = x.candidat == "cadet"
	var soutien: int = x.ordres[2] if cadet else x.ordres[0]
	var accord: bool = x.candidat != "" and x.legitimite + soutien + (GARANTIE if x.alliance != "" else 0) >= SOUTIEN_REQUIS
	if accord:
		r.or = x.dot
		x.stabilite = borne(x.stabilite + 6)
		x.autorite = borne(x.autorite + (-6 if cadet else 6))
		if x.alliance != "":
			r.souvenirs.append([x.alliance, puissance, TEXTES.souvenir_succession, 8, 10, 3600])
		r.notes.append(TEXTES.releve % [TEXTES.branche_cadette if cadet else TEXTES.ligne_directe,
			TEXTES.heritage % x.dot if x.dot else ""])
	else:
		x.stabilite = borne(x.stabilite - 20)
		x.complot = borne(x.complot + 32)
		x.regence = m + REGENCE_MOIS
		r.notes.append(TEXTES.contestee)
	x.legitimite = 58 if accord else 30
	x.mandat += 1
	x.releve = m + (RELEVE_REPUBLIQUE if puissance == "hol" else RELEVE_MONARCHIE)
	x.candidat = ""
	x.alliance = ""
	x.dot = 0
	return r

# ---- 2. Complot et guerre civile ----

# villes : villes d'Europe tenues, dans l'ordre des lieux : [{id, nom, taille, i,
# siege, capitale, tenue (une armée immobile y stationne)}]. Rend {notes, perdue:
# lieu qui fait sécession ("")}.
static func intrigues(x: Dictionary, m: int, villes: Array) -> Dictionary:
	var r := {"notes": [], "perdue": ""}
	var i := faible(x)
	x.meneur = i
	var par_id := {}
	for v in villes:
		par_id[v.id] = v
	if en_guerre(x):
		var g: Dictionary = x.guerre
		g.villes = g.villes.filter(func(id): return par_id.has(id) and not par_id[id].get("capitale", false))
		var tenues: int = g.villes.filter(func(id): return par_id[id].get("tenue", false)).size()
		g.force = borne(g.force - 12 * tenues - (6 if x.stabilite >= 50 else 0) + (4 if not tenues and x.stabilite < 40 else 0))
		if not g.force or g.villes.is_empty():
			_solder(x, m, r)
			return r
		if m >= g.fin:
			for id in g.villes:
				if not par_id[id].get("tenue", false):
					if not par_id[id].get("siege", false):
						_secession(x, m, par_id[id], r)
					break
			x.autorite = borne(x.autorite - 14)
			_solder(x, m, r)
		return r
	var hausse := (5 if x.stabilite < 40 else 0) + (6 if x.ordres[i] < 35 else 0) + (6 if x.regence else 0) \
		+ (2 if x.disettes >= 3 else 0) + (3 if x.autorite > 75 else 0)
	x.complot = borne(x.complot + (hausse if hausse else -3))
	if x.complot >= COMPLOT_ALERTE and x.complot - hausse < COMPLOT_ALERTE:
		r.notes.append(TEXTES.assemblees)
	if m < x.treve or x.complot < COMPLOT_GUERRE:
		return r
	var lieux := villes.filter(func(v): return not v.get("capitale", false) and not v.get("siege", false))
	lieux.sort_custom(func(a, b):
		if a.get("tenue", false) != b.get("tenue", false):
			return not a.get("tenue", false)
		if int(a.taille) != int(b.taille):
			return int(a.taille) > int(b.taille)
		return int(a.i) < int(b.i))
	lieux = lieux.slice(0, 3)
	if lieux.is_empty():
		return r
	x.guerre = {"ordre": i, "villes": lieux.map(func(v): return v.id), "force": FORCE_REBELLE, "fin": m + GUERRE_MOIS}
	x.guerre_civile = true
	x.stabilite = borne(x.stabilite - 12)
	r.notes.append(TEXTES.guerre % ", ".join(lieux.map(func(v): return String(v.get("nom", v.id)))))
	return r

static func _solder(x: Dictionary, m: int, r: Dictionary) -> void:
	x.guerre = {}
	x.guerre_civile = false
	x.treve = m + TREVE_MOIS
	x.complot = 12
	x.stabilite = borne(x.stabilite + 12)
	r.notes.append(TEXTES.fin_conflit)

static func _secession(x: Dictionary, m: int, v: Dictionary, r: Dictionary) -> void:
	if int(x.get("choc", 0)) <= m:
		x.stabilite = borne(x.stabilite - 4)
		x.choc = m + 3
	r.perdue = v.id
	r.notes.append(TEXTES.secession % String(v.get("nom", v.id)))

# ---- 3. Renseignements ----

# {source, texte, fiable} : enquête de moins de trois mois, guerre déclarée, ou rumeur.
static func indices(x: Dictionary, m: int) -> Dictionary:
	var q: Dictionary = x.get("enquete", {})
	if not q.is_empty() and m - int(q.m) < 3 and not en_guerre(x):
		var mo := (Temps.MOIS_DEPART + int(q.m)) % 12
		var an := 1607 + floori((Temps.MOIS_DEPART + int(q.m)) / 12.0)
		return {"source": TEXTES.enquete % [Temps.MOIS[mo], an],
			"texte": TEXTES.enquete_texte % [TEXTES.ordres[int(q.ordre)], int(q.valeur)], "fiable": true}
	if en_guerre(x):
		return {"source": TEXTES.guerre_source, "texte": TEXTES.guerre_texte % TEXTES.ordres[int(x.guerre.ordre)], "fiable": true}
	var bruit := ((m * 7 + int(x.mandat) * 11) % 29) - 14
	var niveau := borne(floori((x.complot + bruit) / 20.0) * 20, 0, 80)
	return {"source": TEXTES.rumeurs, "texte": TEXTES.rumeurs_texte % [niveau, niveau + 20], "fiable": false}

# ---- 4. Actes : Succession (maison) et Renseignements (agents) ----

# id : couronne partenaire (maison) ou ordre "0" à "2" (agents) ; partenaire : cette
# couronne peut garantir la succession (alliée ou liée par traité, sans guerre).
# Chaque acte : {action, nom, cout, effet, refus}.
static func actes(x: Dictionary, page: String, id: String, m: int, tresor: float, puissance: String,
		partenaire := false, noms := {}) -> Array:
	var liste := []
	var rep := puissance == "hol"
	if page == "maison":
		for k in ["direct", "cadet"]:
			liste.append(_acte(x, page, m, tresor, k, TEXTES[k + ("_rep" if rep else "")], TEXTES[k + "_effet"],
				TEXTES.refus_candidat if x.candidat == k else ""))
		if id != "" and partenaire:
			liste.append(_acte(x, page, m, tresor, "noces", TEXTES["noces_rep" if rep else "noces"] % noms.get(id, id),
				TEXTES.noces_effet, TEXTES.refus_famille if x.alliance != "" else ""))
		liste.append(_acte(x, page, m, tresor, "serment", TEXTES.serment, TEXTES.serment_effet,
			TEXTES.refus_serments if x.legitimite >= 100 or x.autorite < 2 else ""))
		if x.regence:
			liste.append(_acte(x, page, m, tresor, "regence", TEXTES.regence, TEXTES.regence_effet, ""))
	elif page == "agents":
		liste.append(_acte(x, page, m, tresor, "espion", TEXTES.espion, TEXTES.espion_effet, ""))
		var i := ["0", "1", "2"].find(id)
		if i >= 0:
			liste.append(_acte(x, page, m, tresor, "parler", TEXTES.parler % TEXTES.ordres[i], TEXTES.parler_effet, ""))
			liste.append(_acte(x, page, m, tresor, "forcer", TEXTES.forcer % TEXTES.ordres[i], TEXTES.forcer_effet,
				TEXTES.refus_conflit if en_guerre(x) else ""))
		if en_guerre(x):
			liste.append(_acte(x, page, m, tresor, "paix", TEXTES.paix, TEXTES.paix_effet, ""))
	return liste

static func _acte(x: Dictionary, page: String, m: int, tresor: float, action: String, nom: String,
		effet: String, bloc: String) -> Dictionary:
	var cout: int = COUTS[action]
	var refus := bloc
	if refus == "":
		if x.actes.get(page, -1) == m:
			refus = TEXTES.refus_deja
		elif not tresor >= cout:
			refus = TEXTES.refus_tresor
	return {"action": action, "nom": nom, "cout": cout, "effet": effet, "refus": refus}

# Signe un acte. Rend {refus} ou {refus: "", royaume (copie), tresor, notes, souvenirs}.
static func signer(x: Dictionary, page: String, id: String, action: String, m: int, tresor: float,
		puissance: String, partenaire := false, noms := {}) -> Dictionary:
	var a := {}
	for k in actes(x, page, id, m, tresor, puissance, partenaire, noms):
		if k.action == action:
			a = k
	if a.is_empty():
		return {"refus": TEXTES.refus_inconnue}
	if a.refus != "":
		return {"refus": a.refus}
	var y := x.duplicate(true)
	var r := {"refus": "", "royaume": y, "tresor": tresor - a.cout, "notes": [], "souvenirs": []}
	y.actes[page] = m
	var i := ["0", "1", "2"].find(id)
	match action:
		"direct", "cadet":
			y.candidat = action
			y.legitimite = borne(y.legitimite + 8)
		"noces":
			y.alliance = id
			y.dot = DOT
			r.souvenirs.append([id, puissance, TEXTES.souvenir_famille, 6, 4, 1800])
		"serment":
			y.legitimite = borne(y.legitimite + 12)
			y.autorite = borne(y.autorite - 2)
		"regence":
			y.regence = 0
			y.stabilite = borne(y.stabilite + 12)
			y.autorite = borne(y.autorite - 8)
			y.legitimite = 55
		"espion":
			y.enquete = {"m": m, "ordre": faible(y), "valeur": y.complot}
		"parler":
			var bon: bool = i == (int(y.guerre.ordre) if en_guerre(y) else faible(y))
			y.ordres[i] = borne(y.ordres[i] + 10)
			if bon:
				y.complot = borne(y.complot - 30)
				if en_guerre(y):
					y.guerre.force = borne(y.guerre.force - 24)
					if not y.guerre.force:
						_solder(y, m, r)
			else:
				r.notes.append(TEXTES.delegation)
		"forcer":
			var bon := i == faible(y)
			y.ordres[i] = borne(y.ordres[i] - 12)
			y.complot = borne(y.complot + (-45 if bon else 25))
			if not bon:
				y.stabilite = borne(y.stabilite - 10)
		"paix":
			y.autorite = borne(y.autorite - 12)
			_solder(y, m, r)
	return r

# ---- 5. Couronne de l'ordinateur ----

# Le prochain acte de la maison ou des renseignements que tente l'ordinateur, dans
# l'ordre de l'ancien ia() : [page, action, id] ou []. etape : 0 renseignements, 1 maison.
static func choix_ia(x: Dictionary, m: int, tresor: float, etape: int) -> Array:
	if etape == 0:
		if en_guerre(x) and tresor > 140:
			return ["agents", "paix", ""]
		if x.complot > 42 and tresor > 50:
			return ["agents", "parler", str(faible(x))]
	elif etape == 1:
		if x.regence and tresor > 120:
			return ["maison", "regence", ""]
		if x.candidat == "" and x.releve - m <= 12 and tresor > 50:
			return ["maison", "direct" if x.ordres[0] >= x.ordres[2] else "cadet", ""]
		if x.candidat != "" and x.releve - m <= 6 and x.legitimite < 70 and tresor > 65:
			return ["maison", "serment", ""]
	return []
