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
