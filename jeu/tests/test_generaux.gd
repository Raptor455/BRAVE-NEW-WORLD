extends "res://tests/cas.gd"

# Registre des généraux : chefs de 1607, étoiles et traits, expérience, blessures,
# rivalités, jalousie des seconds et promesses (simulation/generaux.gd).

const Partie = preload("res://simulation/partie.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Generaux = preload("res://simulation/generaux.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _armee_de(p: Partie, general: String) -> String:
	for id in Troupes.armees(p.monde):
		if Troupes.armee(p.monde, id)["general"] == general:
			return id
	return ""

func test_chefs_de_1607() -> void:
	var p := Partie.new(1)
	egal(Generaux.registre(p.monde).size(), 24, "Un chef par armée de campagne :")
	var spinola := Generaux.chef_de(p.monde, _armee_de(p, "Ambrogio Spinola"))
	egal(Generaux.etoiles(spinola), 3, "Spinola :")
	egal(spinola["traits"], ["polio", "tact", "inten"], "Traits de Spinola :")
	egal(Generaux.etoiles(Generaux.chef_de(p.monde, _armee_de(p, "Maurice de Nassau"))), 4, "Maurice de Nassau :")
	egal(Generaux.trait_nom("polio"), "Preneur de villes", "")
	# le prochain officier français est le premier de la liste qui ne sert pas encore
	egal(Generaux.prochain_nom(p.monde, "fra"), "Bassompierre", "Prochain officier :")

func test_officier_inconnu_tire_ses_traits() -> void:
	var p := Partie.new(1)
	var a := Generaux.general(p.monde, Generaux.creer(p.monde, "fra", "Capitaine 99"))
	var b := Generaux.general(p.monde, Generaux.creer(p.monde, "fra", "Capitaine 98"))
	verifier(Generaux.BONS.has(a["traits"][0]), "Un bon trait au moins")
	verifier(a["traits"].size() <= 2 and b["traits"].size() <= 2, "Au plus un mauvais trait")
	verifier(int(a["xp"]) in [0, 3], "Expérience de départ")

func test_renommee() -> void:
	var p := Partie.new(1)
	var gid := Generaux.creer(p.monde, "fra", "Bassompierre")   # cavalier, 3 XP : 1 étoile
	var g := Generaux.general(p.monde, gid)
	Generaux.gagner_xp(p.monde, gid, 4)
	egal(Generaux.etoiles(g), 2, "7 XP :")
	egal(g["traits"].size(), 2, "La deuxième étoile apporte un trait :")
	Generaux.gagner_xp(p.monde, gid, 5)
	egal(Generaux.etoiles(g), 3, "12 XP :")
	egal(g["traits"].size(), 2, "Pas de trait à la troisième :")

func test_rivalites() -> void:
	var fougueux := {"xp": 3, "traits": ["fouge"]}
	var prudent := {"xp": 7, "traits": ["prud"]}
	var veteran := {"xp": 18, "traits": ["prud"]}
	egal(Generaux.rivalite(fougueux, prudent), 0.85, "Fougueux et prudent :")
	egal(Generaux.rivalite(prudent, {"xp": 3, "traits": []}), 0.9, "Rangs voisins :")
	egal(Generaux.rivalite(fougueux, veteran), 1.0, "Deux étoiles d'écart : pas de rivalité :")

func test_blessure_et_guerison() -> void:
	var p := Partie.new(1)
	var aid := _armee_de(p, "Sully")
	var g := Generaux.chef_de(p.monde, aid)
	g["blessure"] = floorf(Temps.jour(p.monde)) + 10.0
	egal(Generaux.blessure(p.monde, g), 10, "Blessé pour dix jours :")
	p.jouer(4 * JOUR)
	# chez lui, à Paris, il guérit d'un jour de plus chaque jour
	egal(Generaux.blessure(p.monde, g), 2, "Après quatre jours à Paris :")
	p.jouer(3 * JOUR)
	egal(Generaux.blessure(p.monde, g), 0, "Guéri :")

func test_chef_tombe_remplace() -> void:
	var p := Partie.new(1)
	var aid := _armee_de(p, "Sully")
	var gid: String = Troupes.armee(p.monde, aid)["chef"]
	var moral := Troupes.moral(p.monde, aid)
	Generaux.tuer(p.monde, gid)
	verifier(Generaux.general(p.monde, gid)["mort"], "Sully est tombé")
	egal(Troupes.armee(p.monde, aid)["general"], "Bassompierre", "Nouveau chef :")
	egal(Troupes.moral(p.monde, aid), moral - 15.0, "Moral :")

func test_bataille_donne_experience() -> void:
	var p := Partie.new(1)
	var a := _armee_de(p, "Sully")
	var b := _armee_de(p, "Ambrogio Spinola")
	var xa := int(Generaux.chef_de(p.monde, a)["xp"])
	var xb := int(Generaux.chef_de(p.monde, b)["xp"])
	Troupes.apres_bataille(p.monde, [a], [b])
	# chacun gagne son expérience, même s'il tombe ensuite (le tirage vient après)
	var ga := _general_nomme(p, "Sully")
	var gb := _general_nomme(p, "Ambrogio Spinola")
	egal(int(ga["xp"]), xa + Generaux.XP_VICTOIRE, "Vainqueur :")
	egal(int(gb["xp"]), xb + Generaux.XP_DEFAITE, "Vaincu :")
	if gb["mort"]:
		verifier(Troupes.armee(p.monde, b)["general"] != "Ambrogio Spinola", "Un mort est remplacé")

func _general_nomme(p: Partie, nom: String) -> Dictionary:
	for gid in Generaux.registre(p.monde):
		if Generaux.registre(p.monde)[gid]["nom"] == nom:
			return Generaux.registre(p.monde)[gid]
	return {}

func test_ancienne_sauvegarde_recoit_ses_chefs() -> void:
	var p := Partie.new(2)
	var d := p.vers_dict()
	var t: Dictionary = d["monde"]["etat"]["troupes"] if d.has("monde") else d["etat"]["troupes"]
	t.erase("generaux")
	t.erase("prochain_general")
	t.erase("graine_generaux")
	for aid in t["armees"]:
		t["armees"][aid].erase("chef")
	var q := Partie.new(0)
	egal(q.charger(d), "", "Chargement :")
	egal(Generaux.registre(q.monde).size(), 24, "Chefs recréés :")

func test_graine_change_les_tirages() -> void:
	var a := Partie.new(1)
	var b := Partie.new(2)
	verifier(Generaux.tirage(a.monde, "x") != Generaux.tirage(b.monde, "x"), "La graine compte")

# Un second de deux étoiles, jamais promu, réclame puis peut partir ; une
# promesse rompue ajoute 30 de jalousie. La jalousie ne touche que le joueur.
func test_jalousie_et_promesse() -> void:
	var p := Partie.new(1)
	var aid := _armee_de(p, "Sully")
	var sid := Generaux.creer(p.monde, "fra", "Créqui")
	var s := Generaux.general(p.monde, sid)
	s["xp"] = 7
	s["second_de"] = aid
	Troupes.armee(p.monde, aid)["seconds"] = [sid]
	s["jalousie"] = 59.0
	s["promesse"] = int(Temps.jour(p.monde)) + 5
	var joueur := func(c: String) -> bool: return c == "fra"
	for j in range(1, 11):
		Generaux.jour(p.monde, int(Temps.jour(p.monde)) + j, joueur)
	# jour 5 : promesse rompue (+30) ; jour 10 : +1 (2 étoiles, sous Sully qui en a autant : +2)
	egal(s["jalousie"], 92.0, "Jalousie :")
	verifier(s["averti"], "Il réclame son commandement")
	egal(s["promesse"], -1, "Promesse échue :")
	var autre := Generaux.creer(p.monde, "esp", "Carlos Coloma")
	Generaux.general(p.monde, autre)["xp"] = 7
	Troupes.armee(p.monde, _armee_de(p, "Ambrogio Spinola"))["seconds"] = [autre]
	Generaux.jour(p.monde, 20, joueur)
	egal(Generaux.general(p.monde, autre)["jalousie"], 0.0, "L'ordinateur n'a pas de jaloux :")

func test_reprise_exacte() -> void:
	var p := Partie.new(3)
	p.jouer(40 * JOUR)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(not r.has("refus"), "Sauvegarde relue")
	var q: Partie = r.partie
	p.jouer(20 * JOUR)
	q.jouer(20 * JOUR)
	egal(q.monde.etat["troupes"]["generaux"], p.monde.etat["troupes"]["generaux"], "Registre après reprise :")
