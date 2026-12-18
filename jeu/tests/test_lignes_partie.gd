extends "res://tests/cas.gd"

# Lignes branchées dans la partie : ligne d'une armée loin de chez elle, dépôt qui nourrit,
# convoi jugé à son arrivée, ligne coupée qui affame, ordres refusés, reprise exacte.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const R = preload("res://simulation/ravitaillement.gd")
const L = preload("res://simulation/lignes.gd")
const JOUR := Temps.PAS_PAR_JOUR
const FRANCE := "ia:fra"

# Armée française de 4 régiments posée dans un lieu étranger (en paix en 1607).
func _armee(p: Partie, lieu: String) -> String:
	var id := Troupes.creer_armee(p.monde, "fra", "Armée de " + lieu, lieu, {"piquiers": 4})
	R.preparer_armee(p.monde, id)
	return id

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := FRANCE) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_ligne_ouverte_sans_depot() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "bruxelles")
	p.jouer(JOUR)
	egal(L.ligne(p.monde, id).get("depuis", ""), "amiens", "Bruxelles est reliée à Amiens :")
	verifier(L.ligne_ouverte(p.monde, id), "Ligne ouverte")
	var plein := R.capacite(4, true)
	verifier(absf(R.vivres(p.monde, id) - (plein - 4 + 2)) < 1e-6,
		"Une ration par régiment mangée, une demi rendue par la ligne (%.2f)" % R.vivres(p.monde, id))

func test_depot_nourrit_pleinement() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "bruxelles")
	var or_avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "lignes_depot", {"lieu": "amiens"}), "", "Dépôt à Amiens :")
	verifier(absf(Economie.caisse(p.monde, "fra") - (or_avant - L.DEPOT_PRIX)) < 1e-6, "Le dépôt coûte 30 or")
	var stock: float = L.depot(p.monde, "amiens").vivres
	p.jouer(2 * JOUR)
	verifier(absf(R.vivres(p.monde, id) - R.capacite(4, true)) < 1e-6, "Avec un dépôt à la source, l'armée ne puise plus dans ses vivres")
	verifier(L.depot(p.monde, "amiens").vivres < stock + 2 * R.depot_production(2, "Printemps"), "Le dépôt a fourni les rations")

func test_convoi_livre_a_l_arrivee() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "bruxelles")
	_ordre(p, "lignes_depot", {"lieu": "amiens"})
	_ordre(p, "lignes_acheter", {"lieu": "amiens"})
	p.monde.etat["ravitaillement"]["armees"][id]["vivres"] = 20.0
	egal(_ordre(p, "lignes_convoi", {"lieu": "amiens", "armee": id}), "", "Convoi d'Amiens vers Bruxelles :")
	var convois := L.convois_vers(p.monde, id)
	egal(convois.size(), 1, "Un convoi en route :")
	if convois.is_empty():
		return
	var c: Dictionary = convois[0]
	verifier(c.arrivee > Temps.jour(p.monde) + 5.0, "Plus de cinq jours de route pour 185 km (%.1f)" % (c.arrivee - Temps.jour(p.monde)))
	egal(_ordre(p, "lignes_convoi", {"lieu": "amiens", "armee": id}), L.TEXTES["deja_en_route"], "Un seul convoi à la fois :")
	var avant := R.vivres(p.monde, id)
	p.jouer(int(ceil(c.arrivee - Temps.jour(p.monde))) * JOUR + JOUR)
	verifier(L.convois_vers(p.monde, id).is_empty(), "Le convoi est arrivé")
	verifier(R.vivres(p.monde, id) > avant + 100.0, "Le convoi a livré ses rations (%.1f -> %.1f)" % [avant, R.vivres(p.monde, id)])

func test_ligne_coupee_affame_et_convoi_perdu() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "madrid")
	_ordre(p, "lignes_depot", {"lieu": "bayonne"})
	_ordre(p, "lignes_acheter", {"lieu": "bayonne"})
	p.jouer(JOUR)
	p.monde.etat["ravitaillement"]["armees"][id]["vivres"] = 20.0
	egal(L.ligne(p.monde, id).get("etat", ""), "coupee", "Madrid est trop loin de toute ville française :")
	egal(_ordre(p, "lignes_convoi", {"lieu": "bayonne", "armee": id}), "", "Convoi de Bayonne vers Madrid :")
	var c: Dictionary = L.convois_vers(p.monde, id)[0]
	p.jouer(int(ceil(c.arrivee - Temps.jour(p.monde))) * JOUR + JOUR)
	verifier(L.convois_vers(p.monde, id).is_empty(), "Le convoi a été jugé à son arrivée")
	verifier(L.avis(p.monde, "fra").any(func(x): return x.texte.begins_with("Un convoi de") and x.texte.contains("est pris")),
		"Ligne coupée : le convoi est pris")
	verifier(L.avis(p.monde, "esp").is_empty(), "L'Espagne ne voit pas les convois français")
	verifier(R.vivres(p.monde, id) < 20.0, "Rien n'est livré (%.1f)" % R.vivres(p.monde, id))
	_ordre(p, "lignes_auto", {"lieu": "bayonne", "armee": id})
	p.jouer(2 * JOUR)
	verifier(L.convois_vers(p.monde, id).is_empty(), "Pas d'envoi d'office vers une armée coupée")
	p.jouer(10 * JOUR)
	verifier(R.affamee(p.monde, id), "Sans ligne ni convoi, l'armée est affamée")

func test_envoi_d_office() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "lille")
	_ordre(p, "lignes_depot", {"lieu": "amiens"})
	_ordre(p, "lignes_acheter", {"lieu": "amiens"})
	p.monde.etat["ravitaillement"]["armees"][id]["vivres"] = 10.0
	egal(_ordre(p, "lignes_auto", {"lieu": "amiens", "armee": id}), "", "Envois d'office vers Lille :")
	p.jouer(JOUR)
	egal(L.convois_vers(p.monde, id).size(), 1, "Un convoi part de lui-même :")

func test_ordres_refuses() -> void:
	var p := Partie.new(1)
	egal(_ordre(p, "lignes_depot", {"lieu": "madrid"}), L.TEXTES["pas_a_vous"], "Pas de dépôt à Madrid pour la France :")
	egal(_ordre(p, "lignes_depot", {"lieu": "amiens"}, "ia:esp"), L.TEXTES["pas_a_vous"], "L'Espagne ne commande pas Amiens :")
	egal(_ordre(p, "lignes_acheter", {"lieu": "amiens"}), L.TEXTES["pas_de_depot"], "Acheter sans dépôt :")
	_ordre(p, "lignes_depot", {"lieu": "amiens"})
	egal(_ordre(p, "lignes_depot", {"lieu": "amiens"}), L.TEXTES["deja_depot"], "Deux dépôts au même lieu :")
	egal(_ordre(p, "lignes_convoi", {"lieu": "amiens", "armee": 3}), L.TEXTES["mal_formee"], "Convoi mal formé :")
	egal(_ordre(p, "lignes_auto", {"lieu": "amiens"}), L.TEXTES["mal_formee"], "Envoi d'office mal formé :")
	egal(_ordre(p, "lignes_depot", {"lieu": "bayonne"}, "ia:fra"), "", "Dépôt à Bayonne :")
	var id := _armee(p, "bruxelles")
	egal(_ordre(p, "lignes_convoi", {"lieu": "amiens", "armee": id}), L.TEXTES["rien_a_porter"], "Armée pleine :")
	p.monde.etat["lignes"]["depots"]["amiens"]["vivres"] = 5.0
	p.monde.etat["ravitaillement"]["armees"][id]["vivres"] = 0.0
	egal(_ordre(p, "lignes_convoi", {"lieu": "amiens", "armee": id}), L.TEXTES["vide"], "Dépôt presque vide :")
	p.monde.etat["lignes"]["depots"]["amiens"]["vivres"] = 600.0
	egal(_ordre(p, "lignes_acheter", {"lieu": "amiens"}), L.TEXTES["plein"], "Dépôt plein :")
	p.monde.etat["economie"]["tresors"]["fra"] = 5.0
	egal(_ordre(p, "lignes_depot", {"lieu": "paris"}), L.TEXTES["tresor"], "Trésor vide :")

func test_depot_ne_donne_que_ce_qui_manque() -> void:
	var p := Partie.new(1)
	var id := _armee(p, "bruxelles")
	_ordre(p, "lignes_depot", {"lieu": "amiens"})
	p.jouer(2 * JOUR)
	var stock: float = L.depot(p.monde, "amiens").vivres
	p.jouer(JOUR)
	var plein := R.capacite(4, true)
	verifier(absf(R.vivres(p.monde, id) - plein) < 1e-6, "L'armée reste pleine")
	verifier(absf(L.depot(p.monde, "amiens").vivres - minf(600.0, stock + R.depot_production(2, "Printemps") - 4.0)) < 1e-6,
		"Le dépôt ne fournit que les 4 rations mangées (%.2f)" % L.depot(p.monde, "amiens").vivres)

func test_reprise_apres_sauvegarde() -> void:
	var suivie := Partie.new(5)
	var coupee := Partie.new(5)
	for p in [suivie, coupee]:
		var id := _armee(p, "bruxelles")
		_ordre(p, "lignes_depot", {"lieu": "amiens"})
		p.monde.etat["ravitaillement"]["armees"][id]["vivres"] = 10.0
		_ordre(p, "lignes_auto", {"lieu": "amiens", "armee": id})
	suivie.jouer(30 * JOUR)
	coupee.jouer(13 * JOUR + 5)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(coupee))
	verifier(not r.has("refus"), "Sauvegarde relue : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var reprise: Partie = r.partie
	reprise.jouer(30 * JOUR - (13 * JOUR + 5))
	egal(reprise.monde.etat["lignes"], suivie.monde.etat["lignes"], "Lignes après reprise :")
	egal(reprise.monde.etat["ravitaillement"], suivie.monde.etat["ravitaillement"], "Ravitaillement après reprise :")
