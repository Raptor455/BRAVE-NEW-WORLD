extends "res://affichage/ecrans/fenetre.gd"

# Écran Journal (bouton 4, U) : les dépêches du joueur, les plus récentes
# d'abord, en billets datés comme l'ancien registre (jeu/depeches.gd) :
# Guerre, Troupes, Trésor, Affaires. Les onglets filtrent par rubrique ;
# « Pauses » choisit les rubriques qui suspendent le temps à leur arrivée.

const TV = preload("res://affichage/textes.gd").T
const TD = preload("res://affichage/textes_depeches.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Depeches = preload("res://affichage/lecture_depeches.gd")
const Reglages = preload("res://affichage/reglages.gd")
const TT = preload("res://affichage/textes_temps.gd").T
const Arrets = preload("res://affichage/calques/85_temps.gd")

var filtre := ""       # rubrique montrée, « » pour toutes

func construire() -> void:
	onglets.add_child(bouton("toutes", TD.toutes, TD.filtre_aide, Vector2(78, 34), choisir.bind("")))
	for r in Depeches.RUBRIQUES:
		onglets.add_child(bouton(r, TD.rubriques[r], TD.filtre_aide, Vector2(78, 34), choisir.bind(r)))
	actes.add_child(bouton("pauses", TD.pauses, TD.pauses_aide, Vector2(160, 36), ouvrir_pauses))
	choisir("")

func choisir(r: String) -> void:
	filtre = r
	for k in ["toutes"] + Depeches.RUBRIQUES:
		H.allumer(boutons[k], k == (r if r != "" else "toutes"))
	fermer_detail()

func montrer_liste() -> void:
	titre.text = TV.journal_titre
	var toutes := Depeches.depeches(monde(), Lecture.camp_du_joueur(monde(), joueur(), mode()))
	var liste := toutes.filter(func(d): return filtre == "" or d.rubrique == filtre)
	if liste.is_empty():
		ajouter(TV.journal_vide if toutes.is_empty() else TD.vide_rubrique)
	for d in liste:
		ajouter([TD.billet_tete % [Depeches.date(d), TD.rubriques[d.rubrique]], "", null, OR, 14])
		ajouter(d.texte)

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
