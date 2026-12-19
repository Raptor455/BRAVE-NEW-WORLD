extends "res://tests/cas.gd"

# Écran Compagnie (affichage/ecrans/) : la création passe par une commande,
# la table de lecture ne change pas l'état, et une ligne dont le domaine
# n'est pas encore branché est grisée avec sa raison.

const Pilote = preload("res://affichage/pilote.gd")
const Table = preload("res://affichage/ecrans/compagnie_table.gd")
const Ecran = preload("res://affichage/ecrans/compagnie.tscn")
const Lecture = preload("res://affichage/lecture.gd")

func test_table_quatre_rubriques() -> void:
	var titres := []
	for r in Table.RUBRIQUES:
		titres.append(r.titre)
	egal(titres, ["Troupe", "Contrats", "Caisse", "Renom", "Maison"], "Rubriques :")

func test_lieux_de_depart() -> void:
	var lieux := Table.lieux_depart()
	verifier(lieux.size() >= 10, "Trop peu de lieux de départ : %d" % lieux.size())
	var ids := lieux.map(func(l): return l.id)
	verifier(Table.LIEU_DEFAUT in ids, "Amiens absent des lieux de départ")
	verifier(not ("lima" in ids), "Lima n'est pas en Europe")

func test_sans_compagnie_rien_a_lire() -> void:
	var p := Pilote.new(3)
	p.demarrer(false)
	var v := Table.lire(p.partie.monde, p.joueur)
	verifier(v.compagnie.is_empty(), "Compagnie inattendue")
	egal(v.rubriques.size(), 0, "Rubriques sans compagnie :")

func test_lecture_sans_ecriture_et_grises() -> void:
	var p := Pilote.new(4)
	p.demarrer(false)
	egal(p.lever_compagnie({"nom": "Bande noire", "couleurs": ["#1b1b1b", "#f2d16b"], "lieu": "milan"}), "", "Refus :")
	var avant: Dictionary = p.partie.vers_dict()
	var v := Table.lire(p.partie.monde, p.joueur)
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	egal(v.compagnie.nom, "Bande noire", "Nom :")
	egal(v.rubriques.size(), 5, "Rubriques :")
	var lieu: Dictionary = v.rubriques[0].lignes[0]
	egal([lieu.libelle, lieu.texte, lieu.grise], ["Lieu", "Milan", false], "Ligne du lieu :")
	var grises := 0
	for r in v.rubriques:
		for l in r.lignes:
			if l.grise:
				grises += 1
				egal(l.texte, Table.T.vide, "Valeur grisée de %s :" % l.libelle)
				verifier(l.aide.begins_with("Pas encore en jeu"), "Raison absente pour %s" % l.libelle)
	# Tous les domaines de l'écran fournissent vue_compagnie depuis le temps 2 de la compagnie.
	egal(grises, 0, "Lignes grisées :")
	var o: Dictionary = v.rubriques[1].offres
	egal(o.titre, "Offres à Milan", "Titre des offres :")

func test_formats() -> void:
	egal(Table.formater(12, "or"), "12 or", "Or :")
	egal(Table.formater(7, "jours"), "7 jours", "Jours :")
	egal(Table.formater(null, "or"), "—", "Absent :")
	egal(Table.formater(["Quartier-maître"], "liste"), "Quartier-maître", "Liste :")
	egal(Table.formater({"France": 12, "Espagne": -3}, "par_pays"), "France +12\nEspagne -3", "Faveur :")

func test_creation_par_le_formulaire() -> void:
	var p := Pilote.new(5)
	p.demarrer(false)
	var e = Ecran.instantiate()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	verifier(e.champ_nom != null, "Formulaire de création absent")
	egal(e.onglets.size(), 5, "Onglets :")
	e.champ_nom.text = "  "
	verifier(e.lever_compagnie() != "", "Un nom vide doit être refusé")
	e.champ_nom.text = "Compagnie du Dauphin"
	e.choix_fond.select(2)
	egal(e.lever_compagnie(), "", "Refus :")
	var c: Dictionary = Table.lire(p.partie.monde, p.joueur).compagnie
	egal(c.get("nom"), "Compagnie du Dauphin", "Compagnie levée :")
	egal(c.get("couleurs"), ["#9b1c1c", "#f2d16b"], "Couleurs :")
	egal(c.get("lieu"), "amiens", "Lieu par défaut :")
	egal(e.titre.text, "Compagnie du Dauphin", "Titre du volet :")
	egal(c.get("capitaine"), "Gabriel de Vaux", "Capitaine par défaut :")
	e.free()

func _textes(actions: Array) -> Array:
	return actions.map(func(a): return a.texte)

func test_actions_de_la_compagnie() -> void:
	var p := Pilote.new(6)
	p.demarrer(false)
	egal(p.lever_compagnie({"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens",
		"capitaine": "Jean de Gassion", "age": 42}), "", "Levée :")
	var m = p.partie.monde
	var troupe := Table.actions(m, p.joueur, "troupe")
	var types := troupe.map(func(a): return a.type)
	egal(types, ["centrer", "recruter", "acheter_vivres", "engager_officier", "engager_officier", "engager_officier"], "Troupe :")
	verifier(troupe[3].texte.begins_with("Engager : Quartier-maître"), "Officier : %s" % troupe[3].texte)
	egal(Table.actions(m, p.joueur, "contrats"), [], "Sans contrat, pas d'ordre de mission")
	var v := Table.lire(m, p.joueur)
	egal(v.rubriques[0].lignes[1].texte, "Jean de Gassion, 42 ans", "Capitaine :")
	# Un contrat signé : marcher vers l'objectif, rompre en deux clics.
	var offres: Array = v.rubriques[1].offres.liste
	verifier(not offres.is_empty(), "Aucune offre à Amiens")
	if offres.is_empty():
		return
	egal(p.envoyer("signer_contrat", {"offre": offres[0].id}), "", "Signature :")
	var contrats := Table.actions(m, p.joueur, "contrats")
	egal(contrats.map(func(a): return a.type), ["marcher", "rompre_contrat"], "Contrat :")
	verifier(contrats[0].texte.contains(" km · "), "Distance : %s" % contrats[0].texte)
	egal(contrats[0].refus, "", "Marche permise :")
	var e = Ecran.instantiate()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	e.agir(contrats[1])
	verifier(not Lecture.compagnie_du_joueur(m, p.joueur).contrat.is_empty(), "Un clic ne rompt pas")
	egal(e.agir(contrats[1]), "", "Rompre :")
	verifier(Lecture.compagnie_du_joueur(m, p.joueur).contrat.is_empty(), "Contrat rompu au second clic")
	e.free()

func test_rallier_apres_dispersion() -> void:
	var p := Pilote.new(7)
	p.demarrer(false)
	p.lever_compagnie({"nom": "Les Loups", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": "amiens"})
	var m = p.partie.monde
	var c := Lecture.compagnie_du_joueur(m, p.joueur)
	Lecture.Compagnie.fiche(m, c.id).renom = 5
	Lecture.Troupes.armees(m).erase(c.armee)
	var a := Table.actions(m, p.joueur, "troupe")
	egal(a.map(func(x): return x.type), ["rallier"], "Seule action :")
	egal(p.envoyer("rallier", {}), "", "Rallier :")
	egal(Lecture.compagnie_du_joueur(m, p.joueur).renom, 0, "Renom perdu même ralliée avant le relevé :")
	verifier(not Lecture.Troupes.armee(m, str(Lecture.compagnie_du_joueur(m, p.joueur).armee)).is_empty(), "Troupe ralliée")
