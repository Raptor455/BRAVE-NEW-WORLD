extends "res://tests/cas.gd"

# Contrôle des provinces branché dans la partie : prise d'un site secondaire par une
# armée à l'arrêt, province contestée puis usée, pertes du souverain, paix, ordres sur
# les places (réserve, amélioration), secours, reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Controle = preload("res://simulation/controle.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Economie = preload("res://simulation/economie.gd")
const Carte = preload("res://simulation/carte.gd")

func _jours(p: Partie, n: int) -> void:
	for k in n:
		p.pas()
		while not Temps.nouveau_jour(p.monde):
			p.pas()

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "ia:fra") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

# Guerre France–Angleterre, une armée anglaise de piquiers arrêtée à Valognes (Cotentin).
func _essai(lieu := "valognes") -> Partie:
	var p := Partie.new(5)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "ang")] = "guerre"
	Troupes.creer_armee(p.monde, "ang", "Essai", lieu, {"piquiers": 1})
	return p

func test_depart() -> void:
	var p := Partie.new(1)
	egal(p.monde.etat.controle.sites, {}, "Aucun écart au départ :")
	var v := Controle.vue_province(p.monde, "Cotentin")
	egal([v.phase, v.souverain, v.part, v.disputee], ["sure", "fra", 100, false], "Cotentin :")
	var s := Controle.vue_site(p.monde, "cherbourg")
	egal([s.genre, s.niveau, s.garnison, s.duree, s.relie], ["fort", 1, 150, 8, true], "Cherbourg (fort I, sans fort voisin à trois liaisons) :")
	egal(Controle.vue_site(p.monde, "valognes").garnison, 20, "Valognes :")

func test_prise_d_un_bourg() -> void:
	var p := _essai()
	_jours(p, 1)
	egal(Controle.site(p.monde, "valognes").attaque, "ang", "Investi le premier jour :")
	_jours(p, 2)
	egal(Controle.pays_de(p.monde, "valognes"), "ang", "Pris en deux jours :")
	egal(Carte.proprietaire(p.monde, "valognes"), "ang", "La carte suit :")
	var v := Controle.vue_province(p.monde, "Cotentin")
	egal([v.phase, v.disputee, v.occupes], ["contestee", true, 1], "Cotentin contesté :")
	verifier(Controle.front(p.monde, "Cotentin").jours_front >= 1, "La province est au front")

func test_pas_de_prise_en_paix() -> void:
	var p := Partie.new(5)
	Troupes.creer_armee(p.monde, "ang", "Essai", "valognes", {"piquiers": 1})
	_jours(p, 4)
	egal(Controle.pays_de(p.monde, "valognes"), "fra", "Paix :")

func test_la_paix_rend_le_site() -> void:
	var p := _essai()
	_jours(p, 3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "ang")] = "paix"
	_jours(p, 1)
	egal(Controle.pays_de(p.monde, "valognes"), "fra", "Rendu à la paix :")
	egal(p.monde.etat.controle.sites.has("valognes"), false, "Plus d'écart gardé :")

func test_pertes_du_souverain() -> void:
	var p := _essai()
	_jours(p, 3)
	var avant := Economie.caisse(p.monde, "fra")
	var dette := int(p.monde.etat.controle.dettes.get("fra", 0))
	_jours(p, 30)
	verifier(dette > 0 or int(p.monde.etat.controle.dettes.get("fra", 0)) > 0 or Economie.caisse(p.monde, "fra") != avant,
		"La France paie l'occupation")

func test_ordres_de_place() -> void:
	var p := Partie.new(1)
	var or0 := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "place_ordre", {"pays": "fra", "lieu": "cherbourg", "action": "ameliorer"}), "", "Améliorer :")
	egal(Controle.site(p.monde, "cherbourg").niveau, 2, "Niveau II :")
	egal(Economie.caisse(p.monde, "fra"), or0 - 40, "40 or :")
	for id in ["cherbourg", "saintlo", "bayeux"]:
		egal(_ordre(p, "place_ordre", {"pays": "fra", "lieu": id, "action": "renforcer"}), "", "Réserve à %s :" % id)
	egal(Controle.vue_site(p.monde, "cherbourg").garnison, 350, "Cherbourg II + réserve :")
	egal(_ordre(p, "place_ordre", {"pays": "fra", "lieu": "caen", "action": "renforcer"}), "Trois réserves déjà déployées.", "Quatrième :")
	egal(_ordre(p, "place_ordre", {"pays": "fra", "lieu": "bayeux", "action": "retirer"}), "", "Retirer :")
	egal(Controle.reserves_posees(p.monde, "fra"), 2, "Deux réserves :")
	egal(_ordre(p, "place_ordre", {"pays": "fra", "lieu": "valognes", "action": "renforcer"}),
		"Seules les places fortes secondaires peuvent recevoir un renfort.", "Bourg :")
	egal(_ordre(p, "place_ordre", {"pays": "ang", "lieu": "cherbourg", "action": "renforcer"}, "ia:fra"),
		"Ce pays n'est pas le vôtre", "Pays d'un autre :")

func test_secours() -> void:
	var p := Partie.new(1)
	egal(_ordre(p, "province_secours", {"pays": "fra", "province": "Cotentin"}),
		Controle.TEXTES["secours_indisponibles"], "Province intacte :")
	p.monde.etat.controle.fronts["Cotentin"] = {"stabilite": 60, "population": 90, "jours_front": 0, "accalmie": 0, "secours": 0}
	egal(_ordre(p, "province_secours", {"pays": "fra", "province": "Cotentin"}), "", "Secours :")
	egal(Controle.front(p.monde, "Cotentin").secours, 30, "Trente jours :")

func test_reprise_exacte() -> void:
	var p := _essai("cherbourg")
	_jours(p, 3)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r["partie"]
	_jours(p, 10)
	_jours(q, 10)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même état après la reprise :")
	egal(Controle.pays_de(p.monde, "cherbourg"), "ang", "Cherbourg tombée (1 200 contre 200) :")
