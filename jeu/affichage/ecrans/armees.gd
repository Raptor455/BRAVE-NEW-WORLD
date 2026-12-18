extends "res://affichage/ecrans/fenetre.gd"

# Écran Armées (bouton 3, F10) : les armées du joueur, hommes, moral, où elles
# sont et où elles vont ; un clic ouvre le détail des régiments. Les garnisons
# tiennent en une ligne. Puis les flottes : un clic ouvre leurs ordres
# (embarquer, débarquer) ; une dernière ligne arme des navires.

const TV = preload("res://affichage/textes.gd").T
const TM = preload("res://affichage/textes_mer_combat.gd").T
const LectureMer = preload("res://affichage/lecture_mer_combat.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Revue = preload("res://affichage/lecture_revue.gd")
const TR = preload("res://affichage/textes_revue.gd").T

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func montrer_liste() -> void:
	titre.text = TV.armees_titre
	var camp := Lecture.camp_du_joueur(monde(), joueur(), mode())
	var armees := Lecture.armees_du_camp(monde(), camp)
	var garnisons := armees.filter(func(a): return a.place)
	armees = armees.filter(func(a): return not a.place)
	if armees.is_empty():
		ajouter(TV.armees_vide)
	if not garnisons.is_empty():
		var hommes := 0
		for g in garnisons:
			hommes += g.hommes
		ajouter([TV.garnisons % [garnisons.size(), Interface.nombre(hommes)], "", ouvrir_detail.bind(garnisons.map(func(g): return TV.armee_garnison % g.ou + " · " + TV.hommes % Interface.nombre(g.hommes)))])
	for a in armees:
		ajouter([TV.armee_ligne % [a.nom, Interface.nombre(a.hommes), a.moral], _ou(a), ouvrir_detail.bind(_detail_de(a, camp))])
		ajouter([_ou(a), "", null, Color(ENCRE, 0.7), 15])
	_flottes(camp, armees)

# ---- Flottes ----

const Mer = preload("res://simulation/mer.gd")
# Commandes au chantier : un lot de 5 navires d'un type (BATCH de la V250).
const LOT := 5
const ARMER := ["flute", "sloop", "fregate", "galion", "vaisseau"]

func _flottes(camp: String, armees: Array) -> void:
	intertitre(TV.flottes_titre)
	var miennes := Lecture.flottes(monde()).filter(func(f): return f.camp == camp)
	if miennes.is_empty():
		ajouter(TV.flottes_vide)
	for f in miennes:
		var ou: String = TV.flotte_port % f.port if f.port != "" else (TV.flotte_route % f.vers if f.vers != "" else TV.flotte_large)
		ajouter([TV.flotte_ligne % [f.nom, f.navires, ou], TV.flotte_carte, _ouvrir_flotte.bind(f.id)])
	if camp != "" and not Lecture.chantiers_proches(monde(), camp).is_empty():
		ajouter([TV.armer_titre, "", _ouvrir_armer.bind(camp)])

func _ouvrir_flotte(id: String) -> void:
	var m = monde()
	var f: Dictionary = Mer.flotte(m, id)
	if f.is_empty():
		fermer_detail()
		return
	var lignes := [[f.nom, "", null, OR, 20], TV.flotte_carte,
		TV.flotte_vivres % [int(f.eau), int(f.vivres), Mer.places_prises(m, id), Mer.capacite(m, id)]]
	var cm := LectureMer.fiche(m, id)
	if cm.amiral != "":
		lignes.append(TM.fiche_amiral % [cm.amiral, LectureMer.rang(float(f.get("xp", 15.0)))])
	var usure := int(f.get("usure", 0.0))
	if usure > 0:
		lignes.append(TM.usure % usure)
		if Mer.refus_reparer(m, joueur(), {"flotte": id}) == "":
			lignes.append([TM.reparer % Mer.prix_reparation(m, id), "", _ordre.bind("mer_reparer", {"flotte": id})])
	if not f.bord.is_empty():
		lignes.append(TV.flotte_bord % ", ".join(f.bord.map(func(a): return str(Lecture.Troupes.armee(m, a).get("nom", a)))))
		var rive := Mer.rivage(m, id)
		if rive != "" and Mer.refus_debarquer(m, joueur(), {"flotte": id}) == "":
			lignes.append([TV.debarquer % Lecture.lieu(rive).get("nom", rive), "", _ordre.bind("mer_debarquer", {"flotte": id})])
	for a in Lecture.armees_du_camp(m, str(f.camp)):
		if Mer.refus_embarquer(m, joueur(), {"flotte": id, "armee": a.id}) == "":
			lignes.append([TV.embarquer % a.nom, "", _ordre.bind("mer_embarquer", {"flotte": id, "armee": a.id})])
	ouvrir_detail(lignes)

func _ouvrir_armer(camp: String) -> void:
	var lignes := [[TV.armer_titre, "", null, OR, 20]]
	for port in Lecture.chantiers_proches(monde(), camp, 1):
		for k in ARMER:
			var d := {"port": port, "navires": {k: LOT}}
			lignes.append([TM.armer_lot % [LectureMer.navires_texte(d.navires), Lecture.lieu(port).nom, Mer.prix(d.navires),
				Mer.delai_chantier(d.navires)], "", _ordre.bind("mer_acheter", d)])
	ouvrir_detail(lignes)

# Envoie l'ordre (appliqué au pas suivant, donc à la reprise si le jeu est en pause),
# puis revient à la liste, ou montre le refus.
func _ordre(type: String, d: Dictionary) -> void:
	var r: String = pilote.essayer(type, d) if pilote != null else ""
	if r != "":
		ouvrir_detail([[T.refuse % r, "", null, ROUGE]])
	else:
		fermer_detail()

static func _ou(a: Dictionary) -> String:
	if a.place:
		return TV.armee_garnison % a.ou
	if a.vers != "":
		return TV.armee_route % [a.ou, a.vers, a.fatigue]
	return TV.armee_ou % a.ou

# Détail d'une armée : la revue des régiments, comme l'ancienne revue des troupes.
static func _detail_de(a: Dictionary, camp := "") -> Array:
	var lignes := [[a.nom, "", null, OR, 20], _ou(a)]
	if a.general != "":
		lignes.append(TV.armee_general % a.general)
	var revue := Revue.revue(a.regiments, camp)
	lignes.append(TR.regiments % [revue.rangs.size(), Interface.nombre(revue.total)])
	lignes.append([{"dessin": "res://affichage/ecrans/revue_regiments.gd", "valeurs": revue}])
	return lignes
