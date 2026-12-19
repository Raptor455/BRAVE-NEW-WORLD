extends RefCounted

# Statut des possessions d'Amérique (V250, blocs 173 et 174) : chaque ville d'Amérique
# d'une couronne jouée a une institution (Gouverneur, Assemblée locale, Compagnie à
# privilège) et une contestation (0 à 100). Au mois, la contestation suit l'institution,
# les arrivages d'Europe, les sièges et la foire franche ; à 85, soulèvement : trois mois
# pour redescendre sous 70 ou signer l'amnistie, sinon la ville fait sécession (elle ne
# produit plus pour la couronne et sa garnison se disperse).
# Partie du domaine « colonisation » : état dans etat.colonisation.possessions
#   {lieu: {statut, liberte, rupture (mois de la sécession, 0), foire (mois de fin, 0), independante}}

const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Temps = preload("res://simulation/temps.gd")

const STATUTS := {"direct": "Gouverneur", "assemblee": "Assemblée locale", "compagnie": "Compagnie à privilège"}
const COUTS := {"direct": 10, "assemblee": 24, "compagnie": 10, "foire": 25, "amnistie": 45}
const DEPART := 20
const SOULEVEMENT := 85
const APAISEMENT := 70
const AMERIQUE_LON := -25.0

const TEXTES := {
	"soulevement": "Soulèvement à %s ! Trois mois pour négocier avant la sécession.",
	"reprise": "%s reprend ses expéditions.",
	"secession": "%s proclame son indépendance. Le trésor et la garnison perdent la place.",
	"refus_lieu": "Cette ville d'Amérique n'est pas à vous",
	"refus_independante": "Cette ville a fait sécession",
	"refus_statut": "Institution actuelle",
	"refus_foire": "Foire en cours",
	"refus_amnistie": "Aucun soulèvement",
	"refus_or": "Il faut %d or",
}

static func _mois_courant(monde) -> int:
	return int(Temps.jour(monde) / 30.0)

static func _etat(monde) -> Dictionary:
	var c: Dictionary = monde.etat.colonisation
	if not c.has("possessions"):
		c["possessions"] = {}
	return c.possessions

static func en_amerique(id: String) -> bool:
	var l := Carte.lieu(id)
	return not l.is_empty() and l.get("origine", "") != "sites" and l.get("genre", "") != "n" and float(l.lon) < AMERIQUE_LON

# Fiche d'une ville (copie) ; valeurs de départ si elle n'a encore rien vécu.
static func fiche(monde, id: String) -> Dictionary:
	var f: Dictionary = _etat(monde).get(id, {})
	if f.get("camp", "") != Economie.maitre(monde, id):
		f = {}   # ville prise : le nouveau maître repart de l'institution ordinaire
	return {"camp": Economie.maitre(monde, id), "statut": f.get("statut", "direct"), "liberte": int(f.get("liberte", DEPART)), "rupture": int(f.get("rupture", 0)),
		"foire": int(f.get("foire", 0)), "independante": bool(f.get("independante", false))}

static func _ecrire(monde, id: String, f: Dictionary) -> void:
	_etat(monde)[id] = f

# Part de la production exportable que la couronne tire de la ville (1 hors statut).
static func part(monde, id: String) -> float:
	if not _etat(monde).has(id) or _etat(monde)[id].get("camp", "") != Economie.maitre(monde, id):
		return 1.0
	var f := fiche(monde, id)
	if f.independante or f.rupture > 0:
		return 0.0
	var k: float = 0.8 if f.statut == "assemblee" else 1.2 if f.statut == "compagnie" else 1.0
	return k * (1.15 if f.foire > 0 and f.foire >= _mois_courant(monde) else 1.0)

# Villes d'Amérique d'une couronne : [{id, nom, fiche}], les plus contestées d'abord.
# Lieux d'Amérique (la carte ne change pas en cours de partie).
static var _amerique: Array = []

static var _generation_carte := 0

static func _lieux_amerique() -> Array:
	if _generation_carte != Carte.generation():   # une ville est née en cours de partie
		_generation_carte = Carte.generation()
		_amerique = []
	if _amerique.is_empty():
		for id in Carte.ids():
			if en_amerique(id):
				_amerique.append(id)
	return _amerique

static func villes(monde, camp: String) -> Array:
	var o := []
	for id in _lieux_amerique():
		if Economie.maitre(monde, id) == camp:
			o.append({"id": id, "nom": str(Carte.lieu(id).nom), "fiche": fiche(monde, id)})
	o.sort_custom(func(a, b):
		var ra: int = a.fiche.liberte + 100 * int(a.fiche.rupture > 0)
		var rb: int = b.fiche.liberte + 100 * int(b.fiche.rupture > 0)
		return ra > rb if ra != rb else a.nom < b.nom)
	return o

# Au mois, pour les couronnes tenues par un joueur, et pour les villes déjà suivies
# d'une couronne rendue à l'ordinateur (un soulèvement en cours va à son terme).
static func mois(monde) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var m := _mois_courant(monde)
	for camp in Diplomatie.COURONNES:
		if Diplomatie.joue_par_un_joueur(e, camp):
			for v in villes(monde, camp):
				_mois_ville(monde, camp, v.id, m)
	# villes suivies d'une couronne rendue à l'ordinateur
	for id in _etat(monde).keys():
		var camp: String = Economie.maitre(monde, id)
		if camp != "" and Diplomatie.COURONNES.has(camp) and not Diplomatie.joue_par_un_joueur(e, camp):
			_mois_ville(monde, camp, id, m)

static func _mois_ville(monde, camp: String, id: String, m: int) -> void:
	var f := fiche(monde, id)
	if f.independante:
		return
	var fourni: bool = monde.DOMAINES["commerce"].fournie(monde, id)
	var siege: bool = not monde.DOMAINES["sieges"].siege(monde, id).is_empty()
	var foire: bool = f.foire > 0 and f.foire >= m
	var changement: int = 5 if f.statut == "compagnie" else -4 if f.statut == "assemblee" else 0
	var isolement: int = -2 if fourni else 1 if f.liberte < 50 + absi(id.hash()) % 11 else 0
	# Une régence ou une guerre civile divise le gouvernement (royaume du domaine couronne).
	var x: Dictionary = monde.etat.get("couronne", {}).get("royaumes", {}).get(camp, {})
	var divise: bool = int(x.get("regence", 0)) != 0 or bool(x.get("guerre_civile", false))
	var calme: bool = not divise and int(x.get("stabilite", 62)) >= 40
	var crise: bool = divise and int(x.get("stabilite", 62)) < 40 and (m + absi(id.hash())) % 3 == 0
	var retour: int = 1 if f.statut == "direct" and f.liberte >= 61 and calme else 0
	var tensions: int = changement + isolement + (2 if crise else 0) + (4 if siege else 0) - (4 if foire else 0) - retour
	f.liberte = clampi(f.liberte + tensions, 0, 100)
	if f.rupture > 0 and f.liberte < APAISEMENT:
		f.rupture = 0
		_noter(monde, camp, TEXTES.reprise % Carte.lieu(id).nom)
	elif f.rupture == 0 and f.liberte >= SOULEVEMENT:
		f.rupture = m + 3
		_noter(monde, camp, TEXTES.soulevement % Carte.lieu(id).nom)
	elif f.rupture > 0 and m >= f.rupture and not siege:
		_secession(monde, camp, id, f)
	_ecrire(monde, id, f)

static func _secession(monde, camp: String, id: String, f: Dictionary) -> void:
	f.independante = true
	f.rupture = 0
	for a in Troupes.armees(monde).keys():
		var x := Troupes.armee(monde, a)
		if x.camp == camp and x.get("place", false) and x.get("lieu", "") == id:
			Troupes.armees(monde).erase(a)
	_noter(monde, camp, TEXTES.secession % Carte.lieu(id).nom)

static func _noter(monde, camp: String, texte: String) -> void:
	monde.DOMAINES["colonisation"]._noter(monde, camp, texte)

# ---- Actes (commandes possession_*) ----

static func refus_acte(monde, camp: String, id: String, acte: String) -> String:
	if not COUTS.has(acte):
		return "Commande mal formée"
	if camp == "" or not en_amerique(id) or Economie.maitre(monde, id) != camp:
		return TEXTES.refus_lieu
	var f := fiche(monde, id)
	if f.independante:
		return TEXTES.refus_independante
	if STATUTS.has(acte) and f.statut == acte:
		return TEXTES.refus_statut
	if acte == "foire" and f.foire > _mois_courant(monde):
		return TEXTES.refus_foire
	if acte == "amnistie" and f.rupture == 0:
		return TEXTES.refus_amnistie
	if Economie.caisse(monde, camp) < COUTS[acte]:
		return TEXTES.refus_or % COUTS[acte]
	return ""

static func acte(monde, camp: String, id: String, k: String) -> void:
	if not Economie.payer(monde, camp, float(COUTS[k])):
		return
	var f := fiche(monde, id)
	if STATUTS.has(k):
		f.statut = k
		if k == "assemblee":
			f.liberte = clampi(f.liberte - 22, 0, 100)
	elif k == "foire":
		f.liberte = clampi(f.liberte - 12, 0, 100)
		f.foire = _mois_courant(monde) + 3
	elif k == "amnistie":
		f.statut = "assemblee"
		f.rupture = 0
		f.liberte = 40
	_ecrire(monde, id, f)
