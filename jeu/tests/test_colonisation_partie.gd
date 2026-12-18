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
	egal(p.monde.etat.colonisation, {"etablissements": {}, "forts": {}, "chantiers": {}, "avis": []}, "État de départ :")
	# sauvegarde d'avant le branchement : les clés manquantes sont complétées
	p.monde.etat.colonisation = {"etablissements": {}, "forts": {}}
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Ancienne sauvegarde relue : %s" % r.get("refus", ""))
	if r.has("partie"):
		egal(r.partie.monde.etat.colonisation.keys().size(), 4, "Clés complétées :")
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
