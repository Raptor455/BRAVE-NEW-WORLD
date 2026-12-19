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
const C = preload("res://affichage/ecrans/textes_couronnes.gd").C

signal ouvrir(nom: String)   # la scène ouvre un autre écran (Traité → fiche de la nation)
const ACTES := ["guerre", "alliance", "commerce", "ambassade"]
const ACTES_NATIONS := {"guerre": "guerre_n", "alliance": "traite", "commerce": "traite_n", "ambassade": "mission"}

var nations := false   # liste montrée : cours d'Europe ou nations amérindiennes
var choisie := ""
var _ordre := {}       # dernier ordre signé : {type, journal (taille du journal avant)}
var _mois := 12        # durée choisie pour un traité (6, 12, 24, 60)

func construire() -> void:
	onglets.add_child(bouton("liste", T.voir_nations, T.bascule_aide, Vector2(260, 36), basculer))
	for a in ACTES:
		var b := bouton(a, T[a], "", Vector2(0, 40), _acte.bind(a))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 12)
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
	if moi.joueur and L.couronne_du_joueur(monde(), joueur()) == moi.id:
		var attente := []
		for id in cours:
			for p in L.propositions(monde(), moi.id, id):
				attente.append([C.propositions_de % [cours[id].nom, p.texte], "", _ouvrir_cour.bind(id), ROUGE])
		if not attente.is_empty():
			intertitre(C.a_repondre)
			for x in attente:
				ajouter(x)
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
	var moi: String = L.couronne_du_joueur(monde(), joueur())
	if moi != "" and moi != id and mode() == "couronne":
		_fiche(moi, id)
		_griser_actes()
		return
	var cour := L.cour(id)
	var lignes: Array = [[cour.nom, "", null, ROUGE], T.souverain % cour.get("souverain", "—"), str(cour.get("situation", "")), [T.relations, "", null, ROUGE]]
	for autre in L.cours():
		if autre != id:
			lignes.append(T.avec % [L.cour(autre).nom, T.etats.get(L.relation(monde(), id, autre), "")])
	ouvrir_detail(lignes)
	_griser_actes()

# Fiche complète d'une cour pour la couronne jouée (Alliances et conflits de la V250),
# avec ses propositions à accepter ou refuser en tête.
func _fiche(moi: String, id: String) -> void:
	var f := L.fiche_cour(monde(), moi, id)
	var lignes: Array = [[L.cour(id).nom, "", null, ROUGE], f.titre, f.sous]
	for p in L.propositions(monde(), moi, id):
		var appel: bool = p.texte.begins_with(C.prop_appel.get_slice("%", 0))
		lignes.append([p.texte, "", null, ROUGE])
		lignes.append([C.secourir if appel else C.accepter, "", _signer.bind("repondre_proposition", {"par": moi, "id": p.id, "oui": true})])
		lignes.append([C.decliner if appel else C.refuser, C.decliner_aide if appel else "", _signer.bind("repondre_proposition", {"par": moi, "id": p.id, "oui": false}), ROUGE])
	for x in f.lignes:
		lignes.append(["%s : %s" % [x[0], x[1]], "", null, ROUGE if x[2] else ENCRE])
	for n in f.notes:
		lignes.append([n, "", null, OR])
	ouvrir_detail(lignes)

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
			raison = ""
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
	if a == "commerce":
		lignes = _commerce(moi, nom)
	elif a == "ambassade":
		lignes = _ambassade(moi, nom)
	elif a == "guerre" and rel == "guerre":
		lignes = [[T.paix_titre % nom, "", null, ROUGE], T.paix_aide, C.paix_note]
		for o in L.paix_possibles(monde(), moi, choisie):
			lignes.append([o.texte, "", _signer.bind("proposer_paix", {"par": moi, "contre": choisie, "or": o.or, "villes": o.villes}),
				ENCRE if o.accepte else ROUGE])
	elif a == "guerre":
		var cout := L.cout_guerre(monde(), moi, choisie)
		var motif := str(cout.texte)
		var f := L.fiche_cour(monde(), moi, choisie)
		lignes = [[T.guerre_titre % nom, "", null, ROUGE], motif.left(1).to_upper() + motif.substr(1),
			T.guerre_cout % cout.reputation if cout.reputation > 0 else T.guerre_sans_cout]
		for x in f.lignes:
			if x[0] in [C.renforts, C.traite_en_cours, C.treve]:
				lignes.append(["%s : %s" % [x[0], x[1]], "", null, ROUGE if x[2] else ENCRE])
		for n in f.notes:
			if n.begins_with(C.mefiance.get_slice("%", 0)):
				lignes.append([n, "", null, OR])
		lignes.append([T.signer, "", _signer.bind("declarer_guerre", {"par": moi, "contre": choisie}), ROUGE])
	elif rel == "alliance":
		lignes = [[T.rompre_titre % nom, "", null, ROUGE], [T.signer, "", _signer.bind("rompre_alliance", {"par": moi, "avec": choisie}), ROUGE]]
	else:
		lignes = [[T.alliance_titre % nom, "", null, ROUGE], T.alliance_conditions,
			[T.signer, "", _signer.bind("proposer_alliance", {"par": moi, "a": choisie}), ROUGE]]
	ouvrir_detail(lignes)
	_griser_actes()

# Traités et commerce (bloc 171) : durée, trois traités avec l'avis de la cour,
# offre en attente, dénonciation, embargo.
func _commerce(moi: String, nom: String) -> Array:
	var lignes: Array = [[C.commerce_titre % nom, "", null, ROUGE]]
	var o := L.offre_traite(monde(), moi, choisie)
	var e: Dictionary = monde().etat.diplomatie
	var t = L.Cours.traite(e, moi, choisie)
	if not o.is_empty():
		lignes.append([(C.offre_recue if o.recue else C.offre_envoyee) % o.texte, "", null, OR])
		if o.recue:
			lignes.append([C.accepter, "", _signer.bind("repondre_traite", {"par": moi, "id": o.id, "action": "accepter"})])
			lignes.append([C.refuser, "", _signer.bind("repondre_traite", {"par": moi, "id": o.id, "action": "refuser"}), ROUGE])
		else:
			lignes.append([C.retirer, "", _signer.bind("repondre_traite", {"par": moi, "id": o.id, "action": "retirer"}), ROUGE])
	elif t != null:
		var f := L.fiche_cour(monde(), moi, choisie)
		for x in f.lignes:
			if x[0] in [C.traite_en_cours, C.reglement] or String(x[0]).begins_with(C.livraison_recue.get_slice("%", 0)):
				lignes.append(["%s : %s" % [x[0], x[1]], "", null, ROUGE if x[2] and x[0] not in [C.traite_en_cours, C.reglement] else ENCRE])
		lignes.append([C.denoncer, C.denoncer_aide, _signer.bind("denoncer_traite", {"par": moi, "avec": choisie}), ROUGE])
	else:
		lignes.append([C.duree % _mois, "", _changer_duree])
		for x in L.traites_possibles(monde(), moi, choisie, _mois):
			if x.raison == "":
				lignes.append([x.texte, x.aide, _signer.bind("proposer_traite", {"par": moi, "a": choisie, "clauses": x.clauses})])
			else:
				lignes.append([x.texte + " · " + x.raison, x.aide, null, ROUGE])
	if L.Cours.embargo(e, moi, choisie):
		lignes.append([C.embargo_lever, "", _signer.bind("embargo", {"par": moi, "contre": choisie, "lever": true})])
	elif t == null and L.relation(monde(), moi, choisie) != "guerre":
		lignes.append([C.embargo_decreter, C.embargo_aide, _signer.bind("embargo", {"par": moi, "contre": choisie}), ROUGE])
	return lignes

func _changer_duree() -> void:
	_mois = {6: 12, 12: 24, 24: 60, 60: 6}[_mois]
	_acte("commerce")

# Ambassade (60 or, trois clôtures) et ligue défensive contre cette cour.
func _ambassade(moi: String, nom: String) -> Array:
	var e: Dictionary = monde().etat.diplomatie
	var lignes: Array = [[C.ambassade_titre % nom, "", null, ROUGE]]
	var route: bool = L.Cours.co(e).ambassades.has(moi + ">" + choisie)
	if route:
		lignes.append([C.ambassade_route % L.date(L.Cours.co(e).ambassades[moi + ">" + choisie]), "", null, OR])
	elif L.relation(monde(), moi, choisie) == "guerre":
		lignes.append([C.envoyer + " · " + L.Dip.T.AM_GUERRE, C.envoyer_aide, null, ROUGE])
	else:
		lignes.append([C.envoyer, C.envoyer_aide, _signer.bind("ambassade", {"par": moi, "a": choisie})])
	if L.Cours.ligue_contre(e, choisie).has(moi):
		lignes.append([C.ligue_quitter, C.ligue_aide, _signer.bind("ligue", {"par": moi, "contre": choisie, "quitter": true})])
	elif L.Cours.eligible(e, L.Dip, moi, choisie):
		var menace: int = L.Cours.regard(monde(), L.Dip, moi, choisie).danger
		lignes.append([C.ligue_rejoindre % menace, C.ligue_aide, _signer.bind("ligue", {"par": moi, "contre": choisie}), ENCRE if menace >= 45 else ROUGE])
	return lignes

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
		if _ordre.type in ["proposer_alliance", "proposer_paix", "proposer_traite", "repondre_proposition", "repondre_traite",
				"denoncer_traite", "ambassade", "ligue"]:
			var r = L.reponse(monde(), par)
			return T.reponse_ok if r == "" else T.reponse_non % r
		return T.execute
	return T.envoye

func _process(dt: float) -> void:
	if not _detail:
		choisie = ""
	super(dt)
