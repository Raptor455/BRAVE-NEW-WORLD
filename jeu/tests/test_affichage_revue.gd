extends "res://tests/cas.gd"

# Revue des régiments (affichage/lecture_revue.gd, ecrans/revue_regiments.gd) :
# un rang par régiment, corps comptés, figurine de la couronne, rien d'écrit.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const R = preload("res://affichage/lecture_revue.gd")
const Dessin = preload("res://affichage/ecrans/revue_regiments.gd")

func test_revue_d_une_armee() -> void:
	var v := R.revue([{"type": "piquiers", "hommes": 1000.0}, {"type": "mousquet", "hommes": 1200.0}], "esp")
	egal(v.rangs.size(), 2, "Un rang par régiment :")
	egal(v.rangs[0].nom, "Piquiers", "Nom du régiment :")
	egal(v.rangs[0].plein, 1200, "Plein du régiment :")
	egal(v.corps.pied, 2200, "Hommes à pied :")
	egal(v.total, 2200, "Total :")
	egal(v.prefixe, "esp-", "Planche espagnole :")
	verifier(Dessin.planche(v.prefixe + v.rangs[0].planche) != null, "La planche de figurines existe : %s" % (v.prefixe + v.rangs[0].planche))

func test_armees_de_1607_sans_ecriture() -> void:
	var p := Pilote.new(1607)
	p.demarrer()
	var avant: Dictionary = p.partie.vers_dict()
	for a in Lecture.armees_du_camp(p.partie.monde, "fra"):
		var v := R.revue(a.regiments, "fra")
		egal(v.rangs.size(), a.regiments.size(), "Rangs de %s :" % a.nom)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
