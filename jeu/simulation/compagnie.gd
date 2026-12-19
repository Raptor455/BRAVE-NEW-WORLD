extends RefCounted

# Domaine « compagnie » de la partie : la compagnie du joueur (mode principal).
# Les règles pures sont dans compagnie_regles.gd ; ce script tient l'état,
# le fait avancer chaque jour et répond à l'affichage.
#
# monde.etat["compagnie"]["compagnies"] : id -> fiche (textes, nombres, listes) :
#   nom, couleurs [fond, filet], lieu (là où elle se tient), joueur, origine (lieu de levée),
#   armee (id dans les troupes), renom, experience, points, officiers [[clé, fidélité]],
#   attente (jour de réouverture du recrutement d'officiers), contrat ({} sans contrat),
#   accompli {clé de contrat: jour}, appuis {couronne: n}, journal [[jour, texte]]
#
# Liens : l'armée vit dans les troupes (camp = id de la compagnie), sa position dans
# la marche, les guerres dans la diplomatie, la caisse de la compagnie et le trésor
# des couronnes dans l'économie (la prime est réservée à la signature).

const Regles = preload("res://simulation/compagnie_regles.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Marches = preload("res://simulation/couronne_marches.gd")

const TYPE := "cfranche"
const VOISINS_KM := 300.0
const GENERAUX_KM := 430.0
const RESERVE_SUPPOSEE := 500.0   # hommes mobilisables d'une ville, en attendant la population
const JOURNAL_MAX := 60
# L'ancien jeu rallie 12 hommes ; les troupes dissolvent un régiment sous 10 % de son
# plein (12 sur 120) : à 12, la moindre perte la disperserait de nouveau chaque jour.
const RALLIEMENT_HOMMES := 18
# Intendance (bloc 233, cfBuy) : 7 jours de vivres par régiment, au prix du grain
# du marché de la ville (bloc 169 : prix d'un lot ÷ 50), sinon des provisions locales.
const CAPITAINE := "Gabriel de Vaux"
const AGE_CAPITAINE := 30
const AGES := [18, 60]
const ANNEE := Temps.JOURS_PAR_AN
# Maison du capitaine (bloc 195, maisons5 ; bloc 199, création) : nom, devise, origine.
# Les six origines de l'ancien jeu. Le rang de navigation est noté (talents.mer) ; ses
# effets de l'ancien jeu (flotte privée, chartes) ont été écartés avec la compagnie maritime.
const MAISON := "de Vaux"
const DEVISE := "Tenir parole"
const ORIGINES := [
	["Soldat de fortune", "Deux points d'expérience au départ."],
	["Petite noblesse", "Un appui à la cour du lieu de départ."],
	["Maison marchande", "20 or de plus dans la caisse."],
	["Famille exilée", "Deux appuis en France, ou en Angleterre si l'on part de France ; aucun au pays de départ."],
	["Aventurier colonial", "Un rang en Navigation."],
	["Héritier ruiné", "Titre local et dette de 30 or à échéance de 90 jours."],
]
const LOUAGE_CAISSE := 68   # « Les 68 or versés à l'engagement constituent votre caisse » (bloc 233)
const DETTE := {"or": 30, "jours": 90, "relance": 30}
const VIVRES_JOURS := 7
const VIVRES_PRIX := 7

const TEXTES := {
	"quartiers": "Quartiers à %s.",
	"signe": "%s : %d or réservés.",
	"reussi": "%s : +%d or, +2 de renom. %s",
	"echec": "%s : %s Prime rendue.",
	"rompu": "Engagement rompu.",
	"paie": "Solde versée : %d or.",
	"impaye": "Solde impayée : désertions et baisse du moral.",
	"recrues": "%s : %d volontaires rejoignent vos rangs.",
	"officier": "%s rejoint la compagnie.",
	"parti": "%s a quitté votre service.",
	"disperse": "La compagnie est dispersée. Quelques fidèles attendent à %s.",
	"ralliee": "%d fidèles se rassemblent à %s.",
	"vivres": "Ravitaillement à %s : %d or.",
	"capitaine": "%s, %d ans",
	"maison": "Maison %s · « %s » · %s",
	"faits": "%d victoires · %d défaites · %d places prises",
	"dette_soldee": "La dette familiale est soldée.",
	"dette_impayee": "Dette impayée : perte de renom.",
	"titre": "Titre local : %s",
	"dette": "Dette : %d or avant le %s",
	"navigation": "Navigation %d",
	"carriere": "Expérience %d · %d point(s) à placer · Gestion %d · Cour %d · Navigation %d",
	"point": "%s gagne %d point(s) de talent.",
	"talent_inconnu": "Talent inconnu",
	"sans_point": "Aucun point de talent à placer",
	"talent_max": "Talent au plus haut (2)",
	"titre_ble": "Convoi de grain vers %s",
	"titre_garde": "Garde à %s",
	"titre_liaison": "Auprès de %s",
	"titre_front": "Campagne avec %s",
	"offre": "%s · %s · %d or · jusqu'au %s",
	"libre": "Libre de tout engagement",
	"service": "%d jours de service.",
	"livrer": "Livrer un lot de grain.",
}

# ---- Partie neuve et sauvegarde ----

static func preparer(monde) -> void:
	monde.etat["compagnie"] = {"compagnies": {}}

static func compagnies(monde) -> Dictionary:
	return monde.etat["compagnie"]["compagnies"]

static func fiche(monde, id: String) -> Dictionary:
	return compagnies(monde).get(id, {})

static func de_joueur(monde, joueur: String) -> String:
	for id in compagnies(monde):
		if compagnies(monde)[id].joueur == joueur:
			return id
	return ""

# Crée la compagnie et sa troupe de 36 hommes (commandes/creer_compagnie.gd).
# Le capitaine (bloc 233, cfPatron, cfAge) : son nom et son jour de naissance.
# maison : {nom, devise, origine (indice dans ORIGINES), enfants (0, 1 ou 3)}, tout facultatif.
# armee : une compagnie louée par une couronne dont le joueur prend la tête (passation,
# bloc 233) : elle garde ses hommes et sa caisse est la prime de son engagement.
static func creer(monde, joueur: String, nom: String, couleurs: Array, lieu: String,
		capitaine := CAPITAINE, age := AGE_CAPITAINE, maison := {}, armee := "") -> String:
	var id: String = monde.nouvel_id("c")
	var d := Regles.DEPART
	compagnies(monde)[id] = {"nom": nom, "couleurs": couleurs.duplicate(), "lieu": lieu, "joueur": joueur,
		"capitaine": capitaine, "naissance": int(Temps.jour(monde)) - age * ANNEE,
		"maison": str(maison.get("nom", MAISON)), "devise": str(maison.get("devise", DEVISE)),
		"souche": int(maison.get("origine", 0)), "enfants": int(maison.get("enfants", 1)),
		"victoires": 0, "defaites": 0, "prises": 0,
		"origine": lieu, "armee": "", "renom": d.renom, "experience": 0, "points": 1,
		"officiers": [], "attente": 0, "contrat": {}, "accompli": {}, "appuis": {}, "journal": []}
	if armee != "":
		var a := Troupes.armee(monde, armee)
		a.camp = id
		a.erase("louee")
		compagnies(monde)[id].armee = armee
		Economie.encaisser(monde, id, LOUAGE_CAISSE)
	else:
		_lever(monde, id, lieu, d.hommes)
		Economie.encaisser(monde, id, d.or)
	_origine(monde, id, maison)
	monde.DOMAINES["camp"].fonder(monde, id)   # la maison du capitaine (camp, famille)
	monde.DOMAINES["libres"].ouvrir(monde)   # le capitaine rencontre les bandes dès sa création (bloc 186)
	_noter(monde, id, TEXTES.quartiers % Carte.lieu(lieu).get("nom", lieu))
	return id

static func _origine(monde, id: String, maison: Dictionary) -> void:
	var c := fiche(monde, id)
	var pays := Troupes.maitre(monde, c.lieu)
	match int(maison.get("origine", 0)):
		0:
			var x := Regles.apprendre(c.experience, c.points, 2)
			c.experience = x.experience
			c.points = x.points
		1:
			if Diplomatie.COURONNES.has(pays):
				c.appuis[pays] = 1
		2:
			Economie.encaisser(monde, id, 20)
		3:
			c.appuis["ang" if pays == "fra" else "fra"] = 2
		4:
			c["talents"] = {"mer": 1}
		5:
			c["titre"] = pays
			c["dette"] = {"or": DETTE.or, "fin": int(Temps.jour(monde)) + DETTE.jours}

# Dette de l'héritier ruiné (bloc 195) : à l'échéance, payée sur la caisse ; ce qui
# manque est relancé 30 jours plus tard, avec 1 de renom perdu.
static func _dette(monde, id: String, jour: int) -> void:
	var c := fiche(monde, id)
	var d: Dictionary = c.get("dette", {})
	if d.is_empty() or jour < int(d.fin):
		return
	var q := minf(float(d.or), maxf(0.0, Economie.caisse(monde, id)))
	Economie.payer(monde, id, q)
	d.or = float(d.or) - q
	if d.or <= 0.0:
		c.erase("dette")
		_noter(monde, id, TEXTES.dette_soldee)
	else:
		d.fin = jour + DETTE.relance
		c.renom = maxi(0, c.renom - 1)
		_noter(monde, id, TEXTES.dette_impayee)

# Faits d'armes (bloc 188, carrière) : appelés par la bataille et les sièges.
static func noter_bataille(monde, vainqueurs: Array, vaincus: Array) -> void:
	for id in compagnies(monde):
		var c := fiche(monde, id)
		if c.armee in vainqueurs:
			c["victoires"] = int(c.get("victoires", 0)) + 1
		elif c.armee in vaincus:
			c["defaites"] = int(c.get("defaites", 0)) + 1

# Une place prise par camp : comptée aux compagnies de ce camp, ou sous contrat avec lui, présentes.
static func noter_prise(monde, lieu: String, camp: String) -> void:
	for id in compagnies(monde):
		var du_camp: bool = id == camp or str(fiche(monde, id).contrat.get("pays", "")) == camp
		if du_camp and not dispersee(monde, id) and ici(monde, id) == lieu:
			fiche(monde, id)["prises"] = int(fiche(monde, id).get("prises", 0)) + 1

static func _lever(monde, id: String, lieu: String, hommes: float) -> void:
	var c := fiche(monde, id)
	c.armee = Troupes.creer_armee(monde, id, c.nom, lieu, {TYPE: 1})
	# Un millième d'homme de marge : 120 − 108 en réels tombe juste sous le seuil
	# de dissolution des troupes (10 % de l'effectif plein).
	Troupes.pertes(monde, c.armee, Regles.EFFECTIF_MAX - hommes - 0.001)

# ---- Un pas : tout se joue au relevé quotidien ----

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	var jour := int(Temps.jour(monde))
	for id in compagnies(monde):
		_journee(monde, id, jour)

static func _journee(monde, id: String, jour: int) -> void:
	var c := fiche(monde, id)
	# Un an de plus : un point d'expérience au capitaine (capitaines, bloc 191).
	var nee := int(c.get("naissance", -AGE_CAPITAINE * ANNEE))
	if jour > nee and (jour - nee) % ANNEE == 0:
		_apprendre(monde, id, 1)
	if dispersee(monde, id):
		# Dispersée : le contrat échoue, le renom est perdu ; quelques fidèles attendent
		# au lieu de levée que le joueur les rallie (bloc 233, relever / cfRally).
		_disperser(monde, id)
		return
	c.lieu = Troupes.ou_est(monde, c.armee)
	_dette(monde, id, jour)
	if jour % Regles.JOURS_PAIE == 0:
		_paie(monde, id, jour)
	if not c.contrat.is_empty():
		_mission(monde, id, jour)

static func _paie(monde, id: String, jour: int) -> void:
	var c := fiche(monde, id)
	var avant := Economie.caisse(monde, id)
	var r := Regles.paie({"jour": jour, "or": avant, "unites": [Troupes.effectif(monde, c.armee)],
		"moral": Troupes.moral(monde, c.armee), "officiers": c.officiers, "gestion": talent(c, "gestion")})
	_officiers(monde, id, r.officiers, jour)
	Economie.payer(monde, id, avant - r.or)
	if r.paye:
		_noter(monde, id, TEXTES.paie % int(avant - r.or))
	else:
		# Désertions par la règle de la compagnie ; le moral passe par celle des troupes.
		Troupes.pertes(monde, c.armee, Troupes.effectif(monde, c.armee) * (1.0 - Regles.IMPAYE_RESTE))
		Troupes.solde_impayee(monde, id)
		_noter(monde, id, TEXTES.impaye)

static func _officiers(monde, id: String, nouveaux: Array, jour: int) -> void:
	var c := fiche(monde, id)
	for o in c.officiers:
		if not nouveaux.any(func(n): return n[0] == o[0]):
			c.attente = jour + Regles.ATTENTE_APRES_DEPART
			_noter(monde, id, TEXTES.parti % Regles.OFFICIERS[o[0]].nom)
	c.officiers = nouveaux

static func _mission(monde, id: String, jour: int) -> void:
	var c := fiche(monde, id)
	var j: Dictionary = c.contrat
	var ctx := {"jour": jour, "jour_paye": jour, "contrat": j, "lieu": Marche.lieu(monde, c.armee),
		"en_marche": Marche.en_marche(monde, c.armee), "proprietaire": Troupes.maitre(monde, j.ville) if j.ville != "" else "",
		"garnison": j.ville != "" and _garnison(monde, j.ville, j.pays), "distance_general": null,
		"guerres": {j.pays: _ennemis(monde, j.pays)}, "vivres": 0.0, "unites": 0}
	if j.general != "" and Troupes.armee(monde, j.general).get("camp", "") == j.pays:
		ctx.distance_general = _distance(monde, c.armee, j.general)
	var r := Regles.mission_locale(ctx)
	j.reste = r.reste
	if r.issue != "":
		_regler(monde, id, r.issue == "reussi", r.raison)

static func _regler(monde, id: String, ok: bool, raison: String) -> void:
	var c := fiche(monde, id)
	var j: Dictionary = c.contrat
	var r := Regles.reglement_local({"ok": ok, "jour": int(Temps.jour(monde)), "contrat": j, "renom": c.renom,
		"appuis": c.appuis, "officiers": c.officiers, "or": 0, "tresor": 0, "grain": 0})
	# La prime réservée à la signature va à la compagnie, ou revient à l'employeur.
	if ok:
		Economie.encaisser(monde, id, j.prime)
	elif not j.prive:
		Economie.encaisser(monde, j.pays, j.prime)
	c.renom = r.renom
	c.appuis = r.appuis
	c.accompli[j.cle] = r.accompli[j.cle]
	_apprendre(monde, id, r.experience)
	_officiers(monde, id, r.officiers, int(Temps.jour(monde)))
	if not j.prive:
		Diplomatie.signaler_contrat(monde, id, j.pays, 1 if ok else -1)
	_noter(monde, id, (TEXTES.reussi % [j.titre, j.prime, raison]) if ok else (TEXTES.echec % [j.titre, raison]))
	c.contrat = {}

# ---- Ce que la compagnie voit : offres du lieu et des généraux proches ----

static func offres(monde, id: String) -> Array:
	var c := fiche(monde, id)
	if c.is_empty() or Troupes.armee(monde, c.armee).is_empty():
		return []
	var ici := ici(monde, id)
	var ville = null
	var voisins := []
	var pays := Troupes.maitre(monde, ici) if ici != "" else ""
	if Diplomatie.COURONNES.has(pays):
		ville = {"id": ici, "pays": pays, "grain": Regles.LOT, "garnison": _garnison(monde, ici, pays)}
		var proches := Carte.voisins(ici).filter(func(v): return Troupes.maitre(monde, v) == pays \
			and Carte.distance(ici, v) < VOISINS_KM)
		proches.sort_custom(func(a, b): return Carte.distance(ici, a) < Carte.distance(ici, b))
		for v in proches:
			var a := Marche.apercu(monde, c.armee, v)
			if not a.has("refus"):
				voisins.append({"id": v, "jours": a.jours})
	var generaux := []
	for aid in Troupes.armees(monde):
		var camp: String = Troupes.armee(monde, aid).camp
		if Diplomatie.COURONNES.has(camp):
			var d := _distance(monde, c.armee, aid)
			if d < GENERAUX_KM:
				generaux.append({"id": aid, "pays": camp, "distance": d, "en_guerre": not _ennemis(monde, camp).is_empty()})
	generaux.sort_custom(func(a, b): return a.distance < b.distance or (a.distance == b.distance and a.id < b.id))
	var tresors := {}
	for k in Diplomatie.COURONNES:
		tresors[k] = Economie.caisse(monde, k)
	var liste := Regles.offres_locales({"jour": int(Temps.jour(monde)), "renom": c.renom, "cour": talent(c, "cour"),
		"secretaire": _a(c, "secretaire"), "accompli": c.accompli, "ville": ville, "voisins": voisins,
		"generaux": generaux, "tresors": tresors})
	for o in liste:
		var cible: String = Carte.lieu(o.ville).get("nom", o.ville) if o.general == "" \
			else String(Troupes.armee(monde, o.general).get("nom", o.general))
		o["titre"] = TEXTES["titre_" + ("ble" if o.type == "blé" else o.type)] % cible
	return liste

# ---- Carrière du capitaine (bloc 191, capitaines) : expérience, points, talents ----

# La navigation (talents.mer, origine « Aventurier colonial ») reste notée mais ne s'apprend
# pas : sans flotte privée, elle n'a pas d'effet (docs/regles/compagnie.md).
const TALENTS := ["gestion", "cour"]
const TALENT_MAX := 2

static func talent(c: Dictionary, k: String) -> int:
	return int(c.get("talents", {}).get(k, 0))

static func _apprendre(monde, id: String, gain: int) -> void:
	var c := fiche(monde, id)
	var avant := int(c.points)
	var x := Regles.apprendre(int(c.experience), int(c.points), gain)
	c.experience = x.experience
	c.points = x.points
	if int(c.points) > avant:
		_noter(monde, id, TEXTES.point % [c.get("capitaine", CAPITAINE), int(c.points) - avant])

static func refus_talent(monde, id: String, k: String) -> String:
	var c := fiche(monde, id)
	if not TALENTS.has(k):
		return TEXTES.talent_inconnu
	if int(c.points) < 1:
		return TEXTES.sans_point
	if talent(c, k) >= TALENT_MAX:
		return TEXTES.talent_max
	return ""

static func apprendre_talent(monde, id: String, k: String) -> void:
	var c := fiche(monde, id)
	if not c.has("talents"):
		c["talents"] = {}
	c.talents[k] = talent(c, k) + 1
	c.points = int(c.points) - 1

static func _a(c: Dictionary, cle: String) -> bool:
	return c.officiers.any(func(o): return o[0] == cle)

static func _garnison(monde, lieu: String, pays: String) -> bool:
	for aid in Troupes.armees(monde):
		if Troupes.armee(monde, aid).camp == pays and Marche.lieu(monde, aid) == lieu:
			return true
	return false

static func _ennemis(monde, pays: String) -> Array:
	return Diplomatie.ennemis(monde.etat["diplomatie"], pays)

static func _distance(monde, a: String, b: String) -> float:
	var p := Marche.position(monde, a)
	var q := Marche.position(monde, b)
	if p.is_empty() or q.is_empty():
		return INF
	return sqrt(pow(p[0] - q[0], 2) + pow(p[1] - q[1], 2))

# Lieu où la compagnie fait halte ("" en route). Au pas de sa levée, la marche
# ne la suit pas encore : elle est à son lieu de levée.
static func ici(monde, id: String) -> String:
	var a: String = fiche(monde, id).get("armee", "")
	if Marche.position(monde, a).is_empty():
		return Troupes.ou_est(monde, a)
	return Marche.lieu(monde, a)

# ---- Ordres (commandes/signer_contrat.gd, rompre_contrat.gd, recruter.gd, engager_officier.gd) ----

static func signer(monde, id: String, cle: String) -> void:
	var c := fiche(monde, id)
	for o in offres(monde, id):
		if o.cle == cle:
			if not o.prive:
				Economie.payer(monde, o.pays, o.prime)
			c.contrat = o
			_noter(monde, id, TEXTES.signe % [o.titre, o.prime])
			return

static func rompre(monde, id: String) -> void:
	_regler(monde, id, false, TEXTES.rompu)

static func recrues_possibles(monde, id: String) -> int:
	var c := fiche(monde, id)
	return Regles.recrues(Troupes.effectif(monde, c.armee), RESERVE_SUPPOSEE, _a(c, "lieutenant"))

static func recruter(monde, id: String) -> void:
	var c := fiche(monde, id)
	var k := mini(recrues_possibles(monde, id), int(Economie.caisse(monde, id)))
	Troupes.regagner(monde, c.armee, float(k) / Regles.EFFECTIF_MAX)
	Economie.payer(monde, id, k)
	_noter(monde, id, TEXTES.recrues % [Carte.lieu(c.lieu).get("nom", c.lieu), k])

static func engager(monde, id: String, cle: String) -> void:
	var c := fiche(monde, id)
	Economie.payer(monde, id, Regles.OFFICIERS[cle].prix)
	c.officiers.append([cle, float(Regles.FIDELITE_DEPART)])
	_noter(monde, id, TEXTES.officier % Regles.OFFICIERS[cle].nom)

# Sanctions de la dispersion, une seule fois : contrat échoué, renom perdu.
static func _disperser(monde, id: String) -> void:
	var c := fiche(monde, id)
	if c.armee == "":
		return
	if not c.contrat.is_empty():
		_regler(monde, id, false, Regles.TEXTES.objectif)
	c.armee = ""
	c.renom = 0
	_noter(monde, id, TEXTES.disperse % Carte.lieu(c.origine).get("nom", c.origine))

static func dispersee(monde, id: String) -> bool:
	return Troupes.armee(monde, str(fiche(monde, id).get("armee", ""))).is_empty()

# Rassemble les fidèles au lieu de levée (commandes/rallier.gd).
static func rallier(monde, id: String) -> void:
	_disperser(monde, id)   # ralliée avant le relevé du jour : la sanction tombe quand même
	var c := fiche(monde, id)
	var hommes := maxi(Regles.RALLIEMENT.hommes, RALLIEMENT_HOMMES)
	_lever(monde, id, c.origine, hommes)
	c.lieu = c.origine
	_noter(monde, id, TEXTES.ralliee % [hommes, Carte.lieu(c.origine).get("nom", c.origine)])

# Rations qu'un achat ajouterait aux bagages (0 : plus de place).
static func vivres_achetables(monde, id: String) -> float:
	var a: String = fiche(monde, id).get("armee", "")
	var n: int = Troupes.armee(monde, a).get("regiments", []).size()
	var place := Ravitaillement.capacite(n, Ravitaillement.bagages(monde, a)) - Ravitaillement.vivres(monde, a)
	return clampf(place, 0.0, float(VIVRES_JOURS * n))

# Prix de 7 jours au marché d'une ville d'Europe tenue par une couronne : le prix du
# grain d'un lot ÷ 50, arrondi au-dessus (bloc 233, grain()). Les marchés ne vivent pas
# encore dans la partie : stock d'ouverture et besoin de la ville (bloc 169).
static func prix_marche(monde, lieu: String) -> int:
	var l := Carte.lieu(lieu)
	if l.is_empty() or not Diplomatie.COURONNES.has(Troupes.maitre(monde, lieu)) \
			or str(l.get("genre", "")) != "v" or not Marches.en_europe(l):
		return VIVRES_PRIX
	var v := {"id": lieu, "taille": l.get("taille", 0), "port": l.get("port", false), "lat": l.lat, "lon": l.lon,
		"maitre": str(l.get("maitre", "")), "terrain": str(l.get("terrain", "plaine"))}
	return ceili(Marches.prix(0, Marches.ouverture(v)[0], Marches.besoins(v)[0]) / 50.0)

# Prix d'un achat : celui de 7 jours, au prorata de la place libre (1 or au moins).
static func prix_vivres(monde, id: String) -> int:
	var n: int = Troupes.armee(monde, str(fiche(monde, id).get("armee", ""))).get("regiments", []).size()
	var plein := prix_marche(monde, ici(monde, id))
	if n == 0:
		return plein
	return maxi(1, ceili(plein * vivres_achetables(monde, id) / float(VIVRES_JOURS * n) - 0.0001))

static func acheter_vivres(monde, id: String) -> void:
	var c := fiche(monde, id)
	var prix := prix_vivres(monde, id)
	Ravitaillement.recevoir(monde, c.armee, vivres_achetables(monde, id))
	Economie.payer(monde, id, prix)
	_noter(monde, id, TEXTES.vivres % [Carte.lieu(c.lieu).get("nom", c.lieu), prix])

# Lieu que vise le contrat en cours : la ville, ou celle où se tient le général ("" sans cible).
static func objectif(monde, id: String) -> String:
	var j: Dictionary = fiche(monde, id).get("contrat", {})
	if j.is_empty():
		return ""
	if j.general == "":
		return j.ville
	return Troupes.ou_est(monde, j.general) if not Troupes.armee(monde, j.general).is_empty() else ""

static func _noter(monde, id: String, texte: String) -> void:
	var j: Array = fiche(monde, id).journal
	j.push_front([int(Temps.jour(monde)), texte])
	if j.size() > JOURNAL_MAX:
		j.resize(JOURNAL_MAX)

# ---- Écran Compagnie (affichage/ecrans/compagnie_table.gd) ----

static func vue_compagnie(monde, id: String) -> Dictionary:
	var c := fiche(monde, id)
	if c.is_empty():
		return {}
	var jour := int(Temps.jour(monde))
	var j: Dictionary = c.contrat
	return {
		"officiers": c.officiers.map(func(o): return Regles.OFFICIERS[o[0]].role),
		"contrat": TEXTES.libre if j.is_empty() else "%s · %d or · jusqu'au %s" % [j.titre, j.prime, Temps.texte_date(j.fin)],
		"offres": [] if not j.is_empty() else offres(monde, id).map(func(o): return {"id": o.cle,
			"texte": TEXTES.offre % [o.titre, Regles.TEXTES.guilde if o.prive else Diplomatie.T.le(o.pays), o.prime, Temps.texte_date(o.fin)],
			"aide": (TEXTES.service % o.reste) if o.reste > 0 else TEXTES.livrer}),
		"solde": Regles.solde_hebdomadaire(Troupes.effectif(monde, c.armee), c.officiers, talent(c, "gestion")),
		"carriere": TEXTES.carriere % [int(c.experience), int(c.points), talent(c, "gestion"), talent(c, "cour"), talent(c, "mer")],
		"paie": Regles.JOURS_PAIE - jour % Regles.JOURS_PAIE,
		"renom": c.renom,
		"capitaine": TEXTES.capitaine % [c.get("capitaine", CAPITAINE), age_capitaine(monde, id)],
		"maison": " · ".join(PackedStringArray([TEXTES.maison % [c.get("maison", MAISON), c.get("devise", DEVISE),
			ORIGINES[int(c.get("souche", 0))][0]]] + _distinctions(c))),
		"faits": TEXTES.faits % [int(c.get("victoires", 0)), int(c.get("defaites", 0)), int(c.get("prises", 0))],
	}

static func _distinctions(c: Dictionary) -> Array:
	var r := []
	if str(c.get("titre", "")) != "":
		r.append(TEXTES.titre % Diplomatie.T.le(c.titre))
	if int(c.get("talents", {}).get("mer", 0)) > 0:
		r.append(TEXTES.navigation % int(c.talents.mer))
	if not c.get("dette", {}).is_empty():
		r.append(TEXTES.dette % [ceili(float(c.dette.or)), Temps.texte_date(c.dette.fin)])
	return r

static func age_capitaine(monde, id: String) -> int:
	var c := fiche(monde, id)
	return floori((Temps.jour(monde) - float(c.get("naissance", -AGE_CAPITAINE * ANNEE))) / ANNEE)
