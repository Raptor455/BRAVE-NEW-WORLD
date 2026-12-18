extends "res://affichage/ecrans/fenetre.gd"

# Écran Buts (F3, ou le menu) : les cinq buts de la couronne, son score et le
# verdict si la paix se signait aujourd'hui ; le classement des puissances et la
# courbe de leur score, avec une puissance à comparer ; les échéances (paix
# d'Utrecht, capitale occupée, offre de triomphe, verdict) avec le bilan de la
# puissance et les choix de fin, comme l'ancien écran (jeu/buts.gd, bloc 162).
# En mode compagnie, les buts du royaume où se tient la compagnie, en lecture seule.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const LB = preload("res://affichage/lecture_buts.gd")
const Lecture = preload("res://affichage/lecture.gd")
const TB = preload("res://affichage/textes_buts.gd").T
const DESSIN := "res://affichage/ecrans/buts_dessin.gd"
const DEPART := "res://affichage/ecrans/depart.tscn"
const ZOOM_VILLE := 4.5

signal ouvrir(nom: String)

var onglet := "buts"
var rival := ""

func construire() -> void:
	onglets.add_child(bouton("buts", TB.mes_buts, TB.mes_buts_aide, Vector2(132, 36), choisir.bind("buts")))
	onglets.add_child(bouton("classement", TB.classement, TB.classement_aide, Vector2(132, 36), choisir.bind("classement")))
	onglets.add_child(bouton("echeances", TB.echeances, TB.echeances_aide, Vector2(132, 36), choisir.bind("echeances")))
	actes.visible = false
	choisir("buts")

func choisir(o: String) -> void:
	onglet = o
	for k in ["buts", "classement", "echeances"]:
		H.allumer(boutons[k], k == o)
	fermer_detail()

# La couronne montrée : {id, joueur} ; sans buts écrits, la France, en lecture seule.
func montree() -> Dictionary:
	var c := L.couronne_montree(monde(), joueur(), mode())
	if LB.vue(monde(), c.id).is_empty():
		return {"id": "fra", "joueur": false, "sans": c.id}
	return c

func montrer_liste() -> void:
	if monde() == null:
		return
	var c := montree()
	var v := LB.vue(monde(), c.id)
	titre.text = TB.titre % v.nom
	boutons.echeances.text = LB.onglet(LB.cas(monde(), c.id))
	match onglet:
		"classement": _classement(c)
		"echeances": _echeances(c, v, LB.echeance(monde(), c.id))
		_: _buts(c, v)

func _buts(c: Dictionary, v: Dictionary) -> void:
	if not v.fin.is_empty():
		intertitre(v.titre_fin)
		ajouter(TB.fin_texte % [v.nom, v.score])
	ajouter([TB.score % v.score + "  " + TB.sur_cent, "", null, OR, 30])
	ajouter([TB.si_paix % v.titre if v.fin.is_empty() else v.texte_verdict, v.texte_verdict, null, PAPIER])
	var l := LB.classement(monde())
	var rang: int = l.map(func(x): return x.p).find(v.p) + 1
	ajouter([TB.rang % [v.buts.filter(func(b): return b.part >= 1.0).size(), rang, l.size()], "", null, Color(PAPIER, 0.85), 15])
	ajouter([LB.seuils(), "", null, Color(PAPIER, 0.7), 14])
	ajouter([TB.reste % v.reste if v.fin.is_empty() else TB.apres_fin, "", null, Color(PAPIER, 0.7), 15])
	if v.chute != "":
		ajouter([v.chute, "", null, ROUGE])
	if c.has("sans"):
		ajouter([TB.sans_buts % LB.nom(c.sans), "", null, Color(PAPIER, 0.7), 15])
	elif not c.joueur:
		ajouter([TB.lecture_seule, "", null, Color(PAPIER, 0.7), 15])
	ajouter([{"dessin": DESSIN, "valeurs": {"genre": "buts", "buts": v.buts, "choisir": ouvrir_but.bind(c.id)}}])

func _classement(c: Dictionary) -> void:
	if rival == "" or rival == c.id:
		var l := LB.classement(monde())
		rival = l[0].p if l[0].p != c.id or l.size() < 2 else l[1].p
	ajouter([{"dessin": DESSIN, "valeurs": {"genre": "classement", "lignes": LB.classement(monde()), "moi": c.id,
		"rival": rival, "choisir": _comparer}}])
	intertitre(TB.comparaison % LB.nom(rival))
	ajouter([LB.ecart(monde(), c.id, rival), "", null, PAPIER])
	var k := LB.courbe(monde())
	if not k.is_empty():
		intertitre(TB.courbe)
		k["genre"] = "courbe"
		k["moi"] = c.id
		k["rival"] = rival
		ajouter([{"dessin": DESSIN, "valeurs": k}])
	ajouter([TB.comparer_aide, "", null, Color(PAPIER, 0.6), 14])

func _comparer(p: String) -> void:
	rival = p
	rafraichir()

func _echeances(c: Dictionary, v: Dictionary, e: Dictionary) -> void:
	intertitre(e.titre)
	ajouter([e.explication, "", null, Color(PAPIER, 0.85), 15])
	if e.ligne != "":
		ajouter([e.ligne, "", null, ROUGE if e.cas == "chute" else OR, 17])
	if e.capitale != "":
		ajouter([TB.voir % e.capitale_nom, TB.voir_aide, situer.bind(e.capitale)])
	if e.repere != "":
		ajouter([e.repere, "", null, OR, 14])
	# Les choix : conclure ou poursuivre à l'offre, continuer ou recommencer à la fin.
	if c.joueur and e.cas == "offre":
		ajouter([TB.confirmer % TB.choix.conclure[0], TB.choix.conclure[1], confirmer.bind(c.id, "conclure"), OR])
		ajouter([TB.confirmer % TB.choix.poursuivre[0], TB.choix.poursuivre[1], confirmer.bind(c.id, "poursuivre")])
	if e.cas == "fin":
		if v.fin.raison in ["1713", "triomphe"]:
			ajouter([TB.confirmer % TB.choix.libre[0], TB.choix.libre[1], confirmer.bind(c.id, "libre"), OR])
		if ResourceLoader.exists(DEPART):
			ajouter([TB.confirmer % TB.nouvelle, TB.nouvelle_aide, ouvrir.emit.bind("depart")])
	intertitre(TB.bilan)
	ajouter([{"dessin": DESSIN, "valeurs": {"genre": "bilan", "bilan": e.bilan}}])
	intertitre(TB.conditions)
	ajouter([e.conditions, "", null, PAPIER])
	ajouter([TB.sous_45 % LB.seuil_bas(), "", null, Color(PAPIER, 0.6), 14])

# Détail d'un but : ce qu'il rapporte, comment il se compte, ses villes à situer.
func ouvrir_but(i: int, p: String) -> void:
	var d := LB.detail(monde(), p, i)
	if d.is_empty():
		return
	var lignes := [[d.nom, "", null, OR, 22], [d.texte, "", null, PAPIER], [d.mesure, "", null, Color(PAPIER, 0.8), 15],
		[d.eco, "", null, OR, 17]]
	if d.reussite != "":
		lignes.append([d.reussite, "", null, Color("92dfbd"), 15])
	if d.motif != "":
		lignes.append([d.motif, "", null, Color(PAPIER, 0.7), 14])
	for l in d.villes:
		lignes.append([("● " if l.tenu else "○ ") + l.nom, TB.voir_aide, situer.bind(l.id), Color("92dfbd") if l.tenu else PAPIER])
	ouvrir_detail(lignes)

func confirmer(p: String, choix: String) -> void:
	var t: Array = TB.choix[choix]
	ouvrir_detail([[t[0], "", null, OR, 22], [t[1], "", null, PAPIER], [TB.confirmer % t[2], t[1], decider.bind(p, choix), OR]])

func decider(p: String, choix: String) -> void:
	var r: String = pilote.essayer("buts_choisir", {"puissance": p, "choix": choix})
	if r != "":
		ouvrir_detail([[r, "", null, ROUGE]])
		return
	# Poursuivre ou continuer : retour à la carte, en pause ; conclure : le verdict.
	if choix == "conclure":
		choisir("echeances")
	else:
		_fermer()

# Centre la carte de la scène sur un lieu (la scène porte le terrain).
func situer(id: String) -> void:
	var l := Lecture.lieu(id)
	var s = get_tree().current_scene if is_inside_tree() else null
	if l.is_empty() or s == null or not "terrain" in s:
		return
	s.terrain.situer(l.p, ZOOM_VILLE)
