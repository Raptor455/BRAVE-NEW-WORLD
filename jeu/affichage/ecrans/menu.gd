extends "res://affichage/ecrans/fenetre.gd"

# Écran Menu (bouton ☰, Échap) : la partie comme le menu Partie de la V250
# (session.gd) — point de reprise rapide F5/F9 et sa copie de secours,
# sauvegarde automatique du mois, départ de la session, archives datées —,
# les réglages, les fenêtres qui ne tiennent pas dans les 11 boutons de la
# carte, et Quitter. Une fenêtre n'apparaît dans la liste que si sa scène
# affichage/ecrans/<nom>.tscn existe : un chantier ajoute son écran sans
# toucher à ce fichier, en le nommant dans FENETRES.

signal ouvrir(nom: String)

const Archives = preload("res://affichage/archives.gd")
const Reglages = preload("res://affichage/reglages.gd")
const TM = preload("res://affichage/textes_menu.gd").T

# Ordre d'affichage ; seules les fenêtres dont la scène existe sont montrées.
const FENETRES := [
	["colonies", "Colonies", "Vos établissements d'Amérique : fonder, ravitailler, fortifier."],
	["nations", "Nations amérindiennes", "Peuples voisins, accords, tension et commerce."],
	["commerce", "Commerce", "Zones commerciales, routes et convois."],
	["marine", "Marine", "Flottes, ports, embarquer et débarquer."],
	["batailles", "Batailles", "Batailles en cours et passées."],
	["buts", "Buts", "Objectifs et score."],
	["depart", "Nouvelle partie", "Jouer une puissance ou un capitaine, choisir la difficulté (F4)."],
]

var _message := ""
var _page := 0

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func montrer_liste() -> void:
	titre.text = TM.titre
	if pilote != null:
		var ici := Archives.resume_partie(pilote.partie, joueur())
		ajouter([TM.ici % [ici.camp if ici.camp != "" else TM.sans_camp, ici.date, ici["or"]], "", null, PAPIER, 16])
	if _message != "":
		ajouter([_message, "", null, OR, 15])
	intertitre(TM.reprise)
	ajouter([TM.sauver, TM.sauver_aide, sauvegarder])
	var p := Archives.resume(Archives.point(), joueur())
	ajouter([TM.charger % _resume(p, true) if not p.is_empty() else TM.aucune, TM.charger_aide,
		demander_reprise if Archives.point_present() else null])
	var s := Archives.resume(Archives.secours(Archives.point()), joueur())
	if s.get("lisible", false):
		ajouter([TM.secours % _resume(s, true), TM.secours_aide, confirmer.bind(TM.q_secours, _charger.bind(Archives.secours(Archives.point()), false))])
	var a := Archives.resume(Archives.automatique(), joueur())
	if a.get("lisible", false):
		ajouter([TM.auto % _resume(a, true), TM.auto_aide, confirmer.bind(TM.q_charger, _charger.bind(Archives.automatique(), true))])
	if Archives.depart != "":
		ajouter([TM.depart, TM.depart_aide, confirmer.bind(TM.q_depart, _reprendre_depart)])
	intertitre(TM.archives)
	ajouter([TM.archiver, TM.archiver_aide, archiver])
	ajouter([TM.feuilleter % Archives.archives().size(), TM.feuilleter_aide, feuilleter.bind(0)])
	intertitre(TM.reglages)
	for r in [["plein_ecran", TM.plein_ecran], ["sauvegarde_auto", TM.sauvegarde_auto]]:
		ajouter([TM.reglage % [r[1], TM.oui if Reglages.jeu(r[0]) else TM.non], TM.reglage_aide, _basculer.bind(r[0])])
	ajouter([TM.reglage % [TM.pause_ecran, TM.oui if Reglages.pause("ecran") else TM.non], TM.pause_ecran_aide, _basculer_pause.bind("ecran")])
	var presentes := FENETRES.filter(func(f): return ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % f[0]))
	if not presentes.is_empty():
		intertitre(TM.fenetres)
		for f in presentes:
			ajouter([f[1], f[2], ouvrir.emit.bind(f[0])])
	ajouter([TM.quitter, TM.quitter_aide, demander_quitter])
	ajouter([TM.version % str(ProjectSettings.get_setting("application/config/version", "")), "", null, Color(PAPIER, 0.55), 14])

# Court (date et camp) pour les lignes du point de reprise ; avec l'or pour les archives.
# La carte de la scène de partie, pour garder et rendre sa vue.
func _terrain():
	var n := get_parent()
	while n != null:
		if n.get("terrain") != null:
			return n.terrain
		n = n.get_parent()
	return null

static func _resume(r: Dictionary, court := false) -> String:
	if not r.get("lisible", false):
		return TM.illisible
	var camp: String = r.camp if r.camp != "" else TM.sans_camp
	return TM.resume_court % [r.date, camp] if court else TM.resume % [camp, r.date, r["or"]]

# Une question avant de remplacer la partie ou de quitter : Oui fait l'action.
func confirmer(question: String, action: Callable) -> void:
	ouvrir_detail([[question, "", null, OR, 18], [TM.oui_faire, "", func(): fermer_detail(); action.call()]])

func sauvegarder() -> void:
	if pilote == null:
		return
	var e := Archives.enregistrer(pilote, "", _terrain())
	_message = TM.sauve if e == OK else TM.echec % error_string(e)
	rafraichir()

func demander_reprise() -> void:
	if not Archives.point_present():
		_message = TM.aucune
		rafraichir()
		return
	confirmer(TM.q_charger, _charger.bind(Archives.point(), true))

func _charger(chemin: String, avec_secours: bool) -> void:
	if pilote == null:
		return
	var r := Archives.charger(pilote, chemin, avec_secours, _terrain())
	_message = r.refus if r.refus != "" else (TM.charge_secours if r.secours else TM.charge)
	rafraichir()

# Maj+R sur la carte (R de la V250, campagne.gd:642-645) : la même question que le Menu.
func demander_depart() -> void:
	if Archives.depart == "":
		_message = TM.depart_absent
		rafraichir()
		return
	confirmer(TM.q_depart, _reprendre_depart)

func _reprendre_depart() -> void:
	if pilote != null:
		var r := Archives.reprendre_depart(pilote)
		_message = r if r != "" else TM.charge
	rafraichir()

func archiver() -> void:
	if pilote == null:
		return
	var e := Archives.archiver(pilote, _terrain())
	_message = TM.archive if e == OK else TM.echec % error_string(e)
	rafraichir()

# Les archives, quatre par page, les plus récentes d'abord.
func feuilleter(page: int) -> void:
	var toutes := Archives.archives()
	var pages := maxi(1, ceili(toutes.size() / float(Archives.PAR_PAGE)))
	_page = clampi(page, 0, pages - 1)
	var lignes := [[TM.mes_archives % toutes.size(), "", null, OR, 20]]
	if toutes.is_empty():
		lignes.append(TM.sans_archive)
	for c in toutes.slice(_page * Archives.PAR_PAGE, (_page + 1) * Archives.PAR_PAGE):
		var r := Archives.resume(c, joueur())
		lignes.append([_resume(r), TM.archive_ecrite % r.get("ecrite", ""), _une_archive.bind(c)])
	if pages > 1:
		lignes.append([TM.page % [_page + 1, pages], "", null, Color(PAPIER, 0.6), 15])
		if _page > 0:
			lignes.append([TM.precedente, "", feuilleter.bind(_page - 1)])
		if _page + 1 < pages:
			lignes.append([TM.suivante, "", feuilleter.bind(_page + 1)])
	ouvrir_detail(lignes)

func _une_archive(chemin: String) -> void:
	var r := Archives.resume(chemin, joueur())
	var lignes := [[_resume(r), "", null, OR, 18], [TM.archive_ecrite % r.get("ecrite", ""), "", null, Color(PAPIER, 0.6), 15]]
	if r.get("lisible", false):
		lignes.append([TM.charger_archive, TM.q_charger, confirmer.bind(TM.q_charger, _charger.bind(chemin, false))])
	lignes.append([TM.supprimer, TM.supprimer_aide, confirmer.bind(TM.q_supprimer, _supprimer.bind(chemin))])
	lignes.append([TM.retour_archives, "", feuilleter.bind(_page)])
	ouvrir_detail(lignes)

func _supprimer(chemin: String) -> void:
	Archives.supprimer(chemin)
	feuilleter(_page)

func _basculer(cle: String) -> void:
	Reglages.basculer_jeu(cle)
	rafraichir()

func _basculer_pause(cle: String) -> void:
	Reglages.basculer_pause(cle)
	rafraichir()

func demander_quitter() -> void:
	ouvrir_detail([[TM.q_quitter, "", null, OR, 18],
		[TM.sauver_quitter, "", _sauver_et_quitter],
		[TM.quitter_sans, "", func(): get_tree().quit()]])

func _sauver_et_quitter() -> void:
	var e := Archives.enregistrer(pilote, "", _terrain()) if pilote != null else OK
	if e != OK:
		fermer_detail()
		_message = TM.echec % error_string(e)
		rafraichir()
		return
	get_tree().quit()
