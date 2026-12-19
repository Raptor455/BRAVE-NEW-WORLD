extends "res://affichage/ecrans/fenetre.gd"

# Écran Gouvernement : quatre onglets (Trésor, Marchés, États, Royaume) et Fermer.
# Reprend le Conseil de la V250 (conseil.gd, comptes.gd, royaume210.gd) : le joueur
# voit si son royaume s'enrichit, compare l'impôt et les édits avant de signer,
# sert une ville en priorité, bâtit un atelier, signe les actes des États et choisit
# le train de campagne. Un losange marque l'onglet qui demande attention.
# En mode compagnie, il lit le royaume où se tient sa compagnie, sans rien signer.

const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const G = preload("res://affichage/ecrans/lecture_gouvernement.gd")
const Caisse = preload("res://affichage/lecture_caisse.gd")
const Couronne = preload("res://simulation/couronne.gd")
const Marches = preload("res://simulation/couronne_marches.gd")
const Economie = preload("res://simulation/economie.gd")
const Possessions = preload("res://simulation/possessions.gd")
const Temps = preload("res://simulation/temps.gd")
const Maison = Couronne.Maison
const Tresor = Couronne.Tresor
const Provinces = Couronne.Provinces
const Interface = preload("res://affichage/interface.gd")
const ALERTE_COLONIE := 65   # contestation marquée en rouge, comme l'écran Colonies
const ONGLETS := ["tresor", "marches", "etats", "royaume"]
const NOMS := {"tresor": "tresor", "marches": "marches", "etats": "etats_onglet", "royaume": "royaume"}

var onglet := "tresor"
var critere := "tous"
var par_nom := false
var _p := ""          # couronne montrée
var _signable := false
var avec_convois := true      # courbe du trésor : convois en route comptés (V250)
var recherche := ""           # Ctrl+F dans les villes des marchés
var tri_royaume := "revenu"
var page := 0
var sens := "tous"            # filtre des échanges
const PAR_PAGE := 12
var _champ: LineEdit

func construire() -> void:
	for o in ONGLETS:
		onglets.add_child(bouton(o, T[NOMS[o]], T[o + "_aide"], Vector2(96, 36), choisir.bind(o)))
	_champ = LineEdit.new()
	_champ.placeholder_text = T.chercher
	_champ.custom_minimum_size = Vector2(LARGEUR - 36, 34)
	_champ.text_changed.connect(func(t): recherche = t; rafraichir())
	actes.add_child(_champ)
	actes.visible = false

func choisir(o: String) -> void:
	onglet = o
	page = 0
	if o != "marches":   # la recherche ne survit pas au champ caché
		actes.visible = false
		recherche = ""
		_champ.text = ""
	fermer_detail()

func montrer_liste() -> void:
	var c := L.couronne_montree(monde(), joueur(), mode())
	var cour := L.cour(c.id)
	_p = c.id
	_signable = c.joueur and G.domaine_present(monde())
	titre.text = "%s · %s" % [T.gouvernement, cour.get("nom", c.id)]
	var a := G.alertes(monde(), _p) if G.domaine_present(monde()) else {}
	for o in ONGLETS:
		boutons[o].text = (T.alerte if a.get(o, false) else "") + T[NOMS[o]]
		boutons[o].add_theme_stylebox_override("normal", style(OR if o == onglet else CUIR_CLAIR, OR, 1, 1, 1, 1))
		boutons[o].add_theme_color_override("font_color", CUIR if o == onglet else (ROUGE if a.get(o, false) else PAPIER))
	if not c.joueur:
		ajouter([T.lecture_seule, "", null, Color(ENCRE, 0.7)])
	call("_" + onglet, c.id, cour)

func _pale(t: String) -> void:
	ajouter([t, "", null, Color(ENCRE, 0.55), 15])

# ---- Trésor ----

func _tresor(p: String, _cour: Dictionary) -> void:
	var t := L.tresor(monde(), p)
	if not G.domaine_present(monde()):
		intertitre((T.or_depart if t.depart else T.or) % t.or)
		return
	var e := G.entete(monde(), p)
	intertitre(T.entete % [e.or, e.solde])
	ajouter(T.pouvoir % [e.stabilite, e.visee, e.autorite, e.legitimite])
	var c := G.prochaine_cloture(monde())
	ajouter(T.cloture % [c.texte, c.jours])
	var prevue := G.trajectoire(monde(), p, avec_convois)
	intertitre(Caisse.TC.titre)
	ajouter([{"dessin": "res://affichage/ecrans/courbe_tresor.gd", "valeurs": prevue}])
	ajouter([Caisse.verdict(prevue), "", null, ROUGE if prevue.sous_zero >= 0 and prevue.sous_zero <= 90 else OR])
	var attendus: int = G.convois_attendus(monde(), p)[3]
	ajouter([(T.convois_inclus if avec_convois else T.hors_convois) % attendus, T.bascule_convois, _basculer_convois,
		Color(ENCRE, 0.7), 15])
	ajouter([T.encaissements % ", ".join(G.encaissements(monde(), p).map(func(x): return str(x))), T.encaissements_aide])
	intertitre(T.comptes)
	for l in G.comptes(monde(), p):
		ajouter([T.poste % [T.postes[l[0]], l[1]], "", null, ROUGE if l[1] < 0 else ENCRE])
	intertitre(T.impot_titre)
	for r in G.impots(monde(), p):
		ajouter([T.regime % [T.impots[r.cle], r.solde, T.en_vigueur if r.en_vigueur else ""], _effet_impot(r.cle),
			_projet_impot.bind(r), OR if r.en_vigueur else ENCRE])
	_pale(T.conseil_tresor)
	_dette(p)

# Mois de partie (0 = mars 1607) en « avril 1609 ».
func _date(m: int) -> String:
	var t := Temps.MOIS_DEPART + m
	return "%s %d" % [Temps.MOIS[posmod(t, 12)], 1607 + floori(t / 12.0)]

func _dette(p: String) -> void:
	if Couronne.royaume(monde(), p).is_empty() or not p in Tresor.COURONNES:
		return
	var d := Couronne.comptes_du_tresor(monde(), p)
	intertitre(T.dette_titre)
	if d.dette.is_empty():
		ajouter(T.sans_dette)
	else:
		ajouter([T.dette % [d.dette.solde, d.dette.mensuel] + (T.dette_retard % d.dette.retard if d.dette.retard else ""),
			"", null, ROUGE if d.dette.retard else ENCRE])
	ajouter([d.projection.risque if d.projection.risque != "" else T.faillite_sauve, "", null,
		ROUGE if d.projection.risque != "" else ENCRE])
	for e in d.emprunts:
		_ligne_tresor(e.nom, e.texte, e.id, "")
	if not d.dette.is_empty():
		_ligne_tresor(Tresor.TEXTES.solder, Tresor.TEXTES.solder_texte % d.dette.solde, "solder", "")
	_pale(T.conseil_dette)

# Ligne d'un acte du trésor, grisée et suivie de son refus s'il ne passe pas.
func _ligne_tresor(nom: String, texte: String, action: String, lieu: String, dans := []) -> void:
	var refus := Couronne.refus_acte_du_tresor(monde(), _p, action, lieu)
	var l := [nom if refus == "" else T.acte_refus % [nom, refus], texte,
		_projet_tresor.bind(nom if lieu == "" else nom + " · " + L.nom_lieu(lieu), texte, action, lieu),
		OR if refus == "" else Color(ENCRE, 0.5)]
	if dans is Array and lieu != "":
		dans.append(l)
	else:
		ajouter(l)

func _projet_tresor(nom: String, texte: String, action: String, lieu: String) -> void:
	var cout := 0
	if action in ["court", "long"]:
		for e in Couronne.comptes_du_tresor(monde(), _p).emprunts:
			if e.id == action:
				cout = -int(e.capital)   # l'emprunt verse son capital
	elif action == "solder":
		cout = int(Couronne.comptes_du_tresor(monde(), _p).dette.get("solde", 0))
	elif action == "commerce":
		cout = Tresor.COMMERCE_COUT
	_proposer([[nom, "", null, OR, 20], texte], cout, "acte_du_tresor", {"puissance": _p, "action": action, "lieu": lieu},
		Couronne.refus_acte_du_tresor(monde(), _p, action, lieu))

func _basculer_convois() -> void:
	avec_convois = not avec_convois
	rafraichir()

func _effet_impot(cle: String) -> String:
	var i: Dictionary = Economie.IMPOTS[cle]
	return T.impot_effet % [roundi((float(i.revenu) - 1.0) * 100.0), int(i.ordre)]

func _projet_impot(r: Dictionary) -> void:
	var n: String = T.impots[r.cle]
	var lignes := [[n, "", null, OR, 20], _effet_impot(r.cle), T.regime % [n, r.solde, ""]]
	_proposer(lignes, 0, "fixer_impot", {"camp": _p, "impot": r.cle}, T.deja_en_vigueur if r.en_vigueur else "")

# ---- Marchés ----

func _prix(c: int) -> String:
	return ("%.2f" % (c / 100.0)).replace(".", ",")

func _lots(q: int) -> String:
	return ("%.1f" % (q / 10.0)).replace(".", ",")

func _marches(p: String, _cour: Dictionary) -> void:
	if not G.domaine_present(monde()) or G.lots(monde(), p)[0].is_empty():
		ajouter([T.sans_marche, "", null, Color(ENCRE, 0.7)])
		return
	intertitre(T.edits_titre)
	for e in G.edits(monde(), p):
		var n: Array = Marches.TEXTES.edits[e.cle]
		ajouter([T.edit_ligne % [n[0], e.net, e.grains, T.en_vigueur if e.en_vigueur else ""], T.edit_aide % n[1],
			_projet_edit.bind(e.cle), OR if e.en_vigueur else ENCRE])
	intertitre(T.lots)
	var lots := G.lots(monde(), p)
	for i in 3:
		var b: Dictionary = lots[i]
		if b.is_empty():
			continue
		ajouter([T.lot % [Marches.TEXTES.biens[i], _prix(b.cours), _lots(b.prod), _lots(b.besoin), _lots(b.stock),
			T.lot_manque % _lots(b.manque) if b.manque else ""], "", null, ROUGE if b.manque else ENCRE])
	var ech := G.echanges(monde(), p, true)
	ajouter([T.echanges % ech.size(), T.echanges_dernier % G.echanges(monde(), p, false).size(), _ouvrir_echanges])
	var villes := G.villes(monde(), p, critere, par_nom)
	if recherche != "":
		villes = villes.filter(func(v): return v.nom.to_lower().contains(recherche.to_lower()))
	intertitre(T.villes_marches % villes.size())
	for k in T.criteres:
		if k != critere:
			ajouter([T.criteres[k], "", _filtrer.bind(k), Color(ENCRE, 0.7), 15])
	ajouter([T.tri_grains if par_nom else T.tri_nom, "", _trier, Color(ENCRE, 0.7), 15])
	for v in villes:
		ajouter([_ligne_ville(v), "", _ouvrir_ville.bind(v.id), ROUGE if v.manque[0] or v.siege else ENCRE])
	_pale(T.conseil_marches)

func _ouvrir_echanges() -> void:
	var lignes := [[T.echanges % G.echanges(monde(), _p, true).size(), T.echanges_dernier % G.echanges(monde(), _p, false).size(), null, OR, 20]]
	for k in T.sens:
		if k != sens:
			lignes.append([T.sens[k], "", func(): sens = k; _ouvrir_echanges(), Color(ENCRE, 0.7), 15])
	var liste := G.echanges(monde(), _p, true, sens)
	if liste.is_empty():
		lignes.append(T.aucun_echange)
	for x in liste.slice(0, 30):
		lignes.append(T.echange % [x.de, x.vers, Marches.TEXTES.biens[x.bien], _lots(roundi(x.lots * 10.0)), roundi(x.valeur)])
	ouvrir_detail(lignes)

func _ligne_ville(v: Dictionary) -> String:
	var ch := ""
	if not v.chantier.is_empty():
		ch = T.chantier % Marches.TEXTES.travaux[int(v.chantier.g)]
	return T.ville_ligne % [T.priorite_signe if v.priorite else "", v.nom, v.jours, _prix(v.prix[0]),
		(T.siege if v.siege else "") + ch]

func _filtrer(k: String) -> void:
	critere = k
	rafraichir()

func _trier() -> void:
	par_nom = not par_nom
	rafraichir()

func _projet_edit(cle: String) -> void:
	var n: Array = Marches.TEXTES.edits[cle]
	var lignes := [[T.edit_titre % n[0], "", null, OR, 20], n[1]]
	var vigueur := {}
	var projet := {}
	for e in G.edits(monde(), _p):
		if e.en_vigueur:
			vigueur = e
		if e.cle == cle:
			projet = e
	lignes.append(T.comparaison % [vigueur.net, vigueur.grains, vigueur.or_90])
	lignes.append([T.projet % [projet.net, projet.grains, projet.or_90], "", null, OR])
	lignes.append(T.disettes_prevues % projet.crises)
	_proposer(lignes, 0, "decider_marche", {"puissance": _p, "ordre": {"action": "edit", "valeur": cle}},
		T.deja_en_vigueur if projet.en_vigueur else "")

# Fiche d'une ville des marchés, avec ‹ › pour passer aux voisines de la liste.
func _ouvrir_ville(id: String) -> void:
	var villes := G.villes(monde(), _p, critere, par_nom)
	var i := villes.map(func(v): return v.id).find(id)
	if i < 0:
		fermer_detail()
		return
	var v: Dictionary = villes[i]
	var lignes := [[T.ville_titre % v.nom, "", null, OR, 20]]
	for g in 3:
		lignes.append([T.ville_bien % [Marches.TEXTES.biens[g], _lots(v.stock[g]), _lots(v.besoin[g]), _lots(v.prod[g]),
			_prix(v.prix[g]), T.lot_manque % _lots(v.manque[g]) if v.manque[g] else ""], "", null, ROUGE if v.manque[g] else ENCRE])
	if v.siege:
		lignes.append([T.siege.trim_prefix(" · "), "", null, ROUGE])
	if _signable:
		var ordre := {"action": "priorite", "id": id}
		var nom: String = T.retirer_priorite if v.priorite else T.donner_priorite
		lignes.append([nom, "", _proposer.bind([[nom, "", null, OR, 20], v.nom], 0, "decider_marche",
			{"puissance": _p, "ordre": ordre}, ""), OR])
		if v.chantier.is_empty():
			for g in 3:
				var b := {"action": "batir", "id": id, "g": g}
				var refus := Couronne.refus_marche(monde(), _p, b)
				var travail: String = T.batir % [Marches.TEXTES.travaux[g], Marches.PRIX_TRAVAUX[g]]
				lignes.append([travail, refus, _proposer.bind([[travail, "", null, OR, 20], v.nom], Marches.PRIX_TRAVAUX[g],
					"decider_marche", {"puissance": _p, "ordre": b}, refus), OR if refus == "" else Color(ENCRE, 0.5)])
	if i > 0:
		lignes.append([T.precedente, villes[i - 1].nom, _ouvrir_ville.bind(villes[i - 1].id)])
	if i < villes.size() - 1:
		lignes.append([T.suivante, villes[i + 1].nom, _ouvrir_ville.bind(villes[i + 1].id)])
	ouvrir_detail(lignes)

# ---- États ----

func _barre(n: int) -> String:
	var plein := clampi(roundi(n / 10.0), 0, 10)
	return "█".repeat(plein) + "░".repeat(10 - plein)

func _etats(p: String, _cour: Dictionary) -> void:
	var x := Couronne.royaume(monde(), p) if G.domaine_present(monde()) else {}
	if x.is_empty():
		ajouter([T.stabilite, T.stabilite_aide])
		return
	var e := G.entete(monde(), p)
	intertitre(T.ordres_titre)
	ajouter(T.pouvoir % [e.stabilite, e.visee, e.autorite, e.legitimite])
	for i in 3:
		ajouter([T.ordre_barre % [Couronne.TEXTES.ordres[i], _barre(x.ordres[i]), x.ordres[i]], "", null,
			ROUGE if x.ordres[i] < 30 else ENCRE])
	if x.regence:
		ajouter([T.regence % x.regence, "", null, ROUGE])
	intertitre(T.actes_titre)
	for d in Couronne.decisions_du_mois(monde(), p):
		var t: String = d.nom if d.refus == "" else T.acte_refus % [d.nom, d.refus]
		ajouter([t, d.effet, _projet_acte.bind(d), ENCRE if d.refus == "" else Color(ENCRE, 0.5)])
	intertitre(T.intendance)
	for r in G.trains(monde(), p):
		ajouter([T.train_ligne % [Couronne.TEXTES.trains[r.cle], r.frais, ("%.2f" % r.vivres).replace(".", ","),
			T.en_vigueur if r.en_vigueur else ""], r.refus, _projet_train.bind(r), OR if r.en_vigueur else ENCRE])
	_pale(T.conseil_etats)
	_succession(p, x)
	_fronde(p, x)

func _succession(p: String, x: Dictionary) -> void:
	intertitre(T.succession_titre)
	ajouter(T.releve % _date(int(x.releve)))
	var soutien: int = x.ordres[2] if x.candidat == "cadet" else x.ordres[0]
	var garantie := T.garantie % Maison.GARANTIE if x.alliance != "" else ""
	var total: int = x.legitimite + soutien + (Maison.GARANTIE if x.alliance != "" else 0)
	ajouter([T.succession_ligne % [x.legitimite, soutien, garantie, Maison.SOUTIEN_REQUIS], "", null,
		ROUGE if x.candidat == "" or total < Maison.SOUTIEN_REQUIS else ENCRE])
	if x.candidat != "":
		ajouter(T.candidat % T.candidats[x.candidat])
	else:
		ajouter([T.sans_candidat, "", null, ROUGE])
	if x.alliance != "":
		ajouter(T.garante % [L.cour(x.alliance).get("nom", x.alliance), x.dot])
	var liste := Couronne.actes_de_la_maison(monde(), p, "maison")
	for b in Couronne.partenaires(monde(), p):
		for a in Couronne.actes_de_la_maison(monde(), p, "maison", b):
			if a.action == "noces":
				a.id = b
				liste.insert(2, a)
	for a in liste:
		_ligne_acte(a, "maison")

func _fronde(p: String, x: Dictionary) -> void:
	intertitre(T.fronde_titre)
	var i := Couronne.Maison.indices(x, Couronne.mois(monde()))
	ajouter([T.complot % [i.source, i.texte], "", null, ROUGE if Maison.en_guerre(x) else ENCRE])
	if Maison.en_guerre(x):
		var noms := []
		for id in x.guerre.villes:
			noms.append(L.nom_lieu(id))
		ajouter([T.guerre_civile % [", ".join(noms), x.guerre.force, _date(int(x.guerre.fin))], "", null, ROUGE])
	elif int(x.treve) > Couronne.mois(monde()):
		ajouter(T.treve % _date(int(x.treve)))
	var liste := []
	for o in ["", "0", "1", "2"]:
		for a in Couronne.actes_de_la_maison(monde(), p, "agents", o):
			if (o == "") == (a.action in ["espion", "paix"]):
				a.id = o
				liste.append(a)
	for a in liste:
		_ligne_acte(a, "agents")
	_pale(T.conseil_fronde)

func _ligne_acte(a: Dictionary, page: String) -> void:
	var t: String = a.nom if a.refus == "" else T.acte_refus % [a.nom, a.refus]
	ajouter([t, a.effet, _proposer.bind([[a.nom, "", null, OR, 20], a.effet], int(a.cout), "acte_de_la_maison",
		{"puissance": _p, "page": page, "id": a.get("id", ""), "action": a.action}, a.refus),
		ENCRE if a.refus == "" else Color(ENCRE, 0.5)])

func _projet_acte(d: Dictionary) -> void:
	_proposer([[d.nom, "", null, OR, 20], d.effet], int(d.cout), "signer_acte",
		{"puissance": _p, "action": d.action}, d.refus)

func _projet_train(r: Dictionary) -> void:
	var nom: String = Couronne.TEXTES.trains[r.cle]
	_proposer([[nom, "", null, OR, 20], T.train_ligne % [nom, r.frais, ("%.2f" % r.vivres).replace(".", ","), ""]],
		0, "signer_acte", {"puissance": _p, "action": "train_" + r.cle}, T.deja_en_vigueur if r.en_vigueur else r.refus)

# ---- Royaume ----

func _royaume(p: String, cour: Dictionary) -> void:
	ajouter(T.souverain % cour.get("souverain", "—"))
	var capitale := ""
	for l in L.provinces(p, false):
		if l.id == cour.get("capitale"):
			capitale = l.nom
	ajouter(T.capitale % capitale)
	if G.domaine_present(monde()):
		var villes := G.villes_du_royaume(monde(), p)
		if tri_royaume == "nom":
			villes.sort_custom(func(a, b): return a.nom < b.nom)
		elif tri_royaume == "ordre":
			villes.sort_custom(func(a, b): return [a.ordre, a.nom] < [b.ordre, b.nom])
		intertitre(T.villes_royaume % villes.size())
		for k in T.tris_royaume:
			if k != tri_royaume:
				ajouter([T.tris_royaume[k], "", func(): tri_royaume = k; page = 0; rafraichir(), Color(ENCRE, 0.7), 15])
		page = clampi(page, 0, maxi(0, ceili(villes.size() / float(PAR_PAGE)) - 1))
		if villes.size() > PAR_PAGE:
			ajouter([T.page % [page * PAR_PAGE + 1, mini(villes.size(), (page + 1) * PAR_PAGE), villes.size()], "", null, Color(ENCRE, 0.7), 15])
			if page > 0:
				ajouter([T.precedentes, "", func(): page -= 1; rafraichir(), Color(ENCRE, 0.7), 15])
			if (page + 1) * PAR_PAGE < villes.size():
				ajouter([T.suivantes, "", func(): page += 1; rafraichir(), Color(ENCRE, 0.7), 15])
		for v in villes.slice(page * PAR_PAGE, (page + 1) * PAR_PAGE):
			var o: String = T.ordre_inconnu if v.ordre < 0 else str(v.ordre)
			var z := _fiche(v)
			var marques: String = (T.faim % z.faim if int(z.get("faim", 0)) else "") + (T.fievre if int(z.get("fievre", 0)) else "")
			ajouter([T.ville_royaume % [v.nom, o, v.cible, v.revenu] + marques, "", _ouvrir_lieu.bind(v),
				ROUGE if (v.ordre >= 0 and v.ordre < Economie.SEUIL_TROUBLES) or marques != "" else ENCRE])
		_pale(T.conseil_royaume % [Economie.SEUIL_TROUBLES, Economie.SEUIL_REVOLTE])
	else:
		var villes := L.provinces(p, false)
		intertitre(T.provinces % villes.size())
		_lieux(villes)
	var colonies := L.provinces(p, true)
	intertitre(T.colonies % colonies.size())
	_lieux(colonies, G.domaine_present(monde()))
	var flottes := L.flottes(p)
	intertitre(T.flottes % flottes.size())
	for f in flottes:
		var navires := []
		for n in f.navires:
			var genre: String = T.types_navires.get(n, n)
			navires.append("%d %s" % [f.navires[n], genre if f.navires[n] > 1 else genre.trim_suffix("s").trim_suffix("x")])
		ajouter(T.navires % [f.nom, L.nom_lieu(f.port), ", ".join(navires)])

func _ouvrir_lieu(v: Dictionary) -> void:
	var lignes := [[v.nom, "", null, OR, 20], T.ville_royaume % [v.nom, str(v.ordre) if v.ordre >= 0 else T.ordre_inconnu,
		v.cible, v.revenu]]
	var z := _fiche(v)
	var m := Couronne.mois(monde())
	var actes := Couronne.actes_de_ville(monde(), v.id)
	if not z.is_empty():
		lignes.append(T.habitants % [Interface.nombre(z.pop), z.entrees, z.sorties, z.deces])
		if int(z.faim):
			lignes.append([T.disette % z.faim, "", null, ROUGE])
		if int(z.fievre):
			lignes.append([T.epidemie % z.fievre, "", null, ROUGE])
		if int(z.secours) > m:
			lignes.append(T.secours_jusqu % _date(int(z.secours)))
		if int(z.lazaret) > m:
			lignes.append(T.lazaret_jusqu % _date(int(z.lazaret)))
		if Couronne.royaume(monde(), _p).get("accueil", "") == v.id:
			lignes.append(T.refuge_ici)
	var profil := Couronne.profil_local(monde(), v.id)
	var civile := not actes.is_empty()
	if civile and _p in Tresor.COURONNES:
		var trouble := not Couronne._ville_active(monde(), v.id)
		lignes.append(T.prosperite % [Tresor.prosperite(maxf(0, v.ordre), int(z.get("pop", 0)), v.revenu, trouble),
			Tresor.TEXTES.fiscalites[int(profil.get("taux", 0)) + 1], T.comptoir if profil.get("commerce", false) else ""])
	if _signable and civile:
		lignes.append([T.province_titre, "", null, OR, 20])
		for a in actes:
			lignes.append([a.nom if a.refus == "" else T.acte_refus % [a.nom, a.refus], a.effet,
				_proposer.bind([[a.nom, "", null, OR, 20], v.nom, a.effet], int(a.cout), "acte_de_ville",
				{"puissance": _p, "lieu": v.id, "action": a.action}, a.refus), ENCRE if a.refus == "" else Color(ENCRE, 0.5)])
		if _p in Tresor.COURONNES:
			for a in Tresor.actes_locaux(profil, m, Economie.caisse(monde(), _p), true):
				_ligne_tresor(a.nom, a.texte, a.action, v.id, lignes)
	_batiments(v, lignes)
	lignes.append([T.voir_carte, "", _voir.bind(v), OR])
	ouvrir_detail(lignes)

# Bâtiments de la ville : niveaux, chantier en cours, et Bâtir pour la couronne jouée.
func _batiments(v: Dictionary, lignes: Array) -> void:
	var B := Couronne.Batiments
	var offres := Couronne.offres_de_batiments(monde(), _p, v.id)
	var faits := offres.filter(func(o): return o.niveau > 0).map(func(o): return o.nom + (" %d" % o.niveau if o.niveau > 1 else ""))
	lignes.append([T.batiments_titre, "", null, OR, 20])
	lignes.append(", ".join(faits) if not faits.is_empty() else T.sans_batiment)
	var ch := Couronne.chantier_de_batiment(monde(), v.id)
	if not ch.is_empty():
		lignes.append(B.TEXTES.travaux % [B.TEXTES.noms[ch.cle].to_lower(), ch.reste])
	if not _signable:
		return
	for o in offres:
		if o.refus == B.TEXTES.refus_max:
			continue
		var nom: String = B.TEXTES.batir % [o.nom, B.TEXTES.niveau % (o.niveau + 1) if o.niveau else "", o.cout, o.jours]
		lignes.append([nom if o.refus == "" else T.acte_refus % [nom, o.refus], o.effet,
			_proposer.bind([[nom, "", null, OR, 20], v.nom, o.effet], o.cout, "batir_en_ville",
			{"puissance": _p, "lieu": v.id, "batiment": o.cle}, o.refus), ENCRE if o.refus == "" else Color(ENCRE, 0.5)])

# Fiche civile d'une ville d'Europe : celle de la règle, ou celle qu'elle bâtirait
# (avant la première clôture, ou ville prise qui garde habitants, faim et fièvre).
func _fiche(v: Dictionary) -> Dictionary:
	var z := Couronne.fiche_de_ville(monde(), v.id)
	if z.is_empty() and Couronne._est_civile(v.id):
		z = Provinces.fiche(monde().etat["couronne"].get("villes", {}).get(v.id), v.taille, _p)
	return z

func _voir(v: Dictionary) -> void:
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null:
		o.situer(L.Lecture.vers_carte(v.lon, v.lat), 5.0)

func _lieux(lieux: Array, outre_mer := false) -> void:
	for l in lieux:
		var detail := T.lieu_detail % [l.nom, L.nature(l), T.port if l.port else ""]
		var nom: String = l.nom
		var rouge := false
		if outre_mer and Possessions.en_amerique(l.id):
			var f := Possessions.fiche(monde(), l.id)
			nom = T.independante % l.nom if f.independante else T.colonie % [l.nom, Possessions.STATUTS[f.statut], f.liberte]
			rouge = f.rupture > 0 or f.liberte >= ALERTE_COLONIE
		ajouter([nom, str(l.get("note", "")), ouvrir_detail.bind([detail, str(l.get("note", ""))]), ROUGE if rouge else ENCRE])

# ---- Signature : projet, coût, trésor avant et après, Signer ----

func _proposer(lignes: Array, cout: int, type: String, donnees: Dictionary, refus: String) -> void:
	var avant := int(L.tresor(monde(), _p).or)
	lignes.append(T.cout % cout if cout > 0 else T.sans_cout)
	lignes.append(T.tresor_avant_apres % [avant, avant - cout])
	if not _signable:
		lignes.append([T.lecture_seule, "", null, Color(ENCRE, 0.7)])
	elif refus != "":
		lignes.append([refus, "", null, ROUGE])
	else:
		lignes.append([T.signer, "", _signer.bind(type, donnees), ROUGE])
	ouvrir_detail(lignes)

func _signer(type: String, donnees: Dictionary) -> void:
	var refus: String = pilote.envoyer(type, donnees)
	ouvrir_detail([[T.signe if refus == "" else T.refuse % refus, "", null, OR if refus == "" else ROUGE]])

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F and e.ctrl_pressed:
		choisir("marches")
		actes.visible = true
		_champ.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER] and _detail:
		for n in liste.get_children():
			if n is Button and n.text == T.signer:
				n.pressed.emit()
				get_viewport().set_input_as_handled()
				return
