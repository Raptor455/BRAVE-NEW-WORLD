extends "res://tests/cas.gd"

# Carrière du capitaine (bloc 191) : un point de talent toutes les deux années
# d'expérience ; gestion (−1 or de solde par rang) et cour (+2 or aux primes) ;
# effets du camp : grenier et terrain d'exercice quand la compagnie y fait halte.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/compagnie_regles.gd")
const Camp = preload("res://simulation/camp.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Ravitaillement = preload("res://simulation/ravitaillement.gd")
const JOUR := 64

func _ordre(p: Partie, type: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, "j1", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _partie() -> Array:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens", "maison": {"origine": 1}}), "", "Création :")
	Compagnie.Economie.encaisser(p.monde, Compagnie.de_joueur(p.monde, "j1"), 2000)
	return [p, Compagnie.de_joueur(p.monde, "j1")]

func test_talents() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	egal(int(c.points), 1, "Un point au départ :")
	var solde: int = Compagnie.vue_compagnie(p.monde, x[1]).solde
	egal(_ordre(p, "apprendre_talent", {"talent": "gestion"}), "", "Gestion :")
	egal(Compagnie.vue_compagnie(p.monde, x[1]).solde, maxi(1, solde - 1), "Solde allégée :")
	egal(_ordre(p, "apprendre_talent", {"talent": "cour"}), Compagnie.TEXTES.sans_point, "Plus de point :")
	Compagnie._apprendre(p.monde, x[1], 4)
	egal(int(c.points), 2, "Deux points pour quatre d'expérience :")
	egal(_ordre(p, "apprendre_talent", {"talent": "gestion"}), "", "Gestion 2 :")
	egal(_ordre(p, "apprendre_talent", {"talent": "gestion"}), Compagnie.TEXTES.talent_max, "Au plus 2 :")
	egal(_ordre(p, "apprendre_talent", {"talent": "danse"}), Compagnie.TEXTES.talent_inconnu, "Inconnu :")
	verifier(String(Compagnie.vue_compagnie(p.monde, x[1]).carriere).contains("Gestion 2"), "Carrière affichée")
	egal(_ordre(p, "apprendre_talent", {"talent": "mer"}), Compagnie.TEXTES.talent_inconnu, "Navigation non apprise :")

func test_un_an_d_experience() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	var avant := int(c.experience)
	var reste := Compagnie.ANNEE - posmod(int(Compagnie.Temps.jour(p.monde)) - int(c.naissance), Compagnie.ANNEE)
	p.jouer((reste + 1) * JOUR)
	egal(int(c.experience), avant + 1, "Un an de plus :")

func test_grenier_et_exercice() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var id: String = x[1]
	Camp.installer(p.monde, id, "villers")
	var m: Dictionary = Camp.maison(p.monde, id)
	m.camp.batiments["grenier"] = 1
	m.camp.batiments["exercice"] = 1
	m.camp.vivres = 20.0
	var aid: String = Compagnie.fiche(p.monde, id).armee
	Marche.placer(p.monde, aid, "villers")
	var avant := Ravitaillement.vivres(p.monde, aid)
	p.jouer(JOUR + 1)
	verifier(avant > 8.0, "Bagages pleins au départ : %.1f" % avant)
	verifier(Ravitaillement.vivres(p.monde, aid) <= 7.0 * Troupes.armee(p.monde, aid).regiments.size() + 0.01, "Surplus déposé au grenier")
	verifier(float(Camp.maison(p.monde, id).camp.vivres) > 20.0, "Grenier rempli du surplus")
	verifier(String(Camp.vue_compagnie(p.monde, id).batiments[0]).begins_with("Grenier ·"), "Vivres du grenier affichés")
	p.jouer(7 * JOUR)
	verifier(float(Troupes.armee(p.monde, aid).regiments[0].get("xp", 0)) >= 1.0, "Une semaine d'exercice")
