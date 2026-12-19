extends RefCounted

# Domaine « troupes » de la partie : armées, régiments, moral, levées.
# Les règles pures sont dans troupes_regles.gd (prouvées sur l'ancien jeu) ;
# ce script tient l'état, le fait avancer chaque jour et répond aux autres domaines.
#
# monde.etat["troupes"] (seulement des textes, nombres, booléens, listes) :
#   armees  id -> {camp, nom, general, lieu, place, moral, mutinee, regiments: [{type, hommes}]}
#           « garnison » (lieu) : armée de campagne entrée en garnison (garnison.gd)
#           « materiel » : matériel du génie porté par les chariots (genie.gd)
#           « lieu » est le lieu de départ ou de levée ; la position en route est tenue par la marche.
#           « place » : garnison permanente d'une ville (ne quitte pas ses murs).
#   levees  lieu -> {camp, type, jours}   une levée à la fois par ville
#   avis    [{jour, camp, texte}]          derniers messages, pour le journal du joueur
#   impayes camp -> jour de la dernière solde impayée (vaut un mois)
#   patrouilles lieu -> {camp, n}         patrouilles des villes (garnison.gd)
#   generaux, prochain_general : registre des généraux (generaux.gd) ; chaque armée
#           de campagne y renvoie par « chef », ses seconds par « seconds ».
#
# Un camp est une puissance (« fra »), une nation (« hur ») ou une compagnie (« c1 »).
# Le joueur commande la compagnie dont il est le joueur ; l'ordinateur signe ses
# ordres « ia:<camp> ». Les puissances ne sont pas encore tenues par un joueur.

const Regles = preload("res://simulation/troupes_regles.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Generaux = preload("res://simulation/generaux.gd")
const EtatMajor = preload("res://simulation/etat_major.gd")
const Service = preload("res://simulation/service.gd")
const Garnison = preload("res://simulation/garnison.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Genie = preload("res://simulation/genie.gd")

const AVIS_MAX := 50

const TEXTES := {
	"recrues": "Recrues de %s",
	"levee": "%s : un régiment de %s est prêt.",
	"levee_perdue": "La levée de %s est perdue : la ville est tombée.",
}

# ---- Partie neuve ----

static func preparer(monde) -> void:
	var t := {"armees": {}, "levees": {}, "avis": [], "impayes": {}}
	monde.etat["troupes"] = t
	# armées de campagne de 1607 (puissances.json), selon l'armée type si rien n'est précisé
	for a in Donnees.lire("puissances")["armees"]:
		var compo: Dictionary = a.get("composition", Regles.composition(a["puissance"], int(a["regiments"])))
		_creer(monde, a["puissance"], a["general"], a["general"], a["lieu"], false,
			float(a.get("moral", Regles.MORAL_DE_BASE)), compo)
	Generaux.preparer(monde)
	Service.preparer(monde)
	Garnison.preparer(monde)
	# Les garnisons des villes (compagnies de place) arrivent avec les sièges : 288 armées
	# immobiles coûteraient ici plus d'un demi-seconde par an de jeu pour un moral qui ne bouge pas.

static func _creer(monde, camp: String, nom: String, general: String, lieu: String, place: bool,
		moral: float, composition: Dictionary) -> String:
	var regiments := []
	for type in composition:
		for i in int(composition[type]):
			regiments.append({"type": type, "hommes": float(Regles.type_de(type)["hommes"])})
	var id: String = monde.nouvel_id("a")
	monde.etat["troupes"]["armees"][id] = {"camp": camp, "nom": nom, "general": general, "lieu": lieu,
		"place": place, "moral": moral, "mutinee": false, "regiments": regiments}
	return id

# Sauvegarde faite avant le registre des généraux : on le crée au chargement.
static func verifier_donnees(monde) -> String:
	Generaux.preparer(monde)
	monde.etat["troupes"].get_or_add("service", {})
	return ""

# ---- Fonctions lues par les autres domaines et par l'affichage ----

static func armees(monde) -> Dictionary:
	return monde.etat["troupes"]["armees"]

static func armee(monde, id: String) -> Dictionary:
	return armees(monde).get(id, {})

static func effectif(monde, id: String) -> float:
	var h := 0.0
	for u in armee(monde, id).get("regiments", []):
		h += float(u["hommes"])
	return h

static func moral(monde, id: String) -> float:
	return float(armee(monde, id).get("moral", 0.0))

# Lieu où se trouve l'armée, ou le dernier qu'elle a atteint si elle est en route
# (marche) ; son lieu de départ tant que la marche ne la suit pas encore.
static func ou_est(monde, id: String) -> String:
	var l: String = _marche(monde).dernier_lieu(monde, id)
	return l if l != "" else String(armee(monde, id).get("lieu", ""))

# La marche et le ravitaillement préchargent ce script : on les lit par le monde
# pour éviter une boucle. Les troupes jouent avant eux : valeurs du jour précédent.
static func _marche(monde):
	return monde.DOMAINES["marche"]

static func _ravitaillement(monde):
	return monde.DOMAINES["ravitaillement"]

# Pour l'écran Compagnie (affichage/ecrans/compagnie_table.gd) : hommes et moral de
# toutes les armées de la compagnie id. {} tant qu'elle n'a pas de troupe.
static func vue_compagnie(monde, id: String) -> Dictionary:
	var hommes := 0.0
	var poids := 0.0
	var trouve := false
	for aid in armees(monde):
		var a := armee(monde, aid)
		if a["camp"] != id:
			continue
		trouve = true
		var h := effectif(monde, aid)
		hommes += h
		poids += h * float(a["moral"])
	if not trouve:
		return {}
	return {"hommes": int(round(hommes)), "moral": int(round(poids / hommes)) if hommes > 0.0 else 0}

# Nouvelle armée (pour la compagnie du joueur, ou un contingent) : composition {type: nombre}.
# Rend son identifiant.
static func creer_armee(monde, camp: String, nom: String, lieu: String, composition: Dictionary) -> String:
	return _creer(monde, camp, nom, "", lieu, false, Regles.MORAL_DE_BASE, composition)

# Une armée mutinée refuse d'avancer : la marche doit la laisser sur place.
static func arretee(monde, id: String) -> bool:
	return bool(armee(monde, id).get("mutinee", false))

static func levee(monde, lieu: String) -> Dictionary:
	return monde.etat["troupes"]["levees"].get(lieu, {})

# Le maître d'un lieu : tenu par le domaine des sièges (prises comprises).
static func maitre(monde, lieu: String) -> String:
	return monde.DOMAINES["sieges"].maitre(monde, lieu)

# Qui peut donner des ordres à un camp : le joueur de sa compagnie, ou l'ordinateur
# pour un camp qu'aucun joueur ne tient.
static func commande_par(monde, joueur: String, camp: String) -> bool:
	if camp == "":
		return false
	if joueur == "ia:" + camp:
		return ordinateur(monde, camp)
	# Une couronne tenue par un joueur (mode pays) : la diplomatie en garde le maître.
	if _maitre_humain(monde, camp) == joueur:
		return true
	var c: Dictionary = monde.DOMAINES["compagnie"].fiche(monde, camp)
	return not c.is_empty() and c.joueur == joueur

static func ordinateur(monde, camp: String) -> bool:
	return monde.DOMAINES["compagnie"].fiche(monde, camp).is_empty() and _maitre_humain(monde, camp) == ""

# Joueur qui tient cette couronne (mode pays), "" si c'est l'ordinateur.
static func _maitre_humain(monde, camp: String) -> String:
	var j := str(monde.etat.get("diplomatie", {}).get("maitres", {}).get(camp, ""))
	return "" if j == "ia" else j

# ---- Appelées par les autres domaines (ravitaillement, bataille, économie) ----

# Retire n hommes, au prorata des régiments ; dissout les régiments trop faibles, puis l'armée vide.
static func pertes(monde, id: String, n: float) -> void:
	var a := armee(monde, id)
	var total := effectif(monde, id)
	if a.is_empty() or total <= 0.0 or n <= 0.0:
		return
	var k := maxf(0.0, 1.0 - n / total)
	for u in a["regiments"]:
		u["hommes"] = float(u["hommes"]) * k
	_nettoyer(monde, id)

# Hommes rendus régiment par régiment après une bataille : restes = [[rang, type, restés, engagés]] ;
# chaque régiment perd engagés − restés. Un régiment qui n'est plus au même rang
# (dissous entre-temps) fait perdre sa part à l'armée au prorata.
static func rendre_hommes(monde, id: String, restes: Array) -> void:
	var a := armee(monde, id)
	if a.is_empty():
		return
	var ailleurs := 0.0
	for r in restes:
		var k := int(r[0])
		var perdu := maxf(0.0, float(r[3]) - float(r[2]))
		if k >= 0 and k < a["regiments"].size() and a["regiments"][k]["type"] == r[1]:
			a["regiments"][k]["hommes"] = maxf(0.0, float(a["regiments"][k]["hommes"]) - perdu)
		else:
			ailleurs += perdu
	_nettoyer(monde, id)
	if ailleurs > 0.0 and not armee(monde, id).is_empty():
		pertes(monde, id, ailleurs)

# Armée détruite d'un coup (vaincue sans refuge, garnison qui se rend).
static func aneantir(monde, id: String, texte: String) -> void:
	var a := armee(monde, id)
	if a.is_empty():
		return
	_avis(monde, a["camp"], texte % a["nom"])
	armees(monde).erase(id)

# Hommes qui rejoignent au repos : chaque régiment regagne `part` de son effectif plein,
# sans le dépasser (bloc 020 : 0,6 % par jour chez soi à l'arrêt, 1,2 % en garnison ;
# la part est choisie par le ravitaillement).
static func regagner(monde, id: String, part: float) -> void:
	for u in armee(monde, id).get("regiments", []):
		var plein := float(Regles.type_de(u["type"])["hommes"])
		u["hommes"] = minf(plein, float(u["hommes"]) + plein * part)

# Suites d'une bataille : moral des deux camps, repli du vaincu (général prudent : plus tard).
static func apres_bataille(monde, vainqueurs: Array, vaincus: Array) -> void:
	var camp_v := String(armee(monde, vainqueurs[0]).get("camp", "")) if not vainqueurs.is_empty() else ""
	var camp_p := String(armee(monde, vaincus[0]).get("camp", "")) if not vaincus.is_empty() else ""
	for id in armees(monde).keys():
		var a := armee(monde, id)
		var role := ""
		if id in vainqueurs:
			role = "vainqueur"
		elif id in vaincus:
			role = "vaincu"
		elif a["camp"] == camp_v:
			role = "camp_vainqueur"
		elif a["camp"] == camp_p:
			role = "camp_vaincu"
		a["moral"] = Regles.moral_apres_bataille(a["moral"], role)
	Service.apres_bataille(monde, vainqueurs, vaincus)
	var chefs := {}
	for id in vaincus:
		chefs[id] = String(armee(monde, id).get("chef", ""))
	for id in vaincus:
		var a := armee(monde, id)
		if a.is_empty():
			continue
		var r := Regles.repli(a["moral"], a["regiments"])
		a["regiments"] = r["regiments"]
		a["moral"] = r["moral"]
		_nettoyer(monde, id)
	Generaux.apres_bataille(monde, vainqueurs, vaincus, vaincus.filter(func(id): return not armees(monde).has(id)).map(func(id): return chefs[id]))

# Clôture du mois sans solde : −10 de moral dans toutes les armées du camp, qui
# comptent sans solde (risque de mutinerie) pendant le mois qui suit.
static func solde_impayee(monde, camp: String) -> void:
	monde.etat["troupes"]["impayes"][camp] = Temps.jour(monde)
	for id in armees(monde):
		var a := armee(monde, id)
		if a["camp"] == camp:
			a["moral"] = Regles.moral_solde_impayee(a["moral"])

# ---- Ordres (commandes/lever_regiment.gd, commandes/faire_un_exemple.gd) ----

# Avec un modèle de l'atelier (commandes/lever_modele.gd), le délai suit son instruction
# et le régiment paraît avec le modèle (tenue, drapeau) et son moral de départ.
static func lancer_levee(monde, camp: String, lieu: String, type: String, modele := "") -> void:
	var q := {"camp": camp, "type": type, "jours": Regles.type_de(type)["jours_de_levee"]}
	if modele != "":
		q["modele"] = modele
		q["jours"] = Atelier.stats(Atelier.modele(monde, modele)).jours
	monde.etat["troupes"]["levees"][lieu] = q

# Prime aux mutins (payée par la commande) : +20 de moral, fin de la mutinerie.
static func cout_prime(monde, id: String) -> int:
	return Regles.cout_donativum(armee(monde, id).get("regiments", []).size())

static func verser_prime(monde, id: String) -> void:
	var a := armee(monde, id)
	var c := cout_prime(monde, id)
	a["moral"] = minf(100.0, float(a["moral"]) + 20.0)
	a["mutinee"] = false
	_avis(monde, a["camp"], Regles.TEXTES["donativum"] % [a["nom"], c])

# Congés (règle Regles.conges) : l'armée doit se tenir dans une ville de son camp.
static func refus_conges(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("armee") is String:
		return "Commande mal formée"
	var a := armee(monde, d.armee)
	if a.is_empty():
		return "Armée inconnue"
	if not commande_par(monde, joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	var marche: Dictionary = monde.DOMAINES["marche"].armee(monde, d.armee)
	var l := str(marche.get("lieu", ""))
	if l == "" or maitre(monde, l) != a.camp:
		return Regles.TEXTES["conges_ville"]
	var tresor: float = monde.DOMAINES["economie"].caisse(monde, a.camp)
	var deja: bool = a.get("conges", -1) == _mois(monde)
	if Regles.conges_possibles(float(marche.get("fatigue", 0.0)), float(a.moral), tresor, deja):
		return ""
	if deja:
		return Regles.TEXTES["conges_deja"]
	if tresor < Regles.COUT_CONGES:
		return Regles.TEXTES["or"] % Regles.COUT_CONGES
	return Regles.TEXTES["conges_inutiles"]

static func accorder_conges(monde, id: String) -> void:
	var a := armee(monde, id)
	var marche: Dictionary = monde.DOMAINES["marche"].armee(monde, id)
	var r := Regles.conges(float(marche.get("fatigue", 0.0)), float(a.moral), 0.0)
	monde.DOMAINES["economie"].payer(monde, a.camp, Regles.COUT_CONGES)
	marche["fatigue"] = r.fatigue
	a["moral"] = r.moral
	a["conges"] = _mois(monde)

static func _mois(monde) -> int:
	var c: Dictionary = Temps.calendrier(Temps.jour(monde))
	return int(c.annee) * 12 + int(c.mois)

static func faire_un_exemple(monde, id: String) -> void:
	var a := armee(monde, id)
	var r := Regles.decimation(a["moral"], a["regiments"])
	a["moral"] = r["moral"]
	a["regiments"] = r["regiments"]
	a["mutinee"] = false
	_avis(monde, a["camp"], Regles.TEXTES["decimation"] % a["nom"])
	_nettoyer(monde, id)

# ---- Un pas de temps : tout se joue au relevé quotidien ----

static func pas(monde) -> void:
	if not Temps.nouveau_jour(monde):
		return
	_levees_du_jour(monde)
	var jour := int(Temps.jour(monde))
	var saison := Temps.saison(monde)
	Garnison.jour(monde)
	for id in armees(monde).keys():
		_journee(monde, id, jour, saison)
	EtatMajor.revue_ordinateur(monde, jour)
	Generaux.jour(monde, jour, func(camp: String) -> bool: return not ordinateur(monde, camp))
	if Temps.nouveau_mois(monde):
		Service.mensuel(monde, func(camp: String) -> bool: return not ordinateur(monde, camp))

static func _levees_du_jour(monde) -> void:
	var levees: Dictionary = monde.etat["troupes"]["levees"]
	for lieu in levees.keys():
		var q: Dictionary = levees[lieu]
		var r := Regles.avancer_levee(q["jours"], maitre(monde, lieu) == q["camp"])
		q["jours"] = r["jours_restants"]
		if not r["finie"]:
			continue
		levees.erase(lieu)
		var nom_lieu := String(Carte.lieu(lieu).get("nom", lieu))
		if not r["levee"]:
			_avis(monde, q["camp"], TEXTES["levee_perdue"] % nom_lieu)
			continue
		var regiment := {"type": q["type"], "hommes": float(Regles.type_de(q["type"])["hommes"])}
		var moral_recrues := Regles.MORAL_DE_BASE
		var nom_corps: String = Regles.type_de(q["type"])["nom"]
		if q.has("modele"):
			var m := Atelier.modele(monde, q["modele"])
			regiment["modele"] = q["modele"]
			moral_recrues = Atelier.stats(m).get("moral_depart", moral_recrues)
			nom_corps = str(m.get("name", nom_corps))
		var cible := _armee_sur_place(monde, q["camp"], lieu)
		if cible == "":
			cible = _creer(monde, q["camp"], TEXTES["recrues"] % nom_lieu, "", lieu, false, moral_recrues, {})
		var a := armee(monde, cible)
		a["moral"] = Regles.moral_apres_renfort(a["moral"], effectif(monde, cible), moral_recrues, regiment["hommes"])
		a["regiments"].append(regiment)
		if not ordinateur(monde, q["camp"]):
			Service.inscrire(monde, a, regiment, lieu)
		_avis(monde, q["camp"], TEXTES["levee"] % [nom_lieu, nom_corps])

# Première armée de campagne du camp levée ou partie de ce lieu (la marche dira plus tard où elle est).
static func _armee_sur_place(monde, camp: String, lieu: String) -> String:
	for id in armees(monde):
		var a := armee(monde, id)
		if a["camp"] == camp and _marche(monde).lieu(monde, id) == lieu and not a["place"]:
			return id
	return ""

static func _journee(monde, id: String, jour: int, saison: String) -> void:
	var a := armee(monde, id)
	var s := _situation(monde, id, a, saison)
	a["moral"] = Regles.moral_du_jour(a["moral"], Regles.moral_cible(s))
	# Au-dessus de 35, ni désertion ni mutinerie : rien d'autre à faire (une armée mutinée
	# se calme dès 40 et doit encore passer par la règle).
	if a["moral"] >= Regles.MORAL_DESERTION and not a["mutinee"]:
		return
	var avant := effectif(monde, id)
	var hommes := []
	for u in a["regiments"]:
		hommes.append(u["hommes"])
	hommes = Regles.desertion(a["moral"], false, hommes)
	if not a["place"]:
		var ordi := ordinateur(monde, a["camp"])
		var m := Regles.mutinerie_du_jour({"moral": a["moral"], "mutinee": a["mutinee"], "joueur": not ordi,
			"ordinateur": ordi, "affamee": s["affamee"], "solde_impayee": s["solde_impayee"], "hommes": hommes},
			func() -> float: return monde.hasard.reel())
		a["moral"] = m["moral"]
		a["mutinee"] = m["mutinee"]
		hommes = m["hommes"]
		if m["message"] != "":
			_avis(monde, a["camp"], Regles.TEXTES[m["message"]] % a["nom"])
	for i in hommes.size():
		a["regiments"][i]["hommes"] = hommes[i]
	var partis := avant - effectif(monde, id)
	if Regles.prevenir_desertion(partis, jour) and not ordinateur(monde, a["camp"]):
		_avis(monde, a["camp"], Regles.TEXTES["desertion"] % [a["nom"], int(round(partis * 10))])
	_nettoyer(monde, id)

# Ce que les autres domaines savent de l'armée. En attendant leur branchement
# (marche : fatigue, col, position ; ravitaillement : vivres ; économie : solde ;
# camp : camp fortifié), l'armée est comptée chez elle si son lieu est à son camp.
static func _situation(monde, id: String, a: Dictionary, saison: String) -> Dictionary:
	var g := Generaux.chef_de(monde, id)
	var vivres: Dictionary = _ravitaillement(monde)._lire(monde, id)   # une lecture pour affamée et pertes
	var hommes := 0.0
	for u in a["regiments"]:
		hommes += float(u["hommes"])
	return {
		"etoiles": Generaux.etoiles(g) if not g.is_empty() else (0 if a["general"] != "" else -1),
		"traits": g.get("traits", []), "fatigue": _marche(monde).fatigue(monde, id), "camp": false,
		"chez_soi": maitre(monde, ou_est(monde, id)) == a["camp"], "garnison": Garnison.en_garnison(monde, id), "armee_de_place": a["place"],
		"affamee": bool(vivres["affamee"]), "solde_impayee": _sans_solde(monde, a["camp"]), "saison": saison, "col": false,
		"pertes_du_jour": float(vivres["pertes"]), "hommes": hommes,
	}

static func _sans_solde(monde, camp: String) -> bool:
	var impayes: Dictionary = monde.etat["troupes"]["impayes"]
	return impayes.has(camp) and Temps.jour(monde) - float(impayes[camp]) < Temps.JOURS_PAR_MOIS

# Dissout les régiments sous 10 % de leur effectif plein, puis l'armée vide.
static func _nettoyer(monde, id: String) -> void:
	var a := armee(monde, id)
	var gardes := []
	for u in a["regiments"]:
		if Regles.garde(u["type"], u["hommes"]):
			gardes.append(u)
	a["regiments"] = gardes
	if gardes.is_empty():
		_avis(monde, a["camp"], Regles.TEXTES["dissoute"] % a["nom"])
		_liberer_etat_major(monde, id)
		armees(monde).erase(id)

# L'armée disparaît : son chef et ses seconds attendent au lieu où elle était.
static func _liberer_etat_major(monde, id: String) -> void:
	var a := armee(monde, id)
	var lieu := ou_est(monde, id)
	for gid in [String(a.get("chef", ""))] + Array(a.get("seconds", [])):
		var g := Generaux.general(monde, gid)
		if not g.is_empty():
			g["armee"] = ""
			g["second_de"] = ""
			g["lieu"] = lieu

# Un second quitte l'armée : ses régiments reviennent au corps du chef, les corps
# suivants prennent un rang de moins ; il attend au lieu où se tient l'armée.
static func retirer_second(monde, id: String, gid: String) -> void:
	var a := armee(monde, id)
	var k: int = a.get("seconds", []).find(gid) + 1
	if k == 0:
		return
	a["seconds"].remove_at(k - 1)
	for u in a["regiments"]:
		var c := int(u.get("corps", 0))
		if c == k:
			u["corps"] = 0
		elif c > k:
			u["corps"] = c - 1
	var g := Generaux.general(monde, gid)
	g["second_de"] = ""
	g["lieu"] = ou_est(monde, id)

static func _avis(monde, camp: String, texte: String) -> void:
	var avis: Array = monde.etat["troupes"]["avis"]
	avis.append({"jour": Temps.jour(monde), "camp": camp, "texte": texte})
	while avis.size() > AVIS_MAX:
		avis.pop_front()
