extends "res://tests/cas.gd"

# Commerce branché dans la partie : production des colonies, navires marchands
# vendus en Europe, flotte de l'argent, comptoir ouvert par commande, reprise exacte.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_flotte_de_1607_deja_en_mer() -> void:
	var p := Partie.new(2)
	p.jouer(2 * JOUR)
	var flottes := Commerce.convois(p.monde).filter(func(c): return c.genre == "flota")
	egal(flottes.size(), 1, "Flotte de l'argent au départ :")
	if flottes.size() == 1:
		verifier(float(flottes[0].cargaison.get("argent", 0.0)) >= 220.0, "Argent de l'hiver à bord : %s" % str(flottes[0].cargaison))
		verifier(float(flottes[0].arrivee) < 60.0, "Déjà à mi-chemin : arrivée au jour %s" % flottes[0].arrivee)

func test_un_an_de_commerce() -> void:
	var p := Partie.new(3)
	p.jouer(360 * JOUR)
	var e: Dictionary = p.monde.etat["commerce"]
	var esp := Commerce.vue(p.monde, "esp")
	var por := Commerce.vue(p.monde, "por")
	verifier(esp.recettes_an > 300.0, "Recettes de l'Espagne en un an : %.1f" % esp.recettes_an)
	verifier(por.recettes_an > 0.0, "Recettes du Portugal en un an : %.1f" % por.recettes_an)
	verifier(e.flotte.parties >= 2, "Flottes de l'argent parties : %d" % e.flotte.parties)
	verifier(not e.fournies.is_empty(), "Des colonies reçoivent des produits d'Europe")
	verifier(e.marche.inonde.values().any(func(v): return v > 0.0), "Le marché d'Europe a reçu des marchandises")
	for c in e.convois:
		verifier(float(c.arrivee) > Temps.jour(p.monde) - 1.0, "Convoi en retard : %s" % str(c))

func test_comptoir() -> void:
	var p := Partie.new(4)
	egal(_ordre(p, "commerce_comptoir", "esp", {"lieu": "madrid"}), Commerce.TEXTES.refus_amerique, "Madrid :")
	egal(_ordre(p, "commerce_comptoir", "fra", {"lieu": "lahavane"}), Commerce.TEXTES.refus_maitre, "La Havane pour la France :")
	egal(_ordre(p, "commerce_comptoir", "esp", {"lieu": "nulle_part"}), Commerce.TEXTES.refus_lieu, "Lieu inconnu :")
	var avant := Economie.caisse(p.monde, "esp")
	egal(_ordre(p, "commerce_comptoir", "esp", {"lieu": "saintaugustin"}), "", "Saint-Augustin :")
	egal(Economie.caisse(p.monde, "esp"), avant - Commerce.COUT_COMPTOIR, "Prix du comptoir :")
	egal(_ordre(p, "commerce_comptoir", "esp", {"lieu": "saintaugustin"}), Commerce.TEXTES.refus_deja, "Second comptoir :")
	p.jouer(31 * JOUR)
	var st: Dictionary = p.monde.etat["commerce"]["stocks"].get("saintaugustin", {})
	verifier(p.monde.etat["commerce"]["relations"].size() > 0, "La traite a touché des nations voisines")
	verifier(float(st.get("four", 0.0)) + float(st.get("tabac", 0.0)) > 0.0 or Commerce.convois(p.monde).any(func(c): return c.de == "saintaugustin"),
		"Traite à Saint-Augustin : %s" % str(st))

func test_reprise_exacte() -> void:
	var suivie := Partie.new(5)
	var coupee := Partie.new(5)
	suivie.jouer(75 * JOUR)
	coupee.jouer(40 * JOUR + 7)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(coupee))
	verifier(not r.has("refus"), "Sauvegarde relue : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var reprise: Partie = r.partie
	reprise.jouer(75 * JOUR - (40 * JOUR + 7))
	egal(reprise.monde.etat["commerce"], suivie.monde.etat["commerce"], "Commerce après reprise :")

func test_sauvegarde_d_avant_le_branchement() -> void:
	var p := Partie.new(6)
	p.monde.etat["commerce"] = {}
	p.jouer(35 * JOUR)
	verifier(p.monde.etat["commerce"].has("flotte"), "État du commerce complété")
	verifier(Commerce.vue(p.monde, "esp").recettes_an >= 0.0, "Vue lisible")

func test_commande_mal_formee() -> void:
	var p := Partie.new(7)
	egal(_ordre(p, "commerce_comptoir", "esp", {"lieu": 12}), Commerce.TEXTES.refus_lieu, "Lieu en nombre :")
	egal(_ordre(p, "commerce_comptoir", "esp", {}), Commerce.TEXTES.refus_lieu, "Sans lieu :")

func test_douze_mois_de_recettes() -> void:
	var p := Partie.new(8)
	p.jouer(400 * JOUR)
	var e: Dictionary = p.monde.etat["commerce"]
	egal(e.annee["hol"].size(), 11, "Mois passés gardés pour une puissance sans colonie :")
	egal(Commerce.vue(p.monde, "hol").recettes_an, 0.0, "Recettes des Provinces-Unies :")

# Recettes rangées par marchandise : leur somme est celle des douze mois (V250, bloc 132).
func test_recettes_par_produit() -> void:
	var p := Partie.new(3)
	p.jouer(200 * JOUR)
	var r := Commerce.recettes_par_produit(p.monde, "esp")
	verifier(not r.is_empty(), "Des recettes par produit : %s" % str(r))
	var somme := 0.0
	for g in r:
		somme += float(r[g])
	verifier(absf(somme - Commerce.vue(p.monde, "esp").recettes_an) < 1.0 + 0.05 * somme,
		"Somme par produit %.1f contre total %.1f" % [somme, Commerce.vue(p.monde, "esp").recettes_an])

# Un port qui n'expédie plus seul garde son magasin ; « Expédier maintenant » fait partir un navire.
func test_expedier_seul_et_maintenant() -> void:
	var p := Partie.new(5)
	var ports := Commerce.ports(p.monde, "fra")
	verifier(not ports.is_empty(), "Des ports français en Amérique")
	var id: String = ports[0].lieu
	egal(_ordre(p, "commerce_expedier_seul", "fra", {"lieu": id, "seul": false}), "", "Arrêter l'expédition seule :")
	egal(_ordre(p, "commerce_expedier_seul", "esp", {"lieu": id, "seul": false}), Commerce.TEXTES.refus_maitre, "Port d'un autre :")
	egal(_ordre(p, "commerce_expedier", "fra", {"lieu": "paris"}), Commerce.TEXTES.refus_port, "Paris :")
	p.jouer(100 * JOUR)
	verifier(not Commerce.convois(p.monde).any(func(c): return c.de == id and c.genre == "mer" and not c.retour),
		"Aucun navire parti seul de " + id)
	var refus := Commerce.refus_expedier(p.monde, "fra", {"lieu": id})
	if refus == Commerce.TEXTES.refus_glaces:
		p.jouer(120 * JOUR)
		refus = Commerce.refus_expedier(p.monde, "fra", {"lieu": id})
	egal(refus, "", "Expédier possible :")
	egal(_ordre(p, "commerce_expedier", "fra", {"lieu": id}), "", "Expédier maintenant :")
	verifier(Commerce.convois(p.monde).any(func(c): return c.de == id and c.genre == "mer"), "Navire parti de " + id)
	egal(_ordre(p, "commerce_expedier", "fra", {"lieu": id}), Commerce.TEXTES.refus_en_route, "Déjà en route :")

func test_flotte_lue() -> void:
	var p := Partie.new(2)
	p.jouer(2 * JOUR)
	var f := Commerce.flotte(p.monde)
	verifier(f.espagne, "L'Espagne est en jeu")
	egal(String(f.convoi.get("genre", "")), "flota", "Flotte en mer au départ :")

# L'ordinateur ne donne pas d'ordre de commerce pour une couronne tenue par un joueur.
func test_ordinateur_sans_couronne_jouee() -> void:
	var p := Partie.new(3)
	var d := {"lieu": "veracruz", "seul": false}
	egal(_ordre(p, "commerce_expedier_seul", "ia:esp", d), "", "L'ordinateur tient l'Espagne :")
	p.monde.etat.diplomatie.maitres["esp"] = "j1"
	verifier(_ordre(p, "commerce_expedier_seul", "ia:esp", d) != "", "Refusé quand un joueur la tient")
# Convoi de l'Atlantique (bloc 153) : devis, refus, départ, livraison aux greniers
# d'un village fondé près du port, délai de 90 jours.
func test_convoi_de_l_atlantique() -> void:
	var p := Partie.new(6)
	var ports := Commerce.ports_atlantique(p.monde, "fra")
	verifier(not ports.is_empty(), "Des ports français en Amérique")
	var vers: String = ports[0]
	for id in ports:
		if float(preload("res://simulation/carte.gd").lieu(id).lat) < 45.0:
			vers = id
	var l: Dictionary = preload("res://simulation/carte.gd").lieu(vers)
	p.monde.etat.colonisation.etablissements["et1"] = {"nom": "Village témoin", "x": l.x + 20.0, "y": l.y, "camp": "fra",
		"ville": vers, "site": "", "port": false, "pop": 200.0, "palier": "village", "grain": 0.0, "famine": true,
		"exode": false, "jour": 0}
	var d := {"vers": vers, "mission": "secours", "escorte": true}
	var dv := Commerce.devis_atlantique(p.monde, "fra", d)
	egal(dv.or, 26 + 18 + (12 - dv.stock) * 2, "Devis :")
	egal(_ordre(p, "commerce_affreter", "fra", {"vers": "paris", "mission": "secours", "escorte": false}), Commerce.TEXTES.refus_port, "Paris :")
	egal(_ordre(p, "commerce_affreter", "fra", {"vers": vers, "mission": "pillage", "escorte": false}), Commerce.Atlantique.TEXTES.indisponible, "Mission inconnue :")
	if dv.erreur == Commerce.Atlantique.TEXTES.glaces:
		p.jouer(120 * JOUR)
	egal(_ordre(p, "commerce_affreter", "fra", d), "", "Affréter :")
	var c: Array = Commerce.convois(p.monde).filter(func(x): return x.has("charte"))
	egal(c.size(), 1, "Convoi affrété en mer :")
	verifier(Commerce.devis_atlantique(p.monde, "fra", d).erreur != "", "Second affrètement refusé")
	p.jouer((int(c[0].arrivee - Temps.jour(p.monde)) + 2) * JOUR)
	var v: Dictionary = p.monde.etat.colonisation.etablissements["et1"]
	verifier(float(v.grain) > 0.0 or Commerce.avis(p.monde, "fra").any(func(a): return a.texte.contains("perdu")),
		"Vivres livrés au village (ou convoi perdu) : grain %s" % str(v.grain))

func test_atelier_fait_croitre() -> void:
	var Regles = preload("res://simulation/colonisation_regles.gd")
	var base := {"terrain": "plaine", "latitude": 40.0, "site": false, "cote": false, "voisins": 0, "famine": false, "atelier": false, "nation": null}
	var avec := base.duplicate()
	avec.atelier = true
	verifier(absf(Regles.taux_croissance(avec) - Regles.taux_croissance(base) - 0.12) < 0.0001, "Ateliers : +12 points")
