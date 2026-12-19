extends "res://tests/cas.gd"

# Écran de bataille : la scène se charge, une bataille de la compagnie du joueur
# se lit (camps, lieu), la campagne ralentit tant qu'on la regarde, et la même
# clé retrouve la bataille au journal une fois finie.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Bataille = preload("res://simulation/bataille.gd")
const LectureBataille = preload("res://affichage/lecture_bataille.gd")

func test_ecran_se_charge() -> void:
	var scene: PackedScene = load(Interface.chemin_ecran("bataille"))
	verifier(scene != null and scene.can_instantiate(), "bataille.tscn ne se charge pas")

func test_bataille_de_la_compagnie_lue_et_ralentie() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var m = p.partie.monde
	var camp := str(Lecture.compagnie_du_joueur(m, p.joueur).id)
	m.etat.diplomatie.relations[Diplomatie.cle(camp, "esp")] = "guerre"
	Troupes.creer_armee(m, "esp", "Essai", "amiens", {"tercio": 1})
	var n := 0
	while Bataille.en_cours(m).is_empty() and n < 128:
		p.partie.pas()
		n += 1
	var liste := Lecture.batailles(m)
	egal(liste.size(), 1, "Batailles en cours :")
	if liste.is_empty():
		return
	verifier(camp in liste[0].camps, "La compagnie se bat")
	egal(liste[0].lieu, "Amiens", "Lieu :")
	var cle: String = liste[0].cle
	# Le volet : le camp du joueur, ses régiments, le terrain du lieu.
	var inst: Dictionary = liste[0].inst
	var c := LectureBataille.camp_du_joueur(m, inst, p.joueur)
	egal(liste[0].camps[c], camp, "Camp commandé par le joueur :")
	var regs := LectureBataille.regiments(inst, 1 - c)
	egal(regs.size(), 1, "Régiments espagnols :")
	egal(regs[0].nom, "Tercio", "Nom du régiment :")
	egal(regs[0].carres.size(), 10, "Carrés du tercio :")
	verifier(regs[0].hommes > 1400.0 and regs[0].moral > 50.0, "Effectif et moral du tercio lus")
	var b0 := LectureBataille.bilan(inst, 1 - c)
	verifier(is_equal_approx(b0.engages, inst.engages[1 - c]), "Bilan : engagés")
	verifier(not inst.b.terrain.collines.is_empty() and inst.b.terrain.forets.size() >= 2, "Le champ a ses collines et ses bois")
	egal(Bataille.terrain_du_champ(77), Bataille.terrain_du_champ(77), "Même graine, même terrain :")
	p.ralenti = true
	p.basculer_pause()
	p.choisir_vitesse(1)
	var t: int = m.tick
	egal(p.avancer(0.5), 0, "Rien avant une seconde :")
	egal(p.avancer(0.5), 1, "Un pas par seconde à la vitesse 1 :")
	egal(p.avancer(5.0), 2, "Pas plus de deux pas d'un coup :")
	egal(m.tick, t + 3, "Pas joués :")
	p.ralenti = false
	n = 0
	while not Bataille.en_cours(m).is_empty() and n < 256:
		p.partie.pas()
		n += 1
	var trouvee := false
	for j in Bataille.journal(m):
		trouvee = trouvee or Lecture.cle_bataille(j) == cle
	verifier(trouvee, "La bataille finie se retrouve au journal par sa clé")

# Vue libre (BA-42, 46, 47, 51) : l'échelle suit le zoom, la molette garde le
# point sous la souris, le glissé et la mini-carte déplacent la vue.
func test_vue_libre() -> void:
	var E = load("res://affichage/ecrans/bataille.gd")
	egal(E.longueur_echelle(0.11), 1000.0, "Échelle très loin :")
	egal(E.longueur_echelle(0.85), 100.0, "Échelle à l'ouverture :")
	egal(E.longueur_echelle(16.0), 10.0, "Échelle tout près :")
	var e: Control = load(Interface.chemin_ecran("bataille")).instantiate()
	Engine.get_main_loop().root.add_child(e)
	e._vue = Rect2(900, 600, 1500, 840)
	e._vue_cible = e._vue
	var p := Vector2(300, 400)
	var avant: Vector2 = e.metres(p)
	e.zoomer(p, 1.26)
	verifier(e.metres(p).distance_to(avant) < 0.01, "La molette garde le point sous la souris")
	verifier(is_equal_approx(e._echelle(), e._zone().size.x / 1500.0 * 1.26), "Un cran = ×1,26")
	for i in 40:
		e.zoomer(p, 1.26)
	verifier(e._echelle() <= 16.0001, "Zoom borné à 16 px/m")
	e.zoomer(p, 0.0001)
	verifier(e._echelle() >= 0.1099, "Zoom borné à 0,11 px/m")
	var c: Vector2 = e._vue.get_center()
	e.glisser(Vector2(100, 0))
	verifier(e._vue.get_center().x < c.x, "Glisser vers la droite montre la gauche")
	e.centrer(Vector2(1200, 900))
	verifier(e._vue_cible.get_center().distance_to(Vector2(1200, 900)) < 0.01, "Clic sur la mini-carte : vue centrée")
	e.free()

# B1 : ordres spéciaux filtrés et avancement, groupes et leurs avis.
func test_barre_et_groupes() -> void:
	var Barre = load("res://affichage/ecrans/bataille_barre.gd")
	var TB = load("res://affichage/ecrans/textes_bataille.gd")
	var cuir := {"type": "cuirass", "tk": "", "role": "", "feu": "", "veut_h": false, "veut_creuser": false, "veut_carac": false, "herisson": 0.0, "creuse": 0.0}
	var pique := {"type": "piquiers", "tk": "", "role": "", "feu": "", "veut_h": true, "veut_creuser": false, "veut_carac": false, "herisson": 0.6, "creuse": 0.0}
	egal(Barre.concernes([cuir], "h").size(), 0, "Pas de hérisson pour des cuirassiers :")
	egal(Barre.concernes([cuir, pique], "h").size(), 1, "Hérisson pour les piquiers :")
	egal(Barre.etat_manoeuvre([pique], TB.MANOEUVRES[3]), ["Hérisson   60 %", true], "Avancement du hérisson :")
	pique.veut_creuser = true
	pique.creuse = 1.0
	egal(Barre.etat_manoeuvre([pique], TB.MANOEUVRES[4]), [TB.T.retranches, true], "Travaux finis :")
	var e: Control = load(Interface.chemin_ecran("bataille")).instantiate()
	Engine.get_main_loop().root.add_child(e)
	e.regs = [{"reg": 0, "actifs": 4}, {"reg": 4, "actifs": 0}]
	e.cmd.groupe(5, false, false)
	egal(e.cmd.avis, TB.T.groupe_vide % [5, 5], "Groupe libre :")
	e.selection = [0, 4]
	e.cmd.groupe(5, true, false)
	egal(e.cmd.groupes[5], [0, 4], "Groupe enregistré :")
	e.selection = []
	e.cmd.groupe(5, false, false)
	egal(e.selection, [0], "Rappel : seuls les régiments disponibles :")
	egal(e.cmd.avis, TB.T.groupe_rappele % 5, "Avis du rappel :")
	e.regs = [{"reg": 0, "actifs": 0}]
	e.cmd.groupe(5, false, false)
	egal(e.cmd.avis, TB.T.groupe_indispo % [5, 5], "Groupe indisponible :")
	e.free()
