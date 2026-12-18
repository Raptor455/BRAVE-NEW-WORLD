extends RefCounted

# Lecture de la fiche d'un lieu (chantier AF-5), reprise de la fiche de
# cartographe.gd (nom, province, distance à l'armée) et des places de
# places190.gd (maître, garnison, fort, siège). Rien ici n'écrit dans le monde :
# les refus des actions sont ceux que la règle opposerait, lus sans les envoyer.

const Lecture = preload("res://affichage/lecture.gd")
const Carte = preload("res://simulation/carte.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Economie = preload("res://simulation/economie.gd")
const Marche = preload("res://simulation/marche.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Temps = preload("res://simulation/temps.gd")
const Mer = preload("res://simulation/mer.gd")
const LectureMer = preload("res://affichage/lecture_mer_combat.gd")
const LOT := 5
const LOTS := ["flute", "sloop", "fregate", "galion", "vaisseau"]
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")

static var _positions := {}

# Position sur la carte de tout lieu du catalogue, sites de fondation compris
# (Lecture.lieu ne connaît que les lieux de 1607).
static func position(id: String) -> Vector2:
	if not _positions.has(id):
		var l := Lecture.lieu(id)
		var c := Carte.lieu(id)
		_positions[id] = l.p if not l.is_empty() else (Lecture.vers_carte(float(c.lon), float(c.lat))
			if c.has("lon") else Vector2.INF)
	return _positions[id]

# Établissement fondé désigné par son id (« cvN ») ou par le site où il a été fondé, {} sinon.
static func etablissement(monde, id: String) -> Dictionary:
	var e := Colonisation.etablissement(monde, id)
	if not e.is_empty():
		return e
	for v in Colonisation.etablissements(monde).values():
		if str(v.get("site", "")) == id:
			return v
	return {}

# Site du catalogue (carte, marche, sièges) d'un lieu montré : celui d'un établissement fondé.
static func site_de(monde, id: String) -> String:
	return str(etablissement(monde, id).get("site", id))

# Armée que la fiche mesure et fait marcher : celle de la compagnie, sinon
# l'armée choisie sur la carte, sinon la seule armée du camp.
static func armee_du_joueur(monde, camp: String, choisie := "") -> String:
	var c := Compagnie.fiche(monde, camp)
	if not c.is_empty():
		return str(c.get("armee", ""))
	if choisie != "" and not Lecture.Troupes.armee(monde, choisie).is_empty():
		return choisie
	var miennes := Lecture.armees_du_camp(monde, camp)
	return str(miennes[0].id) if miennes.size() == 1 else ""

# Camp au nom duquel on se bat : la couronne du contrat pour une compagnie.
static func employeur(monde, camp: String) -> String:
	var c := Compagnie.fiche(monde, camp)
	if c.is_empty():
		return camp
	return str(c.get("contrat", {}).get("pays", ""))

# Fiche prête à dessiner : {id, nom, genre, province, maitre, maitre_nom, a_moi,
# hostile, garnison, garnison_pleine, fort (-1 inconnu), marche {rations, jour, saison},
# ordre (-1 sans), siege {}, armee, ici, km, jours, refus_marche, actions [{cle, texte, refus, type, donnees}]}.
static func fiche(monde, joueur: String, camp: String, id: String, choisie := "") -> Dictionary:
	var etab := etablissement(monde, id)
	var site := str(etab.get("site", id))
	var l := Carte.lieu(site)
	if l.is_empty():
		return {}
	var maitre := str(etab.camp) if not etab.is_empty() else Sieges.maitre(monde, site)
	var taille := int(l.get("taille", 0))
	var f := {"id": site, "nom": str(etab.get("nom", l.get("nom", site))),
		"province": str(l.get("province", l.get("region", ""))),
		"maitre": maitre, "maitre_nom": Lecture.nom_du_camp(monde, maitre) if maitre != "" else "",
		"a_moi": maitre != "" and maitre in [camp, employeur(monde, camp)],
		"annee": int(l.get("annee", 0)), "port": bool(l.get("port", false)), "taille": taille,
		"genre": _genre(l, etab), "garnison": int(Sieges.garnison(monde, site)),
		"garnison_pleine": int(Sieges.garnison_pleine(site, maitre)),
		"fort": int(l.get("fort", -1)) if l.has("fort") else -1,
		"ordre": Economie.ordre(monde, site), "siege": Sieges.siege(monde, site).duplicate()}
	f["siege_nom"] = Lecture.nom_du_camp(monde, str(f.siege.get("camp", ""))) if not f.siege.is_empty() else ""
	var saison := Temps.saison_locale(Temps.saison(monde), float(l.get("lat", 45.0)))
	f["marche"] = {"rations": int(Ravitaillement.depot_capacite(taille)),
		"jour": int(Ravitaillement.depot_production(taille, saison)), "saison": saison} if taille > 0 else {}
	var pour := employeur(monde, camp)
	f["hostile"] = maitre != "" and pour != "" and pour != maitre \
		and Diplomatie.COURONNES.has(pour) and Diplomatie.en_guerre_de(monde, pour, maitre)
	_armee(monde, joueur, camp, f, armee_du_joueur(monde, camp, choisie))
	_chantier(monde, joueur, camp, f, taille)
	return f

# Chantier naval d'un port (V250 : clic sur un port, son chantier) : la commande en cours
# du joueur, et l'action « Chantier » avec un lot de 5 navires de chaque type.
static func _chantier(monde, joueur: String, camp: String, f: Dictionary, taille: int) -> void:
	if camp == "" or not f.port or taille < 2 or Mer.Grille.mouillage(f.id).is_empty():
		return
	var q: Dictionary = Mer.chantiers(monde).get(f.id, {})
	if not q.is_empty() and q.camp == camp:
		f["en_chantier"] = [LectureMer.navires_texte(q.navires), maxi(0, ceili(float(q.fin) - Temps.jour(monde)))]
	var lots := []
	for k in LOTS:
		var d := {"port": f.id, "navires": {k: LOT}}
		var r := _refus(monde, joueur, "mer_acheter", d)
		lots.append({"cle": "lot", "texte": LectureMer.T.armer_lot % [LectureMer.navires_texte(d.navires), f.nom,
			Mer.prix(d.navires), Mer.delai_chantier(d.navires)], "type": "mer_acheter", "donnees": d, "refus": r})
	if not f.has("actions"):
		f["actions"] = []
	f.actions.append({"cle": "chantier", "type": "", "donnees": {}, "refus": "",
		"lots": lots})

static func _genre(l: Dictionary, etab: Dictionary) -> String:
	if not etab.is_empty():
		return "etablissement"
	if str(l.get("genre", "")) == "n":
		return "nation"
	if int(l.get("taille", 0)) >= 3:
		return "capitale"
	if str(l.get("genre", "")) == "f":
		return "fort"
	if bool(l.get("port", false)):
		return "port"
	return "ville" if int(l.get("taille", 0)) >= 2 else "bourg"

# Distance et actions possibles pour l'armée du joueur.
static func _armee(monde, joueur: String, camp: String, f: Dictionary, armee: String) -> void:
	f["armee"] = armee
	f["armee_nom"] = ""
	f["actions"] = []
	if armee == "":
		return
	var a: Dictionary = Lecture.Troupes.armee(monde, armee)
	f["armee_nom"] = str(a.get("nom", armee))
	var ou := Compagnie.ici(monde, camp) if not Compagnie.fiche(monde, camp).is_empty() \
		else (Marche.lieu(monde, armee) if not Marche.position(monde, armee).is_empty() else Lecture.Troupes.ou_est(monde, armee))
	f["ici"] = ou == f.id
	if not f.ici:
		var ap := Marche.apercu(monde, armee, f.id)
		f["refus_marche"] = str(ap.get("refus", ""))
		f["km"] = int(round(float(ap.get("km", 0.0))))
		f["jours"] = int(ceil(float(ap.get("jours", 0.0))))
		var d := {"armee": armee, "vers": f.id}
		f.actions.append({"cle": "assieger" if f.hostile else "marcher", "type": "marcher", "donnees": d,
			"refus": _refus(monde, joueur, "marcher", d)})
	var comp := not Compagnie.fiche(monde, camp).is_empty()
	if comp and f.ici:
		f.actions.append({"cle": "recruter", "n": Compagnie.recrues_possibles(monde, camp), "type": "recruter",
			"donnees": {}, "refus": _refus(monde, joueur, "recruter", {})})
		var n := nombre_d_offres(monde, camp)
		f.actions.append({"cle": "contrats", "n": n, "type": "", "donnees": {}, "refus": "" if n > 0 else "-"})
	if not f.siege.is_empty() and str(f.siege.get("camp", "")) in [camp, employeur(monde, camp)]:
		for k in ["assaut", "lever"]:
			var d := {"lieu": f.id}
			f.actions.append({"cle": k, "type": "siege_" + k, "donnees": d, "refus": _refus(monde, joueur, "siege_" + k, d)})

static var _offres := [null, "", -1, 0]

# Offres de contrats sur place, relues une fois par jour de jeu (le calcul lance un
# aperçu de marche par ville voisine).
static func nombre_d_offres(monde, camp: String) -> int:
	var jour := int(Temps.jour(monde))
	if _offres[0] != monde.get_instance_id() or _offres[1] != camp or _offres[2] != jour:
		_offres = [monde.get_instance_id(), camp, jour, Compagnie.offres(monde, camp).size()]
	return _offres[3]

# Refus que la règle opposerait à l'ordre maintenant, sans l'envoyer ("" = accepté).
static func _refus(monde, joueur: String, type: String, donnees: Dictionary) -> String:
	var r = Registre.regle(type)
	if r == null:
		return "?"
	var v = r.refus(monde, Commande.creer(type, joueur, monde.tick, donnees))
	return "?" if v == null else str(v)
