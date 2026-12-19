extends "res://tests/cas.gd"

# Le camp et la maison branchés dans la partie : la famille naît avec la compagnie,
# le camp s'installe hors des villes, le chantier avance, l'entretien se paie,
# l'héritier se désigne et succède ; tout se sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Camp = preload("res://simulation/camp.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _ordre(p: Partie, type: String, donnees: Dictionary) -> String:
	var r := p.soumettre(Commande.creer(type, "j1", p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func _partie() -> Array:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"capitaine": "Jean de Gassion", "age": 40}), "", "Création :")
	return [p, Compagnie.de_joueur(p.monde, "j1")]

func test_maison_au_depart() -> void:
	var x := _partie()
	var f: Dictionary = Camp.maison(x[0].monde, x[1]).famille
	var chef: Dictionary = f.membres[f.chef]
	egal([chef.nom, Camp.age(chef, Camp.annee(x[0].monde))], ["Jean de Gassion", 40], "Chef = capitaine :")
	var v := Camp.vue_compagnie(x[0].monde, x[1])
	egal(v.heritier, "Charles", "Le frère majeur hérite avant le fils mineur :")
	egal(v.camp, Camp.TEXTES.sans_camp, "Sans camp :")
	egal(_ordre(x[0], "designer_heritier", {"membre": "m3"}), Camp.TEXTES.mineur % Camp.MAJORITE, "Fils mineur :")
	egal(_ordre(x[0], "designer_heritier", {"membre": "m2"}), Camp.TEXTES.pas_de_sang, "Épouse :")

func test_camp_hors_des_villes() -> void:
	var x := _partie()
	var p: Partie = x[0]
	egal(_ordre(p, "installer_camp", {}), Camp.TEXTES.ville, "Pas dans Amiens :")
	Camp.installer(p.monde, x[1], "villers")
	egal(Camp.vue_compagnie(p.monde, x[1]).camp, "Villers-Bretonneux", "Camp :")
	egal(_ordre(p, "construire", {"batiment": "palissade"}), "", "Palissade :")
	egal(_ordre(p, "construire", {"batiment": "grenier"}), Camp.TEXTES.chantier, "Un chantier à la fois :")
	p.jouer(Camp.BATIMENTS.palissade.jours * JOUR + JOUR)
	egal(Camp.vue_compagnie(p.monde, x[1]).batiments, ["Palissade"], "Palissade bâtie :")
	Economie.encaisser(p.monde, x[1], 100)
	egal(_ordre(p, "construire", {"batiment": "grenier"}), "", "Grenier :")
	var avant := Economie.caisse(p.monde, x[1])
	p.jouer(8 * JOUR)
	verifier(Economie.caisse(p.monde, x[1]) < avant, "Solde et entretien payés")
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement")
	if r.has("partie"):
		p.jouer(10 * JOUR)
		r.partie.jouer(10 * JOUR)
		egal(r.partie.vers_dict(), p.vers_dict(), "Même partie après reprise :")

func test_succession() -> void:
	var x := _partie()
	var p: Partie = x[0]
	var c := Compagnie.fiche(p.monde, x[1])
	c.renom = 10
	Camp._succession(p.monde, x[1])
	egal([c.capitaine, c.renom], ["Charles", 8], "Le frère prend la tête, renom ×0,8 :")
	egal(Compagnie.age_capitaine(p.monde, x[1]), Camp.FAMILLE_DEPART.fratrie, "Âge du nouveau capitaine :")

func test_famille_sur_trois_ans() -> void:
	var x := _partie()
	var p: Partie = x[0]
	p.jouer(3 * Temps.JOURS_PAR_AN * JOUR)
	var f: Dictionary = Camp.maison(p.monde, x[1]).famille
	verifier(f.membres.has(f.chef) and f.membres[f.chef].vivant == 1, "Un chef vivant")
	verifier(f.membres.size() >= 4, "Membres : %d" % f.membres.size())

func _avec_maison(maison: Dictionary, age := 30) -> Array:
	var p := Partie.new(1607)
	egal(_ordre(p, "creer_compagnie", {"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"age": age, "maison": maison}), "", "Création :")
	return [p, Compagnie.de_joueur(p.monde, "j1")]

func test_origines_et_situation_familiale() -> void:
	var x := _avec_maison({"origine": 2, "enfants": 0, "nom": "de Rohan", "devise": "Potius mori"})
	egal(Economie.caisse(x[0].monde, x[1]), 105.0, "Maison marchande : 20 or de plus :")
	var v := Compagnie.vue_compagnie(x[0].monde, x[1])
	egal(v.maison, "Maison de Rohan · « Potius mori » · Maison marchande", "Maison :")
	egal(Camp.maison(x[0].monde, x[1]).famille.membres.size(), 3, "Sans enfant : chef, épouse, frère :")
	x = _avec_maison({"origine": 3, "enfants": 3}, 30)
	var c := Compagnie.fiche(x[0].monde, x[1])
	egal(c.appuis, {"ang": 2}, "Famille exilée partie de France :")
	egal(Compagnie.age_capitaine(x[0].monde, x[1]), 42, "Trois enfants : 42 ans au moins :")
	var f: Dictionary = Camp.maison(x[0].monde, x[1]).famille
	egal(f.membres.size(), 6, "Trois enfants :")
	egal(Camp.heritier(f, Camp.annee(x[0].monde)).id, "m3", "Le fils de 16 ans hérite :")
	egal(Camp.age(f.membres.m2, Camp.annee(x[0].monde)), 36, "L'épouse a 36 ans :")
	x = _avec_maison({"origine": 0})
	egal(Compagnie.fiche(x[0].monde, x[1]).experience, 2, "Soldat de fortune :")
	egal(_ordre(Partie.new(1607), "creer_compagnie", {"nom": "L", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"maison": {"origine": 9}}), "Origine inconnue", "Origine inconnue :")

func test_faits_d_armes() -> void:
	var x := _partie()
	var c := Compagnie.fiche(x[0].monde, x[1])
	Compagnie.noter_bataille(x[0].monde, [c.armee], ["autre"])
	Compagnie.noter_bataille(x[0].monde, ["autre"], [c.armee])
	Compagnie.noter_prise(x[0].monde, "amiens", "esp")
	Compagnie.noter_prise(x[0].monde, "amiens", x[1])
	egal(Compagnie.vue_compagnie(x[0].monde, x[1]).faits, "1 victoires · 1 défaites · 1 places prises", "Faits :")

func test_aventurier_et_heritier_ruine() -> void:
	var x := _avec_maison({"origine": 4})
	var c := Compagnie.fiche(x[0].monde, x[1])
	egal(c.talents, {"mer": 1}, "Aventurier colonial :")
	verifier(Compagnie.vue_compagnie(x[0].monde, x[1]).maison.ends_with("Navigation 1"), "Navigation affichée")
	x = _avec_maison({"origine": 5})
	var p: Partie = x[0]
	c = Compagnie.fiche(p.monde, x[1])
	egal([c.titre, c.dette.or], ["fra", 30], "Héritier ruiné :")
	Economie.payer(p.monde, x[1], Economie.caisse(p.monde, x[1]) - 10)
	c.dette.fin = int(Temps.jour(p.monde)) + 1
	c.renom = 3
	p.jouer(2 * JOUR)
	egal([c.dette.or, c.renom], [20.0, 2], "Dette en partie payée, renom perdu :")
	Economie.encaisser(p.monde, x[1], 100)
	c.dette.fin = int(Temps.jour(p.monde)) + 1
	p.jouer(2 * JOUR)
	verifier(not c.has("dette"), "Dette soldée")
