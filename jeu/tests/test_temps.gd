extends "res://tests/cas.gd"

# Domaine « temps » : les 61 cas de tests/references/temps.json
# (ancien jeu, voir docs/regles/temps.md), puis l'horloge à pas fixes.

const Temps = preload("res://simulation/temps.gd")
const Horloge = preload("res://simulation/horloge.gd")
const ECART := 1e-6

func _regles() -> Dictionary:
	var texte := FileAccess.get_file_as_string("res://tests/references/temps.json")
	return JSON.parse_string(texte).regles

func _proche(a: float, b: float) -> bool:
	return absf(a - b) <= ECART

func _entiers(liste: Array) -> Array:
	var r := []
	for x in liste:
		r.append(int(x))
	return r

func test_calendrier() -> void:
	for c in _regles().calendrier.cas:
		var a: Dictionary = c.attendu
		var o := Temps.calendrier(c.entree.jour)
		verifier(o.jour_du_mois == int(a.jour_du_mois) and o.mois == int(a.mois) and o.annee == int(a.annee)
			and o.saison == a.saison, "%s : attendu %s, obtenu %s" % [c.nom, a, o])
		egal(Temps.texte_date(c.entree.jour), a.date, c.nom + " :")
		egal(Temps.saison_du_jour(c.entree.jour), a.saison, c.nom + " :")

func test_date_en_toutes_lettres() -> void:
	for c in _regles().date_en_toutes_lettres.cas:
		egal(Temps.texte_date(c.entree.jour), c.attendu, c.nom + " :")

func test_saison_selon_latitude() -> void:
	for c in _regles().saison_selon_latitude.cas:
		egal(Temps.saison_locale(c.entree.saison, c.entree.latitude), c.attendu, c.nom + " :")

func test_pas_de_temps() -> void:
	for c in _regles().pas_de_temps.cas:
		var o := Temps.avancer(c.entree.jour, c.entree.dd)
		verifier(_proche(o.jour, c.attendu.jour), "%s : jour %s au lieu de %s" % [c.nom, o.jour, c.attendu.jour])
		egal(Array(o.quotidiens), _entiers(c.attendu.quotidiens), c.nom + " quotidiens :")
		egal(Array(o.clotures), _entiers(c.attendu.clotures), c.nom + " clôtures :")

func test_constantes() -> void:
	for c in _regles().constantes.cas:
		egal(Temps.SECONDES_PAR_JOUR, int(c.attendu), c.nom + " :")

func test_compte_des_cas() -> void:
	var n := 0
	for r in _regles().values():
		n += r.cas.size()
	egal(n, 61, "Cas de référence :")

# Pas fixes : 64 par jour, jour exact à chaque pas, clôture au 30e jour.
func test_pas_fixes_sur_un_mois() -> void:
	var jour := 0.0
	var quotidiens := 0
	var clotures: Array = []
	for i in 30 * Temps.PAS_PAR_JOUR:
		var o := Temps.avancer(jour, 1.0 / Temps.PAS_PAR_JOUR)
		jour = o.jour
		quotidiens += o.quotidiens.size()
		clotures.append_array(o.clotures)
		verifier(jour == Temps.jour_du_pas(i + 1), "Dérive au pas %d" % (i + 1))
	egal(jour, 30.0, "Un mois de pas :")
	egal(quotidiens, 30, "Relevés quotidiens :")
	egal(clotures, [30], "Une seule clôture :")

func test_horloge_pause_et_vitesses() -> void:
	var h := Horloge.new()
	egal(h.ecouler(18.0), 0, "En pause :")
	h.en_pause = false
	egal(h.ecouler(18.0), 64, "Vitesse ×1, 18 secondes = un jour :")
	h.choisir_vitesse(2)
	egal(h.ecouler(1.8), 64, "Vitesse ×10, 1,8 seconde = un jour :")
	h.choisir_vitesse(9)
	egal(h.vitesse, 2, "Vitesse bornée :")
	egal(h.ecouler(600.0), Horloge.PAS_MAX_PAR_APPEL, "Gel rattrapé sans emballement :")
	egal(Horloge.jour(96), 1.5, "96 pas :")

# --- Branchement : la date avance avec la partie ---

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func test_partie_neuve_au_1er_mars_1607() -> void:
	var p := Partie.new()
	egal(Temps.jour(p.monde), 0.0, "Jour de départ :")
	egal(Temps.date_texte(p.monde), "1er mars 1607", "Date de départ :")
	egal(Temps.saison(p.monde), "Printemps", "Saison de départ :")
	verifier(not Temps.nouveau_jour(p.monde) and not Temps.nouveau_mois(p.monde), "Rien de neuf au départ")

# Un an du seul domaine du temps. Le seuil ne vise que le calendrier : le coût
# des autres domaines (armées de 1607) se mesure dans leurs propres tests.
# Local : 0,04 s environ ; le seuil laisse de la marge aux machines de la CI.
func test_un_an_du_calendrier_sans_ecran() -> void:
	var m = Partie.new().monde
	var jours := 0
	var mois: Array = []
	var debut := Time.get_ticks_usec()
	for i in Temps.JOURS_PAR_AN * Temps.PAS_PAR_JOUR:
		Temps.pas(m)
		if Temps.nouveau_jour(m):
			jours += 1
		if Temps.nouveau_mois(m):
			mois.append(Temps.date_texte(m))
	var duree := (Time.get_ticks_usec() - debut) / 1e6
	verifier(duree < 0.5, "Un an de calendrier en %.2f s, au-delà d'une demi-seconde" % duree)
	egal(Temps.jour(m), 360.0, "Jour après un an :")
	egal(Temps.date_texte(m), "1er mars 1608", "Date après un an :")
	egal(jours, 360, "Relevés quotidiens :")
	egal(mois.size(), 12, "Clôtures mensuelles :")
	egal(mois[0], "1er avril 1607", "Première clôture :")
	egal(mois[9], "1er janvier 1608", "Changement d'année :")
	verifier(not Temps.fin_du_plan(m), "1608 avant la fin du plan")

func test_date_reprise_apres_sauvegarde() -> void:
	var p := Partie.new(5)
	p.jouer(45 * Temps.PAS_PAR_JOUR + 17)
	var lu := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(lu.has("partie"), "Reprise : %s" % lu.get("refus", ""))
	var q = lu.partie
	p.jouer(30 * Temps.PAS_PAR_JOUR)
	q.jouer(30 * Temps.PAS_PAR_JOUR)
	egal(Temps.jour(q.monde), Temps.jour(p.monde), "Même jour après reprise :")
	egal(Temps.date_texte(q.monde), "16 mai 1607", "Date après reprise :")

func test_sauvegarde_sans_date_refusee() -> void:
	var p := Partie.new()
	p.monde.etat["temps"] = {}
	var lu := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(lu.get("refus", "") != "", "Une sauvegarde sans date doit être refusée")

func test_fin_du_plan_notee() -> void:
	var p := Partie.new()
	p.monde.etat["temps"].jour = float((Temps.AN_FIN + 1 - Temps.AN_DEPART) * Temps.JOURS_PAR_AN - 60)
	egal(Temps.date_texte(p.monde), "1er janvier 1816", "Après 1815 :")
	verifier(Temps.fin_du_plan(p.monde), "Fin du plan notée")
