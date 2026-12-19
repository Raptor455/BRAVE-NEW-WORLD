extends "res://affichage/ecrans/fenetre.gd"

# Compagnies · C (mode pays), comme l'écran V250 (armees.gd, mode « compagnies ») :
# les offres des compagnies libres auprès de vos généraux (30 ou 90 jours), puis le
# suivi de la commission (présence, quinzaines, rupture en deux clics) ; l'onglet
# Mouvements montre les engagements de toutes les couronnes. Agit par commandes.

const Libres = preload("res://simulation/libres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Marche = preload("res://simulation/marche.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Lecture = preload("res://affichage/lecture.gd")
const TL = preload("res://affichage/textes_libres.gd").T

var volet := "offres"
var duree := 30
var rupture := false
var refus := ""
var general := ""   # général auprès duquel on cherche une compagnie

func construire() -> void:
	onglets.add_child(bouton("offres", TL.offres, TL.onglet_aide, Vector2(150, 34), _volet.bind("offres")))
	onglets.add_child(bouton("mouvements", TL.mouvements, TL.mouvements_aide, Vector2(150, 34), _volet.bind("mouvements")))
	actes.add_child(bouton("d30", TL.duree % 30, TL.duree_aide, Vector2(110, 34), _duree.bind(30)))
	actes.add_child(bouton("d90", TL.duree % 90, TL.duree_aide, Vector2(110, 34), _duree.bind(90)))
	for k in ["offres", "mouvements", "d30", "d90"]:
		boutons[k].toggle_mode = true
	# Comme la V250 (armees35, « marche ») : ouvrir l'écran ouvre le marché d'une couronne.
	if monde() != null and pays() != "" and not Libres.ouvert(monde()):
		pilote.essayer("ouvrir_compagnies", {})

func pays() -> String:
	return Couronne.puissance_du_joueur(monde(), joueur()) if monde() != null else ""

func montrer_liste() -> void:
	if monde() == null:
		return
	titre.text = TL.titre
	var p := pays()
	var j := Libres.commission_de(monde(), p) if p != "" else {}
	boutons.offres.text = TL.commission if not j.is_empty() else TL.offres
	boutons.offres.button_pressed = volet == "offres"
	boutons.mouvements.button_pressed = volet == "mouvements"
	var ouvert := Libres.ouvert(monde())
	boutons.d30.visible = ouvert and j.is_empty() and volet == "offres"
	boutons.d90.visible = boutons.d30.visible
	boutons.d30.button_pressed = duree == 30
	boutons.d90.button_pressed = duree == 90
	if refus != "":
		ajouter([TL.refus % refus, "", null, ROUGE])
	if volet == "mouvements":
		_mouvements()
	elif not ouvert:
		ajouter(TL.ferme)
	elif p == "":
		ajouter(TL.pays)
	elif not j.is_empty():
		_suivi(j)
	else:
		_offres(p)

# Généraux de la couronne qui ont au moins une compagnie libre à 420 km.
func generaux(p: String) -> Array:
	var g := []
	for aid in Troupes.armees(monde()):
		if Troupes.armee(monde(), aid).camp == p and Libres.est_general(monde(), aid):
			g.append(aid)
	return g

func _offres(p: String) -> void:
	var gs := generaux(p)
	if general == "" or not gs.has(general):
		general = gs[0] if not gs.is_empty() else ""
	if general == "":
		ajouter(TL.aucune)
		return
	var chef := String(Troupes.armee(monde(), general).get("nom", ""))
	ajouter([TL.aupres % chef, TL.autre_general if gs.size() > 1 else "", _general_suivant.bind(gs) if gs.size() > 1 else null, OR, 20])
	ajouter([TL.formule, "", null, ENCRE.darkened(0.2)])
	var caisse := Lecture.Economie.caisse(monde(), p)
	var n := 0
	for o in Libres.offres(monde(), p):
		var aid: String = Libres.bande(monde(), o.bande).armee
		var km := Libres.distance(monde(), aid, general)
		if km > Libres.GENERAUX_KM:
			continue
		n += 1
		var prime: int = o.prime30 if duree == 30 else o.prime90
		ajouter([TL.offre % [o.nom, _lieu(o.lieu), roundi(km), o.hommes, int(prime * 15.0 / duree)], TL.localiser, _situer.bind(aid), OR])
		if caisse >= prime:
			ajouter([TL.engager % prime, TL.reserve, _engager.bind(o.bande, general)])
		else:
			ajouter([TL.fonds % prime, "", null, ENCRE.darkened(0.3)])
	if n == 0:
		ajouter(TL.aucune)
	ajouter([TL.reserve, "", null, ENCRE.darkened(0.2)])

func _general_suivant(gs: Array) -> void:
	general = gs[(gs.find(general) + 1) % gs.size()]
	rafraichir()

func _suivi(j: Dictionary) -> void:
	var jour := int(Temps.jour(monde()))
	var aid := String(Libres.bande(monde(), j.bande).get("armee", ""))
	var chef := String(Troupes.armee(monde(), j.general).get("nom", ""))
	var passes := (jour - int(j.debut)) % Libres.QUINZAINE
	ajouter([j.nom, "", null, OR, 24])
	ajouter(TL.suivi % [j.titre, int(j.fin) - jour, int(j.duree), Libres.hommes(monde(), j.bande)])
	ajouter([TL.presence % [chef, int(j.presence)], "", null, OR])
	ajouter(_jauge(j.jours, passes))
	var etat := TL.valide
	if int(j.presence) < Libres.PRESENCE_JOURS:
		etat = TL.interrompre if passes - int(j.presence) > 5 else TL.a_assurer % [Libres.PRESENCE_JOURS - int(j.presence), Libres.QUINZAINE - passes]
	ajouter([etat, "", null, OR])
	var paie := jour + Libres.QUINZAINE - passes
	ajouter(TL.verse % [int(j.verse), int(j.prime), Temps.texte_date(float(paie)), int(j.quinzaine)])
	ajouter([TL.rations, "", null, ENCRE.darkened(0.2)])
	var ici := Marche.lieu(monde(), aid)
	ajouter(TL.position % [_lieu(ici) if ici != "" else TL.en_route, ("%.1f" % Libres.distance(monde(), aid, j.general)).replace(".", ","), chef])
	if rupture:
		ajouter([TL.rompre_aide % (int(j.prime) - int(j.verse)), "", null, OR])
		ajouter([TL.confirmer, "", _rompre])
		ajouter([TL.annuler, "", _basculer_rupture])
	else:
		ajouter([TL.voir_compagnie, "", _situer.bind(aid)])
		ajouter([TL.voir_general, "", _situer.bind(j.general)])
		ajouter([TL.rompre, "", _basculer_rupture])

# Quinze cases : jour passé présent (■), absent (□), à venir (·).
func _jauge(jours: Array, passes: int) -> String:
	var s := ""
	for i in Libres.QUINZAINE:
		s += ("■" if bool(jours[i]) else "□") if i < jours.size() and i < passes else "·"
	return s

func _mouvements() -> void:
	var b := Libres.bulletin(monde())
	if b.is_empty():
		ajouter(TL.bulletin_vide)
	for l in b:
		ajouter(TL.bulletin % [Temps.texte_date(float(l[0])), l[1]])

func _lieu(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))

func _volet(v: String) -> void:
	volet = v
	rupture = false
	rafraichir()

func _duree(d: int) -> void:
	duree = d
	rafraichir()

func _basculer_rupture() -> void:
	rupture = not rupture
	rafraichir()

func _agir(type: String, donnees: Dictionary) -> void:
	refus = pilote.essayer(type, donnees)
	rupture = false
	rafraichir()

func _engager(bande: String, general: String) -> void:
	_agir("engager_bande", {"bande": bande, "general": general, "duree": duree})

func _rompre() -> void:
	_agir("rompre_commission", {})

func _situer(aid: String) -> void:
	var p := Marche.position(monde(), aid)
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null and p.size() == 2:
		o.situer(Lecture.depuis_km(p[0], p[1]), 5.0)
