extends "res://tests/cas.gd"

# Habitants des provinces branchés dans la partie : fiches civiles à la
# première clôture, actes de ville par commande, faim qui pèse sur l'ordre public,
# soupes de l'ordinateur, reprise après sauvegarde.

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
	egal(Couronne.fiche_de_ville(p.monde, "lima"), {}, "Lima relève de l'outre-mer (possessions) :")
	egal(Couronne.actes_de_ville(p.monde, "paris").map(func(a): return a.action), ["accueil", "ble", "soins"], "Actes d'une ville d'Europe :")
	egal(Couronne.actes_de_ville(p.monde, "lima"), [], "Pas d'acte de province en Amérique :")
	egal(Couronne.actes_de_ville(p.monde, "venise"), [], "Une ville neutre n'a pas d'actes :")

func test_l_ordinateur_nourrit_ses_villes() -> void:
	var p := Partie.new(1)
	_jusqu_a_la_cloture(p)
	p.monde.etat.couronne.villes["lyon"].faim = 6   # 4 après la clôture
	p.monde.etat.couronne.villes["lyon"].secours = 0
	var avant := Economie.caisse(p.monde, "fra")
	_jusqu_a_la_cloture(p)
	var z := Couronne.fiche_de_ville(p.monde, "lyon")
	egal(z.secours, Couronne.mois(p.monde) + 3, "Soupes à Lyon signées par l'ordinateur :")
	verifier(avant > 60, "La France avait de quoi payer")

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
