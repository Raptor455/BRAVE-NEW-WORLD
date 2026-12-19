extends "res://tests/cas.gd"

# Génie (simulation/genie.gd, commande genie) : capacité des chariots, achat du
# matériel, machines de siège payées en matériel par un joueur.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Genie = preload("res://simulation/genie.gd")
const Economie = preload("res://simulation/economie.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _sully(p: Partie) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == "Sully":
			return id
	return ""

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "j1") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _jours(p: Partie, n: int) -> void:
	for k in n:
		p.pas()
		while not Temps.nouveau_jour(p.monde):
			p.pas()

func test_capacite_et_achat() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	var s := _sully(p)
	var n: int = Troupes.armee(p.monde, s).regiments.size()
	egal(Genie.capacite(p.monde, s), 20 + 4 * n, "Avec les bagages, 20 + 4 par régiment :")
	egal(Genie.materiel(p.monde, s), Genie.DOTATION, "Dotation de départ avec les bagages :")
	var tresor := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "genie", {"armee": s}), "", "Acheter :")
	egal(Genie.materiel(p.monde, s), Genie.DOTATION + 10, "10 unités de plus :")
	egal(Economie.caisse(p.monde, "fra"), tresor - 25.0, "25 or :")
	Troupes.armee(p.monde, s)["materiel"] = Genie.capacite(p.monde, s)
	egal(_ordre(p, "genie", {"armee": s}), Genie.TEXTES.plein % Genie.capacite(p.monde, s), "Chariots pleins :")
	egal(_ordre(p, "genie", {"armee": s}, "j2"), Genie.TEXTES.pas_la_votre, "Pas l'armée d'un autre :")

func test_plafond_sans_bagages() -> void:
	var p := Partie.new(1)
	var s := _sully(p)
	Troupes.armee(p.monde, s)["materiel"] = 60
	p.monde.etat.ravitaillement.armees[s]["bagages"] = false
	egal(Genie.materiel(p.monde, s), Genie.capacite(p.monde, s), "Sans bagages, le matériel en trop est perdu :")

func test_hors_de_ses_villes() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	var e := Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 1})
	p.pas()
	egal(Genie.capacite(p.monde, e), 24, "Un régiment avec bagages :")
	egal(_ordre(p, "genie", {"armee": e}), Genie.TEXTES.base, "Pas d'achat chez l'Espagnol :")

func test_machines_en_materiel() -> void:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	var e := Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 2})
	_jours(p, 1)
	egal(Sieges.siege(p.monde, "lille").get("camp"), "fra", "Siège ouvert :")
	Troupes.armee(p.monde, e)["materiel"] = 0
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "gabions"}), Genie.TEXTES.manque % [0, 12], "Gabions sans matériel :")
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "contrevallation"}), "", "Les lignes ne coûtent pas de matériel :")
	Troupes.armee(p.monde, e)["materiel"] = 15
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "gabions"}), "", "Gabions :")
	egal(Genie.materiel(p.monde, e), 3, "12 unités prises :")

func test_l_ordinateur_ne_paie_pas() -> void:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	Troupes.creer_armee(p.monde, "fra", "Essai", "lille", {"piquiers": 2})
	_jours(p, 1)
	egal(_ordre(p, "siege_travaux", {"lieu": "lille", "chantier": "gabions"}, "ia:fra"), "", "Gabions de l'ordinateur :")
