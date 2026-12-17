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
	h.choisir_vitesse(3)
	egal(h.ecouler(1.8), 64, "Vitesse ×10, 1,8 seconde = un jour :")
	h.choisir_vitesse(9)
	egal(h.vitesse, 4, "Vitesse bornée :")
	egal(h.ecouler(600.0), Horloge.PAS_MAX_PAR_APPEL, "Gel rattrapé sans emballement :")
	egal(Horloge.jour(96), 1.5, "96 pas :")
