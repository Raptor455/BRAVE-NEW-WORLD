extends "res://affichage/ecrans/fenetre.gd"

# Écran Journal (bouton 4, U) : les dépêches du joueur, les plus récentes
# d'abord, en billets datés comme l'ancien registre (jeu/depeches.gd) :
# Guerre, Troupes, Trésor, Affaires. Les onglets filtrent par rubrique ; un clic sur
# une dépêche montre son lieu ou son armée sur la carte. « Pauses » choisit les
# rubriques qui suspendent le temps ; « Registres » mène au journal des marches
# (départs, haltes, arrivées, jeu/registre.gd) et à la chronique de la guerre.

const TV = preload("res://affichage/textes.gd").T
const TD = preload("res://affichage/textes_depeches.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Depeches = preload("res://affichage/lecture_depeches.gd")
const Reglages = preload("res://affichage/reglages.gd")
const TT = preload("res://affichage/textes_temps.gd").T
const Arrets = preload("res://affichage/calques/85_temps.gd")
const ZOOM_VOIR := 4.5

var filtre := ""       # rubrique montrée, « » pour toutes

func construire() -> void:
	onglets.add_child(bouton("toutes", TD.toutes, TD.filtre_aide, Vector2(78, 34), choisir.bind("")))
	for r in Depeches.RUBRIQUES:
		onglets.add_child(bouton(r, TD.rubriques[r], TD.filtre_aide, Vector2(78, 34), choisir.bind(r)))
	actes.add_child(bouton("pauses", TD.pauses, TD.pauses_aide, Vector2(160, 36), ouvrir_pauses))
	actes.add_child(bouton("registres", TD.registres, TD.registres_aide, Vector2(130, 36), ouvrir_registres))
	choisir("")

func choisir(r: String) -> void:
	filtre = r
	for k in ["toutes"] + Depeches.RUBRIQUES:
		H.allumer(boutons[k], k == (r if r != "" else "toutes"))
	fermer_detail()

func camp() -> String:
	return Lecture.camp_du_joueur(monde(), joueur(), mode())

func montrer_liste() -> void:
	titre.text = TV.journal_titre
	var c := camp()
	var toutes := Depeches.depeches(monde(), c)
	var liste := toutes.filter(func(d): return filtre == "" or d.rubrique == filtre)
	if liste.is_empty():
		ajouter(TV.journal_vide if toutes.is_empty() else TD.vide_rubrique)
	for d in liste:
		ajouter([TD.billet_tete % [Depeches.date(d), TD.rubriques[d.rubrique]], "", null, OR, 14])
		_depeche(d.texte, c)

# Une dépêche : cliquable si elle nomme une armée du camp ou un lieu.
func _depeche(texte_: String, c: String, lignes = null) -> void:
	var cible := Depeches.cible(monde(), c, texte_)
	var l = [texte_, TD.voir_aide, voir.bind(cible)] if not cible.is_empty() else texte_
	if lignes is Array:
		lignes.append(l)
	else:
		ajouter(l)

# Montre la cible sur la carte : centre sur le lieu, ou choisit l'armée et la centre.
func voir(cible: Dictionary) -> void:
	var s = get_tree().current_scene if is_inside_tree() else null
	if s == null or not "terrain" in s:
		return
	var p = null
	if cible.has("armee"):
		p = Lecture.position_armee(monde(), cible.armee)
		if "pions" in s:
			s.pions.choisir(cible.armee)
	elif cible.has("lieu"):
		p = Lecture.lieu(cible.lieu).get("p")
	if p is Vector2 and p.is_finite():
		s.terrain.situer(p, ZOOM_VOIR)

func ouvrir_pauses() -> void:
	# Avancer jusqu'à une date, comme le registre de la V250 (U).
	var lignes := [[TT.avancer, "", null, OR, 20],
		[TT.jusqu_demain, TT.jusqu_demain_aide, _avancer.bind(1)],
		[TT.sept_jours, TT.sept_jours_aide, _avancer.bind(7)],
		[TD.pauses_titre, "", null, OR, 20]]
	for r in Depeches.RUBRIQUES:
		lignes.append([TD.pause_ligne % [TD.rubriques[r], TD.oui if Reglages.pause(r) else TD.non],
			TD.pause_ligne_aide, _basculer.bind(r)])
	lignes.append([TT.pauses_temps, "", null, OR, 20])
	for r in TT.rubriques:
		lignes.append([TD.pause_ligne % [TT.rubriques[r], TD.oui if Reglages.pause(r) else TD.non],
			TD.pause_ligne_aide, _basculer.bind(r)])
	lignes.append([TD.pauses_note, "", null, Color(PAPIER, 0.6), 15])
	ouvrir_detail(lignes)

func _basculer(r: String) -> void:
	Reglages.basculer_pause(r)
	ouvrir_pauses()

func _avancer(jours: int) -> void:
	if pilote != null:
		Arrets.avancer_de(pilote, jours)

func ouvrir_registres() -> void:
	ouvrir_detail([[TD.registres, "", null, OR, 20],
		[TD.marches + " ›", TD.marches_aide, ouvrir_marches],
		[TD.chronique + " ›", TD.chronique_aide, ouvrir_chronique]])

var seule_choisie := false   # journal des marches : seulement l'armée choisie sur la carte

func ouvrir_marches() -> void:
	var s = get_tree().current_scene if is_inside_tree() else null
	var choisie: String = str(s.pions.choisi) if s != null and "pions" in s else ""
	var lignes := [[TD.marches, "", null, OR, 20],
		[TD.filtre_marches % (TD.armee_choisie if seule_choisie else TD.toutes_armees), TD.filtre_marches_aide, _basculer_marches]]
	var l := Depeches.marches(monde(), camp())
	if seule_choisie:
		l = l.filter(func(x): return x.armee == choisie)
	if l.is_empty():
		lignes.append([TD.marches_vide, "", null, Color(PAPIER, 0.7), 15])
	for x in l:
		lignes.append([x.tete, "", null, OR, 14])
		lignes.append([x.texte, TD.voir_aide, voir.bind({"armee": x.armee} if x.vivante else {"lieu": x.lieu})])
	ouvrir_detail(lignes)

func _basculer_marches() -> void:
	seule_choisie = not seule_choisie
	ouvrir_marches()

func ouvrir_chronique() -> void:
	var lignes := [[TD.chronique_titre, "", null, OR, 20]]
	var c := Depeches.chronique(monde())
	if c.is_empty():
		lignes.append(TD.chronique_vide)
	for d in c:
		lignes.append([Depeches.date(d), "", null, OR, 14])
		_depeche(d.texte, "", lignes)
	ouvrir_detail(lignes)
