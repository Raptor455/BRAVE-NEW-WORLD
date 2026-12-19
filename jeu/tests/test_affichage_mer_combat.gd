extends "res://tests/cas.gd"

# Lecture du combat naval pour l'affichage : conseil du joueur, résultat, traces, poursuites.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const LM = preload("res://affichage/lecture_mer_combat.gd")

func _partie() -> Array:
	var p := Partie.new(5)
	var e: Dictionary = p.monde.etat["diplomatie"]
	e.relations[Diplomatie.cle("esp", "hol")] = "guerre"
	e.maitres["hol"] = "joueur"
	var a := Grille.mouillage("brest")
	var t := Grille.trajet(a[0], a[1], Grille.mouillage("plymouth")[0], Grille.mouillage("plymouth")[1])
	var c: Array = t[t.size() / 2]
	var ids := []
	for k in [["esp", {"galion": 6}, 0.0], ["hol", {"fregate": 6, "sloop": 2}, 1.0]]:
		var id := Mer.creer_flotte(p.monde, k[0], "Escadre " + k[0], "brest", k[1])
		var f := Mer.flotte(p.monde, id)
		f.port = ""
		f.x = c[0] + k[2]
		f.y = c[1]
		ids.append(id)
	return [p, ids]

func test_conseil_et_resultat() -> void:
	var r := _partie()
	var p: Partie = r[0]
	egal(LM.conseil(p.monde, "hol"), {}, "Rien avant le contact :")
	p.pas()
	var c := LM.conseil(p.monde, "hol")
	verifier(not c.is_empty(), "Conseil ouvert pour le joueur")
	egal(LM.conseil(p.monde, "esp").get("id", ""), c.get("id", ""), "Lu aussi depuis l'autre camp")
	if c.is_empty():
		return
	egal(c.moi.nom, "Escadre hol", "Ma flotte :")
	verifier(c.moi.navires.contains("6 frégates") and c.moi.navires.contains("2 sloops"), "Navires : %s" % c.moi.navires)
	verifier(c.moi.amiral != "" and c.moi.allure.ends_with("km par jour"), "Amiral et allure : %s, %s" % [c.moi.amiral, c.moi.allure])
	verifier(c.ma_fuite >= 5 and c.ma_fuite <= 92, "Chance de fuite : %d" % c.ma_fuite)
	egal(LM.rencontres(p.monde).size(), 1, "Marque sur la carte :")
	var ordre := Commande.creer("mer_rencontre", "joueur", p.monde.tick, {"rencontre": c.id, "choix": "canon"})
	egal(p.soumettre(ordre), "", "Ordre :")
	p.pas()
	var res := LM.resultat(p.monde, c.id, "hol")
	verifier(res.titre in ["VICTOIRE NAVALE", "DÉFAITE NAVALE", "LES FLOTTES SE SÉPARENT"], "Résultat : %s" % res.get("titre", ""))
	verifier(res.has("mes") and res.has("leurs"), "Pertes des deux côtés")
	egal(LM.traces(p.monde).size(), 1, "Trace de la bataille :")

func test_poursuites() -> void:
	var r := _partie()
	var p: Partie = r[0]
	var ids: Array = r[1]
	Mer.flotte(p.monde, ids[1]).x += 60.0
	p.soumettre(Commande.creer("mer_poursuivre", "joueur", p.monde.tick, {"flotte": ids[1], "cible": ids[0]}))
	p.pas()
	egal(LM.poursuites(p.monde, "hol").size(), 1, "Ligne de poursuite :")
	egal(LM.poursuites(p.monde, "esp").size(), 0, "Pas pour l'autre camp :")
	egal(LM.navires_texte({"vaisseau": 1, "flute": 2}), "1 vaisseau de ligne, 2 flûtes", "Texte des navires :")

func test_chantier_dans_la_fiche_du_port() -> void:
	var p := Partie.new(5)
	var LL = load("res://affichage/lecture_lieu.gd")
	var f: Dictionary = LL.fiche(p.monde, "ia:fra", "fra", "dieppe")
	var ch: Array = f.get("actions", []).filter(func(a): return a.cle == "chantier")
	egal(ch.size(), 1, "Action Chantier à Dieppe :")
	if ch.is_empty():
		return
	egal(ch[0].choix.size(), 5, "Cinq types de navires :")
	egal(ch[0].choix[0].donnees, {"port": "dieppe", "navires": {"flute": 5}}, "Lot de 5 flûtes :")
	var r := p.soumettre(Commande.creer("mer_acheter", "ia:fra", p.monde.tick, ch[0].choix[0].donnees))
	egal(r, "", "Commande :")
	p.pas()
	f = LL.fiche(p.monde, "ia:fra", "fra", "dieppe")
	verifier(f.has("en_chantier"), "Commande en cours affichée")
	verifier(f.actions.filter(func(a): return a.cle == "chantier")[0].choix[1].refus != "", "Chantier occupé")
	egal(LL.fiche(p.monde, "ia:fra", "fra", "paris").get("actions", []).filter(func(a): return a.cle == "chantier").size(), 0,
		"Pas de chantier à Paris :")

# Brest (taille 1 en 1607) : un chantier de flûtes seulement, comme les petits ports de la V250.
func test_petit_chantier_a_brest() -> void:
	var p := Partie.new(5)
	var LL = load("res://affichage/lecture_lieu.gd")
	var ch: Array = LL.fiche(p.monde, "ia:fra", "fra", "brest").get("actions", []).filter(func(a): return a.cle == "chantier")
	egal(ch.size(), 1, "Action Chantier à Brest :")
	if not ch.is_empty():
		egal(ch[0].choix.size(), 1, "Des flûtes seulement :")
		egal(ch[0].choix[0].refus, "", "Lot de flûtes possible :")
	verifier(Mer.refus_acheter(p.monde, "ia:fra", {"port": "brest", "navires": {"fregate": 5}}).contains("flûtes"),
		"Pas de frégates à Brest")
