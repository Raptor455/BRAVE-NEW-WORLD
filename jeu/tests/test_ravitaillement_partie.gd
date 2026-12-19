extends "res://tests/cas.gd"

# Ravitaillement branché dans la partie : vivres de départ, consommation hors de ses
# terres, famine et usure envoyée aux troupes, bagages, écran Compagnie, reprise exacte.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const R = preload("res://simulation/ravitaillement.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

# En 1607 toutes les armées sont chez elles : on en pose une française devant Madrid.
func _armee_dehors(p: Partie) -> String:
	var id := Troupes.creer_armee(p.monde, "fra", "Armée d'Espagne", "madrid", {"piquiers": 4})
	R.preparer_armee(p.monde, id)
	return id if R._situation(p.monde, Troupes.armee(p.monde, id), id)["situation"] == R.DEHORS else ""

func _ordre(p: Partie, type: String, joueur: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_vivres_de_depart() -> void:
	var p := Partie.new(1)
	for id in Troupes.armees(p.monde):
		egal(R.jours(p.monde, id), 35, "%s part avec 35 jours de vivres :" % Troupes.armee(p.monde, id)["nom"])

func test_chez_soi_rien_ne_se_perd() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var hommes := Troupes.effectif(p.monde, sully)
	p.jouer(40 * JOUR)
	egal(R.jours(p.monde, sully), 35, "Sully chez lui garde ses vivres :")
	verifier(not R.affamee(p.monde, sully), "Sully n'a pas faim")
	egal(R.pertes_du_jour(p.monde, sully), 0.0, "Pas d'usure chez soi :")
	verifier(Troupes.effectif(p.monde, sully) >= hommes - 1e-6, "Pas de pertes d'usure chez soi")

func test_hors_de_ses_terres_l_armee_fond() -> void:
	var p := Partie.new(1)
	var id := _armee_dehors(p)
	verifier(id != "", "Une armée française à Madrid est hors de ses terres")
	if id == "":
		return
	var n: int = Troupes.armee(p.monde, id)["regiments"].size()
	var plein := R.capacite(n, true)
	p.jouer(JOUR)
	verifier(absf(R.vivres(p.monde, id) - (plein - n)) < 1e-6, "Un jour au printemps : une ration par régiment (%.2f)" % R.vivres(p.monde, id))
	verifier(R.pertes_du_jour(p.monde, id) > 0.0, "Usure du premier jour")
	p.jouer(35 * JOUR)
	verifier(not Troupes.armee(p.monde, id).is_empty(), "L'armée tient encore après 36 jours")
	if Troupes.armee(p.monde, id).is_empty():
		return
	verifier(R.affamee(p.monde, id), "Après 36 jours, plus de vivres")
	var avant := Troupes.effectif(p.monde, id)
	p.jouer(JOUR)
	if not Troupes.armee(p.monde, id).is_empty():
		var perdus := avant - Troupes.effectif(p.monde, id)
		verifier(perdus >= avant * 0.0012 * 5 - 1e-6, "Affamée : au moins 0,6 %% d’hommes perdus par jour (%.1f sur %.0f)" % [perdus, avant])

func test_regain_chez_soi() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	Troupes.armee(p.monde, sully).erase("garnison")   # chez soi, hors des murs (1,2 % en garnison)
	var plein := Troupes.effectif(p.monde, sully)
	Troupes.pertes(p.monde, sully, plein * 0.1)
	var avant := Troupes.effectif(p.monde, sully)
	p.jouer(JOUR)
	verifier(absf(Troupes.effectif(p.monde, sully) - minf(plein, avant + plein * 0.006)) < 1e-6,
		"Au repos chez soi, 0,6 %% de l'effectif plein revient (%.1f)" % (Troupes.effectif(p.monde, sully) - avant))
	p.jouer(30 * JOUR)
	verifier(Troupes.effectif(p.monde, sully) > avant, "Un mois plus tard, l'armée s'est refaite")

func test_bagages() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully, "avec": false}), "", "Laisser les bagages :")
	egal(R.jours(p.monde, sully), 20, "Sans bagages, 20 jours :")
	verifier(not R.bagages(p.monde, sully), "Bagages laissés")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully, "avec": false}), R.TEXTES["deja_sans_bagages"], "")
	egal(_ordre(p, "bagages", "ia:esp", {"armee": sully, "avec": true}), "Cette armée n'est pas la vôtre", "")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully}), "Commande mal formée", "")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully, "avec": true}), "", "Reprendre les bagages :")
	p.jouer(3 * JOUR)
	egal(R.jours(p.monde, sully), 32, "Chez soi, 4 rations par régiment et par jour :")

func test_vue_compagnie() -> void:
	var p := Partie.new(1)
	egal(R.vue_compagnie(p.monde, "c1"), {}, "Sans troupe, rien à montrer :")
	var id := Troupes.creer_armee(p.monde, "c1", "Compagnie", "amiens", {"piquiers": 2})
	var avant: Dictionary = p.monde.etat["ravitaillement"].duplicate(true)
	egal(R.vue_compagnie(p.monde, "c1"), {"vivres": 35}, "Une compagnie neuve :")
	egal(p.monde.etat["ravitaillement"], avant, "Lire l'écran n'écrit rien :")
	verifier(id != "", "Armée de compagnie créée")

func test_reprise_apres_sauvegarde() -> void:
	var suivie := Partie.new(5)
	var coupee := Partie.new(5)
	suivie.jouer(50 * JOUR)
	coupee.jouer(21 * JOUR + 5)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(coupee))
	verifier(not r.has("refus"), "Sauvegarde relue : %s" % str(r.get("refus", "")))
	if r.has("refus"):
		return
	var reprise: Partie = r.partie
	reprise.jouer(50 * JOUR - (21 * JOUR + 5))
	egal(reprise.monde.etat["ravitaillement"], suivie.monde.etat["ravitaillement"], "Ravitaillement après reprise :")
	egal(reprise.monde.etat["troupes"], suivie.monde.etat["troupes"], "Troupes après reprise :")

func test_sauvegarde_d_avant_le_branchement() -> void:
	var p := Partie.new(2)
	p.monde.etat["ravitaillement"] = {}
	p.jouer(2 * JOUR)
	verifier(p.monde.etat["ravitaillement"]["armees"].size() > 0, "Les fiches se recréent au relevé")

# Une armée française qui marche vers Bruxelles (espagnole) : dehors une fois partie de
# ses terres, elle mange selon le tronçon en cours et s'use en marche.
func test_en_marche_hors_de_ses_terres() -> void:
	var p := Partie.new(1)
	var id := Troupes.creer_armee(p.monde, "fra", "Armée de Flandre", "bruxelles", {"piquiers": 4})
	R.preparer_armee(p.monde, id)
	egal(_ordre(p, "marcher", "ia:fra", {"armee": id, "vers": "paris"}), "", "Ordre de marche :")
	p.jouer(JOUR)
	var s := R._situation(p.monde, Troupes.armee(p.monde, id), id)
	verifier(s["en_marche"], "L'armée est en route")
	verifier(s["route"] != "", "Le tronçon en cours est connu")
	if s["situation"] == R.DEHORS:
		verifier(R.vivres(p.monde, id) < R.capacite(4, true), "Elle a mangé en route")
		verifier(R.pertes_du_jour(p.monde, id) > 0.0, "Usure en marche")

func test_recevoir() -> void:
	var p := Partie.new(1)
	var sully := _armee_de(p, "Sully")
	var n: int = Troupes.armee(p.monde, sully)["regiments"].size()
	egal(R.recevoir(p.monde, sully, 10.0), 0.0, "Armée pleine : rien n'est pris :")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully, "avec": false}), "", "")
	egal(_ordre(p, "bagages", "ia:fra", {"armee": sully, "avec": true}), "", "")
	var avant := R.vivres(p.monde, sully)
	verifier(avant < R.capacite(n, true), "Bagages repris à demi vides")
	egal(R.recevoir(p.monde, sully, 1000.0), R.capacite(n, true) - avant, "Bornée à la capacité :")
	egal(R.vivres(p.monde, sully), R.capacite(n, true), "Pleine après livraison :")
	egal(R.recevoir(p.monde, "inconnue", 5.0), 0.0, "Armée inconnue :")
