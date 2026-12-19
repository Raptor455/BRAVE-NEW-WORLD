extends "res://affichage/ecrans/fenetre.gd"

# Écran Armées (bouton 3, F10) : les armées du joueur, hommes, moral, où elles
# sont et où elles vont ; un clic ouvre le détail des régiments. Les garnisons
# tiennent en une ligne. Puis les flottes : un clic ouvre leurs ordres
# (embarquer, débarquer) ; une dernière ligne arme des navires.

const TV = preload("res://affichage/textes.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Revue = preload("res://affichage/lecture_revue.gd")
const TR = preload("res://affichage/textes_revue.gd").T
const Fiche = preload("res://affichage/lecture_fiche_armee.gd")

signal situer(id: String)   # « Voir sur la carte » : la scène centre l'armée

var armee := ""             # armée dont la fiche est ouverte, "" sur la liste
var _avis := false         # avis de passation ouvert : la relecture ne le remplace pas
var _refus := ""            # dernier ordre refusé, montré en tête de la fiche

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
		ajouter([TV.armee_ligne % [a.nom, Interface.nombre(a.hommes), a.moral], _ou(a), ouvrir_armee.bind(a.id)])
		ajouter([_ou(a), "", null, Color(ENCRE, 0.7), 15])
	_flottes(camp, armees)

# ---- Flottes ----

const Mer = preload("res://simulation/mer.gd")
const FicheFlotte = preload("res://affichage/fiche_flotte.gd")
const ARMER := {"flute": "une flûte", "fregate": "une frégate", "galion": "un galion"}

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

# Fiche d'une flotte (bouton « Escadres » de la barre de la flotte).
func ouvrir_flotte(id: String) -> void:
	_ouvrir_flotte(id)

func _ouvrir_flotte(id: String) -> void:
	var m = monde()
	var f: Dictionary = Mer.flotte(m, id)
	if f.is_empty():
		fermer_detail()
		return
	# Fiche de la V250 : état, vent, réserves, ordres, missions, escales (fiche_flotte.gd).
	var fiche := FicheFlotte.lignes(m, joueur(), id, _ordre, {"titre": OR})
	# La planche porte le nom, l'eau et les vivres : on garde les places et le geste.
	var lignes := fiche.slice(1, 1 + FicheFlotte.ENTETE) + [TV.flotte_carte,
		FicheFlotte.TM.places % [Mer.places_prises(m, id), Mer.capacite(m, id)]]
	if not f.bord.is_empty():
		lignes.append(TV.flotte_bord % ", ".join(f.bord.map(func(a): return str(Lecture.Troupes.armee(m, a).get("nom", a)))))
		var rive := Mer.rivage(m, id)
		if rive != "" and Mer.refus_debarquer(m, joueur(), {"flotte": id}) == "":
			lignes.append([TV.debarquer % Lecture.lieu(rive).get("nom", rive), "", _ordre.bind("mer_debarquer", {"flotte": id})])
	for a in Lecture.armees_du_camp(m, str(f.camp)):
		if Mer.refus_embarquer(m, joueur(), {"flotte": id, "armee": a.id}) == "":
			lignes.append([TV.embarquer % a.nom, "", _ordre.bind("mer_embarquer", {"flotte": id, "armee": a.id})])
	ouvrir_detail(lignes + fiche.slice(1 + FicheFlotte.ENTETE))

func _ouvrir_armer(camp: String) -> void:
	ouvrir_chantier(Lecture.chantiers_proches(monde(), camp, 1))

# Chantier d'un ou plusieurs ports : armer des navires (bouton « Chantier » de la flotte).
func ouvrir_chantier(ports: Array) -> void:
	var lignes := [[TV.armer_titre, "", null, OR, 20]]
	for port in ports:
		for k in ARMER:
			var d := {"port": port, "navires": {k: 1}}
			lignes.append([TV.armer % [ARMER[k], Lecture.lieu(port).nom, Mer.prix(d.navires)], "", _ordre.bind("mer_acheter", d)])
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

# Fiche d'une armée (touche I, second clic sur l'armée choisie, ou clic dans la
# liste) : elle se relit deux fois par seconde tant qu'elle reste ouverte.
func ouvrir_armee(id: String) -> void:
	if id != armee:
		_refus = ""
	armee = id
	var camp := Lecture.camp_du_joueur(monde(), joueur(), mode())
	var a: Array = Lecture.armees_du_camp(monde(), camp).filter(func(x): return x.id == id)
	if a.is_empty():
		armee = ""
		fermer_detail()
		return
	ouvrir_detail(_detail_de(a[0], camp, Fiche.fiche(monde(), joueur(), id)))

func fermer_detail() -> void:
	armee = ""
	_avis = false
	super.fermer_detail()

func rafraichir() -> void:
	if _avis:
		return
	if armee != "":
		ouvrir_armee(armee)
	else:
		super.rafraichir()

# Chef précédent ou suivant parmi les armées de campagne du camp (volet160.gd:70-74).
func _voisine(pas: int) -> void:
	var camp := Lecture.camp_du_joueur(monde(), joueur(), mode())
	var ids: Array = Lecture.armees_du_camp(monde(), camp).filter(func(x): return not x.place).map(func(x): return x.id)
	if ids.size() > 1:
		ouvrir_armee(ids[posmod(ids.find(armee) + pas, ids.size())])

func _agir_fiche(type: String, d: Dictionary) -> void:
	_avis = false
	_refus = pilote.essayer(type, d) if pilote != null else ""
	ouvrir_armee(armee)

# Fiche : chefs ‹ ›, où, général, allure de base ; allure et repos ; vivres et
# discipline ; puis la revue des régiments avec la jauge de fatigue.
func _detail_de(a: Dictionary, camp: String, f: Dictionary) -> Array:
	var lignes := [[a.nom, "", null, OR, 20],
		[TR.precedente, "", _voisine.bind(-1)], [TR.suivante, "", _voisine.bind(1)],
		[TR.situer, "", situer.emit.bind(a.id)], _ou(a)]
	if _refus != "":
		lignes.insert(1, [T.refuse % _refus, "", null, ROUGE])
	if a.general != "":
		lignes.append(TV.armee_general % a.general)
	if f.is_empty():
		return lignes
	# Comme le ruban V250 en tête du volet d'armée (bloc 233) : compagnie louée.
	for x in f.actions.filter(func(x): return x.cle in ["louer", "passation"]):
		lignes.append(_action(x, f))
	lignes.append(TR.base % int(f.base))
	lignes.append([TR.allure_titre, "", null, OR, 20])
	var groupe := ["normale", "forcee", "halte"]
	if not f.en_marche:
		lignes.append([TR.repos % int(f.repos), "", null, Color(ENCRE, 0.7)])
	for x in f.actions.filter(func(x): return x.cle in groupe):
		lignes.append(_action(x, f))
	# Camp, ordre de marche, embuscade et refus de la bataille (A3).
	lignes.append_array(preload("res://affichage/lecture_marche_ordres.gd").lignes(monde(), joueur(), a.id, _agir_fiche))
	lignes.append([TR.intendance_titre, "", null, OR, 20])
	for x in f.actions.filter(func(x): return not x.cle in groupe + ["louer", "passation"]):
		lignes.append(_action(x, f))
	var revue := Revue.revue(a.regiments, camp)
	revue["id"] = a.id
	revue["fatigue"] = f.fatigue
	revue["km_jour"] = f.km_jour
	lignes.append(TR.regiments % [revue.rangs.size(), Interface.nombre(revue.total)])
	lignes.append([{"dessin": "res://affichage/ecrans/revue_regiments.gd", "valeurs": revue}])
	return lignes

# Une action de la fiche : cliquable si la règle l'accepte, sinon grisée avec sa raison.
func _action(x: Dictionary, f: Dictionary) -> Array:
	var t: String = TR[x.cle]
	if x.has("n"):
		t = t % x.n
	elif x.cle == "halte":
		t = t % int(f.repos)
	if x.actif:
		return [TR.actif % t, "", null, OR]
	if x.refus != "":
		return [t, x.refus if x.refus not in ["-", "?"] else "", null, Color(ENCRE, 0.45)]
	if x.cle == "passation":   # définitif : un écran d'avis d'abord (passation, bloc 233)
		return [t, "", _avis_passation.bind(x.donnees)]
	return [t, "", _agir_fiche.bind(x.type, x.donnees)]

func _avis_passation(d: Dictionary) -> void:
	_avis = true
	ouvrir_detail([[TR.passation_avis, "", null, OR], [TR.passation_oui, "", _agir_fiche.bind("incarner_capitaine", d)],
		[TR.passation_non, "", _annuler_avis]])

func _annuler_avis() -> void:
	_avis = false
	ouvrir_armee(armee)
