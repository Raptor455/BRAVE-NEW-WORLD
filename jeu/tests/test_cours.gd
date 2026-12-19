extends "res://tests/cas.gd"

# Cours d'Europe : traités, embargo, ligues, ambassade, propositions de
# l'ordinateur et appels d'un allié. Règles comparées au bloc 171 (cours.json),
# puis jouées dans une partie où la France est tenue par un joueur.

const D = preload("res://simulation/diplomatie.gd")
const K = preload("res://simulation/diplomatie_cours.gd")
const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

var _ref := {}

func _cas(regle: String) -> Array:
	if _ref.is_empty():
		_ref = JSON.parse_string(FileAccess.get_file_as_string("res://tests/references/cours.json"))
	return _ref.regles[regle].cas

# Nombres de JSON (réels) ramenés aux entiers attendus par la règle.
func _clauses(c):
	return null if c == null else K.clauses(c)

func test_clauses() -> void:
	for c in _cas("clauses"):
		egal(var_to_str(K.clauses(c.entree)), var_to_str(_clauses(c.attendu)), c.nom)

func test_impossible() -> void:
	for c in _cas("impossible"):
		var x: Dictionary = c.entree.duplicate(true)
		x.c = _clauses(x.c)
		egal(K.impossible(x), c.attendu, c.nom)

func test_evaluer() -> void:
	for c in _cas("evaluer"):
		var x: Dictionary = c.entree.duplicate(true)
		x.c = _clauses(x.c)
		var r := K.evaluer(x)
		egal(r.get("erreur", ""), c.attendu.get("erreur", ""), c.nom + " erreur")
		egal(r.get("raisons", []).map(func(y): return [y[0], float(y[1])]), c.attendu.get("raisons", []), c.nom + " raisons")
		if c.attendu.has("score"):
			egal(float(r.score), c.attendu.score, c.nom + " score")
			egal(r.ok, c.attendu.ok, c.nom + " accord")
			egal(float(r.plus), c.attendu.plus, c.nom + " don qui ferait accepter")

func test_dette() -> void:
	for c in _cas("dette"):
		egal(float(K.dette({"pret": int(c.entree.pret)})), c.attendu, c.nom)

# ---------- partie : la France jouée ----------

func _partie():
	var p = Partie.new(5)
	p.jouer(1)
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	return p

func _ordre(p, type: String, donnees: Dictionary, joueur := "j1") -> String:
	var r: String = p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.jouer(1)
	return str(p.journal[-1].refus)

func _or(p, s: String) -> float:
	return p.monde.etat.economie.tresors[s]

# Fait avancer la partie au jour voulu (mois franchis un à un).
func _jusqu_a(p, jour: int) -> void:
	while p.monde.etat.diplomatie.jour < jour:
		p.monde.etat.temps.jour = minf(jour, p.monde.etat.diplomatie.jour + 30) - 0.01
		p.jouer(2)

func test_traite_signe_avec_l_ordinateur() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	var c := K.base()
	c.don = 100
	var avant := _or(p, "fra")
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "hol", "clauses": c}), "")
	egal(e.reponses.fra, "", "Les Provinces-Unies signent")
	verifier(K.traite(e, "fra", "hol") != null, "Traité en vigueur")
	egal(_or(p, "fra"), avant - 100, "Don versé")
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "hol", "clauses": c}), "")
	egal(e.reponses.fra, "Un engagement court déjà entre ces couronnes.", "Un traité à la fois")
	egal(_ordre(p, "declarer_guerre", {"par": "fra", "contre": "hol"}), "")
	verifier(K.traite(e, "fra", "hol") == null, "La guerre rompt le traité")
	egal(K.souvenirs(e, "hol", "fra")[0].nom, "Déclaration de guerre", "La cour s'en souvient")

func test_neutralite_et_denonciation() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	var c := K.base()
	c.neutre = true
	c.don = 300
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "ang", "clauses": c}), "")
	egal(e.reponses.fra, "", "L'Angleterre accepte la neutralité payée")
	egal(_ordre(p, "declarer_guerre", {"par": "fra", "contre": "ang"}), D.T.NEUTRALITE, "Neutralité : pas de guerre")
	egal(_ordre(p, "denoncer_traite", {"par": "fra", "avec": "ang"}), "")
	verifier(K.traite(e, "fra", "ang") == null, "Traité dénoncé")
	egal(K.souvenirs(e, "ang", "fra")[0].op, -30.0, "Rancune de la cour")
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "ang", "clauses": K.base()}), "")
	egal(e.reponses.fra, "La cour ne vous recevra pas encore.", "Audience dans 90 jours")

func test_pret_rembourse_chaque_mois() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	p.monde.etat.economie.tresors.hol = 2000.0
	var c := K.base()
	c.pret = 300
	c.emprunt = true
	e.cours.memoire["hol>fra"] = [{"nom": "essai", "op": 30, "foi": 30, "jour": 0, "duree": 9999}]
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "hol", "clauses": c}), "")
	var t = K.traite(e, "fra", "hol")
	if t == null:
		verifier(false, "Emprunt accordé : " + str(e.reponses.fra))
		return
	egal(t.reste, 330, "Dette avec intérêt")
	_jusqu_a(p, 60)
	egal(K.traite(e, "fra", "hol").reste, 330 - 2 * 28, "Une mensualité par clôture (jours 30 et 60)")

func test_embargo() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	egal(_ordre(p, "embargo", {"par": "fra", "contre": "ang"}), "")
	verifier(K.ferme(e, "ang", "fra"), "Échanges fermés")
	egal(_ordre(p, "proposer_traite", {"par": "fra", "a": "ang", "clauses": K.base()}), "")
	egal(e.reponses.fra, "Un embargo est encore en vigueur.", "Pas de traité sous embargo")
	egal(_ordre(p, "embargo", {"par": "fra", "contre": "ang", "lever": true}), "")
	verifier(not K.ferme(e, "ang", "fra"), "Embargo levé")

func test_ambassade() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	var avant := _or(p, "fra")
	egal(_ordre(p, "ambassade", {"par": "fra", "a": "sue"}), "")
	egal(_ordre(p, "ambassade", {"par": "fra", "a": "sue"}), "Une ambassade est déjà en route.")
	_jusqu_a(p, 95)
	verifier(not e.cours.ambassades.has("fra>sue"), "Ambassade revenue après trois clôtures")
	var s := K.souvenirs(e, "sue", "fra")
	egal(s[0].nom if not s.is_empty() else "", "Ambassade reçue", "La cour s'en souvient")

func test_ligue_defensive() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	egal(_ordre(p, "ligue", {"par": "fra", "contre": "hol"}), "")
	egal(e.reponses.fra, "Ligue impossible avec cette cour (alliance, trêve, guerre ou neutralité).", "Pas contre un allié")
	egal(_ordre(p, "ligue", {"par": "fra", "contre": "esp"}), "")
	if e.reponses.fra == "":
		verifier(K.ligue_contre(e, "esp").has("fra"), "Membre de la ligue")
	else:
		egal(e.reponses.fra, "Adhésion refusée. Il faut une menace de 45.", "Menace insuffisante")

func test_appel_d_un_allie() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	D.declarer(e, "esp", "hol", "essai")
	var l := K.propositions_pour(e, "fra")
	egal(l.size(), 1, "Les Provinces-Unies appellent la France")
	if l.is_empty():
		return
	egal([l[0].k, l[0].vs], ["appel", "esp"], "Appel contre l'Espagne")
	egal(_ordre(p, "repondre_proposition", {"par": "fra", "id": l[0].id, "oui": false}), "")
	egal(D.relation(e, "fra", "hol"), "paix", "Refuser rompt l'alliance")
	egal(e.reputation.fra, D.REPUTATION - 5, "Réputation −5")
	verifier(K.souvenirs(e, "hol", "fra").any(func(x): return x.nom == "Secours refusé"), "Souvenir amer")

func test_appel_honore() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	D.declarer(e, "esp", "hol", "essai")
	var l := K.propositions_pour(e, "fra")
	egal(_ordre(p, "repondre_proposition", {"par": "fra", "id": l[0].id, "oui": true}), "")
	verifier(D.en_guerre(e, "fra", "esp"), "La France entre en guerre")
	egal(e.guerres[D.cle("fra", "esp")].liee, D.cle("esp", "hol"), "Guerre liée à celle de l'allié")

func test_l_ordinateur_propose_la_paix() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	D.declarer(e, "fra", "dan", "essai", false)
	_jusqu_a(p, 200)
	var l := K.propositions_pour(e, "fra").filter(func(x): return x.k == "paix")
	egal(l.size(), 1, "Le Danemark, plus faible, propose la paix")
	if l.is_empty():
		return
	egal(_ordre(p, "repondre_proposition", {"par": "fra", "id": l[0].id, "oui": true}), "")
	verifier(not D.en_guerre(e, "fra", "dan"), "Paix acceptée")
	verifier(D.treve(e, "fra", "dan") > 0, "Trêve")

func test_paix_proposee_a_un_joueur_avec_ville() -> void:
	var p = _partie()
	var e: Dictionary = p.monde.etat.diplomatie
	e.maitres["esp"] = "j2"
	D.declarer(e, "fra", "esp", "essai", false)
	var prise := ""
	for id in p.monde.DOMAINES.carte.lieux_de(p.monde, "esp"):
		if p.monde.DOMAINES.carte.lieu(id).get("lon", 0.0) < 6.0 and p.monde.DOMAINES.carte.lieu(id).get("lat", 0.0) > 49.0:
			prise = id
			break
	if prise == "":
		verifier(false, "Une ville espagnole des Pays-Bas")
		return
	p.monde.DOMAINES.carte.ceder(p.monde, prise, "fra")
	verifier(D.villes_en_jeu(p.monde, "fra", "esp").any(func(v): return v.id == prise), "Ville prise en jeu dans la paix")
	egal(_ordre(p, "proposer_paix", {"par": "fra", "contre": "esp", "or": 0, "villes": {prise: "fra"}}), "")
	var l := K.propositions_pour(e, "esp")
	egal(l.size(), 1, "L'Espagne jouée reçoit la proposition")
	egal(_ordre(p, "repondre_proposition", {"par": "esp", "id": l[0].id, "oui": true}, "j2"), "")
	verifier(not D.en_guerre(e, "fra", "esp"), "Paix signée")
	egal(p.monde.DOMAINES.carte.proprietaire(p.monde, prise), "fra", "La ville reste française")

func test_reprise_avec_traites() -> void:
	var p = _partie()
	var c := K.base()
	c.aide = 5
	_ordre(p, "proposer_traite", {"par": "fra", "a": "ang", "clauses": c})
	_ordre(p, "ambassade", {"par": "fra", "a": "sue"})
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Reprise")
	var q = r.partie
	p.jouer(200)
	q.jouer(200)
	egal(q.monde.vers_dict(), p.monde.vers_dict(), "Même état après reprise")
