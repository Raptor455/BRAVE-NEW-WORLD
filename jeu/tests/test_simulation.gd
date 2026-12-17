extends "res://tests/cas.gd"

# Squelette de la simulation : déterminisme, sauvegarde complète,
# commandes refusées sans effet, horloge à pas fixes avec pause.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Horloge = preload("res://simulation/horloge.gd")

func _creation(joueur: String, tick: int, nom := "Compagnie de Picardie"):
	return Commande.creer("creer_compagnie", joueur, tick,
		{"nom": nom, "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens"})

# Une partie type : des ordres à différents pas et des tirages au hasard.
func _scenario(p: Partie, debut: int, fin: int) -> Array:
	var tirages := []
	for t in range(debut, fin):
		if t == 3:
			p.soumettre(_creation("j1", 5))
		if t == 40:
			p.soumettre(_creation("j2", 41, "Bande du Vexin"))
		p.pas()
		tirages.append(p.monde.hasard.entier(0, 1000))
	return tirages

func test_meme_graine_meme_partie() -> void:
	var a := Partie.new(1607)
	var b := Partie.new(1607)
	egal(_scenario(a, 0, 200), _scenario(b, 0, 200), "Tirages :")
	egal(a.vers_dict(), b.vers_dict(), "État :")
	egal(a.monde.compagnies.size(), 2, "Compagnies créées :")

func test_sauvegarde_puis_reprise_identique() -> void:
	var suivie := Partie.new(42)
	var coupee := Partie.new(42)
	_scenario(suivie, 0, 20)
	_scenario(coupee, 0, 20)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(coupee))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	var reprise: Partie = r.partie
	egal(reprise.vers_dict(), suivie.vers_dict(), "Juste après rechargement :")
	egal(_scenario(reprise, 20, 120), _scenario(suivie, 20, 120), "Tirages après reprise :")
	egal(reprise.vers_dict(), suivie.vers_dict(), "État après reprise :")

func test_sauvegarde_sur_disque() -> void:
	var p := Partie.new(7)
	_scenario(p, 0, 50)
	var chemin := "user://tests/squelette.json"
	egal(Sauvegarde.ecrire(p, chemin), OK, "Écriture :")
	var r := Sauvegarde.lire(chemin)
	verifier(r.has("partie") and r.partie.vers_dict() == p.vers_dict(), "Relecture du disque")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))

func test_schema_inconnu_refuse() -> void:
	var texte := JSON.stringify(JSON.from_native({"monde": {"schema": 99}, "file": [], "journal": []}))
	var r := Sauvegarde.depuis_texte(texte)
	verifier(Sauvegarde.depuis_texte("pas du JSON").has("refus"), "Texte illisible refusé")
	verifier(r.has("refus") and String(r.refus).begins_with("Sauvegarde de schéma"), "Schéma 99 refusé")

func test_commande_perimee_refusee() -> void:
	var p := Partie.new(1)
	p.jouer(10)
	verifier(p.soumettre(_creation("j1", 9)).begins_with("Commande périmée"), "Pas 9 après le pas 10")
	egal(p.soumettre(_creation("j1", 10)), "", "Pas courant accepté :")
	verifier(p.soumettre(Commande.creer("piller_rome", "j1", 10)).begins_with("Commande inconnue"), "Type inconnu")

func test_commande_invalide_sans_effet() -> void:
	var p := Partie.new(1)
	p.soumettre(_creation("j1", 0, "  "))
	p.soumettre(_creation("j2", 0))
	p.soumettre(_creation("j2", 0, "Deuxième"))
	p.pas()
	egal(p.monde.compagnies.size(), 1, "Une seule compagnie valable :")
	egal(p.journal.size(), 3, "Trois ordres traités :")
	verifier(p.journal[0].refus != "" and p.journal[1].refus == "" and p.journal[2].refus != "", "Refus attendus")

func test_horloge_pause_et_vitesses() -> void:
	var h := Horloge.new()
	egal(h.ecouler(1.0), 0, "En pause :")
	h.en_pause = false
	egal(h.ecouler(1.0), 24, "Vitesse 2, une seconde :")
	h.choisir_vitesse(0)
	egal(h.ecouler(1.0 / 6.0), 2, "Vitesse 1, un sixième de seconde :")
	h.choisir_vitesse(9)
	egal(h.vitesse, 4, "Vitesse bornée :")
	egal(h.ecouler(60.0), Horloge.PAS_MAX_PAR_APPEL, "Gel rattrapé sans emballement :")
	egal(Horloge.jour(48), 2.0, "48 pas :")

func test_ordre_et_types_gardes_apres_reprise() -> void:
	var p := Partie.new(3)
	for i in 12:
		p.soumettre(_creation("j%d" % i, 0, "Compagnie %d" % i))
	p.soumettre(Commande.creer("creer_compagnie", "j99", 1, {"nom": "Essai", "couleurs": ["#000000", "#ffffff"], "lieu": "rouen", "n": 3}))
	p.pas()
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if r.has("partie"):
		egal(r.partie.monde.compagnies.keys(), p.monde.compagnies.keys(), "Ordre des compagnies :")
		egal(r.partie.vers_dict(), p.vers_dict(), "Entiers gardés :")

func test_ordre_mal_forme_refuse() -> void:
	var p := Partie.new(1)
	p.soumettre(Commande.creer("creer_compagnie", "j1", 0, {"nom": 5, "couleurs": [1, 2], "lieu": "amiens"}))
	p.soumettre(Commande.creer("creer_compagnie", "j2", 0, {"nom": "Bonne", "couleurs": [1, "#ffffff"], "lieu": "amiens"}))
	p.pas()
	egal(p.monde.compagnies.size(), 0, "Aucune compagnie :")
	verifier(p.journal.all(func(j): return j.refus != ""), "Deux refus")
	var c := Commande.new()
	verifier(c.charger({"type": "creer_compagnie"}) != "", "Commande incomplète refusée")

func test_joueur_fixe_par_la_partie() -> void:
	var p := Partie.new(1)
	p.soumettre(_creation("j_usurpe", 0), "j1")
	p.pas()
	egal(p.monde.compagnies.values()[0].joueur, "j1", "Joueur :")

func test_types_et_domaines_gardes() -> void:
	var p := Partie.new(5)
	verifier(p.monde.etat.has("marche") and p.monde.etat.has("bataille"), "Chaque domaine a son état")
	p.monde.etat["essai"] = {"reel": 2.0, "entier": 2, "liste": [1, 1.5], "texte": "a"}
	p.jouer(3)
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if r.has("partie"):
		var t: Dictionary = r.partie.monde.etat.essai
		egal(typeof(t.reel), TYPE_FLOAT, "Réel gardé :")
		egal(typeof(t.entier), TYPE_INT, "Entier gardé :")
		egal(r.partie.vers_dict(), p.vers_dict(), "État complet :")

func test_reels_exacts_au_bit_pres() -> void:
	var p := Partie.new(9)
	var h := RandomNumberGenerator.new()
	h.seed = 3
	var reels := []
	for i in 200:
		reels.append(h.randf() * pow(10.0, h.randi_range(-8, 8)))
	reels.append_array([0.1 + 0.2, -0.0, 1.0e300, 5.0e-324])
	p.monde.etat["essai"] = {"reels": reels}
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if r.has("partie"):
		var relus: Array = r.partie.monde.etat.essai.reels
		var ecarts := 0
		for i in reels.size():
			if not (relus[i] is float) or var_to_bytes(relus[i]) != var_to_bytes(reels[i]):
				ecarts += 1
		egal(ecarts, 0, "Réels différents après rechargement :")
