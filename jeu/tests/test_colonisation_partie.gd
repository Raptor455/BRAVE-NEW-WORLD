extends "res://tests/cas.gd"

# Colonisation branchée dans la partie : fonder par une commande, croissance au jour,
# grenier et revenu au mois, fort bâti par une armée, sauvegarde exacte.

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

# Une armée hollandaise (jouée par l'ordinateur) chez les Mohawks, à 15 km du site de Fort Orange.
func _partie() -> Array:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "hol", "Expédition", "monemin", {"mousquet": 1, "piquiers": 1})
	p.pas()
	return [p, a]

func _ordre(p, type: String, d: Dictionary) -> String:
	return Registre.appliquer(p.monde, Commande.creer(type, "ia:hol", p.monde.tick, d))

func test_fonder_et_grandir() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	var sites := Colonisation.sites_a_portee(p.monde, a)
	verifier(sites.size() > 0 and sites[0].id == "fortorange", "Fort Orange à portée : %s" % str(sites))
	egal(_ordre(p, "fonder", {"armee": a, "site": "nullepart"}), "Ce site n'est pas libre à moins de 40 km", "Site inconnu :")
	egal(_ordre(p, "fonder", {"armee": "a999", "site": "fortorange"}), "Armée inconnue", "Armée inconnue :")
	var caisse := Economie.caisse(p.monde, "hol")
	egal(_ordre(p, "fonder", {"armee": a, "site": "fortorange"}), "", "Fondation :")
	egal(Economie.caisse(p.monde, "hol"), caisse - 120.0, "Or payé :")
	var ids := Colonisation.etablissements(p.monde).keys()
	egal(ids.size(), 1, "Un établissement :")
	var v := Colonisation.etablissement(p.monde, ids[0])
	egal(v.pop, 210.0, "Poste de 60 habitants + 150 sur le site :")
	egal(v.nom, "Fort Orange", "Nom du site :")
	verifier(_ordre(p, "fonder", {"armee": a, "site": "fortorange"}) != "", "Un site ne se fonde qu'une fois")
	egal(Colonisation.zone(p.monde, v.x, v.y).puissance, "hol", "La zone est hollandaise :")
	# deux mois : il grandit, son grenier est relevé, il rapporte
	p.jouer(Temps.PAS_PAR_JOUR * 61)
	verifier(v.pop > 210.0, "Le poste grandit : %f" % v.pop)
	verifier(v.grain >= 0.0, "Grenier relevé")
	# livrer des vivres, accueillir
	egal(_ordre(p, "accueillir", {"etablissement": ids[0]}), "", "Accueillir :")
	var refus := _ordre(p, "livrer_vivres", {"etablissement": ids[0]})
	verifier(refus == "" or refus == "Le grenier est plein", "Livrer des vivres : %s" % refus)
	egal(_ordre(p, "accueillir", {"etablissement": "cv999"}), "Établissement inconnu", "Établissement inconnu :")

func test_palissade_et_fort() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	_ordre(p, "fonder", {"armee": a, "site": "fortorange"})
	var id: String = Colonisation.etablissements(p.monde).keys()[0]
	egal(_ordre(p, "palissade", {"etablissement": id}), "", "Palissade :")
	egal(Colonisation.forts(p.monde).size(), 1, "Un fort :")
	egal(_ordre(p, "palissade", {"etablissement": id}), "Un fort se dresse déjà à moins de 6 km.", "Pas deux palissades :")
	# l'armée bâtit un blockhaus chez elle, à 15 km
	var possible := Colonisation.chantier_possible(p.monde, a)
	egal(possible, {"niveau": "blockhaus", "depuis": ""}, "Chantier possible :")
	egal(_ordre(p, "batir_fort", {"armee": a}), "", "Chantier lancé :")
	egal(_ordre(p, "batir_fort", {"armee": a}), "Un chantier est déjà en cours", "Un seul chantier :")
	var jours: int = Colonisation.chantier(p.monde, a).total
	p.jouer(Temps.PAS_PAR_JOUR * (jours + 1))
	egal(Colonisation.forts(p.monde).size(), 2, "Blockhaus achevé en %d jours :" % jours)
	egal(Colonisation.chantier_possible(p.monde, a).get("niveau", ""), "palissade", "On peut l'élever :")

func test_hors_amerique() -> void:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 1})
	p.pas()
	egal(Registre.appliquer(p.monde, Commande.creer("batir_fort", "ia:fra", p.monde.tick, {"armee": a})),
		"Rejoignez les terres américaines", "En Europe :")

func test_sauvegarde_exacte() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	_ordre(p, "fonder", {"armee": a, "site": "fortorange"})
	_ordre(p, "batir_fort", {"armee": a})
	p.jouer(Temps.PAS_PAR_JOUR * 3)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	var q = r.partie
	p.jouer(Temps.PAS_PAR_JOUR * 35)
	q.jouer(Temps.PAS_PAR_JOUR * 35)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même partie après rechargement :")

func test_etat_de_depart_et_ancienne_sauvegarde() -> void:
	var p := Partie.new(3)
	egal(p.monde.etat.colonisation, {"etablissements": {}, "forts": {}, "chantiers": {}, "avis": [], "decouvertes": {}, "explorateurs": {}, "mandats": {}, "ia": {}, "possessions": {}}, "État de départ :")
	# sauvegarde d'avant le branchement : les clés manquantes sont complétées
	p.monde.etat.colonisation = {"etablissements": {}, "forts": {}}
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Ancienne sauvegarde relue : %s" % r.get("refus", ""))
	if r.has("partie"):
		egal(r.partie.monde.etat.colonisation.keys().size(), 9, "Clés complétées :")
		r.partie.jouer(Temps.PAS_PAR_JOUR * 2)

func test_fort_pris_pendant_les_travaux() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	_ordre(p, "fonder", {"armee": a, "site": "fortorange"})
	# un blockhaus sur place, puis l'élever, puis il change de camp
	Colonisation._nouveau_fort(p.monde, "hol", p.monde.DOMAINES["marche"].position(p.monde, a)[0],
		p.monde.DOMAINES["marche"].position(p.monde, a)[1], "blockhaus", "Essai")
	egal(_ordre(p, "batir_fort", {"armee": a}), "", "Élever le blockhaus :")
	var fid: String = Colonisation.chantier(p.monde, a).depuis
	Colonisation.forts(p.monde)[fid].camp = "ang"
	p.jouer(Temps.PAS_PAR_JOUR * 40)
	egal(Colonisation.forts(p.monde)[fid].niveau, "blockhaus", "Le fort pris n'est pas élevé :")

# En guerre avec la nation dont il occupe les terres, un poste sans fort se vide chaque mois.
func test_guerre_avec_la_nation() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	_ordre(p, "fonder", {"armee": a, "site": "fortorange"})
	var id: String = Colonisation.etablissements(p.monde).keys()[0]
	var v := Colonisation.etablissement(p.monde, id)
	var f: String = p.monde.DOMAINES["nations"].nation_en(v.x, v.y)
	verifier(f != "", "Fort Orange est sur les terres d'une nation")
	if f == "":
		return
	var armes: Dictionary = p.monde.etat.nations.armes
	if not armes.has(f):
		armes[f] = {}
	armes[f]["hol"] = 0
	verifier(Colonisation.en_guerre(p.monde, id), "En guerre avec %s" % f)
	egal(_ordre(p, "accueillir", {"etablissement": id}).begins_with("Impossible"), true, "Pas d'accueil en guerre :")
	var avant: float = v.pop
	p.jouer(Temps.PAS_PAR_JOUR * 31)
	verifier(v.pop < avant, "Le poste se vide : %f → %f" % [avant, v.pop])
	verifier(v.exode, "Exode noté")

# Une armée hollandaise embarque à Amsterdam, traverse l'Atlantique, débarque à la
# Nouvelle-Amsterdam et y fonde un poste ; à bord, elle ne peut rien fonder.
func test_traverser_et_fonder() -> void:
	var Mer = load("res://simulation/mer.gd")
	var p := Partie.new(5)
	var a := Troupes.creer_armee(p.monde, "hol", "Colons", "amsterdam", {"piquiers": 1})
	var f: String = Mer.creer_flotte(p.monde, "hol", "Flûtes de l'Hudson", "amsterdam", {"flute": 2})
	p.pas()
	egal(_ordre(p, "mer_embarquer", {"flotte": f, "armee": a}), "", "Embarquement :")
	p.jouer(Temps.PAS_PAR_JOUR)
	egal(_ordre(p, "mer_naviguer", {"flotte": f, "port": "nouvamsterdam"}), "", "Départ :")
	var n := 0
	while not Mer.flotte(p.monde, f).chemin.is_empty() and n < Temps.PAS_PAR_JOUR * 120:
		p.pas()
		n += 1
	egal(Mer.flotte(p.monde, f).port, "nouvamsterdam", "Arrivée :")
	egal(_ordre(p, "fonder", {"armee": a, "site": "nouvamsterdam"}), "Débarquez l'armée d'abord", "À bord :")
	egal(_ordre(p, "mer_debarquer", {"flotte": f}), "", "Débarquement :")
	p.pas()
	var sites := Colonisation.sites_a_portee(p.monde, a)
	verifier(sites.any(func(s): return s.id == "nouvamsterdam"), "Site à portée : %s" % str(sites))
	egal(_ordre(p, "fonder", {"armee": a, "site": "nouvamsterdam"}), "", "Fondation :")
	egal(Colonisation.etablissements(p.monde).size(), 1, "Un établissement :")

# Colons, explorateurs, découvertes (blocs 121 et 124), chantier X1.
func test_lever_des_colons_au_port() -> void:
	var p := Partie.new(3)
	var ordre := func(d): return Registre.appliquer(p.monde, Commande.creer("lever", "ia:esp", p.monde.tick, d))
	egal(ordre.call({"lieu": "veracruz", "type": "mousquet"}), Colonisation.TEXTES.refus_type, "Type refusé :")
	egal(ordre.call({"lieu": "madrid", "type": "colons"}), Colonisation.TEXTES.refus_port, "Pas un port :")
	var caisse := Economie.caisse(p.monde, "esp")
	egal(ordre.call({"lieu": "veracruz", "type": "colons"}), "", "Colons levés :")
	egal(Economie.caisse(p.monde, "esp"), caisse - 60.0, "60 or payés :")
	egal(ordre.call({"lieu": "veracruz", "type": "explorateurs"}), "", "Explorateurs levés :")
	var n := 0
	for id in Troupes.armees(p.monde):
		if Colonisation.sans_combat(p.monde, id) and Troupes.armee(p.monde, id).camp == "esp":
			n += 1
	egal(n, 2, "Deux troupes sans combat :")
	var ports := Colonisation.ports_de_levee(p.monde, "esp")
	verifier(ports.size() > 2 and ports[0].amerique, "Ports d'Amérique d'abord : %s" % str(ports.slice(0, 3)))

func test_colons_fondent_puis_rejoignent() -> void:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "hol", "Colons", "fortorange", {"colons": 1})
	var b := Troupes.creer_armee(p.monde, "hol", "Colons", "fortorange", {"colons": 1})
	p.pas()
	egal(_ordre(p, "rejoindre", {"armee": a}), Colonisation.TEXTES.refus_village, "Aucun village à rejoindre :")
	egal(_ordre(p, "fonder_colons", {"armee": a}), "", "Les colons fondent :")
	var ids := Colonisation.etablissements(p.monde).keys()
	egal(ids.size(), 1, "Un établissement :")
	var v := Colonisation.etablissement(p.monde, ids[0])
	egal(v.nom, "Fort Orange", "Fondé sur le site :")
	egal(v.pop, 350.0, "200 colons + 150 sur le site :")
	verifier(not Troupes.armees(p.monde).has(a), "Les colons sont devenus le village")
	egal(_ordre(p, "rejoindre", {"armee": b}), "", "Les seconds rejoignent :")
	egal(v.pop, 550.0, "Le village grossit :")
	egal(_ordre(p, "fonder_colons", {"armee": a}), "Armée inconnue", "Plus d'armée :")

func test_explorateurs_et_decouvertes() -> void:
	var pa := _partie()
	var p = pa[0]
	var e := Troupes.creer_armee(p.monde, "hol", "Explorateurs", "monemin", {"explorateurs": 1})
	p.pas()
	egal(_ordre(p, "explorer", {"armee": pa[1], "oui": true}), Colonisation.TEXTES.refus_explorateurs, "Une armée n'explore pas :")
	var Ex = p.monde.DOMAINES["exploration"]
	var avant: int = Ex.cases(p.monde, "hol").size()
	egal(_ordre(p, "explorer", {"armee": e, "oui": true}), "", "Exploration lancée :")
	verifier(Colonisation.explore(p.monde, e), "Ils explorent")
	p.jouer(Temps.PAS_PAR_JOUR * 60)
	verifier(Ex.cases(p.monde, "hol").size() > avant + 5, "Des terres découvertes : %d → %d" % [avant, Ex.cases(p.monde, "hol").size()])
	var dec := Colonisation.decouvertes(p.monde)
	verifier(dec.size() > 0, "Des découvertes nommées : %d" % dec.size())
	egal(_ordre(p, "explorer", {"armee": e, "oui": false}), "", "Arrêt :")
	verifier(not Colonisation.explore(p.monde, e), "Ils n'explorent plus")

func test_colons_surpris_disperses() -> void:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "hol", "Colons", "fortorange", {"colons": 1})
	Troupes.creer_armee(p.monde, "esp", "Tercio", "fortorange", {"piquiers": 1})
	Diplomatie.declarer(p.monde.etat.diplomatie, "esp", "hol", "essai")
	p.jouer(Temps.PAS_PAR_JOUR + 1)
	verifier(not Troupes.armees(p.monde).has(a), "Colons dispersés par l'ennemi")

# Mandats, abandon de chantier, dépôt et vision des forts, IA de colonisation (chantier X1).
func _village(p, camp := "hol") -> String:
	var a := Troupes.creer_armee(p.monde, camp, "Colons", "fortorange", {"colons": 1})
	p.pas()
	Colonisation.fonder_colons(p.monde, a)
	return Colonisation.etablissements(p.monde).keys()[0]

func test_mandats_du_gouverneur() -> void:
	var p := Partie.new(3)
	var id := _village(p)
	var v := Colonisation.etablissement(p.monde, id)
	egal(_ordre(p, "mandat", {"etablissement": id, "mode": "pillage"}), "Commande mal formée", "Mode inconnu :")
	egal(_ordre(p, "mandat", {"etablissement": id, "mode": "export"}), "", "Mandat donné :")
	egal(Colonisation.mandat(p.monde, id).mode, "export", "Mode noté :")
	var b := Colonisation.budget(p.monde, id)
	v.grain = float(b.plafond)
	var caisse := Economie.caisse(p.monde, "hol")
	Colonisation._mandats(p.monde)
	verifier(Colonisation.mandat(p.monde, id).ventes > 0, "Surplus vendus")
	verifier(Economie.caisse(p.monde, "hol") > caisse, "L'or rentre")
	egal(v.grain, float(b.plafond) - b.besoin, "Un mois de vivres vendu :")
	egal(_ordre(p, "mandat", {"etablissement": id, "mode": "secours"}), "", "Secours :")
	v.grain = 0.0
	Colonisation._mandats(p.monde)
	verifier(v.grain > 0.0 and Colonisation.mandat(p.monde, id).depenses > 0, "Vivres achetés : %s" % str(Colonisation.mandat(p.monde, id)))

func test_abandon_depot_et_vision_du_fort() -> void:
	var pa := _partie()
	var p = pa[0]
	var a: String = pa[1]
	egal(_ordre(p, "abandonner_chantier", {"armee": a}), Colonisation.TEXTES.refus_chantier, "Pas de chantier :")
	egal(_ordre(p, "batir_fort", {"armee": a}), "", "Chantier :")
	egal(_ordre(p, "abandonner_chantier", {"armee": a}), "", "Abandon :")
	verifier(Colonisation.chantier(p.monde, a).is_empty(), "Plus de chantier")
	var pos: Array = p.monde.DOMAINES["marche"].position(p.monde, a)
	var f := Colonisation._nouveau_fort(p.monde, "hol", pos[0] + 1.0, pos[1], "palissade", "")
	var Rv = p.monde.DOMAINES["ravitaillement"]
	Rv._fiche(p.monde, a)["vivres"] = 0.0
	var avant: float = Colonisation.forts(p.monde)[f].vivres
	Colonisation._depots(p.monde)
	verifier(Rv.vivres(p.monde, a) > 0.0, "L'armée se ravitaille au fort")
	verifier(Colonisation.forts(p.monde)[f].vivres < avant, "Le fort donne ses vivres")
	var Ex = p.monde.DOMAINES["exploration"]
	var vues: int = Ex.cases(p.monde, "hol").size()
	Colonisation._nouveau_fort(p.monde, "hol", pos[0], pos[1] + 120.0, "bastion", "")
	Colonisation._depots(p.monde)
	verifier(Ex.cases(p.monde, "hol").size() > vues, "Un fort isolé voit alentour")
	egal(Colonisation.fort_qui_controle(p.monde, pos[0], pos[1], "hol"), "", "Pas d'effet sur son camp :")
	egal(Colonisation.defense_fort(p.monde, pos[0], pos[1], "hol"), 1.5, "Défense près du fort :")

func test_ia_de_colonisation() -> void:
	var p := Partie.new(3)
	p.jouer(Temps.PAS_PAR_JOUR * 400)
	var levees := 0
	for id in Troupes.armees(p.monde):
		if Colonisation.sans_combat(p.monde, id):
			levees += 1
	var et := Colonisation.etablissements(p.monde)
	var camps := {}
	for id in et:
		camps[et[id].camp] = true
	verifier(levees + et.size() > 0, "L'ordinateur colonise : %d troupes, %d établissements %s" % [levees, et.size(), str(camps.keys())])
	verifier(camps.has("ang"), "Les Anglais fondent en Virginie : %s" % str(camps.keys()))

# Statut des possessions d'Amérique (blocs 173 et 174).
func test_statut_des_possessions() -> void:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.maitres["esp"] = "j1"
	var ordre := func(d): return Registre.appliquer(p.monde, Commande.creer("possession", "j1", p.monde.tick, d))
	var P = Colonisation.Possessions
	egal(ordre.call({"lieu": "madrid", "acte": "foire"}), P.TEXTES.refus_lieu, "Pas en Amérique :")
	egal(ordre.call({"lieu": "veracruz", "acte": "direct"}), P.TEXTES.refus_statut, "Déjà un gouverneur :")
	egal(ordre.call({"lieu": "veracruz", "acte": "amnistie"}), P.TEXTES.refus_amnistie, "Pas de soulèvement :")
	egal(P.part(p.monde, "veracruz"), 1.0, "Part ordinaire :")
	egal(ordre.call({"lieu": "veracruz", "acte": "compagnie"}), "", "Compagnie à privilège :")
	egal(P.part(p.monde, "veracruz"), 1.2, "Envois +20 % :")
	var f: Dictionary = p.monde.etat.colonisation.possessions["veracruz"]
	f.liberte = 84
	P.mois(p.monde)
	verifier(P.fiche(p.monde, "veracruz").rupture > 0, "Soulèvement à 85")
	egal(P.part(p.monde, "veracruz"), 0.0, "Les envois cessent :")
	egal(ordre.call({"lieu": "veracruz", "acte": "amnistie"}), "", "Amnistie :")
	var g := P.fiche(p.monde, "veracruz")
	egal([g.statut, g.liberte, g.rupture], ["assemblee", 40, 0], "Assemblée, contestation 40 :")
	egal(ordre.call({"lieu": "veracruz", "acte": "foire"}), "", "Foire franche :")
	egal(P.fiche(p.monde, "veracruz").liberte, 28, "Contestation −12 :")
	# soulèvement laissé à lui-même : sécession trois mois plus tard
	p.monde.etat.colonisation.possessions["veracruz"].liberte = 99
	p.monde.etat.colonisation.possessions["veracruz"].statut = "compagnie"
	p.jouer(Temps.PAS_PAR_JOUR * 30 * 5)
	verifier(P.fiche(p.monde, "veracruz").independante, "Sécession : %s" % str(P.fiche(p.monde, "veracruz")))
	egal(ordre.call({"lieu": "veracruz", "acte": "foire"}), P.TEXTES.refus_independante, "Plus d'acte :")
	# l'ordinateur ne gère pas ce statut
	egal(ordre.call({"lieu": "veracruz", "acte": "foire"}), P.TEXTES.refus_independante, "Toujours indépendante :")
	p.monde.DOMAINES["carte"].ceder(p.monde, "veracruz", "fra")
	egal(P.part(p.monde, "veracruz"), 1.0, "Ville prise : le nouveau maître repart à zéro :")
	var por: String = P.villes(p.monde, "por")[0].id
	verifier(not p.monde.etat.colonisation.possessions.has(por), "Couronne jouée seulement")

func test_sans_combat_ni_bataille() -> void:
	var p := Partie.new(3)
	var e := Troupes.creer_armee(p.monde, "fra", "Explorateurs", "paris", {"explorateurs": 1})
	var a := Troupes.creer_armee(p.monde, "hol", "Colons", "fortorange", {"colons": 1})
	var b := Troupes.creer_armee(p.monde, "esp", "Colons", "fortorange", {"colons": 1})
	Diplomatie.declarer(p.monde.etat.diplomatie, "esp", "hol", "essai")
	p.pas()
	egal(Registre.appliquer(p.monde, Commande.creer("explorer", "ia:fra", p.monde.tick, {"armee": e, "oui": true})),
		"Rejoignez les terres américaines", "Pas d'exploration en Europe :")
	p.jouer(Temps.PAS_PAR_JOUR * 2)
	verifier(Troupes.armees(p.monde).has(a) and Troupes.armees(p.monde).has(b), "Deux troupes sans combat s'ignorent")
	verifier(p.monde.etat.bataille.en_cours.is_empty(), "Aucune bataille")
