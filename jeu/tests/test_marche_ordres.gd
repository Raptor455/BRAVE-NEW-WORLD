extends "res://tests/cas.gd"

# Camp fortifié, ordres de marche (avant-garde, nuit), embuscade et refus de la
# bataille (simulation/marche_ordres.gd), joués dans une partie.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Carte = preload("res://simulation/carte.gd")

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _essai(p: Partie, lieu := "paris", camp := "fra") -> String:
	var id := Troupes.creer_armee(p.monde, camp, "Essai", lieu, {"piquiers": 1})
	p.pas()
	return id

func _distance(p: Partie, id: String, l: String) -> float:
	var q := Marche.position(p.monde, id)
	var f := Carte.lieu(l)
	return Vector2(q[0] - float(f.x), q[1] - float(f.y)).length()

# Jusqu'au prochain relevé quotidien compris.
func _jusqu_au_jour(p: Partie) -> void:
	var j := floorf(float(p.monde.etat.temps.jour))
	while floorf(float(p.monde.etat.temps.jour)) == j:
		p.pas()

func test_camp_refuse_en_ville_amie_et_en_marche() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "camper", "ia:fra", {"armee": id}), Ordres.TEXTES.camp_halte, "À Paris :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	egal(_ordre(p, "camper", "ia:fra", {"armee": id}), Ordres.TEXTES.en_marche, "En marche :")
	egal(_ordre(p, "camper", "ia:fra", {}), Marche.TEXTES.mal_formee, "Sans armée :")

func test_un_jour_de_travaux_puis_repos_de_15() -> void:
	var p := Partie.new(1)
	var id := _essai(p)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Ordre :")
	p.jouer(64 * 3)
	egal(_ordre(p, "halte", "ia:fra", {"armee": id}), "", "Halte :")
	Marche.armee(p.monde, id).fatigue = 50.0
	egal(_ordre(p, "camper", "ia:fra", {"armee": id}), "", "Camp :")
	egal(Ordres.camp(p.monde, id), "travaux", "Travaux :")
	egal(_ordre(p, "camper", "ia:fra", {"armee": id}), Ordres.TEXTES.camp_deja, "Deux fois :")
	_jusqu_au_jour(p)
	egal(Ordres.camp(p.monde, id), "travaux", "Encore en travaux le lendemain :")
	egal(Marche.fatigue(p.monde, id), 44.0, "Repos de 6 pendant les travaux :")
	_jusqu_au_jour(p)
	egal(Ordres.camp(p.monde, id), "pret", "Camp prêt :")
	egal(Marche.fatigue(p.monde, id), 29.0, "Repos de 15 au camp :")
	egal(Ordres.defense(p.monde, id), Ordres.CAMP_DEFENSE, "Défense du camp :")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(Ordres.camp(r.partie.monde, id), "pret", "Camp gardé par la sauvegarde :")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "amiens"}), "", "Départ :")
	egal(Ordres.camp(p.monde, id), "", "Le départ lève le camp :")

func test_avant_garde_et_nuit() -> void:
	var p := Partie.new(1)
	var col := _essai(p)
	var ag := _essai(p)
	var nuit := _essai(p)
	egal(_ordre(p, "ordre_de_marche", "ia:fra", {"armee": ag, "ordre": "ag"}), "", "Avant-garde :")
	egal(_ordre(p, "ordre_de_marche", "ia:fra", {"armee": nuit, "ordre": "nuit"}), "", "Nuit :")
	egal(_ordre(p, "ordre_de_marche", "ia:fra", {"armee": nuit, "ordre": "vite"}), Ordres.TEXTES.ordre_inconnu, "Ordre inconnu :")
	for id in [col, ag, nuit]:
		p.soumettre(Commande.creer("marcher", "ia:fra", p.monde.tick, {"armee": id, "vers": "amiens"}))
	p.pas()
	Marche.armee(p.monde, col).fatigue = 0.0
	Marche.armee(p.monde, ag).fatigue = 0.0
	Marche.armee(p.monde, nuit).fatigue = 0.0
	_jusqu_au_jour(p)
	_jusqu_au_jour(p)
	var d := [_distance(p, col, "paris"), _distance(p, ag, "paris"), _distance(p, nuit, "paris")]
	verifier(d[1] < d[0] and d[0] < d[2], "Avant-garde plus lente, nuit plus rapide (%s)" % str(d))
	egal(Marche.fatigue(p.monde, ag), 8.0, "Deux jours avec avant-garde :")
	egal(Marche.fatigue(p.monde, nuit), 18.0, "Deux nuits de marche (+5 par jour) :")
	egal(Ordres.ordre(p.monde, nuit), "nuit", "L'ordre reste :")

func test_embuscade_en_terrain_couvert_seulement() -> void:
	verifier(not Ordres.couvert(float(Carte.lieu("amiens").x), float(Carte.lieu("amiens").y)), "Amiens en plaine")
	verifier(Ordres.couvert(float(Carte.lieu("cuzco").x), float(Carte.lieu("cuzco").y)), "Cuzco dans les Andes")
	var p := Partie.new(1)
	var plaine := _essai(p, "amiens")
	egal(_ordre(p, "embuscade", "ia:fra", {"armee": plaine, "oui": true}), Ordres.TEXTES.couvert, "En plaine :")
	egal(_ordre(p, "embuscade", "ia:fra", {"armee": plaine, "oui": false}), "", "Lever une embuscade est toujours permis :")
	var andes := _essai(p, "cuzco", "esp")
	egal(_ordre(p, "refuser_bataille", "ia:esp", {"armee": andes, "oui": true}), "", "Refus :")
	egal(_ordre(p, "embuscade", "ia:esp", {"armee": andes, "oui": true}), "", "Embuscade :")
	verifier(Ordres.embuscade(p.monde, andes) and not Ordres.refuse(p.monde, andes), "L'embuscade remplace le refus")
	egal(_ordre(p, "marcher", "ia:esp", {"armee": andes, "vers": Carte.voisins("cuzco")[0]}), "", "Départ :")
	verifier(not Ordres.embuscade(p.monde, andes), "Le départ lève l'embuscade")

func test_surprise() -> void:
	var p := Partie.new(1)
	var a := _essai(p, "paris")
	var d := _essai(p, "amiens", "esp")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": a, "vers": "amiens"}), "", "Ordre :")
	egal(Ordres.surprise(p.monde, [a], [d]), 1.0, "Rencontre ordinaire :")
	Marche.armee(p.monde, d).embuscade = true
	egal(Ordres.surprise(p.monde, [a], [d]), 1.0 / 1.35, "Colonne prise en embuscade :")
	Marche.armee(p.monde, a).ordre = "ag"
	egal(Ordres.surprise(p.monde, [a], [d]), 1.0 / 1.1, "Avec avant-garde :")
	Marche.armee(p.monde, a).ordre = "nuit"
	egal(Ordres.surprise(p.monde, [a], [d]), 1.0 / 1.5, "De nuit :")
	Marche.armee(p.monde, d).embuscade = false
	egal(Ordres.surprise(p.monde, [a], [d]), 1.12, "Attaque de nuit :")

func test_se_derober() -> void:
	var p := Partie.new(1)
	var a := _essai(p, "paris")
	var d := _essai(p, "amiens", "esp")
	var cav := func(_ids: Array) -> float: return 0.0
	egal(Ordres.chance_de_derobade(p.monde, [a], [d], cav), 0.0, "Sans refus :")
	egal(_ordre(p, "refuser_bataille", "ia:esp", {"armee": d, "oui": true}), "", "Refus :")
	egal(Ordres.chance_de_derobade(p.monde, [a], [d], cav), 0.65, "Chance de base :")
	Marche.armee(p.monde, d).fatigue = 70.0
	egal(Ordres.chance_de_derobade(p.monde, [a], [d], cav), 0.4, "Épuisée :")
	Marche.armee(p.monde, d).fatigue = 0.0
	var f := Carte.lieu("paris")
	Ordres.se_derober(p.monde, d, [float(f.x), float(f.y)], true)
	egal(Marche.fatigue(p.monde, d), 20.0, "Fatigue de la dérobade :")
	verifier(Marche.en_marche(p.monde, d), "Elle recule")
	verifier(not Ordres.refuse(p.monde, d), "Le refus est consommé")

func test_l_ordinateur_campe_hors_de_ses_terres() -> void:
	var p := Partie.new(1)
	var id := _essai(p, "amiens", "esp")
	_jusqu_au_jour(p)
	egal(Ordres.camp(p.monde, id), "travaux", "Espagnols arrêtés en France :")
	var chez_soi := _essai(p, "paris")
	_jusqu_au_jour(p)
	egal(Ordres.camp(p.monde, chez_soi), "", "Pas de camp dans ses villes :")

# ---- Lus par la bataille ----

const Bataille = preload("res://simulation/bataille.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _guerre(p: Partie) -> void:
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"

func _moral(inst: Dictionary, camp: int) -> float:
	var m := 0.0
	var n := 0
	for c in inst.b.carres:
		if int(c.camp) == camp:
			m += float(c.moral)
			n += 1
	return m / maxf(1, n)

func test_surprise_et_camp_dans_la_bataille() -> void:
	var p := Partie.new(1)
	var a := _essai(p, "paris")
	var d := _essai(p, "amiens", "esp")
	var juste := Bataille.ouvrir(p.monde, [[a], [d]])
	var surpris := Bataille.ouvrir(p.monde, [[a], [d]], ["attaquer", "attaquer"], {}, 1.0 / 1.35)
	var r0 := _moral(juste, 0) / _moral(juste, 1)
	var r1 := _moral(surpris, 0) / _moral(surpris, 1)
	verifier(absf(r1 / r0 - 1.0 / 1.35) < 1e-3, "Moral de départ : rapport %.3f au lieu de 1/1,35" % (r1 / r0))
	verifier(absf(float(surpris.b.carres[0].mod.a) / float(juste.b.carres[0].mod.a) - sqrt(1.0 / 1.35)) < 2e-3, "Attaque de l'attaquant surpris ×√(1/1,35)")
	egal(Bataille.modificateurs(p.monde, d, 1).d, 1.0, "Sans camp :")
	Marche.armee(p.monde, d).camp = "pret"
	egal(Bataille.modificateurs(p.monde, d, 1).d, 1.15, "Camp fortifié en défense :")
	egal(Bataille.modificateurs(p.monde, d, 0).d, 1.0, "Pas en attaque :")

func test_derobade_ou_bataille() -> void:
	for graine in [1, 2, 3, 4, 5, 6]:
		var p := Partie.new(graine)
		_guerre(p)
		var d := _essai(p, "amiens", "esp")
		var a := _essai(p, "paris")
		Marche.armee(p.monde, d).refus = true
		p.soumettre(Commande.creer("marcher", "ia:fra", p.monde.tick, {"armee": a, "vers": "amiens"}))
		var n := 0
		while n < 64 * 30 and Bataille.en_cours(p.monde).is_empty() and Marche.fatigue(p.monde, d) < 8.0:
			p.pas()
			n += 1
		verifier(not Ordres.refuse(p.monde, d), "Graine %d : le refus est consommé" % graine)
		if Bataille.en_cours(p.monde).is_empty():
			verifier(Marche.fatigue(p.monde, d) >= 20.0 and Marche.en_marche(p.monde, d), "Graine %d : dérobée, elle recule" % graine)
			verifier(not Bataille.libre(p.monde, d), "Graine %d : répit après la dérobade" % graine)
		else:
			verifier(Marche.fatigue(p.monde, d) >= 8.0, "Graine %d : rattrapée (fatigue +8)" % graine)

func test_la_bataille_decouvre_l_embuscade() -> void:
	var p := Partie.new(1)
	_guerre(p)
	var a := _essai(p, "paris")
	var d := _essai(p, "amiens", "esp")
	Marche.armee(p.monde, d).embuscade = true
	var inst := Bataille.ouvrir(p.monde, [[a], [d]])
	Bataille.suites(p.monde, inst, Bataille.restes(inst), 1, "")
	verifier(not Ordres.embuscade(p.monde, d), "Embuscade levée après la bataille")

# ---- Éclaireurs ----

func test_eclaireurs_reperent_l_ennemi() -> void:
	var p := Partie.new(1)
	_guerre(p)
	var a := _essai(p, "amiens")
	# une armée espagnole à 45-125 km dans chaque direction n'échappe pas aux quatre patrouilles
	var proches := []
	for l in ["abbeville", "peronne", "beauvais", "doullens"]:
		proches.append(_essai(p, l, "esp"))
	var avis_avant: int = p.monde.etat.troupes.get("avis", []).size()
	egal(_ordre(p, "eclaireurs", "ia:fra", {"armee": a}), "", "Départ :")
	verifier(not Ordres.reperes(p.monde, a).is_empty(), "Points reconnus")
	verifier(p.monde.etat.troupes.get("avis", []).size() > avis_avant, "Dépêches des éclaireurs")
	egal(_ordre(p, "eclaireurs", "ia:fra", {"armee": a}), Ordres.TEXTES.eclaireurs_delai % 12, "Douze jours d'attente :")
	p.jouer(64 * 9)
	egal(Ordres.reperes(p.monde, a), [], "Les points ne sont plus vus après huit jours :")

func test_surveiller_les_environs() -> void:
	var p := Partie.new(1)
	var a := _essai(p, "amiens")
	egal(_ordre(p, "surveiller", "ia:fra", {"armee": a, "oui": true}), "", "Mission :")
	p.jouer(64 * 2)
	verifier(Ordres.eclaireurs_prets(p.monde, a) > 0.0, "Les éclaireurs sont partis d'eux-mêmes")
	var premier := Ordres.eclaireurs_prets(p.monde, a)
	p.jouer(64 * 13)
	verifier(Ordres.eclaireurs_prets(p.monde, a) > premier, "Et repartent une fois prêts")
