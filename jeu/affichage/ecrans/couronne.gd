extends "res://affichage/ecrans/fenetre.gd"

# Couronne (F8) : les huit dossiers de la V250 (couronnes.gd) — Trésor, Provinces,
# Convois, Commerce, Escadres, Régiments, Ambassades, Colonies. Chaque dossier
# résume la situation, liste ses lignes et mène à l'écran qui la conduit, sans le
# dupliquer. Seul le livre des régiments donne ses ordres ici (nom de tradition,
# exercice, repos), par les commandes du service (simulation/service.gd).
# ← → changent de dossier. Rien n'est écrit dans l'état sans commande.

signal ouvrir(nom: String)

const TD = preload("res://affichage/ecrans/textes_dossiers.gd").T
const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Caisse = preload("res://affichage/lecture_caisse.gd")
const Provinces = preload("res://affichage/lecture_provinces.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const Cours = preload("res://simulation/diplomatie_cours.gd")
const Dip = preload("res://simulation/diplomatie.gd")
const Service = preload("res://simulation/service.gd")
const Regles = preload("res://simulation/troupes_regles.gd")
const Temps = preload("res://simulation/temps.gd")
const CLES := ["tresor", "provinces", "convois", "commerce", "escadres", "regiments", "ambassades", "colonies"]
const ECRANS := ["gouvernement", "gouvernement", "commerce", "commerce", "armees", "etat_major", "diplomatie", "colonies"]

var dossier := 0
var _p := ""          # couronne montrée
var _avis := ""       # réponse au dernier ordre du livre des régiments

func construire() -> void:
	agrandissable = true
	actes.visible = false
	var rangs := VBoxContainer.new()
	rangs.add_theme_constant_override("separation", 4)
	onglets.add_child(rangs)
	for r in 2:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		rangs.add_child(h)
		for i in range(r * 4, r * 4 + 4):
			h.add_child(bouton(CLES[i], TD.dossiers[i], TD.conseils[i], Vector2(97, 32), choisir.bind(i)))

func choisir(i: int) -> void:
	dossier = posmod(i, CLES.size())
	_avis = ""
	fermer_detail()

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		choisir(dossier + (1 if e.keycode == KEY_RIGHT else -1))
		get_viewport().set_input_as_handled()
		return
	super(e)   # F11 : agrandir ou réduire le volet

func montrer_liste() -> void:
	var m = monde()
	if m == null:
		return
	var c := L.couronne_montree(m, joueur(), mode())
	_p = c.id
	titre.text = TD.titre % L.cour(_p).get("nom", _p)
	for i in CLES.size():
		var b: Button = boutons[CLES[i]]
		b.add_theme_stylebox_override("normal", style(OR if i == dossier else CUIR_CLAIR, OR, 1, 1, 1, 1))
		b.add_theme_color_override("font_color", CUIR if i == dossier else PAPIER)
	if not c.joueur:
		ajouter([TD.lecture_seule, "", null, Color(ENCRE, 0.7)])
	intertitre(TD.dossiers[dossier])
	call("_" + CLES[dossier], m)
	ajouter([TD.ouvrir % TD.ecrans[ECRANS[dossier]], "", ouvrir.emit.bind(ECRANS[dossier]), OR])
	ajouter([TD.conseils[dossier], "", null, Color(ENCRE, 0.6), 15])

func _pale(t: String) -> void:
	ajouter([t, "", null, Color(ENCRE, 0.7), 15])

func _n(x: float) -> String:
	return Interface.nombre(roundi(x))

# ---- Les huit dossiers ----

func _tresor(m) -> void:
	ajouter(TD.or % _n(L.tresor(m, _p).or))
	var b := L.budget(m, _p)
	if not b.is_empty():
		ajouter(TD.solde % [int(b.solde), int(b.recettes), int(b.depenses)])
	var impot := L.impot(m, _p)
	if impot != "":
		ajouter(TD.impot % TD.niveaux_impot.get(impot, impot))
	ajouter(TD.commerce_an % _n(Commerce.vue(m, _p).recettes_an))
	var prevue := Caisse.prevision(m, _p, false)
	if not prevue.is_empty():
		ajouter([{"dessin": "res://affichage/ecrans/courbe_tresor.gd", "valeurs": prevue}])
		ajouter([Caisse.verdict(prevue), "", null, ROUGE if prevue.sous_zero >= 0 and prevue.sous_zero <= 90 else OR])

func _provinces(m) -> void:
	var b := Provinces.bilan_pays(m, _p)
	ajouter(TD.provinces % [b.provinces, b.lieux])
	ajouter(TD.sieges % [b.sieges, b.isoles])
	var al := Provinces.alertes(m, _p)
	intertitre(TD.alertes)
	if al.is_empty():
		_pale(TD.calme)
	for a in al.slice(0, 8):
		ajouter(["%s · %s" % [a.nom, a.texte], a.province, _situer.bind(a.lieu), ROUGE if a.gravite >= 3 else ENCRE])
	for v in Provinces.liste_du_pays(m, _p).slice(0, 12):
		ajouter(TD.province_disputee % [v.nom, v.part] if v.disputee else TD.province % [v.nom, v.lieux])

func _convois(m) -> void:
	var liste := Commerce.convois(m).filter(func(x): return x.camp == _p)
	liste.sort_custom(func(a, b): return float(a.arrivee) < float(b.arrivee))
	ajouter(TD.convois % liste.size())
	if liste.is_empty():
		_pale(TD.aucun)
	var j := Temps.jour(m)
	for x in liste.slice(0, 12):
		var part := clampf((j - float(x.depart)) / maxf(1.0, float(x.arrivee) - float(x.depart)), 0.0, 1.0)
		ajouter([TD.convoi % [L.nom_lieu(x.de), L.nom_lieu(x.vers), roundi(part * 100.0)] + " · " + str(TD.genres.get(x.genre, x.genre)),
			TD.convoi_aide % [roundi(_valeur(x.cargaison)), Temps.texte_date(float(x.arrivee))]])

func _valeur(cargaison: Dictionary) -> float:
	var prix := Commerce.marche(monde())
	var s := 0.0
	for g in cargaison:
		s += float(cargaison[g]) * (float(prix[g].prix) if prix.has(g) else 1.5)
	return s

func _commerce(m) -> void:
	var v := Commerce.vue(m, _p)
	ajouter(TD.recettes_an % _n(v.recettes_an))
	var mois: Array = m.etat.get("commerce", {}).get("annee", {}).get(_p, [])
	if not mois.is_empty():
		ajouter(TD.mois_commerce % ", ".join(mois.slice(-6).map(func(x): return _n(float(x)))))
	ajouter(TD.comptoirs % (", ".join(v.comptoirs.map(func(l): return L.nom_lieu(l))) if not v.comptoirs.is_empty() else TD.aucun))
	ajouter(TD.entrepot % _n(v.entrepot))

func _escadres(m) -> void:
	var miennes := Lecture.flottes(m).filter(func(f): return f.camp == _p)
	var navires := 0
	var hommes := 0
	for f in miennes:
		navires += f.navires
		hommes += f.troupes
	ajouter(TD.escadres % [miennes.size(), navires, hommes])
	for f in miennes:
		var ou: String = TD.au_port % f.port if f.port != "" else (TD.en_route % f.vers if f.vers != "" else TD.au_large)
		ajouter([TD.escadre % [f.nom, f.navires, ou], "", _voir.bind(f.p)])

func _regiments(m) -> void:
	var armees := Lecture.armees_du_camp(m, _p)
	var n := 0
	var hommes := 0
	for a in armees:
		n += a.regiments.size()
		hommes += a.hommes
	ajouter(TD.regiments % [n, _n(hommes), armees.filter(func(a): return not a.place).size()])
	if _avis != "":
		ajouter([_avis, "", null, OR])
	for a in armees:
		if a.place:
			continue
		for i in a.regiments.size():
			var u: Dictionary = a.regiments[i]
			ajouter([TD.regiment % [_nom(u, i), a.nom, _n(float(u.get("hommes", 0))), TD.chevrons[Service.chevrons(u)]],
				"", _lire_regiment.bind(a.id, i)])

func _nom(u: Dictionary, i: int) -> String:
	if u.has("tradition"):
		return str(u.tradition)
	var nom := str(Regles.type_de(str(u.get("type", ""))).get("nom", u.get("type", "")))
	return "%s %02d" % [nom, i + 1]

func _lire_regiment(armee: String, i: int) -> void:
	_avis = ""
	_ouvrir_regiment(armee, i)

func _ouvrir_regiment(armee: String, i: int) -> void:
	var m = monde()
	var a: Dictionary = Lecture.Troupes.armee(m, armee)
	if a.is_empty() or i >= a.regiments.size():
		fermer_detail()
		return
	var u: Dictionary = a.regiments[i]
	var l: Dictionary = u.get("livret", {})
	var lignes := [[_nom(u, i), "", null, OR, 20]]
	if l.has("numero"):
		lignes.append(TD.livret % [int(l.numero), Temps.texte_date(float(l.get("debut", 0)))])
	lignes.append(TD.armee % [a.nom, int(Lecture.Troupes.moral(m, armee)), int(Lecture.Marche.fatigue(m, armee))])
	if _avis != "":
		lignes.append([_avis, "", null, OR])
	if u.has("tradition"):
		lignes.append(_acte(armee, i, {"acte": "nommer", "regiment": i, "valeur": "origine"}, TD.origine))
	else:
		lignes.append(_acte(armee, i, {"acte": "nommer", "regiment": i, "valeur": "tradition"}, TD.nommer % Service.nom_de_tradition(a, i)))
	lignes.append(_acte(armee, i, {"acte": "exercer", "regiment": i}, TD.exercer % Service.PRIX_EXERCICE))
	lignes.append(_acte(armee, i, {"acte": "conges"}, TD.conges % Regles.COUT_CONGES))
	for t in l.get("journal", []):
		lignes.append([str(t), "", null, Color(ENCRE, 0.7), 15])
	ouvrir_detail(lignes)

# Une ligne d'ordre : cliquable si le service l'accepte, sinon pâle avec sa raison.
func _acte(armee: String, i: int, d: Dictionary, texte: String) -> Array:
	d["armee"] = armee
	var refus := Service.refus(monde(), armee, d) if L.couronne_montree(monde(), joueur(), mode()).joueur else TD.lecture_seule
	if refus != "":
		return [texte, refus, null, Color(ENCRE, 0.45)]
	return [texte, "", _ordonner.bind(armee, i, d)]

func _ordonner(armee: String, i: int, d: Dictionary) -> void:
	var r: String = pilote.essayer("service", d) if pilote != null else "—"
	_avis = TD.fait if r == "" else TD.refus % r
	_ouvrir_regiment(armee, i)

func _ambassades(m) -> void:
	var e: Dictionary = m.etat.get("diplomatie", {})
	var guerres := L.guerres(m).filter(func(w): return _p in [w.attaquant, w.defenseur])
	var traites := 0
	var lignes := []
	var cours := L.cours()
	for id in cours:
		if id == _p:
			continue
		var rel := L.relation(m, _p, id)
		var t = Cours.traite(e, _p, id) if not e.is_empty() else null
		if t != null:
			traites += 1
			lignes.append([TD.avec_traite % [cours[id].nom, Temps.texte_date(float(t.fin))], "", ouvrir.emit.bind("diplomatie")])
		else:
			lignes.append([TD.cour % [cours[id].nom, TD.etats.get(rel, rel)], "", ouvrir.emit.bind("diplomatie"), ROUGE if rel == "guerre" else ENCRE])
	ajouter(TD.guerres % guerres.size())
	ajouter(TD.traites % traites)
	for x in lignes:
		ajouter(x)

func _colonies(m) -> void:
	var et := Colonisation.etablissements(m)
	var forts := Colonisation.forts(m).values().filter(func(f): return f.camp == _p).size()
	var miens := et.keys().filter(func(id): return et[id].camp == _p)
	miens.sort()
	var pop := 0
	for id in miens:
		pop += int(et[id].pop)
	ajouter(TD.colonies % [miens.size(), _n(pop), forts])
	for id in miens:
		var v: Dictionary = et[id]
		ajouter([TD.colonie % [v.nom, TD.paliers.get(v.palier, v.palier), _n(v.pop)] + (TD.famine if v.famine else ""),
			"", null, ROUGE if v.famine or v.exode else ENCRE])

# ---- Carte ----

func _voir(p: Vector2) -> void:
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null:
		o.situer(p, 4.0)

func _situer(id: String) -> void:
	_voir(Lecture.lieu(id).get("p", Vector2.ZERO))
