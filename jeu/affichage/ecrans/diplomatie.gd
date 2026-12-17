extends "res://affichage/ecrans/fenetre.gd"

# Écran Diplomatie : 6 boutons (liste, guerre ou paix, alliance, commerce,
# ambassade, fermer). Le joueur choisit une cour, voit ce qu'elle pense
# de lui, et agit sur elle (docs/interface/ecrans.md, section 3).
# En mode compagnie : la faveur auprès de chaque royaume et les guerres en
# cours ; les actes sont ceux d'une couronne, donc grisés avec leur raison.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const ACTES := ["guerre", "alliance", "commerce", "ambassade"]
const ACTES_NATIONS := {"guerre": "guerre_n", "alliance": "traite", "commerce": "traite_n", "ambassade": "mission"}

var nations := false   # liste montrée : cours d'Europe ou nations amérindiennes
var choisie := ""

func construire() -> void:
	onglets.add_child(bouton("liste", T.voir_nations, T.bascule_aide, Vector2(260, 36), basculer))
	for a in ACTES:
		var b := bouton(a, T[a], "", Vector2(0, 40), func(): pass)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 15)
		actes.add_child(b)
	titre.text = T.diplomatie

func basculer() -> void:
	nations = not nations
	choisie = ""
	fermer_detail()

func montrer_liste() -> void:
	boutons.liste.text = T.voir_cours if nations else T.voir_nations
	_griser_actes()
	if nations:
		var n := L.nations()
		for id in n:
			ajouter([n[id].nom, str(n[id].get("nom_propre", "")), _ouvrir_nation.bind(id)])
		return
	var c := L.compagnie_du_joueur(monde(), joueur())
	var moi := L.couronne_montree(monde(), joueur(), mode())
	var cours := L.cours()
	for id in cours:
		var f = L.faveur(monde(), str(c.get("id", "")), id) if not c.is_empty() else null
		var etat := T.faveur_inconnue if f == null else T.faveur % [int(f), L.niveau_faveur(monde(), int(f))]
		if moi.joueur and id != moi.id:
			etat = T.etats.get(L.relation(monde(), moi.id, id), "")
		ajouter(["%s · %s" % [cours[id].nom, etat], T.faveur_aide if f == null else "", _ouvrir_cour.bind(id),
			ROUGE if moi.joueur and L.relation(monde(), moi.id, id) == "guerre" else ENCRE])
	intertitre(T.guerres_cours)
	var g := L.guerres(monde())
	if g.is_empty():
		ajouter(T.aucune_guerre)
	for w in g:
		ajouter(T.une_guerre % [L.cour(w.attaquant).get("nom", w.attaquant), L.cour(w.defenseur).get("nom", w.defenseur), str(w.get("debut", ""))])

func _ouvrir_cour(id: String) -> void:
	choisie = id
	var cour := L.cour(id)
	var lignes: Array = [[cour.nom, "", null, ROUGE], T.souverain % cour.get("souverain", "—"), str(cour.get("situation", "")), [T.relations, "", null, ROUGE]]
	for autre in L.cours():
		if autre != id:
			lignes.append(T.avec % [L.cour(autre).nom, T.etats.get(L.relation(monde(), id, autre), "")])
	ouvrir_detail(lignes)
	_griser_actes()

func _ouvrir_nation(id: String) -> void:
	choisie = id
	var n: Dictionary = L.nations()[id]
	ouvrir_detail([[n.nom, "", null, ROUGE], str(n.get("nom_propre", "")), T.chef % n.get("chef", "—"),
		T.langue % n.get("langue", "—"), T.villages % n.get("villages", []).size()])
	_griser_actes()

# Aucun acte n'agit encore : chacun dit pourquoi au survol.
func _griser_actes() -> void:
	var moi := L.couronne_montree(monde(), joueur(), mode())
	for a in ACTES:
		boutons[a].text = T[ACTES_NATIONS[a]] if nations else T[a]
		var raison := T.mode_pays if not moi.joueur else (T.pas_branche_n if nations else T.pas_branche)
		if moi.joueur and choisie == "":
			raison = T.choisir_cour
		griser(a, raison)
	if not nations and moi.joueur and choisie != "" and L.relation(monde(), moi.id, choisie) == "guerre":
		boutons.guerre.text = T.paix

func _process(dt: float) -> void:
	if not _detail:
		choisie = ""
	super(dt)
