extends "res://tests/cas.gd"

# Camp de base, famille et héritier (docs/regles/camp.md). Domaine neuf, sans
# références de l'ancien jeu : chaque règle est prouvée sur des cas écrits à la main.

const Camp = preload("res://simulation/camp.gd")
const Hasard = preload("res://simulation/hasard.gd")
const NOMS := {"chef": "Jean", "epouse": "Marie", "enfant": "Pierre", "fratrie": "Louis"}

func _camp_avec(batiments: Array) -> Dictionary:
	var c := Camp.camp_neuf("amiens")
	for b in batiments:
		c.batiments[b] = 1
	return c

func test_installation() -> void:
	var ok := {"a_camp": false, "type_lieu": "campagne", "guerre": false, "or": 40}
	egal(Camp.refus_installation(ok), "", "campagne, 40 or")
	egal(Camp.refus_installation(ok.merged({"type_lieu": "village"}, true)), "", "village")
	egal(Camp.refus_installation(ok.merged({"type_lieu": "ville"}, true)), Camp.TEXTES.ville, "ville")
	egal(Camp.refus_installation(ok.merged({"guerre": true}, true)), Camp.TEXTES.guerre, "guerre")
	egal(Camp.refus_installation(ok.merged({"or": 39}, true)), Camp.TEXTES.or % 40, "or")
	egal(Camp.refus_installation(ok.merged({"a_camp": true}, true)), Camp.TEXTES.deja, "déjà")

func test_chantier_et_jours() -> void:
	var c := Camp.camp_neuf("x")
	egal(Camp.refus_construction(c, "tour", 99), Camp.TEXTES.inconnu, "inconnu")
	egal(Camp.refus_construction(c, "logis", 49), Camp.TEXTES.or % 50, "trop cher")
	egal(Camp.refus_construction(c, "palissade", 25), "", "palissade payable")
	c = Camp.lancer_chantier(c, "palissade")
	egal(Camp.refus_construction(c, "grenier", 99), Camp.TEXTES.chantier, "un chantier à la fois")
	for i in 4:
		c = Camp.jour(c)
	verifier(not c.batiments.has("palissade"), "palissade finie trop tôt")
	c = Camp.jour(c)
	egal(c.batiments.get("palissade"), 1, "palissade au 5e jour")
	egal(c.chantier, "", "chantier libéré")
	egal(Camp.refus_construction(c, "palissade", 99), Camp.TEXTES.bati, "déjà construit")
	verifier(Camp.actif(c, "palissade"), "palissade active")

func test_demenagement() -> void:
	var c := Camp.lancer_chantier(_camp_avec(["palissade", "grenier"]), "logis")
	c.vivres = 20.0
	var ok := {"type_lieu": "campagne", "guerre": false, "or": 40}
	egal(Camp.refus_demenagement(c, ok), "", "déménagement possible")
	egal(Camp.refus_demenagement(c, ok.merged({"type_lieu": "ville"}, true)), Camp.TEXTES.ville, "pas en ville")
	c = Camp.demenager(c, "abbeville")
	egal(c.lieu, "abbeville", "lieu")
	verifier(not c.batiments.has("palissade") and c.batiments.has("grenier"), "tout part, sauf la palissade")
	egal(c.vivres, 0.0, "vivres du grenier laissés")
	egal(c.chantier, "", "chantier perdu")
	verifier(not Camp.actif(c, "grenier"), "rien n'agit pendant le déménagement")
	egal(Camp.refus_construction(c, "logis", 99), Camp.TEXTES.demenage, "pas de chantier en route")
	for i in Camp.DEMENAGEMENT_JOURS:
		c = Camp.jour(c)
	egal(Camp.refus_demenagement(c, ok), "", "de nouveau possible")
	verifier(Camp.actif(c, "grenier"), "grenier actif après 7 jours")

func test_entretien_et_perte() -> void:
	var c := _camp_avec(["grenier", "exercice", "logis"])
	egal(Camp.entretien(c), 5, "entretien 1 + 2 + 2")
	var r := Camp.semaine(c, {"or": 12.0, "garde": true, "guerre": false, "tirage": 0.0})
	egal(r.or, 7.0, "entretien payé")
	egal(r.camp.impaye, 0, "à jour")
	for i in 3:
		r = Camp.semaine(r.camp, {"or": 4.0, "garde": true, "guerre": false, "tirage": 0.0})
		egal(r.or, 4.0, "rien payé si la caisse ne suffit pas")
		verifier(not Camp.actif(r.camp, "grenier"), "impayé : sans effet")
	egal(r.perdu, "", "rien perdu avant 4 semaines")
	r = Camp.semaine(r.camp, {"or": 4.0, "garde": true, "guerre": false, "tirage": 0.0})
	egal(r.perdu, "logis", "le plus cher est perdu")
	egal(r.camp.impaye, 0, "compte remis à zéro")
	egal(Camp.entretien(r.camp), 3, "reste grenier et exercice")

func test_pillage() -> void:
	var c := _camp_avec(["grenier"])
	c.vivres = 30.0
	c = Camp.lancer_chantier(c, "logis")
	var base := {"or": 10.0, "garde": false, "guerre": true, "tirage": 0.07}
	var r := Camp.semaine(c, base)
	verifier(r.pille, "8 % sans palissade")
	egal(r.camp.vivres, 0.0, "grenier vidé")
	egal(r.camp.chantier, "", "chantier arrêté")
	verifier(not Camp.semaine(c, base.merged({"garde": true}, true)).pille, "gardé")
	verifier(not Camp.semaine(c, base.merged({"guerre": false}, true)).pille, "en paix")
	c.batiments["palissade"] = 1
	verifier(not Camp.semaine(c, base).pille, "palissade : 2 % seulement")
	verifier(Camp.semaine(c, base.merged({"tirage": 0.019}, true)).pille, "palissade : sous 2 %")
	verifier(Camp.semaine(c, base.merged({"or": 0.0}, true)).pille, "impayée, la palissade ne protège pas")
	c.impaye = 3
	var perte := Camp.semaine(c, base.merged({"or": 0.0, "tirage": 0.5}, true))
	egal(perte.perdu, "grenier", "grenier perdu, le plus cher")
	egal(perte.camp.vivres, 0.0, "ses vivres avec lui")

func test_grenier_infirmerie_exercice() -> void:
	var nu := Camp.camp_neuf("x")
	var c := _camp_avec(["grenier", "infirmerie", "exercice"])
	egal(Camp.deposer_vivres(nu, 10.0).portes, 10.0, "sans grenier, rien déposé")
	var d := Camp.deposer_vivres(c, 70.0)
	egal(d.camp.vivres, 60.0, "grenier plein à 60 jours")
	egal(d.portes, 10.0, "le reste est porté")
	var m := Camp.manger_au_camp(d.camp, 1.0)
	egal(m.a_prendre, 0.0, "mange au grenier")
	egal(m.camp.vivres, 59.0, "grenier entamé")
	egal(Camp.manger_au_camp(nu, 1.0).a_prendre, 1.0, "sans grenier, vivres portés")
	egal(Camp.gueris(30.0, c), 10.0, "tiers guéri")
	egal(Camp.gueris(30.0, nu), 3.0, "dixième sans infirmerie")
	egal(Camp.exercice(0, c), 1, "+1 d'expérience")
	egal(Camp.exercice(3, c), 3, "plafond 3")
	egal(Camp.exercice(0, nu), 0, "sans terrain")

func test_mortalite() -> void:
	egal(Camp.mortalite_annuelle(30), 0.005, "jeune")
	egal(Camp.mortalite_annuelle(45), 0.01, "40 ans")
	egal(Camp.mortalite_annuelle(59), 0.03, "50 ans")
	egal(Camp.mortalite_annuelle(65), 0.07, "60 ans")
	egal(Camp.mortalite_annuelle(80), 0.15, "vieillard")
	verifier(Camp.mort_en_bataille(false, 0.009) and not Camp.mort_en_bataille(false, 0.01), "défaite 1 %")
	verifier(Camp.mort_en_bataille(true, 0.0019) and not Camp.mort_en_bataille(true, 0.002), "victoire 0,2 %")

# Mort très rare : sur 2 000 chefs de 30 ans tirés chaque jour pendant un an,
# environ 0,5 % meurent ; jamais plus de 1,5 %.
func test_mort_rare_sur_un_an() -> void:
	var h := Hasard.new(1607)
	var morts := 0
	for chef in 2000:
		for j in Camp.JOURS_PAR_AN:
			if Camp.mort_du_jour(30, h.reel()):
				morts += 1
				break
	verifier(morts > 0 and morts < 30, "morts dans l'année à 30 ans : %d sur 2000" % morts)

func test_naissance() -> void:
	verifier(Camp.naissance_du_jour(25, 0.0006), "naissance possible")
	verifier(not Camp.naissance_du_jour(25, 0.0007), "25 % par an, tiré par jour")
	verifier(not Camp.naissance_du_jour(40, 0.0), "pas après 40 ans")
	var f := Camp.naitre(Camp.famille_depart(1607, NOMS), 1610, "f", "Anne")
	egal(f.membres.m5.naissance, 1610, "née en 1610")
	egal(f.suivant, 6, "identifiant suivant")

func test_talents() -> void:
	var chef := {"gestion": 3, "cour": 1, "commandement": 5}
	egal(Camp.talents_a_majorite(chef, 0), {"gestion": 1, "cour": 0, "commandement": 2}, "moitié")
	egal(Camp.talents_a_majorite(chef, 8), {"gestion": 2, "cour": 1, "commandement": 3}, "logis")

func test_ordre_de_succession() -> void:
	var f := Camp.famille_depart(1607, NOMS)
	egal(Camp.age(f.membres.m1, 1607), 30, "chef de 30 ans")
	egal(Camp.heritier(f, 1607), {"id": "m4", "regence": false}, "1607 : le frère, fils mineur")
	egal(Camp.heritier(f, 1617), {"id": "m3", "regence": false}, "1617 : le fils majeur")
	f.membres.m4.vivant = 0
	egal(Camp.heritier(f, 1607), {"id": "m3", "regence": true}, "sans frère : régence")
	f = Camp.naitre(f, 1590, "f", "Anne")  # aînée née plus tôt (cas d'école)
	egal(Camp.heritier(f, 1610).id, "m5", "la fille majeure avant le fils mineur")
	egal(Camp.heritier(f, 1617).id, "m3", "le fils majeur avant sa sœur aînée")
	f.designe = "m5"
	egal(Camp.heritier(f, 1617).id, "m5", "la fille désignée passe d'abord")
	f.designe = "m3"
	egal(Camp.heritier(f, 1610).id, "m5", "désigné mineur : ordre normal")
	for id in ["m3", "m5"]:
		f.membres[id].vivant = 0
	egal(Camp.heritier(f, 1610).id, "", "personne")

func test_succession() -> void:
	var c := {"renom": 25, "moral": 70.0, "officiers": [["lieutenant", 65]]}
	var r := Camp.succession(Camp.famille_depart(1607, NOMS), 1608, c)
	verifier(not r.dissoute, "le frère succède")
	egal(r.famille.chef, "m4", "nouveau chef")
	egal(r.famille.membres.m1.vivant, 0, "ancien chef mort")
	egal(r.renom, 20, "renom × 0,8")
	egal(r.moral, 60.0, "moral −10")
	egal(r.officiers, [["lieutenant", 55]], "fidélité −10")
	egal(r.famille.regence, 0, "sans régence")
	egal(r.texte, Camp.TEXTES.succession % "Louis", "texte")
	egal(r.famille.membres.m3.lien, "neveu", "le fils du défunt devient neveu")
	egal(r.famille.membres.m2.lien, "veuve", "la veuve ne donne plus d'enfants à la maison")
	var g := Camp.naitre(r.famille, 1609, "h", "Jacques")
	egal(Camp.heritier(g, 1630).id, "m5", "à majorité égale, le fils du chef passe avant le neveu")
	egal(Camp.heritier(g, 1620).id, "m3", "le neveu majeur passe avant le fils mineur")
	var f := Camp.famille_depart(1607, NOMS)
	f.membres.m4.vivant = 0
	r = Camp.succession(f, 1608, c)
	egal(r.famille.chef, "m3", "le fils sous régence")
	egal(r.famille.regence, 1617, "régence jusqu'en 1617")
	egal(r.renom, 15, "renom × 0,6")
	egal(r.moral, 50.0, "moral −20")
	egal(r.famille.membres.m2.lien, "mere", "l'épouse devient la mère")
	egal(r.famille.regent, "m2", "la mère est régente")
	egal(r.famille.membres.m1.lien, "ancien", "ancien chef")
	f.membres.m3.vivant = 0
	r = Camp.succession(f, 1608, c)
	verifier(r.dissoute, "personne : compagnie dissoute")

# La famille se sauvegarde sans perte (seulement nombres, textes, listes, dictionnaires).
func test_sauvegarde() -> void:
	var etat := {"camp": Camp.lancer_chantier(_camp_avec(["grenier"]), "logis"),
		"famille": Camp.famille_depart(1607, NOMS)}
	var relu = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(etat))))
	egal(relu, etat, "aller-retour JSON")
