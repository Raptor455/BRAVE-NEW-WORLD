extends "res://affichage/ecrans/fenetre.gd"

# Écran Gouvernement : 4 boutons (Trésor, Royaume, Outre-mer, Fermer).
# Le joueur voit si son royaume s'enrichit ou s'appauvrit, et prend la
# décision qui l'attend (docs/interface/ecrans.md, section 2).
# En mode compagnie, il lit le royaume où se tient sa compagnie.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const Caisse = preload("res://affichage/lecture_caisse.gd")
const ONGLETS := ["tresor", "royaume", "outre_mer"]

var onglet := "tresor"

func construire() -> void:
	for o in ONGLETS:
		onglets.add_child(bouton(o, T[o], "", Vector2(128, 36), choisir.bind(o)))
	actes.visible = false

func choisir(o: String) -> void:
	onglet = o
	fermer_detail()

func montrer_liste() -> void:
	var c := L.couronne_montree(monde(), joueur(), mode())
	var cour := L.cour(c.id)
	titre.text = "%s · %s" % [T.gouvernement, cour.get("nom", c.id)]
	for o in ONGLETS:
		boutons[o].add_theme_stylebox_override("normal", style(OR if o == onglet else CUIR_CLAIR, OR, 1, 1, 1, 1))
		boutons[o].add_theme_color_override("font_color", CUIR if o == onglet else PAPIER)
	if not c.joueur:
		ajouter([T.lecture_seule, "", null, Color(ENCRE, 0.7)])
	call("_" + onglet, c.id, cour)

func _tresor(p: String, _cour: Dictionary) -> void:
	var t := L.tresor(monde(), p)
	intertitre((T.or_depart if t.depart else T.or) % t.or)
	var b := L.budget(monde(), p)
	if b.is_empty():
		ajouter([T.solde, T.solde_aide])
	else:
		ajouter([T.solde_du_mois % b.solde, T.recettes_charges % [b.recettes, b.depenses]])
	var prevue := Caisse.prevision(monde(), p, false)
	if not prevue.is_empty():
		intertitre(Caisse.TC.titre)
		ajouter([{"dessin": "res://affichage/ecrans/courbe_tresor.gd", "valeurs": prevue}])
		ajouter([Caisse.verdict(prevue), "", null, ROUGE if prevue.sous_zero >= 0 and prevue.sous_zero <= 90 else OR])
	intertitre(T.a_decider)
	ajouter(T.rien_a_decider)
	intertitre(T.finances)
	var impot := L.impot(monde(), p)
	for f in T.lignes_finances:
		if f == T.lignes_finances[0] and impot != "":
			ajouter([T.impot % T.niveaux_impot.get(impot, impot), T.impot_aide])
		else:
			ajouter([f + " : —", T.finance_aide])

func _royaume(p: String, cour: Dictionary) -> void:
	ajouter(T.souverain % cour.get("souverain", "—"))
	var capitale := ""
	var villes := L.provinces(p, false)
	for l in villes:
		if l.id == cour.get("capitale"):
			capitale = l.nom
	ajouter(T.capitale % capitale)
	ajouter([T.stabilite, T.stabilite_aide])
	intertitre(T.provinces % villes.size())
	_lieux(villes)

func _outre_mer(p: String, _cour: Dictionary) -> void:
	var colonies := L.provinces(p, true)
	intertitre(T.colonies % colonies.size())
	_lieux(colonies)
	var flottes := L.flottes(p)
	intertitre(T.flottes % flottes.size())
	for f in flottes:
		var navires := []
		for n in f.navires:
			var genre: String = T.types_navires.get(n, n)
			navires.append("%d %s" % [f.navires[n], genre if f.navires[n] > 1 else genre.trim_suffix("s").trim_suffix("x")])
		ajouter(T.navires % [f.nom, L.nom_lieu(f.port), ", ".join(navires)])

func _lieux(lieux: Array) -> void:
	for l in lieux:
		var detail := T.lieu_detail % [l.nom, L.nature(l), T.port if l.port else ""]
		ajouter([l.nom, str(l.get("note", "")), ouvrir_detail.bind([detail, str(l.get("note", ""))])])
