extends "res://tests/cas.gd"

# Domaine carte : données de 1607, projection, catalogue et graphe des routes.

const Carte = preload("res://simulation/carte.gd")
const Donnees = preload("res://simulation/donnees.gd")
const Monde = preload("res://simulation/monde.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Partie = preload("res://simulation/partie.gd")

# Paris–Amiens dans l'ancien atlas (blocs 011 et 014) : route tracée sur le relief,
# relevée dans le jeu navigateur par outils/donnees/routes.cjs.
const PARIS_AMIENS_ANCIEN := 125.4825251968287
# Ligne droite et route Paris–Rouen relevées dans jeu/BILAN-V40.md.
const PARIS_ROUEN_ROUTE := 119.9

# Ensembles de lieux à l'est de l'Atlantique qu'aucune route de terre ne relie à Paris,
# comme dans l'ancien atlas : on ne les rejoint que par la mer. Chaque ensemble est
# désigné par son plus petit identifiant, avec son nombre de lieux.
const ISOLES_EUROPE := {
	"athboy250": 11,    # Irlande
	"ceuta": 6,         # côte de Barbarie
	"messine": 2,       # Sicile
	"bastia": 1,        # Corse
	"cagliari": 1,      # Sardaigne
	"funchal": 1,       # Madère
	"laspalmas": 1,     # Canaries
	"santacruz": 1,     # Canaries
	"ribeiragrande": 1, # Açores
	"arguin": 1,        # comptoirs d'Afrique
	"cacheu": 1,
	"elmina": 1,
}

func test_tous_les_fichiers_se_chargent() -> void:
	for nom in Donnees.FICHIERS:
		var d := Donnees.lire(nom)
		verifier(not d.is_empty(), "Fichier %s vide ou illisible" % nom)
		egal(Donnees.versions()[nom], 1, "Version de %s :" % nom)

func test_donnees_en_lecture_seule() -> void:
	var d := Donnees.lire("lieux")
	verifier(d.is_read_only(), "lieux.json modifiable")
	verifier((d.lieux as Array).is_read_only(), "Liste des lieux modifiable")
	verifier(Carte.lieu("paris").is_read_only(), "Fiche de Paris modifiable")

func test_catalogue_complet() -> void:
	var lieux := Donnees.lire("lieux")
	var localites := Donnees.lire("localites")
	var attendu: int = lieux.lieux.size() + lieux.sites.size()
	var communs := 0
	for l in localites.lieux:
		if lieux.lieux.any(func(x): return x.id == l.id):
			communs += 1
		else:
			attendu += 1
	egal(Carte.ids().size(), attendu, "Lieux au catalogue :")
	verifier(communs > 0, "Aucun chef de localité rattaché à un lieu")
	for id in Carte.ids():
		var f := Carte.lieu(id)
		verifier(f.has("nom") and is_finite(f.x) and is_finite(f.y), "Fiche incomplète : %s" % id)
	# Un chef garde la position de lieux.json et gagne la province de la localité.
	var amiens := Carte.lieu("amiens")
	egal(amiens.origine, "lieux", "Origine d'Amiens :")
	egal(amiens.localite, "chef", "Amiens dans les localités :")
	verifier(amiens.has("province"), "Amiens sans province")

func test_projection_identique_a_l_ancien_jeu() -> void:
	# Valeurs de jeu/atlas/depart.json (ancien jeu, laeaF du bloc 008b).
	var p := Carte.km(2.35, 48.86)
	verifier(absf(p[0] - 9749.701680096201) < 1e-6 and absf(p[1] - 2874.642947168918) < 1e-6,
		"Paris projeté en %s" % str(p))
	var a := Carte.km(2.3, 49.89)
	verifier(absf(a[0] - 9688.056336176722) < 1e-6 and absf(a[1] - 2770.4001107041377) < 1e-6,
		"Amiens projeté en %s" % str(a))
	for lonlat in [[2.35, 48.86], [-71.2, 46.8], [-77.0, -12.0], [24.0, 60.0]]:
		var q := Carte.km(lonlat[0], lonlat[1])
		var r := Carte.lon_lat(q[0], q[1])
		verifier(absf(r[0] - lonlat[0]) < 1e-9 and absf(r[1] - lonlat[1]) < 1e-9,
			"Aller-retour de %s : %s" % [str(lonlat), str(r)])
	verifier(absf(Carte.distance("paris", "amiens") - 121.10622354434895) < 1e-6,
		"Paris–Amiens à vol d'oiseau : %f" % Carte.distance("paris", "amiens"))

func test_troncons_valides() -> void:
	var types: Dictionary = Donnees.lire("routes").types
	for t in Donnees.lire("routes").troncons:
		verifier(Carte.lieu(t.a).size() > 0 and Carte.lieu(t.b).size() > 0, "Tronçon orphelin %s/%s" % [t.a, t.b])
		verifier(types.has(t.type), "Type inconnu : %s" % t.type)
		verifier(t.km > 0.0 and t.tf >= 0.55 and t.tf <= 1.0, "Tronçon %s/%s : %s" % [t.a, t.b, str(t)])
	var t := Carte.troncon("amiens", "paris")
	egal(t.type, "route", "Paris–Amiens :")
	egal(Carte.troncon("paris", "amiens"), t, "Tronçon dans les deux sens :")
	egal(Carte.troncon("paris", "quebec"), {}, "Tronçon inexistant :")
	verifier(Carte.voisins("paris").has("amiens"), "Amiens hors des voisins de Paris")

func test_paris_amiens_comme_l_ancien_atlas() -> void:
	var c := Carte.chemin("paris", "amiens")
	verifier(absf(c.km - PARIS_AMIENS_ANCIEN) <= PARIS_AMIENS_ANCIEN * 0.01,
		"Paris–Amiens : %f km, ancien atlas %f" % [c.km, PARIS_AMIENS_ANCIEN])
	egal(c.lieux[0], "paris", "Départ :")
	egal(c.lieux[-1], "amiens", "Arrivée :")
	egal(c.troncons.size(), c.lieux.size() - 1, "Tronçons du chemin :")
	var r := Carte.chemin("paris", "rouen")
	verifier(absf(r.km - PARIS_ROUEN_ROUTE) <= PARIS_ROUEN_ROUTE * 0.01, "Paris–Rouen : %f km" % r.km)

func test_chemin_deterministe_et_symetrique() -> void:
	var aller := Carte.chemin("brest", "vienne")
	verifier(not aller.is_empty(), "Brest–Vienne introuvable")
	egal(Carte.chemin("brest", "vienne"), aller, "Deux calculs :")
	var retour := Carte.chemin("vienne", "brest")
	verifier(absf(retour.km - aller.km) < 1e-9, "Aller %f, retour %f" % [aller.km, retour.km])
	egal(Carte.chemin("paris", "paris").km, 0.0, "Chemin vers soi :")
	egal(Carte.chemin("paris", "inconnu"), {}, "Lieu inconnu :")

# Grands chemins ajoutés en complément de l'ancienne carte (outils/donnees/routes.cjs).
func test_nord_relie_par_terre() -> void:
	for paire in [["paris", "stockholm"], ["paris", "abo"], ["dantzig", "riga"], ["reval", "abo"], ["copenhague", "hambourg"]]:
		verifier(not Carte.chemin(paire[0], paire[1]).is_empty(), "%s–%s introuvable par terre" % paire)
	var t := Carte.troncon("hambourg", "slagelse250")
	verifier(float(t.km) > 300.0 and float(t.km) < 450.0, "Hambourg–Slagelse par le Jutland : %f km" % float(t.km))

# Chaque route de terre porte son tracé dessiné, qui part de a et finit à b.
func test_traces_des_routes() -> void:
	var sans := 0
	for id in Carte.ids():
		for v in Carte.voisins(id):
			var t := Carte.troncon(id, v)
			if t.a != id:
				continue
			var tr: Array = t.get("trace", [])
			egal(tr.size() % 2, 0, "Tracé %s–%s en couples :" % [t.a, t.b])
			if tr.is_empty():
				sans += 1
				continue
			var a := Carte.lieu(t.a)
			var b := Carte.lieu(t.b)
			var long := sqrt(pow(tr[0] - a.x, 2) + pow(tr[1] - a.y, 2)) + sqrt(pow(tr[-2] - b.x, 2) + pow(tr[-1] - b.y, 2))
			for i in range(2, tr.size(), 2):
				long += sqrt(pow(tr[i] - tr[i - 2], 2) + pow(tr[i + 1] - tr[i - 1], 2))
			verifier(long <= float(t.km) * 1.05 + 1.0 and long >= float(t.km) * 0.85 - 1.0,
				"Tracé %s–%s : %f km pour %f" % [t.a, t.b, long, float(t.km)])
	verifier(sans < 100, "%d routes sans tracé" % sans)

func test_amerique_seulement_par_mer() -> void:
	egal(Carte.chemin("paris", "quebec"), {}, "Paris–Québec à pied :")
	var mer := Carte.chemin("larochelle", "portroyal", true)
	verifier(not mer.is_empty(), "La Rochelle–Port-Royal introuvable par mer")

func test_europe_connexe() -> void:
	var limite: float = Donnees.lire("marchandises").longitude_des_ameriques
	var vus := {}
	var ensembles := {}
	var ids := Carte.ids()
	ids.sort()
	ids.erase("paris")
	ids.push_front("paris")
	for depart in ids:
		var f := Carte.lieu(depart)
		if f.origine == "sites" or float(f.lon) <= limite or vus.has(depart):
			continue
		var taille := 0
		var file := [depart]
		vus[depart] = true
		while not file.is_empty():
			taille += 1
			for v in Carte.voisins(file.pop_back()):
				if not vus.has(v):
					vus[v] = true
					file.append(v)
		ensembles[depart] = taille
	# Paris passe en premier : son ensemble porte son nom, tous les autres sont isolés.
	verifier(ensembles.get("paris", 0) > 900, "Ensemble de Paris : %d lieux" % ensembles.get("paris", 0))
	ensembles.erase("paris")
	var isoles: Array = ensembles.keys()
	isoles.sort()
	var attendus: Array = ISOLES_EUROPE.keys()
	attendus.sort()
	egal(isoles, attendus, "Ensembles isolés :")
	for d in ensembles:
		egal(ensembles[d], ISOLES_EUROPE.get(d, 0), "Lieux de l'ensemble de %s :" % d)

func test_sauvegarde_ne_garde_que_les_versions() -> void:
	var p := Partie.new(1607)
	egal(p.monde.etat.carte.donnees, Donnees.versions(), "Versions notées :")
	egal(Carte.verifier_donnees(p.monde), "", "Versions au départ :")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(Carte.verifier_donnees(r.partie.monde), "", "Versions après rechargement :")
	r.partie.monde.etat.carte.donnees.routes = 0
	verifier(Carte.verifier_donnees(r.partie.monde) != "", "Version périmée non signalée")

func test_proprietaires_au_depart() -> void:
	var m := Monde.new(1607)
	egal(Carte.proprietaire(m, "paris"), "fra", "Paris :")
	egal(Carte.proprietaire(m, "lahavane"), "esp", "La Havane :")
	egal(Carte.proprietaire(m, "quebec"), "", "Québec, à fonder en 1608 :")
	egal(Carte.proprietaire(m, "inconnu"), "", "Lieu inconnu :")
	var tenus := 0
	for id in Carte.ids():
		var f := Carte.lieu(id)
		var p := Carte.proprietaire(m, id)
		if f.origine == "sites":
			egal(p, "", "Site %s déjà tenu :" % id)
			continue
		tenus += 1
		verifier(Carte.genre_de_maitre(p) != "", "Maître inconnu pour %s : %s" % [id, p])
	egal(m.etat.carte.proprietaires.size(), tenus, "Lieux avec un maître :")
	# Chaque capitale est tenue par sa puissance ; chaque nation tient sa capitale.
	var puissances: Dictionary = Donnees.lire("puissances").puissances
	for k in puissances:
		egal(Carte.proprietaire(m, puissances[k].capitale), k, "Capitale de %s :" % k)
		verifier(Carte.lieux_de(m, k).has(puissances[k].capitale), "%s ne liste pas sa capitale" % k)
	egal(Carte.genre_de_maitre("emp"), "etat", "Saint-Empire :")
	egal(Carte.genre_de_maitre("iro"), "nation", "Iroquois :")
	egal(Carte.genre_de_maitre("rom"), "", "Maître antique :")
	# Les localités d'un chef sont au même maître que lui.
	for l in Donnees.lire("localites").lieux:
		if l.genre == "chef":
			egal(Carte.proprietaire(m, l.id), l.pays, "Chef %s :" % l.id)

func test_ceder_puis_sauvegarder() -> void:
	var p := Partie.new(1607)
	var m = p.monde
	egal(Carte.ceder(m, "amiens", "esp"), "", "Amiens à l'Espagne :")
	egal(Carte.proprietaire(m, "amiens"), "esp", "Amiens après cession :")
	verifier(Carte.lieux_de(m, "esp").has("amiens"), "Amiens absent des lieux espagnols")
	verifier(not Carte.lieux_de(m, "fra").has("amiens"), "Amiens encore français")
	var avant := Sauvegarde.en_texte(p)
	verifier(Carte.ceder(m, "amiens", "rom") != "", "Maître inconnu accepté")
	verifier(Carte.ceder(m, "atlantide", "fra") != "", "Lieu inconnu accepté")
	egal(Sauvegarde.en_texte(p), avant, "Refus sans effet :")
	var r := Sauvegarde.depuis_texte(avant)
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	egal(Carte.proprietaire(r.partie.monde, "amiens"), "esp", "Amiens après rechargement :")
	egal(r.partie.monde.etat.carte, m.etat.carte, "État de la carte rechargé :")

func test_sauvegarde_sans_maitres_refusee() -> void:
	var p := Partie.new(1607)
	p.monde.etat.carte.erase("proprietaires")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(not r.has("partie"), "Sauvegarde sans maîtres acceptée")
