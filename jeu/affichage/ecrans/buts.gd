extends "res://affichage/ecrans/fenetre.gd"

# Écran Buts (ouvert depuis le menu) : les cinq buts de la couronne, son score et le
# verdict si la paix se signait aujourd'hui, puis le classement des puissances et la
# courbe de leur score, comme l'ancien bloc 162. En mode compagnie, les buts du
# royaume où se tient la compagnie, en lecture seule.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const LB = preload("res://affichage/lecture_buts.gd")
const TB = preload("res://affichage/textes_buts.gd").T
const DESSIN := "res://affichage/ecrans/buts_dessin.gd"

var onglet := "buts"

func construire() -> void:
	onglets.add_child(bouton("buts", TB.mes_buts, TB.mes_buts_aide, Vector2(150, 36), choisir.bind("buts")))
	onglets.add_child(bouton("classement", TB.classement, TB.classement_aide, Vector2(150, 36), choisir.bind("classement")))
	actes.visible = false
	choisir("buts")

func choisir(o: String) -> void:
	onglet = o
	for k in ["buts", "classement"]:
		H.allumer(boutons[k], k == o)
	fermer_detail()

func montrer_liste() -> void:
	if monde() == null:
		return
	var c := L.couronne_montree(monde(), joueur(), mode())
	var v := LB.vue(monde(), c.id)
	var sans_buts := ""
	if v.is_empty():
		sans_buts = TB.sans_buts % LB.nom(c.id)
		c = {"id": "fra", "joueur": false}
		v = LB.vue(monde(), "fra")
	titre.text = TB.titre % v.nom
	if onglet == "classement":
		ajouter([{"dessin": DESSIN, "valeurs": {"genre": "classement", "lignes": LB.classement(monde()), "moi": c.id}}])
		var k := LB.courbe(monde())
		if not k.is_empty():
			intertitre(TB.courbe)
			k["genre"] = "courbe"
			ajouter([{"dessin": DESSIN, "valeurs": k}])
		return
	if not v.fin.is_empty():
		intertitre(v.titre_fin)
		ajouter(TB.fin_texte % [v.nom, v.score])
	ajouter([TB.score % v.score + "  " + TB.sur_cent, "", null, OR, 30])
	ajouter([TB.si_paix % v.titre if v.fin.is_empty() else v.texte_verdict, v.texte_verdict, null, PAPIER])
	ajouter([TB.reste % v.reste if v.fin.is_empty() else TB.apres_fin, "", null, Color(PAPIER, 0.7), 15])
	if v.chute != "":
		ajouter([v.chute, "", null, ROUGE])
	if sans_buts != "":
		ajouter([sans_buts, "", null, Color(PAPIER, 0.7), 15])
	elif not c.joueur:
		ajouter([TB.lecture_seule, "", null, Color(PAPIER, 0.7), 15])
	ajouter([{"dessin": DESSIN, "valeurs": {"genre": "buts", "buts": v.buts}}])
