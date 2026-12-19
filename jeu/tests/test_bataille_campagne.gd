extends "res://tests/cas.gd"

# Bataille dans la campagne (rattrapage V250, fil B2) : rôles d'attaquant et de
# défenseur, armées voisines, moral et fatigue portés dans la bataille, terrain du
# lieu, pertes régiment par régiment, résolution immédiate, retraite, repli.

const Partie = preload("res://simulation/partie.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Commande = preload("res://commandes/commande.gd")
const Carte = preload("res://simulation/carte.gd")

func _partie() -> Partie:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	return p

func _ouvrir(p: Partie) -> Dictionary:
	var n := 0
	while Bataille.en_cours(p.monde).is_empty() and n < 64 * 3:
		p.pas()
		n += 1
	return {} if Bataille.en_cours(p.monde).is_empty() else Bataille.en_cours(p.monde)[0]

# L'armée qui marche attaque ; le défenseur immobile tient, avec l'armée amie voisine.
func test_attaquant_et_voisines() -> void:
	var p := _partie()
	var e1 := Troupes.creer_armee(p.monde, "esp", "Essai", "corbie", {"tercio": 1})
	var e2 := Troupes.creer_armee(p.monde, "esp", "Renfort", "corbie", {"chevleg": 1})
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 2, "piquiers": 1})
	p.pas()
	Marche.marcher(p.monde, a, "corbie")
	var inst := _ouvrir(p)
	verifier(not inst.is_empty(), "La bataille s'ouvre à l'arrivée")
	if inst.is_empty():
		return
	egal(inst.ids[0], [a], "Attaquant :")
	egal(inst.ids[1].size(), 2, "Défenseurs (l'armée et sa voisine) :")
	verifier(e1 in inst.ids[1] and e2 in inst.ids[1], "Les deux armées espagnoles se battent")
	egal(inst.plans, ["attaquer", "tenir"], "Plans :")
	egal(inst.regs[0].size(), 5, "Chaque régiment garde son rang, son type et son modèle d'atelier :")

# Une armée épuisée et démoralisée entre dans la bataille plus faible.
func test_moral_et_fatigue() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 1})
	var m0 := Bataille.modificateurs(p.monde, a, 0)
	egal(m0, {"a": 1.0, "d": 1.0, "m": 0.92, "s": 1.0, "cav": 1.0}, "Armée fraîche sans général :")
	var gid: String = load("res://simulation/generaux.gd").creer(p.monde, "fra", "Essai")
	var g: Dictionary = load("res://simulation/generaux.gd").general(p.monde, gid)
	g["xp"] = 7
	g["traits"] = ["cav", "prud"]
	Troupes.armee(p.monde, a)["chef"] = gid
	egal(Bataille.modificateurs(p.monde, a, 1), {"a": 1.08, "d": 1.12, "m": 1.06, "s": 1.0, "cav": 1.25},
		"Général deux étoiles, cavalier et prudent, en défense :")
	Troupes.armee(p.monde, a)["chef"] = ""
	p.pas()
	Troupes.armee(p.monde, a)["moral"] = 20.0
	Marche.armee(p.monde, a)["fatigue"] = 60.0
	var m := Bataille.modificateurs(p.monde, a, 0)
	verifier(m.m < 0.85 and m.s < 0.85 and m.a < 0.95, "Moral, vitesse et attaque baissent : " + str(m))
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	var u: Dictionary = inst.b.carres[int(inst.regs[0][1][0])]
	verifier(u.has("mod") and is_equal_approx(float(u.mod.s), m.s), "Le carré emporte ses multiplicateurs")

# Le champ suit le pays : plus de bois en forêt, plus de collines en montagne.
func test_terrain_du_lieu() -> void:
	egal(Bataille.nature_du_lieu("briancon"), "montagne", "Briançon :")
	egal(Bataille.nature_du_lieu("amiens"), "plaine", "Amiens :")
	egal(Bataille.nature_du_lieu("quebec"), "foret", "Québec :")
	var pl := Bataille.terrain_du_champ(7)
	egal(Bataille.terrain_du_champ(7, "plaine"), pl, "Plaine inchangée :")
	verifier(Bataille.terrain_du_champ(7, "foret").forets.size() == pl.forets.size() + 2, "Deux bois de plus en forêt")
	verifier(Bataille.terrain_du_champ(7, "montagne").collines.size() == pl.collines.size() + 1, "Une colline de plus en montagne")

# Résolution immédiate : définitive, pertes régiment par régiment, retour au journal.
func test_resolution_immediate() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 3, "piquiers": 2, "cuirass": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	var ch := Bataille.chances(p.monde, inst)
	verifier(ch > 0.55 and ch < 1.0, "Six régiments contre un tercio : chances favorables (%.2f)" % ch)
	Bataille.en_cours(p.monde).append(inst)
	var r := p.soumettre(Commande.creer("trancher_bataille", "ia:fra", p.monde.tick, {"armee": a, "issue": "auto"}))
	egal(r, "", "Ordre accepté :")
	p.pas()
	verifier(Bataille.en_cours(p.monde).is_empty(), "La bataille est finie aussitôt")
	var j: Dictionary = Bataille.journal(p.monde).back()
	egal(j.issue, "auto", "Issue :")
	verifier(j.retour[0] > 0.0 and j.retour[0] < j.engages[0], "Retour en campagne noté (%.0f sur %.0f)" % [j.retour[0], j.engages[0]])
	var hs := {}
	for u in Troupes.armee(p.monde, a).get("regiments", []):
		hs[roundi(u.hommes)] = true
	verifier(hs.size() > 1, "Les régiments ne reviennent pas tous au même effectif")
	verifier(JSON.from_native(p.monde.vers_dict()) is Dictionary, "La partie se sauvegarde encore")

# Retraite : l'attaquant renonce, perd 3 %, puis 8 % sur la route du repli.
func test_retraite() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 2})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 2})
	p.pas()
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	Bataille.en_cours(p.monde).append(inst)
	var h0 := Troupes.effectif(p.monde, a)
	var j := Bataille.retraite(p.monde, inst, 0)
	egal(j.vainqueur, 1, "Vainqueur :")
	egal(j.issue, "retraite", "Issue :")
	verifier(absf(Troupes.effectif(p.monde, a) - h0 * 0.97 * 0.92) < 1.0, "L'attaquant perd 3 %% puis 8 %% (%.0f sur %.0f)" % [Troupes.effectif(p.monde, a), h0])
	verifier(j.replis.has(a), "Il se replie")

# Une garnison battue se rend ; une armée sans refuge est anéantie.
func test_garnison_rendue_et_aneantie() -> void:
	var p := _partie()
	var g := Troupes._creer(p.monde, "fra", "Garnison", "", "reims", true, 65.0, {"mousquet": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 2})
	p.pas()
	var inst := Bataille.ouvrir(p.monde, [[e], [g]])
	var j := Bataille.suites(p.monde, inst, Bataille.restes(inst), 0, "")
	egal(j.replis.get(g, ""), "rendue", "La garnison :")
	verifier(Troupes.armee(p.monde, g).is_empty(), "La garnison a disparu")
	# sans un seul lieu ami ni neutre, plus de refuge
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 1})
	var e2 := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 2})
	p.pas()
	for l in p.monde.etat.carte.proprietaires:
		p.monde.etat.carte.proprietaires[l] = "esp"
	for l in Carte.ids():
		p.monde.etat.sieges.maitres[l] = "esp"
	verifier(Bataille.refuge(p.monde, a, "reims") == "", "Aucun refuge dans un pays tout ennemi")
	var inst2 := Bataille.ouvrir(p.monde, [[e2], [a]])
	var j2 := Bataille.suites(p.monde, inst2, Bataille.restes(inst2), 0, "")
	egal(j2.replis.get(a, ""), "aneantie", "L'armée sans refuge :")

# Le vaincu se replie vers son lieu le plus proche, sans ennemi à moins de 8 km.
func test_refuge_le_plus_proche() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 1})
	Troupes.creer_armee(p.monde, "esp", "Essai", "amiens", {"tercio": 1})
	p.pas()
	var r := Bataille.refuge(p.monde, a, "amiens")
	verifier(r != "" and r != "amiens", "Refuge hors d'Amiens (%s)" % r)
	egal(Troupes.maitre(p.monde, r), "fra", "Le refuge est français :")

# Le vainqueur devant une ville ennemie commence le siège quand le vaincu s'est replié.
func test_vainqueur_assiege() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 3})
	p.pas()
	var inst := Bataille.ouvrir(p.monde, [[e], [a]])
	Bataille.suites(p.monde, inst, Bataille.restes(inst), 0, "")
	var n := 0
	while p.monde.DOMAINES["sieges"].siege(p.monde, "reims").is_empty() and n < 64 * 8:
		p.pas()
		n += 1
	verifier(not p.monde.DOMAINES["sieges"].siege(p.monde, "reims").is_empty(), "Le siège de Reims s'ouvre")

# Le conseil lit les deux armées, leur composition, les chances ; le rapport dit les suites.
func test_lecture_conseil_et_suites() -> void:
	var LB = load("res://affichage/lecture_bataille.gd")
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Armée de Champagne", "reims", {"mousquet": 2, "piquiers": 1})
	var e := Troupes.creer_armee(p.monde, "esp", "Tercio de Naples", "reims", {"tercio": 1})
	p.pas()
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	var c: Dictionary = LB.conseil(p.monde, inst, 1)
	egal(c.attaque, false, "Le camp 1 défend :")
	egal(c.camps[0].armees, ["Tercio de Naples"], "Mon armée d'abord :")
	egal(c.camps[1].compo, ["2 × Mousquetaires", "1 × Piquiers"], "Composition adverse :")
	verifier(c.chances != "" and c.date != "", "Chances et date lues")
	Bataille.en_cours(p.monde).append(inst)
	var j := Bataille.retraite(p.monde, inst, 1)
	var s: String = LB.consequences(p.monde, j)
	verifier(s.contains("Retraite") and s.contains("Tercio de Naples"), "Suites : " + s)

# Le registre lit aussi une entrée ancienne (sans lieu, noms, retour, issue ni replis).
func test_registre_entree_ancienne() -> void:
	var p := _partie()
	Bataille.journal(p.monde).append({"jour": 3.0, "camps": ["fra", "esp"], "armees": [["a1"], ["a2"]],
		"vainqueur": 1, "duree": 95.0, "engages": [3000.0, 2500.0], "pertes": [900.0, 300.0]})
	var e = load("res://affichage/ecrans/batailles.tscn").instantiate()
	e.pilote = {"partie": {"monde": p.monde}, "joueur": "", "mode": "compagnie"}
	Engine.get_main_loop().root.add_child(e)
	e.ouvrir(0)
	egal(e.rang, 0, "Rapport ouvert :")
	verifier(e.liste.get_child_count() > 4, "Le rapport ancien s'affiche")
	e.feuilleter(1)
	egal(e.rang, 0, "Un seul rapport : on reste dessus :")
	e.queue_free()

# Sortie de la garnison : elle livre bataille aux assiégeants, puis rentre ou se rend.
func test_sortie_de_la_garnison() -> void:
	var p := _partie()
	var S = p.monde.DOMAINES["sieges"]
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"mousquet": 1})
	var n := 0
	while S.siege(p.monde, "reims").is_empty() and n < 64 * 3:
		p.pas()
		n += 1
	verifier(not S.siege(p.monde, "reims").is_empty(), "Reims est assiégée")
	var g0: float = S.garnison(p.monde, "reims")
	verifier(g0 > 0.0, "Reims a une garnison (%.0f)" % g0)
	var r := p.soumettre(Commande.creer("siege_sortie", "ia:fra", p.monde.tick, {"lieu": "reims"}))
	egal(r, "", "Sortie acceptée :")
	p.pas()
	egal(Bataille.en_cours(p.monde).size(), 1, "La sortie ouvre une bataille :")
	egal(S.garnison(p.monde, "reims"), 0.0, "La garnison est hors des murs :")
	n = 0
	while (not Bataille.en_cours(p.monde).is_empty() or S._sortie_de(p.monde, "reims") != "") and n < 64 * 4:
		p.pas()
		n += 1
	verifier(Bataille.en_cours(p.monde).is_empty(), "La bataille est finie")
	egal(S._sortie_de(p.monde, "reims"), "", "Plus d'armée de sortie :")
	var j: Dictionary = Bataille.journal(p.monde).back()
	if int(j.vainqueur) == 0:
		verifier(S.garnison(p.monde, "reims") > 0.0, "Victorieuse, la garnison est rentrée")
	else:
		egal(j.replis.values().has("rendue"), true, "Vaincue, la garnison s'est rendue :")

# Deux chefs rivaux côte à côte se gênent : l'attaque baisse.
func test_rivalite() -> void:
	var p := _partie()
	var G = load("res://simulation/generaux.gd")
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 1})
	var b := Troupes.creer_armee(p.monde, "fra", "Voisine", "reims", {"mousquet": 1})
	p.pas()
	for x in [[a, ["fouge"]], [b, ["prud"]]]:
		var gid: String = G.creer(p.monde, "fra", "Essai")
		G.general(p.monde, gid)["traits"] = x[1]
		G.general(p.monde, gid)["xp"] = 0
		Troupes.armee(p.monde, x[0])["chef"] = gid
	egal(Bataille.modificateurs(p.monde, a, 0).a, 1.12, "Hors bataille commune, pas de gêne :")
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	var seule := Bataille.ouvrir(p.monde, [[a], [e]])
	egal(seule.b.carres[0].mod.a, 1.12, "La voisine ne combat pas : pas de gêne :")
	var ens := Bataille.ouvrir(p.monde, [[a, b], [e]])
	var vus := {}
	for c in ens.b.carres:
		if int(c.camp) == 0:
			vus[c.mod.a] = true
	verifier(vus.has(0.952) and vus.has(0.85), "Ensemble : fougueux 1,12 × 0,85 et prudent × 0,85 (%s)" % str(vus.keys()))
	var pr := Bataille.chances(p.monde, ens)
	var chef_b: String = Troupes.armee(p.monde, b)["chef"]
	Troupes.armee(p.monde, b)["chef"] = ""
	var pn := Bataille.chances(p.monde, ens)
	Troupes.armee(p.monde, b)["chef"] = chef_b
	verifier(absf(sqrt(pr / (1.0 - pr)) - 0.85 * sqrt(pn / (1.0 - pn))) < 1e-9, "Chances sans bataille jouée : rivalité comptée (%.3f contre %.3f)" % [pr, pn])
	# trois chefs à 4, 2 et 2 étoiles : seuls les deux premiers comptent, écart 2, pas de gêne
	var c3 := Troupes.creer_armee(p.monde, "fra", "Troisième", "reims", {"mousquet": 1})
	var gid3: String = G.creer(p.monde, "fra", "Essai")
	Troupes.armee(p.monde, c3)["chef"] = gid3
	G.general(p.monde, gid3)["traits"] = []
	G.general(p.monde, gid3)["xp"] = G.XP_ETOILE[4]
	G.general(p.monde, Troupes.armee(p.monde, a)["chef"])["xp"] = G.XP_ETOILE[2]
	G.general(p.monde, Troupes.armee(p.monde, b)["chef"])["xp"] = G.XP_ETOILE[2]
	egal(Bataille.rivalite_du_camp(p.monde, [a, b, c3]), 1.0, "4, 2 et 2 étoiles : pas de rivalité :")
	egal(Bataille.rivalite_du_camp(p.monde, [a, b]), 0.85, "Les deux à 2 étoiles seuls : rivaux :")

# Difficulté (DIFF.bat de la V250) : la cote du camp du joueur ×1,18 en facile,
# ×0,88 en difficile ; rien entre ordinateurs ni à plusieurs joueurs.
func _presque(a: float, b: float, m: String) -> void:
	verifier(absf(a - b) < 1e-9, "%s %f contre %f" % [m, a, b])

func test_difficulte() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 2})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	var p0 := Bataille.chances(p.monde, inst)
	var Depart = preload("res://simulation/depart.gd")
	Depart.choisir(p.monde, "facile")
	_presque(Bataille.chances(p.monde, inst), p0, "Entre ordinateurs, la difficulté ne joue pas :")
	if not p.monde.etat.has("diplomatie"):
		p.monde.etat["diplomatie"] = {}
	if not p.monde.etat.diplomatie.has("maitres"):
		p.monde.etat.diplomatie["maitres"] = {}
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	var r0 := p0 / (1.0 - p0)
	var pf := Bataille.chances(p.monde, inst)
	_presque(pf / (1.0 - pf), r0 * 1.18, "Facile, joueur attaquant : cote ×1,18 :")
	Depart.choisir(p.monde, "difficile")
	var pd := Bataille.chances(p.monde, inst)
	_presque(pd / (1.0 - pd), r0 * 0.88, "Difficile : cote ×0,88 :")
	p.monde.etat.diplomatie.maitres.erase("fra")
	p.monde.etat.diplomatie.maitres["esp"] = "j1"
	pd = Bataille.chances(p.monde, inst)
	_presque(pd / (1.0 - pd), r0 / 0.88, "Difficile, joueur défenseur : cote de l'attaquant ÷0,88 :")
	p.monde.etat.diplomatie.maitres["fra"] = "j2"
	_presque(Bataille.chances(p.monde, inst), p0, "À deux joueurs, la difficulté ne joue pas :")

# Chevrons (+5 % d'attaque, +4 % de moral chacun) et doctrine du camp, régiment par régiment.
func _mod_du_regiment(inst: Dictionary, k: int) -> Dictionary:
	return inst.b.carres[int(inst.regs[k][1][0])].mod

func test_chevrons_et_doctrine() -> void:
	var p := _partie()
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 2})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	Troupes.armee(p.monde, a)["regiments"][0]["xp"] = 12
	var base := Bataille.ouvrir(p.monde, [[a], [e]])
	var v0 := _mod_du_regiment(base, 0)
	var v1 := _mod_du_regiment(base, 1)
	egal(base.regs[0][2], 0, "Premier régiment suivi :")
	_presque(float(v0.a) / float(v1.a), 1.15, "Trois chevrons : +15 % d'attaque :")
	verifier(absf(float(v0.m) / float(v1.m) - 1.12) < 0.002, "Trois chevrons : +12 %% de moral (%s contre %s)" % [str(v0.m), str(v1.m)])
	_presque(Bataille.veterans(p.monde, [a]), 1.075, "vetMul, deux régiments égaux dont un à trois chevrons :")
	Troupes.armee(p.monde, a)["regiments"][0]["xp"] = 0
	p.monde.etat["troupes"].get_or_add("service", {})["fra"] = {"reserve": 0, "doctrine": "elan", "reforme": -1, "mois": -1, "numero": 0}
	var el := Bataille.ouvrir(p.monde, [[a], [e]])
	var d1 := _mod_du_regiment(el, 1)
	verifier(absf(float(d1.a) / float(v1.a) - 1.05) < 0.002, "Élan : +5 %% d'attaque (%s)" % str(d1.a))
	verifier(absf(float(d1.d) / float(v1.d) - 0.97) < 0.002, "Élan : −3 %% de défense (%s)" % str(d1.d))
