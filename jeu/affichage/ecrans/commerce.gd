extends "res://affichage/ecrans/fenetre.gd"

# Écran Commerce (menu, Échap) : 2 boutons (Ouvrir un comptoir, Fermer).
# L'essentiel d'abord : recettes, marché d'Europe, routes en mer ; le détail d'un clic.
# En mode compagnie, on lit le commerce des couronnes sans le conduire.

const TC = preload("res://affichage/ecrans/textes_commerce.gd").T
const Lecture = preload("res://affichage/lecture.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")
const Donnees = preload("res://simulation/donnees.gd")
const LP = preload("res://affichage/lecture_pirates.gd")
const TM = preload("res://affichage/textes_mer_combat.gd").T

func construire() -> void:
	onglets.visible = false
	actes.add_child(bouton("comptoir", TC.comptoir, TC.comptoir_aide, Vector2(LARGEUR - 32, 40), _choisir_lieu))

func _camp() -> String:
	return Lecture.camp_du_joueur(monde(), joueur(), mode())

func _couronne() -> bool:
	return Donnees.lire("puissances")["puissances"].has(_camp())

func montrer_liste() -> void:
	titre.text = TC.titre
	var camp := _camp()
	if not _couronne():
		griser("comptoir", TC.comptoir_compagnie)
	elif Commerce.lieux_pour_comptoir(monde(), camp).is_empty():
		griser("comptoir", TC.comptoir_aucun)
	else:
		griser("comptoir", "")
	if _couronne():
		var v := Commerce.vue(monde(), camp)
		intertitre(TC.votre_couronne)
		ajouter([TC.recettes_an % roundi(v.recettes_an), TC.recettes_aide])
		ajouter(TC.convois % v.convois)
		ajouter(TC.comptoirs % (", ".join(v.comptoirs.map(func(l): return _lieu(l))) if not v.comptoirs.is_empty() else TC.aucun))
		ajouter(TC.entrepot % roundi(v.entrepot))
		_produits(camp)
		_flotte(camp)
		_atlantique(camp)
		_ports(camp)
	if not _couronne():
		_couronnes()
		_flotte(camp)
	_marche()
	if _couronne():
		_convois(camp)
	else:
		_routes("")
	_pirates(camp)

func _produits(camp: String) -> void:
	intertitre(TC.produits)
	var r := Commerce.recettes_par_produit(monde(), camp)
	var m := Commerce.marche(monde())
	var gs := r.keys()
	gs.sort_custom(func(a, b): return r[a] > r[b] if r[a] != r[b] else a < b)
	if gs.is_empty():
		ajouter(TC.aucun_produit)
	for g in gs:
		var nom: String = TC.manuf if g == "manuf" else String(m[g].nom) if m.has(g) else g
		ajouter([TC.produit % [nom, roundi(r[g])], TC.produit_aide])

const Atlantique = preload("res://simulation/atlantique.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
var escorte := false   # choix du formulaire d'affrètement (pas de l'état du jeu)

func _atlantique(camp: String) -> void:
	var ps := Commerce.ports_atlantique(monde(), camp)
	if ps.is_empty():
		return
	intertitre(TC.atlantique)
	var alertes := []
	for c in Commerce.convois(monde()):
		if c.camp == camp and c.has("attente"):
			alertes.append(TC.atl_suspendu % [_lieu(c.vers), maxi(0, Atlantique.ATTENTE - floori(Temps.jour(monde()) - float(c.attente)))])
	var et := Colonisation.etablissements(monde())
	for id in et:
		if et[id].camp == camp and et[id].palier != "ville" and not Colonisation.en_guerre(monde(), id):
			var b := Colonisation.budget(monde(), id)
			if float(b.manque) > 0.0:
				alertes.append(TC.atl_disette % [et[id].nom, ceili(float(b.manque))])
	for a in alertes.slice(0, 3):
		ajouter([a, TC.atl_alertes, null, ROUGE])
	if alertes.size() > 3:
		ajouter([TC.atl_autres % (alertes.size() - 3), TC.atl_alertes, null, ROUGE])
	# Les ports qui ont des villages autour d'abord, puis les plus grands.
	var tri := ps.map(func(id): return [Atlantique.proches(monde(), camp, id).villages.size(), int(Carte.lieu(id).taille), id])
	tri.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else (a[1] > b[1] if a[1] != b[1] else a[2] < b[2]))
	for t in tri.slice(0, 3):
		ajouter([TC.affreter % _lieu(t[2]), TC.affreter_aide, _affreter.bind(t[2])])

func _affreter(vers: String) -> void:
	var camp := _camp()
	var loc := Atlantique.proches(monde(), camp, vers)
	var actifs := 0
	for id in loc.villages:
		var a: Dictionary = Colonisation.etablissement(monde(), id).get("atelier", {})
		actifs += 1 if not a.is_empty() and float(a.fin) > Temps.jour(monde()) else 0
	var st: float = float(monde().etat.get("commerce", {}).get("stocks", {}).get(vers, {}).get("manuf", 0.0))
	var de := Commerce.depart_atlantique(monde(), camp, vers)
	var lignes := [[TC.atl_titre % _lieu(vers), "", null, ROUGE, 20],
		TC.atl_local % [loc.villages.size(), actifs, ("%.1f" % st).replace(".", ",")]]
	if de != "":
		lignes.append(TC.atl_depart % [_lieu(de), Temps.texte_date(Temps.jour(monde()) + 45.0)])
	lignes.append([TC.atl_escorte_oui if escorte else TC.atl_escorte_non, TC.atl_escorte_aide, _basculer_escorte.bind(vers)])
	for k in ["secours", "atelier", "foire"]:
		var d := {"vers": vers, "mission": k, "escorte": escorte}
		var dv := Commerce.devis_atlantique(monde(), camp, d)
		var t: String = TC.atl_mission % [Atlantique.MISSIONS[k].nom, int(dv.or)]
		var aide: String = Atlantique.MISSIONS[k].texte + (TC.atl_stock % int(dv.stock) if int(dv.stock) > 0 else "")
		if dv.erreur == "":
			lignes.append([t, aide, _envoyer.bind("commerce_affreter", d)])
		else:
			lignes.append([t, dv.erreur, null, Color(ENCRE, 0.45)])
	ouvrir_detail(lignes)

func _basculer_escorte(vers: String) -> void:
	escorte = not escorte
	_affreter(vers)

func _ports(camp: String) -> void:
	var ps := Commerce.ports(monde(), camp)
	if ps.is_empty():
		return
	intertitre(TC.ports)
	ps.sort_custom(func(a, b): return a.valeur > b.valeur if a.valeur != b.valeur else a.lieu < b.lieu)
	# Les plus riches, et toujours ceux qui attendent vos ordres.
	var montres := ps.filter(func(p): return not p.seul) + ps.filter(func(p): return p.seul).slice(0, PORTS_MONTRES)
	for p in ps:
		if p in montres:
			ajouter([TC.port % [_lieu(p.lieu), roundi(p.valeur), "" if p.seul else TC.port_manuel], TC.port_aide, _port.bind(p.lieu)])
	if ps.size() > montres.size():
		ajouter([TC.ports_autres % (ps.size() - montres.size()), "", _tous_les_ports.bind(ps)])

func _tous_les_ports(ps: Array) -> void:
	var lignes := [[TC.ports, "", null, ROUGE, 20]]
	for p in ps:
		lignes.append([TC.port % [_lieu(p.lieu), roundi(p.valeur), "" if p.seul else TC.port_manuel], TC.port_aide, _port.bind(p.lieu)])
	ouvrir_detail(lignes)

const PORTS_MONTRES := 5

func _port(id: String) -> void:
	var p: Dictionary = {}
	for x in Commerce.ports(monde(), _camp()):
		if x.lieu == id:
			p = x
	if p.is_empty():
		return
	var lignes := [[_lieu(id), "", null, ROUGE, 20], TC.port % [_lieu(id), roundi(p.valeur), ""]]
	if p.refus == "":
		lignes.append([TC.expedier, TC.expedier_aide, _envoyer.bind("commerce_expedier", {"lieu": id})])
	else:
		lignes.append([TC.expedier, p.refus, null, Color(ENCRE, 0.45)])
	lignes.append([TC.seul_oui if p.seul else TC.seul_non, TC.seul_aide,
		_envoyer.bind("commerce_expedier_seul", {"lieu": id, "seul": not p.seul})])
	lignes.append([TC.voir, "", _voir.bind(Lecture.lieu(id).get("p", Vector2.ZERO))])
	ouvrir_detail(lignes)

func _envoyer(type: String, d: Dictionary) -> void:
	if pilote != null:
		pilote.envoyer(type, d)
	fermer_detail()

# Pirates et corsaires (bloc 132) : état de chaque groupe, clic pour voir sur la carte.
func _pirates(camp: String) -> void:
	intertitre(TM.pirates_titre)
	for g in LP.groupes(monde(), camp):
		var ligne: String = TM.voir % [g.nom, g.etat]
		if g.p == null:
			ajouter(ligne)
		else:
			ajouter([ligne, TM.voir_aide, _voir.bind(g.p)])

# Centre la carte (outils de carte) sans fermer l'écran.
func _voir(p: Vector2) -> void:
	var o := get_tree().get_first_node_in_group("outils_carte") if is_inside_tree() else null
	if o != null:
		o.situer(p, 4.0)

# Position d'un convoi : entre ses deux lieux, selon les jours écoulés.
func _ou(c: Dictionary) -> Array:
	var a: Vector2 = Lecture.lieu(c.de).get("p", Vector2.ZERO)
	var b: Vector2 = Lecture.lieu(c.vers).get("p", Vector2.ZERO)
	var j := Temps.jour(monde())
	var t := clampf((j - float(c.depart)) / maxf(1.0, float(c.arrivee) - float(c.depart)), 0.0, 1.0)
	return [a.lerp(b, t), t]

func _flotte(camp: String) -> void:
	var f := Commerce.flotte(monde())
	intertitre(TC.flotte)
	if not f.espagne:
		ajouter(TC.flotte_absente)
		return
	var aide: String = TC.flotte_aide_esp if camp == "esp" else TC.flotte_aide
	if not f.convoi.is_empty():
		var c: Dictionary = f.convoi
		var o := _ou(c)
		ajouter([TC.flotte_mer % [_lieu(c.de), _lieu(c.vers), roundi(o[1] * 100.0), roundi(_valeur(c.cargaison))],
			TC.flotte_galions % int(c.escorte) + aide, _voir.bind(o[0])])
	else:
		var mois := int(Temps.calendrier(Temps.jour(monde())).mois) - 1
		var prochain: String = TC.mois_flotte[0] if mois >= f.mois[1] or mois < f.mois[0] else TC.mois_flotte[1]
		ajouter([TC.flotte_port % prochain, aide])
	if not f.retenue.is_empty():
		ajouter([TC.flotte_retenue, "", null, ROUGE])
	ajouter(TC.flotte_bilan % [int(f.parties) - int(f.perdues) - (0 if f.convoi.is_empty() else 1), int(f.perdues)])

func _convois(camp: String) -> void:
	intertitre(TC.routes)
	var liste := Commerce.convois(monde()).filter(func(c): return c.camp == camp and c.genre != "flota")
	liste.sort_custom(func(a, b): return float(a.arrivee) < float(b.arrivee))
	if liste.is_empty():
		ajouter(TC.aucune_route)
	for c in liste.slice(0, 12):
		var o := _ou(c)
		var esc: String = (TC.convoi_escorte % int(c.escorte) if int(c.escorte) > 0 else TC.convoi_seul) \
			if c.genre == "mer" else String(TC.genres.get(c.genre, c.genre))
		ajouter([TC.convoi % [_lieu(c.de), _lieu(c.vers), roundi(o[1] * 100.0), esc],
			TC.convoi_aide % [roundi(_valeur(c.cargaison)), Temps.texte_date(float(c.arrivee))], _voir.bind(o[0])])

func _marche() -> void:
	intertitre(TC.marche)
	var m := Commerce.marche(monde())
	for g in m:
		var d: Dictionary = m[g]
		var unite: String = TC.unites.get(d.unite, d.unite)
		var ligne: String = (TC.prix_bas if d.prix < d.base * 0.95 else TC.prix) % [d.nom, _ecus(d.prix), unite]
		var aide: String = TC.prix_aide % [_ecus(d.base), roundi(d.inonde), d.unite]
		ajouter([ligne, aide, ouvrir_detail.bind([ligne, d.description, aide])])

func _routes(camp: String) -> void:
	intertitre(TC.routes)
	var groupes := {}
	var ordre := []
	for c in Commerce.convois(monde()):
		if (camp != "" and c.camp != camp) or c.genre == "canot" or c.genre == "caravane":
			continue
		var cle := "%s|%s|%s" % [c.genre, c.de, c.vers]
		if not groupes.has(cle):
			groupes[cle] = {"c": c, "n": 0, "or": 0.0, "arrivee": float(c.arrivee)}
			ordre.append(cle)
		groupes[cle].n += 1
		groupes[cle]["or"] += _valeur(c.cargaison)
		groupes[cle].arrivee = minf(groupes[cle].arrivee, float(c.arrivee))
	ordre.sort_custom(func(a, b): return groupes[a]["or"] > groupes[b]["or"])
	if ordre.is_empty():
		ajouter(TC.aucune_route)
	for cle in ordre.slice(0, 8):
		var g: Dictionary = groupes[cle]
		var c: Dictionary = g.c
		var ligne: String = TC.route_flotte % [_lieu(c.de), _lieu(c.vers), roundi(g["or"])] if c.genre == "flota" \
			else (TC.route_un if g.n == 1 else TC.route) % ([_lieu(c.de), _lieu(c.vers), roundi(g["or"])] if g.n == 1
				else [_lieu(c.de), _lieu(c.vers), roundi(g["or"]), g.n])
		# Ligne simple (sans clic) : elle passe à la ligne au lieu de déborder du volet.
		ajouter([ligne, TC.route_aide % Temps.texte_date(g.arrivee)])

func _couronnes() -> void:
	intertitre(TC.couronnes)
	var p: Dictionary = Donnees.lire("puissances")["puissances"]
	var camps := p.keys()
	var vues := {}
	for c in camps:
		vues[c] = Commerce.vue(monde(), c)
	camps.sort_custom(func(a, b): return vues[a].recettes_an > vues[b].recettes_an)
	for c in camps:
		ajouter([TC.couronne % [_nom(c), roundi(vues[c].recettes_an)], TC.couronne_aide % [vues[c].convois, vues[c].comptoirs.size()]])

func _choisir_lieu() -> void:
	var lignes := [[TC.choisir_lieu, "", null, ROUGE, 20]]
	for id in Commerce.lieux_pour_comptoir(monde(), _camp()):
		lignes.append([TC.lieu_comptoir % _lieu(id), "", _ouvrir.bind(id)])
	ouvrir_detail(lignes)

func _ouvrir(id: String) -> void:
	pilote.envoyer("commerce_comptoir", {"lieu": id})
	fermer_detail()

# 3,1 à la française.
func _ecus(x: float) -> String:
	return ("%.1f" % x).replace(".", ",")

func _valeur(cargaison: Dictionary) -> float:
	var m := Commerce.marche(monde())
	var v := 0.0
	for g in cargaison:
		v += float(cargaison[g]) * (float(m[g].prix) if m.has(g) else 1.5)
	return v

func _lieu(id: String) -> String:
	return String(Carte.lieu(id).get("nom", id))

func _nom(camp: String) -> String:
	return String(Donnees.lire("puissances")["puissances"].get(camp, {}).get("nom", camp))
