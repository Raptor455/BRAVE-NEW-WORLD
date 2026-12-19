extends RefCounted

# Domaine « libres » : les compagnies libres de 1607 (bandes) et les commissions
# que les couronnes leur signent (bloc 186, service-libre ; écran V250 armees.gd,
# mode « compagnies »).
#
# Le marché s'ouvre à la première consultation (bouton Compagnies, ou création d'une
# compagnie de joueur) : jusque-là, l'ordre de bataille de 1607 reste celui du scénario.
# Chaque bande est une armée d'une compagnie franche, camp « bande<i> », neutre.
# Une couronne finance une seule commission à la fois : 30 ou 90 jours auprès d'un de
# ses généraux. Le trésor réserve toute la prime à la signature ; la bande la touche par
# quinzaine si elle s'est tenue 10 jours sur 15 à 15 km ou moins du général.
#
# monde.etat["libres"] :
#   ouvert (bool), bandes {camp: {index, nom, couleur, origine, armee, renom, libre, halte}},
#   commissions [{bande, nom, pays, general, titre, duree, debut, fin, prime, quinzaine,
#   verse, presence, jours [bool], cible}], bulletin [[jour, texte]], dernier (jour relevé)

const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")

const TYPE := "cfranche"
const DUREES := [30, 90]
const GENERAUX_KM := 420.0
const PRESENCE_KM := 15.0
const PRESENCE_JOURS := 10
const QUINZAINE := 15
const MORAL_GENERAL := 3.0
const IA_KM := 125.0          # une couronne de l'ordinateur engage une bande à moins de 125 km
const IA_MARGE := 40          # … si son trésor garde 40 or après la prime de 30 jours
const MORAL_BANDE := 78.0
const BULLETIN_MAX := 30
# Compagnie louée (engager, bloc 233) : 68 or, une compagnie franche pleine, moral 80.
const LOUAGE := {"prix": 68, "moral": 80.0}

# [nom, base, seconde ville, hommes, couleur] (profils du bloc 186)
const PROFILS := [
	["Les Renards de l'Escaut", "anvers", "bruxelles", 74, "#bd8043"],
	["Les Gardes de Zélande", "middelbourg", "rotterdam", 86, "#51979c"],
	["La Maison du Lys", "lille", "paris", 68, "#6885bc"],
	["Les Loups du Pô", "milan", "genes", 104, "#9682b3"],
	["Les Frères du Tage", "lisbonne", "porto", 82, "#82a375"],
	["La Rose du Nord", "londres", "bristol", 92, "#c25c5b"],
	["Les Nefs du Ponant", "brest", "nantes", 46, "#627c94"],
	["Les Pèlerins de Castille", "madrid", "valladolid", 71, "#b26956"],
	["La Maison de la Meuse", "rotterdam", "amsterdam", 40, "#578e93"],
	["Les Meuniers de Picardie", "amiens", "rouen", 62, "#8080a9"],
	["Les Pionniers de Bahia", "salvador", "ilheus", 34, "#aa7b44"],
	["Les Aigles de Sicile", "palerme", "naples", 55, "#aa6951"],
	["Les Fils de la Tamise", "bristol", "plymouth", 42, "#957093"],
	["La Nouvelle Aquitaine", "bordeaux", "larochelle", 44, "#537eac"],
	["Les Cavaliers de Grenade", "granada", "malaga", 70, "#997642"],
	["Les Sucriers du Brésil", "olinda", "recife", 32, "#679568"],
	["Les Acadiens libres", "portroyal", "portroyal", 32, "#b27b6f"],
	["Les Frères des Antilles", "lahavane", "santiagocuba", 38, "#a99056"],
	["Les Gardes du Nord", "york", "hull", 53, "#78949d"],
	["Le Guet du Rhône", "lyon", "marseille", 65, "#837ea2"],
]

const TEXTES := {
	"engagement": "Engagement auprès de %s · %d j.",
	"titre": "Service de %s",
	"achevee": "Commission achevée.",
	"interrompu": "Service interrompu · %d jours de présence sur 15.",
	"rompu": "Contrat rompu.",
	"dissoute": "Compagnie dissoute.",
	"indisponible": "Général indisponible.",
	"comptes": "%s %d or versés, %d rendus au trésor.",
	"disperse": "La troupe se disperse.",
	# refus
	"ferme": "Ouvrez d'abord le marché des compagnies",
	"bande": "Compagnie inconnue",
	"occupee": "Cette compagnie sert déjà",
	"general": "Choisissez un de vos généraux",
	"loin": "Le général est à plus de 420 km",
	"une": "Une commission à la fois",
	"duree": "Durée de 30 ou 90 jours",
	"fonds": "Fonds insuffisants",
	"aucune": "La commission a déjà pris fin",
	"pays": "Vous ne tenez pas de couronne",
	"louee_nom": "Les Francs %s",
	"louee": "%s · %d hommes passent sous les ordres de %s.",
	"ville_tenue": "Arrêtez l'armée dans une de vos villes",
	"pas_louee": "Seule une compagnie louée peut changer de chef",
	"seule": "Rassemblez la compagnie seule dans une ville pour en prendre la tête",
	"passation": "%s quitte le service de %s : son capitaine prend la tête de la compagnie.",
}

# ---- Partie neuve et sauvegarde ----

static func preparer(monde) -> void:
	monde.etat["libres"] = _vide()

static func _vide() -> Dictionary:
	return {"ouvert": false, "bandes": {}, "commissions": [], "bulletin": [], "dernier": 0}

# Sauvegarde faite avant ce domaine : marché fermé.
static func verifier_donnees(monde) -> String:
	if not monde.etat.has("libres"):
		monde.etat["libres"] = _vide()
	return ""

static func _e(monde) -> Dictionary:
	return monde.etat["libres"]

static func ouvert(monde) -> bool:
	return bool(_e(monde).ouvert)

# Ouvre le marché : les vingt bandes de 1607 entrent en campagne (demarrer, bloc 186).
static func ouvrir(monde) -> void:
	var e := _e(monde)
	if e.ouvert:
		return
	e.ouvert = true
	var jour := int(Temps.jour(monde))
	e.dernier = jour
	for i in PROFILS.size():
		var p: Array = PROFILS[i]
		if Carte.lieu(p[1]).is_empty():
			continue
		var camp := "bande%d" % i
		var aid := Troupes.creer_armee(monde, camp, p[0], p[1], {TYPE: 1})
		var a := Troupes.armee(monde, aid)
		a.regiments[0].hommes = float(p[3])
		a.moral = MORAL_BANDE
		Marche.placer(monde, aid, p[1])
		Economie.encaisser(monde, camp, 95 if i >= 6 else 60)
		e.bandes[camp] = {"index": i, "nom": p[0], "couleur": p[4], "origine": p[1], "armee": aid,
			"renom": 0, "libre": jour + 3 + i, "halte": jour + 1}

# ---- Lecture ----

static func bandes(monde) -> Dictionary:
	return _e(monde).bandes

static func bande(monde, camp: String) -> Dictionary:
	return bandes(monde).get(camp, {})

static func est_bande(camp: String) -> bool:
	return camp.begins_with("bande")

static func hommes(monde, camp: String) -> int:
	return int(round(Troupes.effectif(monde, bande(monde, camp).get("armee", ""))))

static func commissions(monde) -> Array:
	return _e(monde).commissions

static func bulletin(monde) -> Array:
	return _e(monde).bulletin

static func emploi(monde, camp: String) -> Dictionary:
	for j in commissions(monde):
		if j.bande == camp:
			return j
	return {}

# Camp dont une bande partage les guerres : son employeur, ou "" (neutre) sans commission.
static func camp_de_guerre(monde, camp: String) -> String:
	if not est_bande(camp):
		return camp
	return String(emploi(monde, camp).get("pays", ""))

static func commission_de(monde, pays: String) -> Dictionary:
	for j in commissions(monde):
		if j.pays == pays:
			return j
	return {}

# Solde d'une bande par semaine (bloc 233 : un or par six hommes).
static func solde(monde, camp: String) -> int:
	return int(ceil(hommes(monde, camp) / 6.0))

# Prix par quinzaine (prix, bloc 186) et prime totale (termes « fixe », bloc 188).
static func prix(monde, camp: String, duree: int) -> int:
	return int(ceil(hommes(monde, camp) / 6.0)) * 2 + (16 if duree == 90 else 11) \
		+ mini(8, int(bande(monde, camp).get("renom", 0)))

static func prime(monde, camp: String, duree: int) -> int:
	return prix(monde, camp, duree) * (duree / QUINZAINE)

# Un général de couronne peut employer une bande (chef, bloc 186).
static func est_general(monde, aid: String) -> bool:
	var a := Troupes.armee(monde, aid)
	return not a.is_empty() and not a.place and Diplomatie.COURONNES.has(a.camp) \
		and not bool(a.get("louee", false)) and Marche.position(monde, aid).size() == 2

# Position en km ; une armée tout juste levée (pas encore suivie par la marche) est à son lieu.
static func position(monde, aid: String) -> Array:
	var p := Marche.position(monde, aid)
	if p.is_empty() and not Troupes.armee(monde, aid).is_empty():
		var l := Carte.lieu(Troupes.ou_est(monde, aid))
		if not l.is_empty():
			return [float(l.x), float(l.y)]
	return p

static func distance(monde, a: String, b: String) -> float:
	var p := position(monde, a)
	var q := position(monde, b)
	if p.size() != 2 or q.size() != 2:
		return INF
	return sqrt(pow(p[0] - q[0], 2) + pow(p[1] - q[1], 2))

# Généraux à 420 km au plus d'une bande, les plus proches d'abord (en guerre : 100 km de moins).
# chefs : relevé de _chefs(), fait une fois par jour.
static func generaux(monde, camp: String, pays := "", chefs := []) -> Array:
	var b := bande(monde, camp)
	var p := position(monde, b.armee)
	if p.size() != 2:
		return []
	if chefs.is_empty():
		chefs = _chefs(monde)
	var r := []
	for g in chefs:
		if pays == "" or g.camp == pays:
			var d := sqrt(pow(p[0] - g.x, 2) + pow(p[1] - g.y, 2))
			if d <= GENERAUX_KM:
				r.append([d - (100.0 if g.guerre else 0.0), g.id])
	r.sort()
	return r.map(func(x): return x[1])

# Généraux des couronnes : [{id, camp, x, y, guerre}].
static func _chefs(monde) -> Array:
	var guerre := {}
	var r := []
	for aid in Troupes.armees(monde):
		if est_general(monde, aid):
			var c: String = Troupes.armee(monde, aid).camp
			if not guerre.has(c):
				guerre[c] = not _ennemis(monde, c).is_empty()
			var q := Marche.position(monde, aid)
			r.append({"id": aid, "camp": c, "x": q[0], "y": q[1], "guerre": guerre[c]})
	return r

static func _ennemis(monde, pays: String) -> Array:
	return Diplomatie.ennemis(monde.etat["diplomatie"], pays)

# Offres vues par une couronne : bandes libres près d'au moins un de ses généraux.
# [{bande, nom, couleur, hommes, lieu, km, general, prime30, prime90}], les plus proches d'abord.
static func offres(monde, pays: String) -> Array:
	var r := []
	var chefs := _chefs(monde)
	for camp in bandes(monde):
		var b := bande(monde, camp)
		if not emploi(monde, camp).is_empty() or Troupes.armee(monde, b.armee).is_empty():
			continue
		var g := generaux(monde, camp, pays, chefs)
		if g.is_empty():
			continue
		r.append({"bande": camp, "nom": b.nom, "couleur": b.couleur, "hommes": hommes(monde, camp),
			"lieu": Troupes.ou_est(monde, b.armee), "km": int(round(distance(monde, b.armee, g[0]))),
			"general": g[0], "prime30": prime(monde, camp, 30), "prime90": prime(monde, camp, 90)})
	r.sort_custom(func(x, y): return x.km < y.km or (x.km == y.km and x.bande < y.bande))
	return r

# ---- Signer, finir ----

static func refus_signer(monde, camp: String, general: String, duree: int) -> String:
	if not ouvert(monde):
		return TEXTES.ferme
	var b := bande(monde, camp)
	if b.is_empty() or Troupes.armee(monde, b.armee).is_empty():
		return TEXTES.bande
	if not emploi(monde, camp).is_empty():
		return TEXTES.occupee
	if not DUREES.has(duree):
		return TEXTES.duree
	if not est_general(monde, general):
		return TEXTES.general
	var pays: String = Troupes.armee(monde, general).camp
	if not commission_de(monde, pays).is_empty():
		return TEXTES.une
	if distance(monde, b.armee, general) > GENERAUX_KM:
		return TEXTES.loin
	if Economie.caisse(monde, pays) < prime(monde, camp, duree):
		return TEXTES.fonds
	return ""

static func signer(monde, camp: String, general: String, duree: int) -> void:
	var b := bande(monde, camp)
	var g := Troupes.armee(monde, general)
	var jour := int(Temps.jour(monde))
	var j := {"bande": camp, "nom": b.nom, "pays": g.camp, "general": general,
		"titre": TEXTES.titre % g.nom, "duree": duree, "debut": jour, "fin": jour + duree,
		"prime": prime(monde, camp, duree), "quinzaine": prix(monde, camp, duree),
		"verse": 0, "presence": 0, "jours": [], "cible": ""}
	Economie.payer(monde, g.camp, j.prime)
	Marche.halte(monde, b.armee)   # la bande quitte sa route pour rejoindre le général
	commissions(monde).append(j)
	_publier(monde, b.nom, TEXTES.engagement % [g.nom, duree])
	_suivre(monde, j)

static func fin(monde, camp: String, ok: bool, motif: String) -> void:
	var j := emploi(monde, camp)
	if j.is_empty():
		return
	var reste: int = int(j.prime) - int(j.verse)
	Economie.encaisser(monde, j.pays, reste)
	commissions(monde).erase(j)
	var b := bande(monde, camp)
	if not b.is_empty():
		var jour := int(Temps.jour(monde))
		if not Troupes.armee(monde, b.armee).is_empty():
			Marche.halte(monde, b.armee)
		b.libre = jour + 7
		b.halte = jour + 2
		if ok:
			b.renom = int(b.renom) + 2
	_publier(monde, j.nom, TEXTES.comptes % [motif, int(j.verse), reste])

static func _publier(monde, nom: String, texte: String) -> void:
	var l: Array = bulletin(monde)
	l.push_front([int(Temps.jour(monde)), nom + " · " + texte])
	if l.size() > BULLETIN_MAX:
		l.resize(BULLETIN_MAX)

# La bande marche vers son général s'il a bougé (suivre, bloc 186).
static func _suivre(monde, j: Dictionary) -> void:
	var b := bande(monde, j.bande)
	if distance(monde, b.armee, j.general) <= 6.0:
		return
	var vers = Marche.lieu(monde, j.general)
	if vers == "":
		vers = Marche.position(monde, j.general)
	var cle := str(vers)
	if cle == j.cible and Marche.en_marche(monde, b.armee):
		return
	if Marche.apercu(monde, b.armee, vers).has("refus"):
		return
	Marche.marcher(monde, b.armee, vers)
	j.cible = cle

# ---- Un pas : tout se joue au relevé quotidien ----

static func pas(monde) -> void:
	var e := _e(monde)
	if not e.ouvert or not Temps.nouveau_jour(monde):
		return
	var jour := int(Temps.jour(monde))
	if int(e.dernier) >= jour:
		return
	e.dernier = jour
	for j in commissions(monde).duplicate():
		_service(monde, j, jour)
	var chefs := []
	for camp in bandes(monde).keys():
		_itineraire(monde, camp, jour, chefs)

static func _service(monde, j: Dictionary, jour: int) -> void:
	var b := bande(monde, j.bande)
	var aid: String = b.get("armee", "")
	if b.is_empty() or Troupes.armee(monde, aid).is_empty():
		fin(monde, j.bande, false, TEXTES.dissoute)
		return
	if not est_general(monde, j.general) or Troupes.armee(monde, j.general).camp != j.pays:
		fin(monde, j.bande, false, TEXTES.indisponible)
		return
	_suivre(monde, j)
	var proche := distance(monde, aid, j.general) <= PRESENCE_KM
	j.jours.append(proche)
	if proche:
		j.presence = int(j.presence) + 1
		Ravitaillement.recevoir(monde, aid, 1.0)   # rations fournies par le général
	if jour <= int(j.debut) or (jour - int(j.debut)) % QUINZAINE != 0:
		return
	var present := int(j.presence)
	j.presence = 0
	j.jours = []
	if present < PRESENCE_JOURS:
		fin(monde, j.bande, false, TEXTES.interrompu % present)
		return
	Economie.encaisser(monde, j.bande, j.quinzaine)
	j.verse = int(j.verse) + int(j.quinzaine)
	var g := Troupes.armee(monde, j.general)
	g.moral = minf(100.0, float(g.moral) + MORAL_GENERAL)
	if jour >= int(j.fin):
		fin(monde, j.bande, true, TEXTES.achevee)

# Vie d'une bande libre (itineraire, bloc 186) : solde chaque semaine, vivres en ville,
# engagement par une couronne de l'ordinateur, sinon va-et-vient entre ses deux villes.
static func _itineraire(monde, camp: String, jour: int, chefs: Array) -> void:
	var b := bande(monde, camp)
	var aid: String = b.armee
	if Troupes.armee(monde, aid).is_empty():
		return
	if jour % 7 == 0:
		var s := solde(monde, camp)
		if Economie.caisse(monde, camp) < s:
			Troupes.pertes(monde, aid, Troupes.effectif(monde, aid) * 0.1)
			var a := Troupes.armee(monde, aid)
			if a.is_empty():
				_publier(monde, b.nom, TEXTES.disperse)
				return
			a.moral = maxf(0.0, float(a.moral) - 6.0)
		Economie.payer(monde, camp, minf(s, Economie.caisse(monde, camp)))
	if not emploi(monde, camp).is_empty():
		return
	var ville := Marche.lieu(monde, aid)
	if ville != "" and not Carte.lieu(ville).is_empty() and Ravitaillement.jours(monde, aid) < 10 \
			and Economie.caisse(monde, camp) >= 4:
		Ravitaillement.recevoir(monde, aid, 10.0)
		Economie.payer(monde, camp, 4)
	if jour >= int(b.libre) and _engager_par_l_ia(monde, camp, chefs):
		return
	# Le va-et-vient des bandes libres entre leurs deux villes (itineraire, bloc 186) n'est
	# pas repris : vingt colonnes en marche coûtent trois secondes de simulation par mois
	# (Marche._rencontres compare chaque armée qui bouge à toutes les autres à chaque pas).
	# Une bande libre tient ses quartiers ; elle marche quand elle sert un général.

# chefs : relevé partagé par les bandes du jour, fait à la première qui en a besoin.
static func _engager_par_l_ia(monde, camp: String, chefs: Array) -> bool:
	var b := bande(monde, camp)
	var prime30 := prime(monde, camp, 30)
	var payeurs := Diplomatie.COURONNES.filter(func(c): return Troupes.ordinateur(monde, c) \
		and commission_de(monde, c).is_empty() and Economie.caisse(monde, c) >= prime30 + IA_MARGE)
	if payeurs.is_empty():
		return false
	if chefs.is_empty():
		chefs.append_array(_chefs(monde))
	for g in generaux(monde, camp, "", chefs):
		var pays: String = Troupes.armee(monde, g).camp
		if payeurs.has(pays) and distance(monde, b.armee, g) < IA_KM:
			signer(monde, camp, g, 30)
			return true
	return false

# ---- Compagnie louée et passation (bloc 233 : engager, passation) ----

static func refus_louer(monde, pays: String, armee: String) -> String:
	var a := Troupes.armee(monde, armee)
	if a.is_empty() or a.camp != pays or a.place:
		return TEXTES.general
	var l := Marche.lieu(monde, armee)
	if l == "" or Troupes.maitre(monde, l) != pays:
		return TEXTES.ville_tenue
	if Economie.caisse(monde, pays) < LOUAGE.prix:
		return TEXTES.fonds
	return ""

# Une compagnie franche pleine sous les ordres de la couronne, à côté de l'armée.
static func louer(monde, pays: String, armee: String) -> String:
	var l := Marche.lieu(monde, armee)
	Economie.payer(monde, pays, LOUAGE.prix)
	var nom: String = TEXTES.louee_nom % _de(String(Carte.lieu(l).get("nom", l)))
	var aid := Troupes.creer_armee(monde, pays, nom, l, {TYPE: 1})
	var a := Troupes.armee(monde, aid)
	a.moral = LOUAGE.moral
	a["louee"] = true
	Marche.placer(monde, aid, l)   # suivie tout de suite par la marche, même en pause
	_publier(monde, nom, TEXTES.louee % [nom, hommes_armee(monde, aid), Diplomatie.T.le(pays)])
	return aid

static func hommes_armee(monde, aid: String) -> int:
	return int(round(Troupes.effectif(monde, aid)))

static func _de(nom: String) -> String:
	return ("d'" + nom) if "AEIOUÉÈÂÎÔH".contains(nom.left(1)) else ("de " + nom)

static func refus_passation(monde, pays: String, armee: String) -> String:
	var a := Troupes.armee(monde, armee)
	if a.is_empty() or a.camp != pays:
		return TEXTES.general
	if not bool(a.get("louee", false)):
		return TEXTES.pas_louee
	if Marche.lieu(monde, armee) == "" or a.regiments.size() != 1 or String(a.regiments[0].type) != TYPE:
		return TEXTES.seule
	return ""

# Le joueur quitte le gouvernement de sa couronne (l'ordinateur la reprend) et devient
# le capitaine de la compagnie louée, indépendant et neutre. Définitif.
static func passation(monde, joueur: String, pays: String, armee: String) -> String:
	var a := Troupes.armee(monde, armee)
	var nom: String = a.nom
	var l := Marche.lieu(monde, armee)
	monde.etat["diplomatie"]["maitres"][pays] = "ia"
	var id: String = monde.DOMAINES["compagnie"].creer(monde, joueur, nom, ["#b73429", "#f2d16b"], l,
		monde.DOMAINES["compagnie"].CAPITAINE, monde.DOMAINES["compagnie"].AGE_CAPITAINE, {}, armee)
	_publier(monde, nom, TEXTES.passation % [nom, Diplomatie.T.le(pays)])
	return id
