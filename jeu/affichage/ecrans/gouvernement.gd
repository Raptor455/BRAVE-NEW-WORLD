extends "res://affichage/ecrans/fenetre.gd"

# Écran Gouvernement : 4 boutons (Trésor, Royaume, Outre-mer, Fermer).
# Le joueur voit si son royaume s'enrichit ou s'appauvrit, et prend la
# décision qui l'attend (docs/interface/ecrans.md, section 2).
# En mode compagnie, il lit le royaume où se tient sa compagnie.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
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
	vider()
	if not c.joueur:
		ajouter([T.lecture_seule, "", null, Color(ENCRE, 0.7)])
	call("_" + onglet, c.id, cour)

func _tresor(p: String, _cour: Dictionary) -> void:
	var t := L.tresor(monde(), p)
	intertitre((T.or_depart if t.depart else T.or) % t.or)
	ajouter([T.solde, T.solde_aide])
	intertitre(T.a_decider)
	ajouter(T.rien_a_decider)
	intertitre(T.finances)
	for f in T.lignes_finances:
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
		ajouter([l.nom, str(l.get("note", "")), ouvrir_detail.bind([
			T.lieu_detail % [l.nom, T.taille[clampi(int(l.taille), 0, 4)], T.port if l.port else ""],
			str(l.get("note", ""))])])
