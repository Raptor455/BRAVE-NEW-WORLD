extends "res://tests/cas.gd"

# Écrans Gouvernement (4 boutons) et Diplomatie (6 boutons) : le compte de
# la maquette, chaque bouton gardé branché ou grisé avec sa raison, et
# l'état de la partie inchangé par la lecture.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const L = preload("res://affichage/ecrans/couronnes_lecture.gd")

class FauxPilote:
	var partie
	var joueur := "j1"
	var mode := "compagnie"
	func envoyer(type: String, donnees: Dictionary) -> String:
		return partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)

func _pilote(mode := "compagnie"):
	var p := FauxPilote.new()
	p.mode = mode
	p.partie = Partie.new(1607)
	p.partie.soumettre(Commande.creer("creer_compagnie", "j1", 0,
		{"nom": "Compagnie de Picardie", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens"}), "j1")
	p.partie.pas()
	return p

func _ouvrir(nom: String, pilote) -> Control:
	var e: Control = load("res://affichage/ecrans/%s.tscn" % nom).instantiate()
	e.pilote = pilote
	Engine.get_main_loop().root.add_child(e)
	return e

func _boutons_sans_raison(e: Control) -> Array:
	var sans := []
	for cle in e.boutons:
		var b: Button = e.boutons[cle]
		if b.disabled and b.tooltip_text == "":
			sans.append(cle)
	return sans

func test_gouvernement_quatre_boutons() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir("gouvernement", p)
	egal(e.compte_boutons(), 4, "Boutons :")
	verifier(e.titre.text.contains("France"), "Amiens est français : %s" % e.titre.text)
	for o in ["tresor", "royaume", "outre_mer"]:
		e.choisir(o)
		verifier(e.liste.get_child_count() > 2, "Onglet %s vide" % o)
	e.choisir("royaume")
	verifier(e.liste.get_children().any(func(n): return n is Label and n.text.contains("Paris")), "Capitale absente")
	egal(_boutons_sans_raison(e), [], "Grisés sans raison :")
	egal(p.partie.monde.vers_dict(), avant, "État changé par l'écran :")
	e.free()

func test_diplomatie_six_boutons() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir("diplomatie", p)
	egal(e.compte_boutons(), 6, "Boutons :")
	for a in e.ACTES:
		verifier(e.boutons[a].disabled, "Acte %s actif en mode compagnie" % a)
	egal(_boutons_sans_raison(e), [], "Grisés sans raison :")
	e._ouvrir_cour("esp")
	verifier(e._detail and e.liste.get_child(0).text == e.T.retour, "Détail d'une cour sans retour")
	e.fermer_detail()
	e.basculer()
	egal(e.liste.get_child_count(), L.nations().size(), "Nations listées :")
	egal(p.partie.monde.vers_dict(), avant, "État changé par l'écran :")
	e.free()

func test_lecture_situation_de_1607() -> void:
	egal(L.relation(null, "fra", "hol"), "alliance", "France–Provinces-Unies :")
	egal(L.relation(null, "hol", "esp"), "paix", "Cessez-le-feu de 1607 :")
	egal(L.tresor(null, "fra"), {"or": 700, "depart": true}, "Trésor de la France :")
	var monde = _pilote().partie.monde
	egal(L.tresor(monde, "fra").depart, false, "Trésor lu dans l'économie :")
	verifier(L.budget(monde, "fra").has("solde"), "Budget de la France absent")
	egal(L.impot(monde, "fra"), "norm", "Impôt de départ :")
	verifier(L.provinces("fra", true).size() >= 1, "Port-Royal absent de l'outre-mer français")
	egal(L.faveur(null, "c1", "fra"), null, "Faveur avant la diplomatie :")

func test_mode_couronne_sans_royaume() -> void:
	var e := _ouvrir("diplomatie", _pilote("couronne"))
	for a in e.ACTES:
		verifier(e.boutons[a].tooltip_text == e.T.choisir_cour, "Acte %s : %s" % [a, e.boutons[a].tooltip_text])
	e._ouvrir_cour("esp")
	verifier(e.boutons.guerre.tooltip_text == e.T.pas_branche, "Raison en mode couronne : %s" % e.boutons.guerre.tooltip_text)
	e.free()
	var g := _ouvrir("gouvernement", _pilote("couronne"))
	verifier(not g.liste.get_children().any(func(n): return n is Label and n.text == g.T.lecture_seule), "Texte du mode compagnie en mode couronne")
	g.free()

func test_outre_mer_hors_d_europe() -> void:
	var noms := L.provinces("por", true).map(func(l): return l.id)
	verifier(noms.size() > 5, "Outre-mer portugais : %s" % [noms])
	verifier(L.provinces("esp", false).all(func(l): return float(l.lat) > 34.0), "Canaries rangées en Europe")

func _signer(e: Control) -> void:
	for n in e.liste.get_children():
		if n is Button and n.text == e.T.signer:
			n.pressed.emit()
			return
	echecs.append("Pas de ligne « Signer »")

func test_mode_couronne_signe_guerre_puis_alliance() -> void:
	var p = _pilote("couronne")
	p.partie.monde.etat.diplomatie.maitres["fra"] = "j1"
	var e := _ouvrir("diplomatie", p)
	e._ouvrir_cour("esp")
	verifier(not e.boutons.guerre.disabled and not e.boutons.alliance.disabled, "Actes grisés pour le roi de France")
	verifier(e.boutons.commerce.disabled and e.boutons.commerce.tooltip_text != "", "Commerce sans raison")
	e._acte("guerre")
	_signer(e)
	p.partie.pas()
	egal(L.relation(p.partie.monde, "fra", "esp"), "guerre", "Après la déclaration :")
	verifier(L.guerres(p.partie.monde).any(func(g): return g.attaquant == "fra" and g.defenseur == "esp"), "Guerre France–Espagne absente")
	e.fermer_detail()
	e._ouvrir_cour("esp")
	egal(e.boutons.guerre.text, e.T.paix, "Bouton en guerre :")
	e._ouvrir_cour("ang")
	e._acte("alliance")
	_signer(e)
	p.partie.pas()
	verifier(L.reponse(p.partie.monde, "fra") != null, "Pas de réponse de l'Angleterre")
	e.fermer_detail()
	verifier(e.liste.get_child(7).text.begins_with("Votre démarche"), "Réponse non montrée : %s" % e.liste.get_child(7).text)
	e._ouvrir_cour("ang")
	e._acte("alliance")
	_signer(e)
	p.partie.pas()
	e.fermer_detail()
	egal(e.liste.get_child(7).text.begins_with(e.T.refuse.left(14)), true, "Second envoi dans le mois non refusé : %s" % e.liste.get_child(7).text)
	e.free()
