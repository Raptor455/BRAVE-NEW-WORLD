extends "res://tests/cas.gd"

# Habitants des provinces et outre-mer branchés dans la partie : fiches civiles à la
# première clôture, actes de ville par commande, faim qui pèse sur l'ordre public,
# soulèvement et sécession d'une ville d'Amérique, reprise après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Provinces = preload("res://simulation/couronne_provinces.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const MOIS := Temps.PAS_PAR_JOUR * Temps.JOURS_PAR_MOIS

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _jusqu_a_la_cloture(p: Partie) -> void:
	for i in MOIS + 1:
		p.pas()
		if Temps.nouveau_mois(p.monde):
			return

func test_fiches_a_la_premiere_cloture() -> void:
	var p := Partie.new(1)
	egal(p.monde.etat.couronne.villes, {}, "Aucune fiche au départ :")
	_jusqu_a_la_cloture(p)
	var paris := Couronne.fiche_de_ville(p.monde, "paris")
	egal(paris.get("maitre"), "fra", "Fiche de Paris :")
	verifier(int(paris.get("pop", 0)) >= Provinces.peuples(3) * 0.25, "Habitants de Paris comptés")
	egal(Couronne.fiche_de_ville(p.monde, "lima").get("statut"), "direct", "Lima a un gouverneur :")
	verifier(int(Couronne.fiche_de_ville(p.monde, "lima").get("liberte", 0)) > 0, "Contestation de Lima comptée")
	egal(Couronne.actes_de_ville(p.monde, "paris").map(func(a): return a.action), ["accueil", "ble", "soins"], "Actes d'une ville d'Europe :")
	egal(Couronne.actes_de_ville(p.monde, "lima").map(func(a): return a.action),
		["direct", "assemblee", "compagnie", "foire", "amnistie"], "Actes d'une ville d'Amérique :")
	egal(Couronne.actes_de_ville(p.monde, "venise"), [], "Une ville neutre n'a pas d'actes :")

func test_l_ordinateur_apaise_ses_colonies() -> void:
	var p := Partie.new(1)
	_jusqu_a_la_cloture(p)
	p.monde.etat.couronne.villes["lima"].liberte = 80
	_jusqu_a_la_cloture(p)
	egal(Couronne.fiche_de_ville(p.monde, "lima").statut, "assemblee", "Assemblée à Lima signée par l'ordinateur :")

func test_actes_de_ville_par_commande() -> void:
	var p := Partie.new(1)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	verifier(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "madrid", "action": "ble"}) != "", "Pas d'acte dans une ville espagnole")
	verifier(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "paris"}) != "", "Ordre mal formé refusé")
	var avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "paris", "action": "ble"}), "", "Soupes à Paris :")
	egal(Economie.caisse(p.monde, "fra"), avant - Provinces.SOUPES[0], "Soupes payées :")
	egal(Couronne.fiche_de_ville(p.monde, "paris").get("secours"), 3, "Soupes jusqu'au mois 3 :")
	egal(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "lyon", "action": "soins"}),
		Provinces.TEXTES.refus_deja, "Un acte de province par mois :")
	egal(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "paris", "action": "accueil"}),
		Provinces.TEXTES.refus_deja, "Même rubrique, même mois :")
	_jusqu_a_la_cloture(p)
	egal(_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "lyon", "action": "accueil"}), "", "Refuge à Lyon le mois suivant :")
	egal(Couronne.royaume(p.monde, "fra").accueil, "lyon", "Refuge noté :")
	egal(Couronne.fiche_de_ville(p.monde, "paris").get("secours"), 3, "Les soupes passent la clôture :")

func test_faim_et_ordre_public() -> void:
	var p := Partie.new(1)
	_jusqu_a_la_cloture(p)
	var z: Dictionary = p.monde.etat.couronne.villes["lyon"]
	z.faim = 4
	z.fievre = 2
	var cible_avant := Economie.ordre_cible(Economie._situation_ordre(p.monde, "lyon"))
	verifier(cible_avant >= 0, "Cible lue")
	z.faim = 0
	z.fievre = 0
	var cible_saine := Economie.ordre_cible(Economie._situation_ordre(p.monde, "lyon"))
	egal(cible_saine - cible_avant, mini(9, cible_saine), "Faim et fièvre : −9 à l'ordre visé :")

func test_soulevement_et_secession() -> void:
	var p := Partie.new(1)
	# Un joueur tient l'Espagne : l'ordinateur ne signerait pas l'assemblée à sa place.
	_ordre(p, "prendre_couronne", "j1", {"puissance": "esp"})
	_jusqu_a_la_cloture(p)
	var z: Dictionary = p.monde.etat.couronne.villes["lima"]
	z.liberte = 90
	z.statut = "compagnie"
	var stab := int(Couronne.royaume(p.monde, "esp").stabilite)
	_jusqu_a_la_cloture(p)
	z = p.monde.etat.couronne.villes["lima"]
	verifier(int(z.rupture) > 0, "Lima se soulève")
	var avis: Array = p.monde.etat.couronne.avis
	verifier(avis.any(func(a): return a.camp == "esp" and String(a.texte).begins_with("Soulèvement à Lima")), "Avis du soulèvement")
	egal(Provinces.part(z, Couronne.mois(p.monde)), 0.0, "Plus rien n'est exporté :")
	for i in 3:
		_jusqu_a_la_cloture(p)
	z = p.monde.etat.couronne.villes["lima"]
	verifier(z.get("independante", false), "Lima proclame son indépendance")
	verifier(avis.any(func(a): return String(a.texte).begins_with("Lima proclame")), "Avis de la sécession")
	verifier(int(Couronne.royaume(p.monde, "esp").stabilite) < stab + 3, "Stabilité ébranlée")

func test_reprise_apres_sauvegarde() -> void:
	var p := Partie.new(3)
	_ordre(p, "prendre_couronne", "j1", {"puissance": "fra"})
	_ordre(p, "acte_de_ville", "j1", {"puissance": "fra", "lieu": "paris", "action": "soins"})
	_jusqu_a_la_cloture(p)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(not r.has("refus"), "Reprise : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	egal(r.partie.monde.etat.couronne.villes, p.monde.etat.couronne.villes, "Fiches reprises :")
	_jusqu_a_la_cloture(p)
	_jusqu_a_la_cloture(r.partie)
	egal(r.partie.monde.etat.couronne.villes, p.monde.etat.couronne.villes, "Même clôture après reprise :")
