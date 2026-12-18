extends "res://tests/cas.gd"

# Nations amérindiennes branchées dans la partie (temps 2) : état de 1607 tiré de
# nations.json, pas mensuel (pression, guérilla, raids, épidémies), ordres d'une
# compagnie (émissaire, rencontre, traité), reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Nations = preload("res://simulation/nations.gd")
const R = preload("res://simulation/nations_regles.gd")
const Temps = preload("res://simulation/temps.gd")

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "j1") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _mois(p: Partie, n: int) -> void:
	for k in n:
		p.pas()
		while not Temps.nouveau_mois(p.monde):
			p.pas()

func test_depart_1607() -> void:
	var p := Partie.new(1)
	var e: Dictionary = p.monde.etat.nations
	egal(e.pop.size(), 33, "Nations :")
	egal(e.pop.hur, 25000, "Wendats :")
	egal(Nations.attitude(p.monde, "iro", "fra"), -30.0, "Iroquois envers la France :")
	egal(Nations.reputation(p.monde, "fra"), 50.0, "Réputation de départ :")
	verifier(e.guerres.any(func(w): return [w.a, w.b].has("hur") and [w.a, w.b].has("iro")), "Wendats et Iroquois en guerre")
	egal(Nations.pression(p.monde, "pow", "ang"), 0, "Jamestown, déjà là en 1607, ne presse pas")
	var l: Dictionary = preload("res://simulation/carte.gd").lieu("ossossane")
	egal(Nations.nation_en(l.x, l.y), "hur", "Ossossané est en terre wendat :")
	var q = Nations.nation_pour_colonie(p.monde, "fra", 0.0, 0.0)
	egal(q, null, "Hors de toute terre :")

func test_rencontre_et_traite() -> void:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "ossossane"}), "", "Création :")
	var id: String = p.monde.etat.compagnie.compagnies.keys()[0]
	verifier(_ordre(p, "nations_traite", {"nation": "hur", "clause": "commerce"}).contains("refus"), "Inconnus : refus")
	egal(_ordre(p, "nations_visite", {"nation": "iro", "mode": "rencontre"}), Nations.TEXTES.trop_loin, "Rencontre loin :")
	egal(_ordre(p, "nations_visite", {"nation": "hur", "mode": "rencontre"}), "", "Rencontre :")
	egal(Nations.attitude(p.monde, "hur", id), 8.0, "Attitude après la rencontre :")
	egal(_ordre(p, "nations_visite", {"nation": "hur", "mode": "emissaire"}), Nations.TEXTES.trop_tot, "Deux visites :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "alliance"}), Nations.TEXTES.sans_commerce, "Alliance :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "commerce"}), "", "Commerce :")
	verifier(Nations.traite(p.monde, "hur", id, "commerce"), "Traité noté")
	egal(Nations.traite_de(p.monde, "hur", id), 1.5, "Traite avec traité :")
	egal(_ordre(p, "nations_traite", {"nation": "atlantes", "clause": "commerce"}), Nations.TEXTES.inconnue, "Inconnue :")

# Colons anglais sur les terres des Powhatans sans accord : guérilla, puis guerre.
func test_guerilla_puis_guerre() -> void:
	var p := Partie.new(7)
	var e: Dictionary = p.monde.etat.nations
	e.base["pow|ang"] = -3
	e.attitude.pow["ang"] = -30.0
	egal(Nations.palier(p.monde, "pow", "ang"), 2, "Palier de départ :")
	# Environ 4 % par mois en guérilla (Powhatans prudents) : on attend la guerre, huit ans au plus.
	_mois(p, 24)
	for i in 72:
		if Nations.en_guerre_contre(p.monde, "pow", "ang"):
			break
		_mois(p, 1)
	verifier(Nations.attitude(p.monde, "pow", "ang") < -30.0, "La pression fâche les Powhatans")
	var raids: Array = e.avis.filter(func(n): return n.camp == "ang" and n.texte.begins_with("Raid sur Jamestown"))
	verifier(not raids.is_empty(), "Raids de guérilla sur Jamestown")
	verifier(raids.any(func(n): return not n.texte.ends_with(": 0 or perdus.")), "Les raids ont pris de l'or aux Anglais")
	verifier(Nations.en_guerre_contre(p.monde, "pow", "ang"), "La guérilla a tourné à la guerre ouverte")

# Ligne de frontière franchie : la nation lésée et les autres se fâchent, la parole
# ne vaut plus ; un traité mené à son terme fait monter la réputation.
func test_traites_rompus_ou_echus() -> void:
	var p := Partie.new(2)
	var e: Dictionary = p.monde.etat.nations
	p.monde.etat.diplomatie.maitres["ang"] = "j9"   # l'ordinateur anglais ne vient pas réparer
	e.traites["pow|ang"] = {"frontiere": {"fin": 99999, "fb": -1}}
	e.traites["hur|fra"] = {"commerce": {"fin": 1, "fb": 0}}
	var avant := Nations.attitude(p.monde, "pow", "ang")
	_mois(p, 1)
	egal(e.traites.has("pow|ang"), false, "Frontière rompue :")
	verifier(Nations.attitude(p.monde, "pow", "ang") <= avant - 20.0, "Les Powhatans se fâchent")
	egal(Nations.reputation(p.monde, "ang"), 41.0, "Réputation anglaise :")
	egal(Nations.attitude(p.monde, "hur", "ang"), -6.0, "Les autres nations l'apprennent :")
	egal(e.traites.has("hur|fra"), false, "Commerce échu :")
	egal(Nations.reputation(p.monde, "fra"), 52.0, "Réputation française :")

func test_un_an_et_reprise() -> void:
	var p := Partie.new(11)
	_mois(p, 12)
	var e: Dictionary = p.monde.etat.nations
	var total := 0
	for f in e.pop:
		total += int(e.pop[f])
		verifier(int(e.pop[f]) <= int(e.pop0[f]), "Pas de croissance chez " + f)
		verifier(int(e.pop[f]) >= R.POPULATION_PLANCHER or int(e.pop0[f]) < R.POPULATION_PLANCHER, "Plancher chez " + f)
	verifier(total > 0, "Des habitants")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r.partie
	_mois(p, 2)
	_mois(q, 2)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même suite après reprise :")

# Mode pays : la couronne du joueur donne les ordres aux nations (bloc 141) :
# cadeaux chaque printemps, cession de terres, monopole de la traite, alliance
# militaire avec ses partis de guerriers.
func test_ordres_d_une_couronne() -> void:
	var p := Partie.new(5)
	egal(_ordre(p, "prendre_couronne", {"puissance": "fra"}), "", "Prendre la France :")
	var e: Dictionary = p.monde.etat.nations
	e.attitude.hur["fra"] = 45.0
	egal(_ordre(p, "nations_visite", {"nation": "hur", "mode": "emissaire"}), "", "Émissaire de la couronne :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "cadeaux", "or": 45}), Nations.TEXTES.cadeaux, "Montant :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "cadeaux", "or": 60}), "", "Cadeaux :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "monopole"}), Nations.TEXTES.sans_commerce_m, "Monopole sans commerce :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "commerce"}), "", "Commerce :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "monopole"}), "", "Monopole :")
	egal(Nations.monopole(p.monde, "hur"), "fra", "Monopole tenu :")
	egal(Nations.traite_de(p.monde, "hur", "hol"), 0.0, "Les Hollandais n'achètent plus aux Wendats :")
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "cession"}), "", "Cession :")
	verifier(e.cessions.has("hur|fra"), "Terres cédées")
	egal(Nations.pression(p.monde, "hur", "fra"), 0, "Plus de pression après la cession")
	var avant := Nations.Troupes.armees(p.monde).size()
	egal(_ordre(p, "nations_traite", {"nation": "hur", "clause": "alliance"}), "", "Alliance :")
	var nouvelles := []
	for id in Nations.Troupes.armees(p.monde):
		var a: Dictionary = Nations.Troupes.armee(p.monde, id)
		if a.camp == "fra" and a.lieu == "ossossane":
			nouvelles.append(id)
	egal(Nations.Troupes.armees(p.monde).size(), avant + 1, "Une armée de guerriers :")
	egal(nouvelles.size(), 1, "À Ossossané, pour la France :")
	# Avril : les cadeaux sont remis (ou la parole rompue faute d'or).
	var or_avant := Nations.Economie.caisse(p.monde, "fra")
	while Nations.Temps.calendrier(Nations.Temps.jour(p.monde)).mois != Nations.AVRIL:
		_mois(p, 1)
	verifier(e.avis.any(func(n): return n.camp == "fra" and n.texte.begins_with("Cadeaux du printemps")), "Cadeaux remis en avril")
	verifier(Nations.traite(p.monde, "hur", "fra", "cadeaux"), "La clause court toujours")
	verifier(or_avant > 0.0, "Trésor de départ")

# Sans or au printemps, la clause des cadeaux est rompue.
func test_cadeaux_impayes() -> void:
	var p := Partie.new(6)
	egal(_ordre(p, "prendre_couronne", {"puissance": "ang"}), "", "Prendre l'Angleterre :")
	egal(_ordre(p, "nations_traite", {"nation": "pow", "clause": "cadeaux", "or": 150}), "", "Cadeaux :")
	var rep := Nations.reputation(p.monde, "ang")
	p.monde.etat.nations.traites["pow|ang"].cadeaux.or = 10000000   # plus que tout le trésor
	while Nations.Temps.calendrier(Nations.Temps.jour(p.monde)).mois != Nations.AVRIL:
		_mois(p, 1)
	verifier(not Nations.traite(p.monde, "pow", "ang", "cadeaux"), "Clause rompue")
	verifier(Nations.reputation(p.monde, "ang") < rep, "La parole ne vaut plus")

# L'ordinateur traite avec ses voisines : en un an, au moins une couronne de
# l'ordinateur a signé avec une nation.
func test_ia_des_couronnes() -> void:
	var p := Partie.new(8)
	_mois(p, 12)
	var signes := 0
	for cle in p.monde.etat.nations.traites:
		if cle.get_slice("|", 1) in Nations.Diplomatie.COURONNES:
			signes += 1
	verifier(signes > 0, "Traités signés par l'ordinateur : %d" % signes)
