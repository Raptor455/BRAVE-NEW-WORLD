extends RefCounted

# Convoi de l'Atlantique (bloc 153 de la V250, « Conseil de l'Atlantique ») : une couronne
# affrète un navire de douze balles de produits d'Europe vers un de ses ports d'Amérique,
# avec une mission : Greniers (vivres aux villages les plus fragiles), Ateliers (+12 points
# de croissance pendant 120 jours) ou Foire (marché avec une nation liée par traité :
# réputation commune). Le navire est un convoi du commerce (seule l'arrivée compte) ;
# ce script dit le devis, les refus et la livraison. Pas d'état propre : le convoi porte
# sa « charte » {k, f}, et le commerce tient chartes {camp: {port: jour du prochain départ}}.

const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Nations = preload("res://simulation/nations.gd")

const MISSIONS := {
	"secours": {"nom": "Greniers", "or": 26,
		"texte": "Échanger les balles contre des vivres et servir d'abord les greniers les plus fragiles."},
	"atelier": {"nom": "Ateliers", "or": 38,
		"texte": "Fournir des outils aux villages voisins : leur croissance gagne 12 points pendant 120 jours à pleine charge."},
	"foire": {"nom": "Foire", "or": 32,
		"texte": "Tenir un marché avec une nation voisine liée par un traité de commerce : jusqu'à 2 points de réputation commune."},
}
const BALLES := 12
const OR_PAR_BALLE_MANQUANTE := 2
const ESCORTE := {"or": 18, "vaisseaux": 3}
const RAYON := 180.0          # villages servis autour du port
const RAYON_NATIONS := 320.0  # nations voisines du port (rayon de la traite)
const DELAI := 90             # un affrètement par port tous les 90 jours
const ATTENTE := 30           # jours au large avant la perte de la cargaison
const VIVRES_PAR_BALLE := 4
const JOURS_PAR_BALLE := 10   # outils : 12 balles = 120 jours
const BALLES_PAR_POINT := 6   # foire : un point de réputation pour 6 balles

const TEXTES := {
	"indisponible": "Expédition indisponible",
	"siege": "Port assiégé",
	"glaces": "Le port est fermé par les glaces",
	"en_route": "Une expédition est déjà en route",
	"delai": "Nouvel affrètement possible dans %d j",
	"foire": "Il faut une nation voisine liée par un traité de commerce",
	"or": "Trésor insuffisant (%d or)",
	"part": "%s · %s → %s · %d balles embarquées pour %d or.",
	"perdu": "Port perdu à %s : la mission est annulée et sa cargaison perdue.",
	"suspendu": "Au large de %s : débarquement suspendu.",
	"attente": "Après 30 jours d'attente, la cargaison de %s est perdue.",
	"vivres": "%d vivres distribués. ",
	"outils": "%d village(s) outillés pour %d jours. ",
	"marche": "Marché avec %s : réputation %d sur 100. ",
	"magasin": "%s balles mises en magasin.",
	"livre": "%s · %s",
}

static func hiver_glace(monde, lieu: String) -> bool:
	return Temps.saison(monde) == "Hiver" and float(Carte.lieu(lieu).get("lat", 0)) >= 45.0

# Établissements du camp à 180 km du port (hors villes) ; « sites » : ceux en paix.
static func proches(monde, camp: String, port: String) -> Dictionary:
	var l := Carte.lieu(port)
	var villages := []
	var sites := []
	var et := Colonisation.etablissements(monde)
	var ids := et.keys()
	ids.sort()
	for id in ids:
		var v: Dictionary = et[id]
		if v.camp != camp or v.palier == "ville" or Vector2(v.x, v.y).distance_to(Vector2(l.x, l.y)) > RAYON:
			continue
		villages.append(id)
		if not Colonisation.en_guerre(monde, id):
			sites.append(id)
	var nations := []
	for f in Nations._ordre(Nations.fiches()):
		var pres: bool = Nations.nation_en(l.x, l.y) == f
		for v in Nations.fiches()[f].get("villages", []):
			var q := Carte.lieu(v)
			pres = pres or (not q.is_empty() and Vector2(q.x, q.y).distance_to(Vector2(l.x, l.y)) <= RAYON_NATIONS)
		if pres:
			nations.append(f)
	return {"villages": villages, "sites": sites, "nations": nations}

static func accord(monde, camp: String, f: String) -> bool:
	return Nations.traite(monde, f, camp, "commerce") and not Nations.en_guerre_contre(monde, f, camp) \
		and Nations.traite_de(monde, f, camp) > 0.0

# La nation de la foire : la mieux disposée des voisines liées par traité, ou "".
static func partenaire(monde, camp: String, port: String) -> String:
	var meilleure := ""
	for f in proches(monde, camp, port).nations:
		if accord(monde, camp, f) and (meilleure == "" or Nations.attitude(monde, f, camp) > Nations.attitude(monde, meilleure, camp)):
			meilleure = f
	return meilleure

# Devis : {or, stock (balles prises à l'entrepôt d'Europe), erreur}. e : état du commerce.
static func devis(monde, e: Dictionary, camp: String, de: String, vers: String, k: String, escorte: bool) -> Dictionary:
	if not MISSIONS.has(k):
		return {"or": 0, "stock": 0, "erreur": TEXTES.indisponible}
	var stock := mini(BALLES, int(floor(float(e.entrepots.get(camp, 0.0)))))
	var o: int = MISSIONS[k].or + (BALLES - stock) * OR_PAR_BALLE_MANQUANTE + (ESCORTE.or if escorte else 0)
	var erreur := ""
	if not Sieges.siege(monde, de).is_empty() or not Sieges.siege(monde, vers).is_empty():
		erreur = TEXTES.siege
	elif hiver_glace(monde, vers):
		erreur = TEXTES.glaces
	elif e.convois.any(func(c): return c.camp == camp and c.vers == vers and c.has("charte")):
		erreur = TEXTES.en_route
	elif Temps.jour(monde) < float(e.chartes.get(camp, {}).get(vers, 0)):
		erreur = TEXTES.delai % ceili(float(e.chartes[camp][vers]) - Temps.jour(monde))
	elif k == "foire" and partenaire(monde, camp, vers) == "":
		erreur = TEXTES.foire
	elif Economie.caisse(monde, camp) < o:
		erreur = TEXTES["or"] % o
	return {"or": o, "stock": stock, "erreur": erreur}

# À l'arrivée : rend vrai si le convoi doit rester au large un jour de plus.
static func livrer(monde, e: Dictionary, c: Dictionary, jour: float) -> bool:
	var camp: String = c.camp
	var b: String = c.vers
	var nom := str(Carte.lieu(b).get("nom", b))
	if Economie.maitre(monde, b) != camp:
		_avis(monde, e, camp, TEXTES.perdu % nom)
		return false
	if not Sieges.siege(monde, b).is_empty() or hiver_glace(monde, b):
		if not c.has("attente"):
			c["attente"] = floor(jour)
			_avis(monde, e, camp, TEXTES.suspendu % nom)
		if jour - float(c.attente) < ATTENTE:
			return true
		_avis(monde, e, camp, TEXTES.attente % nom)
		return false
	var k: String = c.charte.k
	var q := float(c.cargaison.get("manuf", 0.0))
	var reste := q
	var bilan := ""
	var loc := proches(monde, camp, b)
	if k == "secours":
		var vivres := floorf(q * VIVRES_PAR_BALLE)
		var livres := 0.0
		var besoins := []
		for id in loc.sites:
			besoins.append([id, Colonisation.budget(monde, id)])
		besoins.sort_custom(func(x, y): return x[1].stock / maxf(1.0, x[1].besoin) < y[1].stock / maxf(1.0, y[1].besoin))
		for x in besoins:
			var part := minf(vivres, maxf(0.0, 5.0 * x[1].besoin - x[1].stock))
			if part <= 0.0:
				continue
			var v: Dictionary = Colonisation.etablissement(monde, x[0])
			v.grain = float(x[1].stock) + part
			if part >= float(x[1].manque):
				v.famine = false
			vivres -= part
			livres += part
		reste -= livres / VIVRES_PAR_BALLE
		if livres > 0.0:
			bilan = TEXTES.vivres % int(livres)
	elif k == "atelier" and not loc.villages.is_empty():
		var duree := floori(q * JOURS_PAR_BALLE)
		for id in loc.villages:
			var v: Dictionary = Colonisation.etablissement(monde, id)
			var a: Dictionary = v.get("atelier", {})
			v["atelier"] = {"camp": camp, "fin": maxf(float(a.get("fin", 0.0)) if a.get("camp", "") == camp else 0.0, floor(jour) + duree)}
		reste = 0.0
		bilan = TEXTES.outils % [loc.villages.size(), duree]
	elif k == "foire":
		var f := str(c.charte.get("f", ""))
		if f in loc.nations and accord(monde, camp, f) and q >= BALLES_PAR_POINT:
			var gain := floorf(q / BALLES_PAR_POINT)
			Nations.gagner_reputation(monde, camp, gain)
			reste -= gain * BALLES_PAR_POINT
			bilan = TEXTES.marche % [str(Nations.fiches()[f].get("nom", f)), roundi(Nations.reputation(monde, camp))]
	if reste > 0.0:
		var st: Dictionary = e.stocks.get_or_add(b, {})
		st["manuf"] = snappedf(float(st.get("manuf", 0.0)) + reste, 0.01)
		bilan += TEXTES.magasin % str(snappedf(reste, 0.01)).replace(".", ",")
	_avis(monde, e, camp, TEXTES.livre % [nom, bilan.strip_edges()])
	return false

static func _avis(monde, e: Dictionary, camp: String, texte: String) -> void:
	e.avis.append({"camp": camp, "jour": floor(Temps.jour(monde)), "texte": texte})
	if e.avis.size() > 30:
		e.avis.pop_front()
