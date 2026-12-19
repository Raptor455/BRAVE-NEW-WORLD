extends RefCounted

# Domaine « quebec » : la partie guidée Québec 1608 (bloc 167 de l'ancien jeu,
# outils/depart.cjs de la V250). Un quart d'heure qui montre le cœur colonial :
# le 3 juillet 1608, Champlain débarque à Québec avec vingt-huit compagnons.
# Cinq étapes : choisir Champlain, fonder un poste sur la côte de Beaupré,
# affréter un convoi de vivres avant les glaces, sceller un traité avec les Innus,
# passer l'hiver. Le domaine n'ajoute aucune règle de campagne : il pose la mise
# en place, constate les étapes et joue trois faits de l'hiver 1608-1609 (les
# glaces, le mal de terre, les Innus affamés), seulement dans cette partie.
#
# monde.etat["quebec"] : {} hors de la partie guidée, sinon
#   {actif, d0, etape, sel, cv, liv, gl, sc, h, inn, fin, armee, habitation,
#    convoi (vrai tant que le convoi de Québec navigue), bilan [textes], avis [{jour, camp, texte}]}
#   etape : 0 à 4, 5 une fois l'hiver passé ; inn : 0 rien, 1 question posée,
#   2 vivres partagés, 3 refus ou rien à partager ; h : compagnons en vie.

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Exploration = preload("res://simulation/exploration.gd")
const Mer = preload("res://simulation/mer.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Depart = preload("res://simulation/depart.gd")
const Atlantique = preload("res://simulation/atlantique.gd")

const CAMP := "fra"
const D0 := 482            # 3 juillet 1608 (jour 0 = 1er mars 1607)
const GLACES := 630        # décembre 1608
const MAL := 675           # mal de terre, janvier-février 1609
const FAIM := 705          # les Innus affamés, février 1609
const PRINTEMPS := 720     # 1er mars 1609
const HOMMES := 28
# Les compagnons forment un régiment d'explorateurs (40 hommes pleins, dissous sous 4) :
# les 8 survivants de l'hiver le plus dur le gardent, à l'échelle historique (la V250
# multipliait par 30 pour échapper à la dissolution).
const TYPE := "explorateurs"
const QUEBEC := "quebec"
const BEAUPRE := [-71.1, 46.95]   # côte de Beaupré (V250 : -70.85, 47.05, en eau sur la grille de main)
const ARRIVEE_KM := 5.0    # Champlain est arrivé à moins de 5 km de Beaupré
const VILLAGES_KM := 180.0 # villages de Québec : à 180 km au plus
const NATIONS := ["inn", "alg", "hur"]
const CADEAUX := 30       # or du traité proposé aux Innus chaque printemps
const PART := 3.0         # unités de grain demandées par les Innus affamés
const FIN_DU_GUIDE := 5
# Le fleuve reconnu de Tadoussac à Québec (voyages de 1603 et de 1608) : lon, lat, rayon en km.
const FLEUVE := [[-71.21, 46.81, 90.0], [-70.6, 47.2, 70.0], [-70.1, 47.7, 70.0], [-69.72, 48.14, 80.0]]
const AVIS_MAX := 30

const TEXTES := {
	"debarque": "3 juillet 1608 : Champlain débarque à la pointe de Québec avec vingt-huit compagnons. L'Habitation s'élève au pied du cap.",
	"glaces": "Décembre 1608 : les glaces ferment le Saint-Laurent. Plus aucun navire avant le printemps.",
	"glaces_sans": "Décembre 1608 : les glaces ferment le Saint-Laurent, et le convoi n'est pas arrivé.",
	"mal": "Février 1609 : le mal de terre frappe l'Habitation. %sil reste %d compagnons à Champlain.",
	"mal_convoi": "Les vivres du convoi limitent le mal : ",
	"mal_sans": "Sans vivres frais, ",
	"faim_question": "Février 1609 : des Innus affamés passent le fleuve sur les glaces et demandent des vivres.",
	"faim_don": "%s partage son grenier avec les Innus affamés : ils s'en souviendront.",
	"faim_refus": "Les Innus affamés repartent les mains vides.",
	"faim_rien": "Des Innus affamés passent le fleuve sur les glaces : vous n'avez rien à partager.",
	"printemps": "Printemps 1609 : la Nouvelle-France a passé son premier hiver.",
	"bilan_villages": "%s : %s, %d habitants, %d unités au grenier.",
	"un_village": "Un village",
	"des_villages": "%d villages",
	"bilan_traite": "Un traité avec les %s.",
	"bilan_livre": "Le convoi a débarqué ses vivres avant les glaces.",
	"bilan_perdu": "Le convoi n'a pas atteint Québec avant l'hiver.",
	"bilan_hommes": "%d des %d compagnons de Champlain ont vu le printemps.",
	"poste": "Beaupré",
	"refus_guide": "La partie guidée de Québec n'est pas en cours",
	"refus_etape": "Cette décision n'est pas de cette étape",
	"refus_champlain": "Champlain est indisponible",
	"refus_loin": "Champlain doit d'abord gagner la côte de Beaupré",
	"refus_marche": "Champlain est encore en route",
	"refus_or": "Il faut %d or",
	"refus_question": "Les Innus n'ont rien demandé",
	"refus_couronne": "La France a déjà un autre maître",
}

static func preparer(monde) -> void:
	monde.etat["quebec"] = {}

static func _e(monde) -> Dictionary:
	if not monde.etat.get("quebec") is Dictionary:
		monde.etat["quebec"] = {}
	return monde.etat["quebec"]

# Lecture sans écriture (une sauvegarde d'avant ce domaine n'a pas la clé).
static func etat(monde) -> Dictionary:
	var e = monde.etat.get("quebec", {})
	return e if e is Dictionary else {}

static func actif(monde) -> bool:
	return bool(etat(monde).get("actif", false))

static func _noter(monde, texte: String) -> void:
	var a: Array = _e(monde).get_or_add("avis", [])
	a.append({"jour": floorf(Temps.jour(monde)), "camp": CAMP, "texte": texte})
	while a.size() > AVIS_MAX:
		a.pop_front()

# ---- Lectures ----

static func champlain(monde) -> String:
	var id := str(etat(monde).get("armee", ""))
	return id if not Troupes.armee(monde, id).is_empty() else ""

# Les compagnons : les explorateurs de Champlain (une levée qui le rejoint n'en fait pas partie).
static func compagnons(monde) -> int:
	var h := 0.0
	for u in Troupes.armee(monde, champlain(monde)).get("regiments", []):
		if u.type == TYPE:
			h += float(u.hommes)
	return roundi(h)

static func beaupre() -> Array:
	return Carte.km(BEAUPRE[0], BEAUPRE[1])

# Villages fondés par la France depuis le débarquement, à 180 km de Québec
# (sans l'Habitation elle-même), du plus ancien au plus récent.
static func villages(monde) -> Array:
	var q := Carte.lieu(QUEBEC)
	var e := etat(monde)
	var r := []
	var et := Colonisation.etablissements(monde)
	var ids := et.keys()
	ids.sort()
	for id in ids:
		var v: Dictionary = et[id]
		if id == str(e.get("habitation", "")) or v.camp != CAMP or float(v.jour) < float(e.get("d0", D0)):
			continue
		if Vector2(v.x - q.x, v.y - q.y).length() < VILLAGES_KM:
			r.append(id)
	return r

static func traite(monde) -> String:
	var nations = monde.DOMAINES["nations"]
	for f in NATIONS:
		for clause in nations.CLAUSES:
			if nations.traite(monde, f, CAMP, clause):
				return f
	return ""

# Distance de Champlain à la côte de Beaupré, en km (INF s'il manque).
static func km_de_beaupre(monde) -> float:
	var a := champlain(monde)
	if a == "":
		return INF
	var p: Array = monde.DOMAINES["marche"].position(monde, a)
	if p.is_empty():
		return INF
	var b := beaupre()
	return Vector2(float(p[0]) - b[0], float(p[1]) - b[1]).length()

# Champlain hiverne à l'Habitation : à Québec et arrêté (hors de Québec, ses vivres s'épuisent).
static func a_quebec(monde) -> bool:
	var a := champlain(monde)
	return a != "" and not en_route(monde) and str(monde.DOMAINES["marche"].lieu(monde, a)) == QUEBEC

static func en_route(monde) -> bool:
	var a := champlain(monde)
	return a != "" and monde.DOMAINES["marche"].en_marche(monde, a)

# Raison qui empêche de fonder le poste de Beaupré, "" si c'est possible.
static func raison_fonder(monde) -> String:
	if not actif(monde):
		return TEXTES.refus_guide
	if int(etat(monde).get("etape", 0)) != 1:
		return TEXTES.refus_etape
	var a := champlain(monde)
	if a == "":
		return TEXTES.refus_champlain
	if en_route(monde):
		return TEXTES.refus_marche
	if km_de_beaupre(monde) > ARRIVEE_KM:
		return TEXTES.refus_loin
	var b := beaupre()
	var r := Colonisation.raison_ici(monde, CAMP, b[0], b[1])
	if r != "":
		return Colonisation.TEXTES.refus_ici % r
	if Economie.caisse(monde, CAMP) < Colonisation.Regles.POSTE.or:
		return TEXTES.refus_or % Colonisation.Regles.POSTE.or
	return ""

# ---- Mise en place, sur une partie neuve de 1607 ----

static func refus_mettre_en_place(monde, joueur: String) -> String:
	var m := Couronne.puissance_du_joueur(monde, joueur)
	if m != "" and m != CAMP:
		return TEXTES.refus_couronne
	var maitre := str(monde.etat["diplomatie"]["maitres"].get(CAMP, "ia"))
	if maitre != "ia" and maitre != joueur:
		return TEXTES.refus_couronne
	return ""

# Le joueur prend la France en facile ; la date passe au 3 juillet 1608. Le reste
# du monde garde son état du printemps 1607 (comme la V250), sauf la diplomatie,
# qui rattrape seule les jours franchis à son pas suivant.
static func mettre_en_place(monde, joueur: String) -> void:
	Couronne.prendre(monde, joueur, CAMP)
	Depart.choisir(monde, "facile")
	monde.etat["temps"]["jour"] = float(D0)
	# Québec devient un lieu français, avec son port et l'Habitation.
	Carte.ceder(monde, QUEBEC, CAMP)
	monde.etat["sieges"].get_or_add("maitres", {})[QUEBEC] = CAMP
	var attitudes: Dictionary = monde.etat["nations"].get("attitude", {}).duplicate(true)
	var hab := Colonisation.fonder(monde, CAMP, QUEBEC)
	monde.etat["nations"]["attitude"] = attitudes  # l'Habitation est bâtie avec l'accord des Innus
	var v := Colonisation.etablissement(monde, hab)
	v.pop = float(HOMMES)
	v.palier = Colonisation.Regles.palier(v.pop)
	v.grain = 2.0 * ceili(v.pop / 25.0)
	Colonisation.avis(monde).pop_back()
	# Champlain : l'armée de Port-Royal passe à Québec, vingt-huit compagnons.
	var a := ""
	var ids := Troupes.armees(monde).keys()
	ids.sort()
	for id in ids:
		var t: Dictionary = Troupes.armee(monde, id)
		if t.camp == CAMP and "Champlain" in str(t.get("general", "")) + str(t.get("nom", "")):
			a = id
			break
	if a == "":
		a = Troupes.creer_armee(monde, CAMP, "Champlain", QUEBEC, {TYPE: 1})
	var t: Dictionary = Troupes.armee(monde, a)
	t.lieu = QUEBEC
	t.regiments = [{"type": TYPE, "hommes": float(HOMMES)}]
	monde.etat["marche"].armees.erase(a)
	monde.etat["marche"].en_route.erase(a)
	monde.etat.get("ravitaillement", {}).get("armees", {}).erase(a)
	Mer.creer_flotte(monde, CAMP, "Le Don-de-Dieu", QUEBEC, {"flute": 1})
	for f in FLEUVE:
		var p := Carte.km(f[0], f[1])
		Exploration.decouvrir(monde, CAMP, p[0], p[1], f[2])
	monde.etat["quebec"] = {"actif": true, "d0": D0, "etape": 0, "sel": 0, "cv": 0, "liv": 0, "gl": 0, "sc": 0,
		"h": HOMMES, "inn": 0, "fin": 0, "armee": a, "habitation": hab, "convoi": false, "bilan": [], "avis": []}
	_noter(monde, TEXTES.debarque)

# ---- Gestes du guide (appelés par les commandes, après leur refus) ----

static func choisir(monde) -> void:
	_e(monde).sel = 1
	constater(monde)

static func fonder(monde) -> String:
	Economie.payer(monde, CAMP, Colonisation.Regles.POSTE.or)
	var b := beaupre()
	var id := Colonisation.fonder_poste(monde, CAMP, b[0], b[1], TEXTES.poste)
	constater(monde)
	return id

# Les Innus affamés : partager trois unités du grenier le mieux garni (+12), ou refuser (−8).
static func repondre_aux_innus(monde, donner: bool) -> void:
	var e := _e(monde)
	if int(e.inn) > 1:
		return
	e.inn = 3
	var att: Dictionary = monde.etat["nations"].get("attitude", {})
	if not att.has("inn"):
		return
	var r := _grenier_garni(monde)
	var a := float(att.inn.get(CAMP, 0.0))
	if donner and r != "":
		var v := Colonisation.etablissement(monde, r)
		v.grain = float(v.grain) - PART
		att.inn[CAMP] = minf(100.0, a + 12.0)
		e.inn = 2
		_noter(monde, TEXTES.faim_don % v.nom)
	else:
		att.inn[CAMP] = maxf(-100.0, a - 8.0)
		_noter(monde, TEXTES.faim_refus if r != "" else TEXTES.faim_rien)

static func _grenier_garni(monde) -> String:
	var best := ""
	var g := PART - 0.001
	for id in villages(monde):
		var v := Colonisation.etablissement(monde, id)
		if float(v.grain) > g:
			g = float(v.grain)
			best = id
	return best

# ---- Le pas ----

static func pas(monde) -> void:
	var e := _e(monde)
	if not e.get("actif", false) or int(e.fin) > 0:
		return
	_suivre_convoi(monde)
	if not Temps.nouveau_jour(monde):
		constater(monde)
		return
	var d := floori(Temps.jour(monde))
	_rangs(monde)
	if d >= GLACES and not e.gl:
		e.gl = 1
		_noter(monde, TEXTES.glaces_sans if e.cv and not e.liv else TEXTES.glaces)
	if d >= MAL and not e.sc:
		_mal_de_terre(monde)
	if d >= PRINTEMPS and int(e.inn) == 1:
		repondre_aux_innus(monde, false)   # sans réponse au printemps : les Innus sont repartis
	if d >= FAIM and not e.inn:
		if _grenier_garni(monde) == "" or not monde.etat["nations"].get("attitude", {}).has("inn"):
			repondre_aux_innus(monde, false)
		else:
			e.inn = 1
			_noter(monde, TEXTES.faim_question)
	constater(monde)

# Aucun renfort avant le printemps : la compagnie ne dépasse pas les compagnons en vie.
static func _rangs(monde) -> void:
	var a := champlain(monde)
	if a == "":
		return
	var reste := float(_e(monde).h)
	for u in Troupes.armee(monde, a).regiments:
		if u.type == TYPE:
			u.hommes = minf(float(u.hommes), reste)
			reste -= float(u.hommes)

# Le mal de terre (scorbut) : vingt des vingt-huit hommes sont morts cet hiver-là.
# Des vivres frais venus de France en sauvent la moitié.
static func _mal_de_terre(monde) -> void:
	var e := _e(monde)
	e.sc = 1
	e.h = HOMMES - (10 if e.liv else 20)
	_rangs(monde)
	if champlain(monde) != "":
		_noter(monde, TEXTES.mal % [TEXTES.mal_convoi if e.liv else TEXTES.mal_sans, compagnons(monde)])

# Le convoi de Québec : compté au départ, livré s'il sort de la liste avec l'avis
# de livraison de l'Atlantique (« Québec · … »), perdu sinon.
static func _suivre_convoi(monde) -> void:
	var e := _e(monde)
	var en_mer := false
	for c in monde.DOMAINES["commerce"].convois(monde):
		if c.get("camp", "") == CAMP and c.get("vers", "") == QUEBEC and c.get("charte", {}) is Dictionary:
			en_mer = true
	if en_mer and not e.cv:
		e.cv = floori(Temps.jour(monde))
	if e.convoi and not en_mer and not e.liv:
		var nom := (Atlantique.TEXTES.livre % [str(Carte.lieu(QUEBEC).nom), ""]).strip_edges()
		var av: Array = monde.DOMAINES["commerce"].avis(monde, CAMP)
		for i in range(av.size() - 1, -1, -1):
			var t := str(av[i].get("texte", ""))
			if t.contains(str(Carte.lieu(QUEBEC).nom)):
				if t.begins_with(nom):
					e.liv = floori(Temps.jour(monde))
				break
	e.convoi = en_mer

# Constate les étapes acquises, dans l'ordre ; au printemps, le bilan.
static func constater(monde) -> void:
	var e := _e(monde)
	if not e.get("actif", false) or int(e.fin) > 0:
		return
	var p := 0
	while p < FIN_DU_GUIDE and _acquise(monde, p):
		p += 1
	e.etape = p
	if p == FIN_DU_GUIDE:
		e.fin = maxi(1, floori(Temps.jour(monde)))
		e.bilan = bilan(monde)
		_noter(monde, TEXTES.printemps)

static func _acquise(monde, p: int) -> bool:
	var e := _e(monde)
	match p:
		0:
			return bool(e.sel)
		1:
			return not villages(monde).is_empty()
		2:
			return bool(e.cv)
		3:
			return traite(monde) != ""
		4:
			if floori(Temps.jour(monde)) < PRINTEMPS or champlain(monde) == "":
				return false
			for id in villages(monde):
				if Colonisation.etablissement(monde, id).famine:
					return false
			return true
	return false

static func bilan(monde) -> Array:
	var e := _e(monde)
	var noms := []
	var hab := 0
	var grain := 0
	for id in villages(monde):
		var v := Colonisation.etablissement(monde, id)
		noms.append(v.nom)
		hab += roundi(float(v.pop))
		grain += roundi(float(v.grain))
	var l := [TEXTES.bilan_villages % [TEXTES.des_villages % noms.size() if noms.size() > 1 else TEXTES.un_village,
		", ".join(noms), hab, grain]]
	var f := traite(monde)
	if f != "":
		l.append(TEXTES.bilan_traite % str(monde.DOMAINES["nations"].fiches().get(f, {}).get("nom", f)))
	l.append(TEXTES.bilan_livre if e.liv else TEXTES.bilan_perdu)
	l.append(TEXTES.bilan_hommes % [compagnons(monde), HOMMES])
	return l
