extends "res://tests/cas.gd"

# Troupes branchées dans la partie : armées de 1607, levée en ville, moral du jour,
# pertes, ordres refusés, reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var c := Commande.creer(type, joueur, p.monde.tick, donnees)
	var r := p.soumettre(c)
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_armees_de_1607() -> void:
	var p := Partie.new(1)
	var campagne := 0
	var places := 0
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["place"]:
			places += 1
		else:
			campagne += 1
	egal(campagne, 24, "Armées de campagne :")
	egal(places, 0, "Pas encore de garnisons (elles viendront avec les sièges) :")
	var spinola := Troupes.armee(p.monde, _armee_de(p, "Ambrogio Spinola"))
	egal(spinola["regiments"].size(), 16, "Spinola :")
	egal(spinola["moral"], 78.0, "Moral de Spinola :")
	egal(spinola["lieu"], "bruxelles", "Spinola :")
	var sully := _armee_de(p, "Sully")
	var types := {}
	for u in Troupes.armee(p.monde, sully)["regiments"]:
		types[u["type"]] = types.get(u["type"], 0) + 1
	egal(types, Troupes.Regles.composition("fra", 8), "Armée de Sully, selon l'armée type de la France :")
	var champlain := Troupes.armee(p.monde, _armee_de(p, "Champlain"))
	egal(champlain["regiments"].map(func(u): return [u["type"], u["hommes"]]), [["cfranche", 120.0]], "Champlain :")

func test_levee_a_paris() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "piquiers"}), "", "Levée :")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "mousquet"}),
		"Une levée est déjà en cours dans cette ville", "Seconde levée :")
	p.jouer(19 * JOUR - 2)
	egal(Troupes.armee(p.monde, sully)["regiments"].size(), 8, "Avant le vingtième jour :")
	p.jouer(JOUR)
	egal(Troupes.armee(p.monde, sully)["regiments"].size(), 9, "Après vingt jours :")
	verifier(Troupes.levee(p.monde, "paris").is_empty(), "La file de Paris est libre")
	verifier(String(p.monde.etat["troupes"]["avis"].back()["texte"]).begins_with("Paris : un régiment de Piquiers"), "Avis de levée")

func test_ordres_refuses() -> void:
	var p := Partie.new(1)
	egal(_ordre(p, "lever_regiment", "ia:esp", {"camp": "fra", "lieu": "paris", "type": "piquiers"}), "Ce camp n'est pas le vôtre", "")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "madrid", "type": "piquiers"}),
		"On ne lève des troupes que dans une ville que l'on tient", "")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "cgarn"}),
		"Les compagnies de place ne se lèvent pas ainsi", "")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "legion"}),
		"Type de régiment inconnu : legion", "")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": 3}), "Commande mal formée", "")
	egal(_ordre(p, "lever_regiment", "ia:", {"camp": "", "lieu": "paris", "type": "piquiers"}), "Ce camp n'est pas le vôtre", "Camp vide :")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "atlantide", "type": "piquiers"}), "Lieu inconnu : atlantide", "")
	egal(_ordre(p, "faire_un_exemple", "ia:fra", {"armee": _armee_de(p, "Sully")}), "Cette armée n'est pas mutinée", "")

func test_moral_du_jour() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var spinola := _armee_de(p, "Ambrogio Spinola")
	p.jouer(JOUR)
	# Sully (2 étoiles) en garnison à Paris dès le départ (garnison.gd) : cible 70 + 2 × 3 + 5 = 81 ;
	# Spinola (3 étoiles), en garnison à Bruxelles, part de 78 et monte.
	egal(Troupes.moral(p.monde, sully), 67.0, "Sully après un jour :")
	egal(Troupes.moral(p.monde, spinola), 80.0, "Spinola après un jour :")
	p.jouer(10 * JOUR)
	egal(Troupes.moral(p.monde, sully), 81.0, "Sully après onze jours :")

func test_pertes_et_dissolution() -> void:
	var p := Partie.new(1)
	var champlain := _armee_de(p, "Champlain")
	Troupes.pertes(p.monde, champlain, 60.0)
	egal(Troupes.effectif(p.monde, champlain), 60.0, "Champlain après 60 pertes :")
	Troupes.pertes(p.monde, champlain, 50.0)
	verifier(Troupes.armee(p.monde, champlain).is_empty(), "Sous 10 % l'armée est dissoute")

# Une France sans solde depuis des mois : moral au plus bas, désertion, mutineries tirées au hasard.
func _france_sans_solde(p: Partie) -> void:
	_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "piquiers"})
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["camp"] == "fra":
			Troupes.armee(p.monde, id)["moral"] = 0.0
	Troupes.solde_impayee(p.monde, "fra")

func test_reprise_apres_sauvegarde() -> void:
	var suivie := Partie.new(9)
	var coupee := Partie.new(9)
	for p in [suivie, coupee]:
		_france_sans_solde(p)
	suivie.jouer(8 * JOUR)
	var mutinees := 0
	for id in Troupes.armees(suivie.monde):
		mutinees += int(Troupes.arretee(suivie.monde, id))
	verifier(mutinees > 0, "Sans solde et sous 20 de moral, une armée au moins s'est mutinée")
	suivie.jouer(17 * JOUR)
	coupee.jouer(12 * JOUR + 7)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(coupee))
	verifier(not r.has("refus"), "Sauvegarde relue : %s" % str(r.get("refus", "")))
	var reprise: Partie = r.partie
	reprise.jouer(25 * JOUR - (12 * JOUR + 7))
	egal(reprise.monde.etat["troupes"], suivie.monde.etat["troupes"], "Troupes après reprise :")
	egal(reprise.monde.hasard.vers_dict(), suivie.monde.hasard.vers_dict(), "Hasard après reprise :")
	verifier(Troupes.effectif(suivie.monde, _armee_de(suivie, "Sully")) < 8 * 1200.0, "Des hommes ont déserté")

func test_faire_un_exemple() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	a["mutinee"] = true
	a["moral"] = 15.0
	var avant := Troupes.effectif(p.monde, sully)
	egal(_ordre(p, "faire_un_exemple", "ia:fra", {"armee": sully}), "", "Faire un exemple :")
	verifier(not Troupes.arretee(p.monde, sully), "La mutinerie cesse")
	egal(Troupes.effectif(p.monde, sully), avant * 0.9, "Un homme sur dix :")
	verifier(Troupes.moral(p.monde, sully) >= 30.0, "Moral +15")
	egal(_ordre(p, "faire_un_exemple", "ia:esp", {"armee": sully}), "Cette armée n'est pas la vôtre", "")

# Un an de jeu doit tenir en 3 s sur la machine de référence. Sur une machine plus lente ou
# chargée (CI), la limite suit un étalon de calcul mesuré juste après, sans jamais dépasser
# le double : le test relève une règle devenue plus lente, pas une machine occupée.
const AN_MAX := 3.0
const ETALON_REFERENCE := 0.048
const ETALON_PLAFOND := 2.0

func _etalon() -> float:
	var debut := Time.get_ticks_usec()
	var d := {}
	var s := 0.0
	for i in 400000:
		d[i & 1023] = float(i) * 0.5
		s += float(d.get((i * 7) & 1023, 0.0))
	return (Time.get_ticks_usec() - debut) / 1000000.0

func test_un_an_sans_ecran() -> void:
	_etalon()  # à froid, le premier passage est plus lent : il ne compte pas
	var duree := INF
	var etalon := INF
	for essai in 2:
		var p := Partie.new(3)
		var debut := Time.get_ticks_usec()
		p.jouer(360 * JOUR)
		var d := (Time.get_ticks_usec() - debut) / 1000000.0
		if essai == 0:
			# colons et explorateurs levés par l'ordinateur (colonisation) ne comptent pas
			var armees := Troupes.armees(p.monde).keys().filter(func(id): return not p.monde.DOMAINES["colonisation"].sans_combat(p.monde, id))
			egal(armees.size(), 24, "Les armées tiennent un an :")
		# Le meilleur des deux essais, chacun rapporté à l'étalon mesuré aussitôt après.
		var e := _etalon()
		if essai == 0 or d / e < duree / etalon:
			duree = d
			etalon = e
		if duree < AN_MAX:
			break
	var limite := AN_MAX * clampf(etalon / ETALON_REFERENCE, 1.0, ETALON_PLAFOND)
	verifier(duree < limite, "Un an de jeu en %.2f s pour %.2f s permises, étalon %.3f s (le temps vise une seconde pour toute la partie)" % [duree, limite, etalon])

func test_vue_compagnie() -> void:
	var p := Partie.new(1)
	egal(Troupes.vue_compagnie(p.monde, "c1"), {}, "Sans troupe :")
	var a := Troupes.creer_armee(p.monde, "c1", "Bande noire", "amiens", {"cfranche": 2})
	Troupes.armee(p.monde, a)["moral"] = 70.0
	Troupes.creer_armee(p.monde, "c1", "Détachement", "amiens", {"cfranche": 1})
	egal(Troupes.vue_compagnie(p.monde, "c1"), {"hommes": 360, "moral": 68}, "Trois compagnies franches :")

func test_regagner() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var avant := Troupes.effectif(p.monde, sully)
	Troupes.pertes(p.monde, sully, avant * 0.1)
	var u: Dictionary = Troupes.armee(p.monde, sully)["regiments"][0]
	var plein := float(Troupes.Regles.type_de(u["type"])["hommes"])
	var h: float = u["hommes"]
	Troupes.regagner(p.monde, sully, 0.006)
	egal(u["hommes"], minf(plein, h + plein * 0.006), "Un jour de repos :")
	for i in 100:
		Troupes.regagner(p.monde, sully, 0.012)
	egal(Troupes.effectif(p.monde, sully), avant, "Jamais au-delà de l'effectif plein :")

# La levée rejoint l'armée qui se trouve dans la ville, pas celle qui en est partie.
func test_levee_apres_le_depart() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	egal(_ordre(p, "marcher", "ia:fra", {"armee": sully, "vers": "amiens"}), "", "Sully part pour Amiens :")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "piquiers"}), "", "Levée :")
	p.jouer(21 * JOUR)
	egal(Troupes.armee(p.monde, sully)["regiments"].size(), 8, "Sully n'a pas reçu la levée :")
	var recrues := 0
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["nom"] == "Recrues de Paris":
			recrues += 1
	egal(recrues, 1, "Les recrues forment une armée à Paris :")
	verifier(Troupes.ou_est(p.monde, sully) != "paris", "Sully n'est plus à Paris")

# La faim relevée par le ravitaillement fait baisser le moral (−25 sur la cible).
func test_faim_et_moral() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var spinola := _armee_de(p, "Ambrogio Spinola")
	p.jouer(JOUR)
	var f: Dictionary = p.monde.etat["ravitaillement"]["armees"][sully]
	f["affamee"] = true
	f["vivres"] = 0.0
	var m0 := Troupes.moral(p.monde, sully)
	p.jouer(JOUR)
	egal(Troupes.moral(p.monde, sully), m0 - 2.0, "Sully affamé perd 2 points :")
	verifier(Troupes.moral(p.monde, spinola) >= 70.0, "Spinola, nourri, reste au-dessus de 70")

const Economie = preload("res://simulation/economie.gd")

func test_levee_payee() -> void:
	var p := Partie.new(1)
	var avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "paris", "type": "piquiers"}), "", "Levée :")
	egal(Economie.caisse(p.monde, "fra"), avant - 45.0, "45 or pour des piquiers :")
	p.monde.etat["economie"]["tresors"]["fra"] = 10.0
	egal(_ordre(p, "lever_regiment", "ia:fra", {"camp": "fra", "lieu": "lyon", "type": "piquiers"}), "Pas assez d'or : 45 or", "Caisse vide :")
	verifier(Troupes.levee(p.monde, "lyon").is_empty(), "Pas de levée sans or")

func test_verser_prime() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var a := Troupes.armee(p.monde, sully)
	a["mutinee"] = true
	a["moral"] = 15.0
	p.monde.etat["economie"]["tresors"]["fra"] = 31.0
	egal(_ordre(p, "verser_prime", "ia:fra", {"armee": sully}), "Pas assez d'or : 32 or", "8 régiments : 32 or :")
	p.monde.etat["economie"]["tresors"]["fra"] = 100.0
	egal(_ordre(p, "verser_prime", "ia:fra", {"armee": sully}), "", "Prime :")
	egal(Economie.caisse(p.monde, "fra"), 68.0, "Caisse après la prime :")
	verifier(not Troupes.arretee(p.monde, sully), "La mutinerie cesse")
	verifier(Troupes.moral(p.monde, sully) >= 35.0 - 2.0, "Moral +20")

# Mode pays : le joueur qui tient une couronne commande ses armées ; l'ordinateur ne les joue plus.
func test_couronne_tenue_par_un_joueur() -> void:
	var p := Partie.new(1)
	egal(Troupes.ordinateur(p.monde, "fra"), true, "France à l'ordinateur au départ :")
	verifier(not Troupes.commande_par(p.monde, "j1", "fra"), "j1 ne commande pas la France")
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	egal(Troupes.ordinateur(p.monde, "fra"), false, "France tenue par j1 :")
	verifier(Troupes.commande_par(p.monde, "j1", "fra"), "j1 commande la France")
	verifier(not Troupes.commande_par(p.monde, "ia:fra", "fra"), "L'ordinateur ne commande plus la France")
	verifier(not Troupes.commande_par(p.monde, "j2", "fra"), "Un autre joueur non plus")
	egal(_ordre(p, "lever_regiment", "j1", {"camp": "fra", "lieu": "paris", "type": "mousquet"}), "", "Levée à Paris :")
