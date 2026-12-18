extends "res://tests/cas.gd"

# Sièges branchés dans la partie (temps 2) : ouverture à l'arrêt devant une place
# ennemie, prise au bout du besoin, maître changé pour tous les domaines, quatre
# choix et sort de la ville par commandes, reprise exacte après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

# Partie en guerre France–Espagne, une armée française de piquiers devant une place espagnole.
func _essai(lieu := "lille", regiments := 2) -> Array:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var id := Troupes.creer_armee(p.monde, "fra", "Essai", lieu, {"piquiers": regiments})
	_jours(p, 1)
	return [p, id]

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

func test_garnisons_de_depart() -> void:
	var p := Partie.new(1)
	egal(Sieges.garnison(p.monde, "lille"), 480.0, "Lille (2 compagnies espagnoles) :")
	egal(Sieges.garnison(p.monde, "paris"), 960.0, "Paris (4 compagnies) :")
	egal(Sieges.maitre(p.monde, "lille"), "esp", "Maître de Lille :")

func test_siege_puis_prise() -> void:
	var e := _essai()
	var p: Partie = e[0]
	var s := Sieges.siege(p.monde, "lille")
	egal(s.get("camp"), "fra", "Siège ouvert :")
	egal(s.get("besoin"), 30, "Besoin d'une ville :")
	_jours(p, 31)
	egal(Sieges.siege(p.monde, "lille").is_empty(), true, "Siège fini :")
	egal(Sieges.maitre(p.monde, "lille"), "fra", "Lille française :")
	egal(Troupes.maitre(p.monde, "lille"), "fra", "Vu par les troupes :")
	verifier(Sieges.garnison(p.monde, "lille") < 480.0 * 0.05, "La garnison se refait depuis zéro")

func test_pas_de_siege_en_paix() -> void:
	var p := Partie.new(3)
	Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 1})
	_jours(p, 2)
	egal(Sieges.siege(p.monde, "lille").is_empty(), true, "Paix :")

func test_lever_et_ne_pas_rouvrir() -> void:
	var p: Partie = _essai()[0]
	egal(_ordre(p, "siege_lever", {"lieu": "lille"}, "ia:esp"), Sieges.TEXTES["pas_a_vous"], "Ordre de l'ennemi :")
	egal(_ordre(p, "siege_lever", {"lieu": "lille"}), "", "Lever :")
	_jours(p, 3)
	egal(Sieges.siege(p.monde, "lille").is_empty(), true, "Pas rouvert :")

func test_travaux_et_brèche_de_mine() -> void:
	var p: Partie = _essai()[0]
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "contrevallation"}), "", "Contrevallation :")
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "contrevallation"}), Sieges.TEXTES["chantier_deja"], "Deux fois :")
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "catapulte"}), Sieges.TEXTES["chantier_inconnu"], "Inconnu :")
	var s := Sieges.siege(p.monde, "lille")
	var pret := int(s["travaux"]["contrevallation"])
	egal(pret - int(Temps.jour(p.monde)), 6, "Contrevallation de deux régiments (×1,4) :")
	var avant: float = s["jours"]
	_jours(p, 7)
	verifier(Sieges.siege(p.monde, "lille")["jours"] - avant > 7.0, "La contrevallation presse le siège")

func test_pillage() -> void:
	var p: Partie = _essai()[0]
	egal(_ordre(p, "siege_sort", {"lieu": "lille", "sort": "bruler"}), Sieges.TEXTES["sort_inconnu"], "Sort inconnu :")
	egal(_ordre(p, "siege_sort", {"lieu": "lille", "sort": "piller"}), "", "Piller :")
	_jours(p, 31)
	egal(p.monde.etat.sieges.butins.get("fra"), 60, "Butin d'une ville :")

func test_assaut_sur_place_vide() -> void:
	var e := _essai()
	var p: Partie = e[0]
	p.monde.etat.sieges.garnisons["lille"] = 0.0
	var h := Troupes.effectif(p.monde, e[1])
	egal(_ordre(p, "siege_assaut", {"lieu": "lille"}), "", "Assaut :")
	egal(Sieges.maitre(p.monde, "lille"), "fra", "Prise d'assaut :")
	var perte := 1.0 - Troupes.effectif(p.monde, e[1]) / h
	verifier(perte >= 0.12 * 0.7 - 1e-9 and perte <= 0.12 * 1.3 + 1e-9, "Pertes d'une ville vide : %f" % perte)

func test_negocier_une_fois_tous_les_dix_jours() -> void:
	var p: Partie = _essai()[0]
	p.monde.etat.sieges.places["lille"]["negocie"] = int(Temps.jour(p.monde)) - 3
	egal(_ordre(p, "siege_negocier", {"lieu": "lille"}), Sieges.TEXTES["negocier_tot"], "Offre trop tôt :")
	p.monde.etat.sieges.places["lille"]["negocie"] = int(Temps.jour(p.monde)) - 10
	egal(_ordre(p, "siege_negocier", {"lieu": "lille"}), "", "Offre au dixième jour :")

func test_ordres_refuses_sans_assiegeants() -> void:
	var e := _essai()
	var p: Partie = e[0]
	egal(_ordre(p, "marcher", {"armee": e[1], "vers": "bruxelles"}), "", "Départ :")
	egal(_ordre(p, "siege_assaut", {"lieu": "lille"}), Sieges.TEXTES["sans_assiegeants"], "Assaut sans armée :")

func test_armee_de_secours_suspend_le_siege() -> void:
	var p: Partie = _essai()[0]
	var avant: float = Sieges.siege(p.monde, "lille")["jours"]
	Troupes.creer_armee(p.monde, "esp", "Secours", "lille", {"piquiers": 1})
	p.pas()
	egal(_ordre(p, "siege_assaut", {"lieu": "lille"}), Sieges.TEXTES["secours"], "Assaut refusé :")
	egal(Sieges.siege(p.monde, "lille").get("jours", avant), avant, "Siège suspendu le jour de l'arrivée :")

func test_ancienne_sauvegarde_sans_etat() -> void:
	var p := Partie.new(1)
	p.monde.etat["sieges"] = {}
	_jours(p, 1)
	egal(Sieges.garnison(p.monde, "lille"), 480.0, "État refait :")

func test_reprise_exacte_en_plein_siege() -> void:
	var p: Partie = _essai()[0]
	_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "mine"})
	_jours(p, 4)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	egal(r.get("refus", ""), "", "Rechargement :")
	var q: Partie = r["partie"]
	_jours(p, 12)
	_jours(q, 12)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même état après la reprise :")
