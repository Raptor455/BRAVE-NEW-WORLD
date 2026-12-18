extends "res://affichage/ecrans/fenetre.gd"

# Écran Diplomatie : 6 boutons (liste, guerre ou paix, alliance, commerce,
# ambassade, fermer). Le joueur choisit une cour, voit ce qu'elle pense
# de lui, et agit sur elle (docs/interface/ecrans.md, section 3).
# En mode compagnie : la faveur auprès de chaque royaume et les guerres en
# cours ; les actes sont ceux d'une couronne, donc grisés avec leur raison.
# En mode couronne : Guerre (ou Paix) et Alliance s'ouvrent sur leurs
# conditions, puis la signature envoie l'ordre du domaine de la diplomatie.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const EcranNations = preload("res://affichage/ecrans/nations.gd")

signal ouvrir(nom: String)   # la scène ouvre un autre écran (Traité → fiche de la nation)
const ACTES := ["guerre", "alliance", "commerce", "ambassade"]
const ACTES_NATIONS := {"guerre": "guerre_n", "alliance": "traite", "commerce": "traite_n", "ambassade": "mission"}

var nations := false   # liste montrée : cours d'Europe ou nations amérindiennes
var choisie := ""
var _ordre := {}       # dernier ordre signé : {type, journal (taille du journal avant)}
const OR_PAIX := 100   # indemnité proposée en un clic ; le détail chiffré viendra avec le trésor

func construire() -> void:
	onglets.add_child(bouton("liste", T.voir_nations, T.bascule_aide, Vector2(260, 36), basculer))
	for a in ACTES:
		var b := bouton(a, T[a], "", Vector2(0, 40), _acte.bind(a))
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
		var etat := T.faveur_inconnue if f == null else T.faveur % [int(f.n), f.texte]
		if moi.joueur:
			etat = T.votre_couronne if id == moi.id else T.etats.get(L.relation(monde(), moi.id, id), "")
		ajouter(["%s · %s" % [cours[id].nom, etat], T.faveur_aide if f == null else "", _ouvrir_cour.bind(id),
			ROUGE if moi.joueur and L.relation(monde(), moi.id, id) == "guerre" else ENCRE])
	var suite := _suite_de_l_ordre(moi.id)
	if suite != "":
		ajouter([suite, "", null, ROUGE])
	intertitre(T.guerres_cours)
	var g := L.guerres(monde())
	if g.is_empty():
		ajouter(T.aucune_guerre)
	for w in g:
		ajouter(T.une_guerre % [L.cour(w.attaquant).get("nom", w.attaquant), L.cour(w.defenseur).get("nom", w.defenseur), str(w.get("debut", ""))])
	var chronique := L.chronique(monde())
	if not chronique.is_empty():
		intertitre(T.chronique)
	for x in chronique:
		ajouter("%s : %s" % x)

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

# Chaque acte grisé dit pourquoi au survol.
func _griser_actes() -> void:
	var moi := L.couronne_montree(monde(), joueur(), mode())
	var maitre: bool = moi.joueur and L.couronne_du_joueur(monde(), joueur()) == moi.id
	for a in ACTES:
		boutons[a].text = T[ACTES_NATIONS[a]] if nations else T[a]
		var raison := T.mode_pays if not moi.joueur else (T.pas_branche_n if nations else T.pas_branche)
		if maitre and not nations:
			raison = {"guerre": "", "alliance": "", "commerce": T.pas_commerce, "ambassade": T.pas_ambassade}[a]
		if nations:   # ordres aux nations : couronne ou compagnie, dans la fiche de la nation
			raison = {"guerre": T.n_guerre, "alliance": "", "commerce": T.n_fourrures, "ambassade": T.n_mission}[a]
			if raison == "" and choisie == "":
				raison = T.n_choisir
		if moi.joueur and (choisie == "" or choisie == moi.id) and raison in ["", T.pas_branche]:
			raison = T.choisir_cour
		griser(a, raison)
		if raison == "":
			boutons[a].tooltip_text = T.n_ordres if nations else T[a + "_aide"]
	if not nations and moi.joueur and choisie != "" and L.relation(monde(), moi.id, choisie) == "guerre":
		boutons.guerre.text = T.paix
	if not nations and moi.joueur and choisie != "" and L.relation(monde(), moi.id, choisie) == "alliance":
		boutons.alliance.text = T.rompre

# Conditions de l'acte, puis la signature (une ligne du détail).
func _acte(a: String) -> void:
	if nations:
		EcranNations.demandee = choisie
		ouvrir.emit("nations")
		return
	var moi: String = L.couronne_du_joueur(monde(), joueur())
	var nom: String = L.cour(choisie).get("nom", choisie)
	var rel := L.relation(monde(), moi, choisie)
	var lignes: Array = []
	if a == "guerre" and rel == "guerre":
		lignes = [[T.paix_titre % nom, "", null, ROUGE], T.paix_aide,
			[T.paix_sans, "", _signer.bind("proposer_paix", {"par": moi, "contre": choisie, "or": 0})],
			[T.paix_offrir % OR_PAIX, "", _signer.bind("proposer_paix", {"par": moi, "contre": choisie, "or": OR_PAIX})],
			[T.paix_exiger % OR_PAIX, "", _signer.bind("proposer_paix", {"par": moi, "contre": choisie, "or": -OR_PAIX})]]
	elif a == "guerre":
		var cout := L.cout_guerre(monde(), moi, choisie)
		var motif := str(cout.texte)
		lignes = [[T.guerre_titre % nom, "", null, ROUGE], motif.left(1).to_upper() + motif.substr(1),
			T.guerre_cout % cout.reputation if cout.reputation > 0 else T.guerre_sans_cout,
			[T.signer, "", _signer.bind("declarer_guerre", {"par": moi, "contre": choisie}), ROUGE]]
	elif rel == "alliance":
		lignes = [[T.rompre_titre % nom, "", null, ROUGE], [T.signer, "", _signer.bind("rompre_alliance", {"par": moi, "avec": choisie}), ROUGE]]
	else:
		lignes = [[T.alliance_titre % nom, "", null, ROUGE], T.alliance_conditions,
			[T.signer, "", _signer.bind("proposer_alliance", {"par": moi, "a": choisie}), ROUGE]]
	ouvrir_detail(lignes)
	_griser_actes()

func _signer(type: String, donnees: Dictionary) -> void:
	_ordre = {"type": type, "journal": pilote.partie.journal.size()}
	var refus: String = pilote.envoyer(type, donnees)
	if refus != "":
		_ordre = {}
	ouvrir_detail([[T.envoye if refus == "" else T.refuse % refus, "", null, ROUGE]])

# Ce qu'est devenu le dernier ordre signé ici : refusé par le domaine au pas
# suivant (journal de la partie), ou appliqué, avec la réponse de la cour.
func _suite_de_l_ordre(par: String) -> String:
	if _ordre.is_empty():
		return ""
	var journal: Array = pilote.partie.journal
	for i in range(_ordre.journal, journal.size()):
		var j: Dictionary = journal[i]
		if j.commande.joueur != joueur() or j.commande.type != _ordre.type:
			continue
		if str(j.refus) != "":
			return T.refuse % j.refus
		if _ordre.type in ["proposer_alliance", "proposer_paix"]:
			var r = L.reponse(monde(), par)
			return T.reponse_ok if r == "" else T.reponse_non % r
		return T.execute
	return T.envoye

func _process(dt: float) -> void:
	if not _detail:
		choisie = ""
	super(dt)
