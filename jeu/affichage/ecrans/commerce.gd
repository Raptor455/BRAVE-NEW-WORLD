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
	if not _couronne():
		_couronnes()
	_marche()
	_routes(camp if _couronne() else "")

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
