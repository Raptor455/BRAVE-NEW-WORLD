extends RefCounted

# Dessin de l'atelier des régiments (ecrans/atelier.gd), aux places de jeu/armees.gd (V250).
# Chaque fonction reçoit l'écran « a » : son état (tenue, volet, dossier…) et ses zones cliquables.

const H = preload("res://affichage/theme.gd")
const I = preload("res://affichage/interface.gd")
const T = preload("res://affichage/ecrans/textes_atelier.gd").T
const Atelier = preload("res://simulation/atelier.gd")
const Tenues = preload("res://affichage/tenues.gd")
const Drapeau = preload("res://affichage/drapeau.gd")
const FOND := Color("0a1b23")
const ENCRE := Color("132c34")
const SAGE := Color("27494b")
const ROUILLE := Color("d87b65")
const TRAIT := Color("9e895658")
const SCENE := Rect2(175, 215, 544, 316)
const DEFILE := Rect2(89, 53, 1422, 720)

# ---- Outils ----

static func mot(a: Control, p: Vector2, s: String, corps: int, ton: Color, police := "texte", centre := false) -> void:
	var f := H.police(police)
	if centre:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * 0.5
	a.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, ton)

static func court(s: String, w: float, corps: int, police := "texte") -> String:
	var f := H.police(police)
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= w:
		return s
	var r := s
	while r != "" and f.get_string_size(r + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x > w:
		r = r.left(-1)
	return r + "…"

static func boite(a: Control, r: Rect2, fond: Color, bord: Color, rayon := 4) -> void:
	a.draw_style_box(H.boite(fond, bord, rayon), r)

static func bouton(a: Control, r: Rect2, cle: String, s: String, actif := false, corps := 15) -> void:
	a.zones[cle] = r
	var dessus: bool = a.survol == cle
	boite(a, r, H.OR if actif else (SAGE if dessus else ENCRE), H.OR if actif or dessus else TRAIT)
	mot(a, r.get_center() + Vector2(0, corps * 0.36), court(s, r.size.x - 12, corps, "gras"), corps, H.NUIT if actif else H.IVOIRE, "gras", true)

static func rubrique(a: Control, s: String, y: int) -> void:
	mot(a, Vector2(761, y), s, 23, H.OR, "titre")
	var l := H.police("titre").get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	a.draw_line(Vector2(781 + l, y - 7), Vector2(1420, y - 7), TRAIT)

static func options(a: Control, cle: String, liste: Dictionary, y: int, colonnes: int, h: int) -> void:
	var w := 665.0 / colonnes
	var i := 0
	for valeur in liste:
		var r := Rect2(762 + i % colonnes * w, y + floori(float(i) / colonnes) * (h + 7), w - 7, h)
		var choisi: bool = valeur == (a.pays if cle == "pays" else str(a.tenue.get(cle, "")))
		bouton(a, r, "opt:%s:%s" % [cle, valeur], str(liste[valeur]), choisi, (13 if colonnes >= 6 else 14) if h <= 40 else 16)
		i += 1

static func teinte(a: Control, nom: String, cle: String, y: int) -> void:
	mot(a, Vector2(761, y + 23), nom, 15, H.PALE, "gras")
	a.zones["rgb:" + cle] = Rect2(908, y, 38, 32)
	a.draw_circle(Vector2(926, y + 16), 14, Color(a.tenue[cle]), true, -1, true)
	a.draw_arc(Vector2(926, y + 16), 14, 0, TAU, 32, H.OR, 1, true)
	mot(a, Vector2(926, y + 22), "+", 17, H.IVOIRE, "gras", true)
	for i in a.NUANCIER.size():
		var c: String = "#" + a.NUANCIER[i]
		var r := Rect2(958 + 36 * i, y, 30, 32)
		var cle_b := "opt:%s:%s" % [cle, c]
		if c == str(a.tenue[cle]) or a.survol == cle_b:
			boite(a, r.grow(2), FOND, H.OR)
		boite(a, r, Color(c), TRAIT, 3)
		a.zones[cle_b] = r

static func champ(a: Control, cle: String, r: Rect2, vide: String) -> void:
	var actif: bool = a.saisie == cle
	a.zones["mot:" + cle] = r
	boite(a, r, SAGE if actif else ENCRE, H.OR if actif else TRAIT)
	var s := str(a.tenue[cle])
	if actif and int(a.temps * 2) % 2 == 0:
		s += "│"
	mot(a, r.position + Vector2(14, r.size.y * 0.5 + 8), court(s if s != "" else vide, r.size.x - 27, 21, "titre"), 21, H.IVOIRE if s != "" else H.PALE, "titre")

static func pagination(a: Control, x: int, y: int, n: int) -> void:
	if n <= a.PAR_PAGE:
		return
	var total := ceili(float(n) / a.PAR_PAGE)
	if a.page > 0:
		bouton(a, Rect2(x, y, 82, 33), "avant", T.avant, false, 14)
	mot(a, Vector2(x + 133, y + 22), T.page % [a.page + 1, total], 15, H.PALE, "gras", true)
	if a.page + 1 < total:
		bouton(a, Rect2(x + 185, y, 82, 33), "apres", T.apres, false, 14)

static func genre(a: Control) -> String:
	var p := Tenues.revue_de(str(a.tenue.get("base", "")))
	return "art" if p == "revue-canon" else ("cav" if p in ["revue-cuirass", "revue-reitres", "revue-chevleg"] else "inf")

# ---- Écran ----

static func ecran(a: Control) -> void:
	a.zones["fond"] = Rect2(0, 0, 1600, 900)
	a.draw_rect(Rect2(0, 0, 1600, 900), Color("030d14ad"))
	if a.defile and not a.dossier.is_empty():
		boite(a, Rect2(67, 35, 1466, 830), FOND, H.CUIVRE, 9)
		a.draw_rect(DEFILE, Color("31402f"))
		a.draw_rect(Rect2(DEFILE.position + Vector2(0, 470), Vector2(DEFILE.size.x, 250)), Color("3d4c37"))
		_enseigne_defile(a)
		mot(a, Vector2(123, 826), T.defile_bas % [a.tenue.name, I.nombre(a.dossier.stats.hommes)], 24, H.IVOIRE, "titre")
		bouton(a, Rect2(1229, 791, 264, 49), "retour", T.defile_retour, true)
		return
	var cadre := Rect2(141, 65, 1318, 770)
	boite(a, cadre, FOND, H.CUIVRE, 9)
	var p := cadre.position + Vector2(34, 53)
	mot(a, p, T.titre, 33, H.IVOIRE, "titre")
	bouton(a, Rect2(cadre.end.x - 210, p.y - 31, 175, 44), "fermer", T.fermer)
	a.draw_line(Vector2(p.x, p.y + 25), Vector2(cadre.end.x - 34, p.y + 25), TRAIT)
	if a.dossier.is_empty():
		mot(a, Vector2(800, 440), T.compagnie, 22, H.IVOIRE, "titre", true)
		mot(a, Vector2(800, 480), T.compagnie_2, 17, H.PALE, "texte", true)
		return
	var x := cadre.end.x - 437
	mot(a, Vector2(x, p.y - 19), T.tresor % str(a.dossier.date).to_upper(), 13, H.PALE, "gras")
	mot(a, Vector2(x, p.y + 8), T.or % I.nombre(a.dossier.or), 22, H.OR, "titre")
	vue(a)
	if a.message != "":
		mot(a, Vector2(800, 728), court(a.message, 1060, 16, "gras"), 16, H.OR, "gras", true)
	if a.fil_libre != "":
		rgb(a)

static func vue(a: Control) -> void:
	var g := genre(a)
	var onglets := ["Corps", "Livrées"]
	if g != "art":
		onglets.append_array(["Uniforme", "Officier"])
	if g == "cav":
		onglets.append("Chevaux")
	onglets.append_array(["Enseigne", "Collection", "Modèles", "Levée"])
	if not a.volet in onglets and a.volet != "Retrait":
		a.volet = "Corps"
	var pas := 1256.0 / onglets.size()
	for i in onglets.size():
		bouton(a, Rect2(175 + pas * i, 159, pas - 6, 38), "vue:" + onglets[i], T.volets[onglets[i]], a.volet == onglets[i])
	_estrade(a, genre(a))
	var st: Dictionary = a.dossier.stats
	var valeurs := [I.nombre(st.hommes), str(int(st.moral_depart)), T.km % a.dossier.km, T.jours % st.jours, T.or % st.prix]
	for i in valeurs.size():
		var vx := 225 + 109 * i
		mot(a, Vector2(vx, 653), T.stats[i], 12, H.PALE, "gras", true)
		mot(a, Vector2(vx, 684), valeurs[i], 22, H.OR, "titre", true)
		if i > 0:
			a.draw_line(Vector2(vx - 55, 644), Vector2(vx - 55, 686), TRAIT)
	mot(a, Vector2(176, 580), T.nom, 13, H.PALE, "gras")
	champ(a, "name", Rect2(235, 551, 484, 47), str(a.dossier.corps.get(a.tenue.base, "")))
	mot(a, Vector2(175, 621), "%s   ·   %s" % [a.dossier.corps.get(a.tenue.base, a.tenue.base), a.dossier.instruction[a.tenue.train]], 17, H.IVOIRE, "gras")
	match a.volet:
		"Corps": corps(a)
		"Livrées": livrees(a)
		"Uniforme", "Officier", "Chevaux", "Enseigne": aspect(a, g)
		"Collection": collection(a)
		_: registre(a)
	a.draw_line(Vector2(175, 744), Vector2(1425, 744), TRAIT)
	bouton(a, Rect2(175, 764, 265, 46), "defile", T.defile)
	if a.ouvert != "":
		bouton(a, Rect2(458, 764, 133, 46), "copier", T.dupliquer)
		bouton(a, Rect2(600, 764, 119, 46), "supprimer", T.retirer)
		bouton(a, Rect2(728, 764, 148, 46), "nouveau", T.nouveau)
	if a.modifie or a.ouvert == "":
		bouton(a, Rect2(1143, 764, 282, 46), "enregistrer", T.enregistrer, true, 17)
	elif a.volet != "Levée":
		bouton(a, Rect2(1143, 764, 282, 46), "vue:Levée", T.choisir_ville, true, 17)
	else:
		mot(a, Vector2(1278, 794), T.enregistre, 18, H.PALE, "titre", true)

static func corps(a: Control) -> void:
	rubrique(a, T.choisir_corps, 254)
	options(a, "base", a.dossier.corps, 280, 3, 53)
	rubrique(a, T.instruction, 497)
	options(a, "train", a.dossier.instruction, 519, 3, 48)
	mot(a, Vector2(762, 606), T.effet[a.tenue.train], 16, H.IVOIRE)
	mot(a, Vector2(762, 640), T.en_ville if a.dossier.ville_requise else T.en_bourg, 16, H.PALE)
	mot(a, Vector2(762, 674), T.enregistrer_avant, 16, H.PALE)

static func livrees(a: Control) -> void:
	rubrique(a, T.etoffes, 248)
	var liste: Array = Atelier.donnees()["livrees"]
	for i in liste.size():
		var l: Dictionary = liste[i]
		var r := Rect2(762 + i % 2 * 333, 270 + floori(i / 2.0) * 68, 323, 59)
		var cle := "livree:" + str(i)
		var actif: bool = l.teintes.keys().all(func(k): return l.teintes[k] == a.tenue[k])
		boite(a, r, SAGE if a.survol == cle or actif else ENCRE, H.OR if actif else TRAIT)
		a.zones[cle] = r
		var couleurs := ["veste", "bas", "passement", "habit"]
		for c in couleurs.size():
			a.draw_rect(Rect2(r.position + Vector2(14 + c * 18, 12), Vector2(18, 35)), Color(l.teintes[couleurs[c]]))
		mot(a, r.position + Vector2(105, 36), l.nom, 18, H.IVOIRE, "titre")

static func aspect(a: Control, _g: String) -> void:
	var c: Dictionary = Atelier.donnees()["choix"]
	match a.volet:
		"Enseigne":
			rubrique(a, T.champ, 239)
			options(a, "pattern", c.pattern, 255, 6, 34)
			rubrique(a, T.embleme, 368)
			options(a, "embleme", c.embleme, 383, 6, 34)
			if a.tenue.embleme != "aucun":
				options(a, "place", c.place, 474, 5, 34)
			teinte(a, T.fond, "fond", 525)
			teinte(a, T.motif, "motif", 568)
			teinte(a, T["liseré"], "metal", 611)
			if a.tenue.embleme == "lettres":
				mot(a, Vector2(761, 687), T.monogramme, 15, H.PALE, "gras")
				champ(a, "initiales", Rect2(929, 654, 155, 44), "BN")
		"Chevaux":
			rubrique(a, T.robe, 253)
			options(a, "robe", c.robe, 275, 5, 46)
		_:
			# Les couleurs se voient sur les figurines ; coiffures, coupes, bottes, plumes et
			# selles attendent que Godot dessine lui-même les figurines (planches fixes ici).
			var chef: bool = a.volet == "Officier"
			rubrique(a, T.etoffes, 250)
			teinte(a, T.habit if chef else T.veste, "habit" if chef else "veste", 280)
			if not chef:
				teinte(a, T.bas, "bas", 330)
			teinte(a, T.echarpe if chef else T.galon, "echarpe" if chef else "passement", 330 if chef else 380)

static func collection(a: Control) -> void:
	rubrique(a, T.collections, 242)
	options(a, "pays", T.pays, 256, 4, 35)
	var patrons := Atelier.patrons(a.pays, a.dossier.camp, str(a.tenue.base))
	for i in patrons.size():
		var p: Dictionary = patrons[i]
		var r := Rect2(762 + i % 2 * 333, 356 + floori(i / 2.0) * 78, 323, 69)
		var cle := "patron:" + str(i)
		boite(a, r, SAGE if a.survol == cle else ENCRE, TRAIT)
		a.zones[cle] = r
		Drapeau.dessiner(a, p.tenue, Rect2(r.position + Vector2(12, 16), Vector2(74, 37)))
		mot(a, r.position + Vector2(100, 29), court(p.tenue.name, 217, 15, "gras"), 15, H.IVOIRE, "gras")
		var nom := str(a.dossier.corps.get(p.tenue.base, p.tenue.base))
		mot(a, r.position + Vector2(100, 51), T.adapter % nom if p.adapter else nom, 13, H.OR)
	mot(a, Vector2(762, 691), T.patron_note, 15, H.PALE)

static func registre(a: Control) -> void:
	if a.volet == "Retrait":
		rubrique(a, T.retrait, 259)
		mot(a, Vector2(762, 331), T.retrait_note, 17, H.PALE)
		bouton(a, Rect2(762, 404, 242, 44), "retirer", T.confirmer)
		bouton(a, Rect2(1014, 404, 145, 44), "vue:Modèles", T.annuler, true)
		return
	var lever: bool = a.volet == "Levée"
	var liste: Array = a.dossier.villes if lever else a.dossier.modeles
	rubrique(a, T.ville_levee if lever else T.vos_modeles, 242)
	if liste.is_empty() or (lever and (a.modifie or a.ouvert == "")):
		mot(a, Vector2(762, 342), T.vide, 17, H.PALE)
		return
	a.page = mini(a.page, ceili(float(liste.size()) / a.PAR_PAGE) - 1)
	for i in range(a.page * a.PAR_PAGE, mini(liste.size(), (a.page + 1) * a.PAR_PAGE)):
		var n: Dictionary = liste[i]
		var r := Rect2(762, 263 + i % a.PAR_PAGE * 73, 657, 65)
		boite(a, r, ENCRE, TRAIT)
		if lever:
			mot(a, r.position + Vector2(18, 27), n.nom, 19, H.IVOIRE, "titre")
			if n.refus != "":
				mot(a, r.position + Vector2(18, 50), court(n.refus, 612, 15), 15, ROUILLE)
			else:
				mot(a, r.position + Vector2(18, 50), T.hommes_ville % [a.dossier.corps.get(a.tenue.base, ""), n.taille], 15, H.PALE)
				bouton(a, Rect2(r.position + Vector2(422, 12), Vector2(218, 41)), "lever:" + n.id, T.lever % a.dossier.stats.prix)
		else:
			mot(a, r.position + Vector2(18, 28), n.tenue.name, 19, H.IVOIRE, "titre")
			mot(a, r.position + Vector2(18, 51), "%s  ·  %s" % [a.dossier.corps.get(n.tenue.base, n.tenue.base), a.dossier.instruction[n.tenue.train]], 15, H.PALE)
			Drapeau.dessiner(a, n.tenue, Rect2(r.position + Vector2(400, 14), Vector2(74, 37)))
			bouton(a, Rect2(r.position + Vector2(488, 12), Vector2(154, 41)), "existant:" + str(i), T.ouvrir, a.ouvert == n.id)
	pagination(a, 950, 651, liste.size())

static func rgb(a: Control) -> void:
	a.zones["fond_rgb"] = Rect2(0, 0, 1600, 900)
	a.draw_rect(Rect2(0, 0, 1600, 900), Color("030d14bf"))
	boite(a, Rect2(540, 306, 520, 288), FOND, H.CUIVRE, 9)
	mot(a, Vector2(800, 355), T.rgb_titre, 25, H.OR, "titre", true)
	mot(a, Vector2(800, 391), T.rgb_aide, 17, H.PALE, "texte", true)
	boite(a, Rect2(657, 419, 80, 56), Color(a.code_rgb.rpad(6, "0")), TRAIT)
	boite(a, Rect2(751, 419, 191, 56), SAGE, H.OR)
	mot(a, Vector2(846, 456), "#" + a.code_rgb.rpad(6, "_"), 23, H.IVOIRE, "gras", true)
	bouton(a, Rect2(582, 510, 189, 46), "ignorer", T.rgb_annuler)
	if a.code_rgb.length() == 6:
		bouton(a, Rect2(785, 510, 233, 46), "appliquer", T.rgb_appliquer, true)

# ---- Figurines (dessinées sur les nœuds au matériau de la tenue) ----

# Scène de la revue (V250 : revue()) ou défilé ; « officier » : nœud au matériau des officiers.
static func figurines(a: Control, c: Control, officier: bool) -> void:
	if a.dossier.is_empty() or a.fil_libre != "":
		return
	var nom := Tenues.revue_de(str(a.tenue.base))
	var g := genre(a)
	if a.defile:
		defile(a, c, officier, g)
		return
	var lignes: Array = [0] if g == "art" else [0, 1, 2, 3, 4]
	if g == "cav":
		var robe := ["bai", "noir", "gris", "alezan"].find(str(a.tenue.robe))
		lignes = [robe if robe >= 0 else 0, 4, robe if robe >= 0 else 2]
	var n := lignes.size()
	var largeur := 196.0 if n != 1 else 286.0
	var pas := 431.0 / n
	var y := 510.0 if n == 5 else 497.0
	for i in n:
		var est_officier: bool = (g == "inf" and lignes[i] == 1) or (g == "cav" and lignes[i] == 4)
		if est_officier != officier:
			continue
		var x := 447.0 + pas * (i - (n - 1) * 0.5)
		var pose := 0 if g == "art" else int(a.temps * [4, 3, 3, 13, 6][i % 5]) % 8
		Tenues.figurine(c, nom, pose, lignes[i], Vector2(x, y), largeur)

# Cadre, cercles, hampe et drapeau au vent, sous les figurines (sur l'écran lui-même :
# les nœuds des figurines teignent tout ce qu'ils dessinent).
static func _estrade(a: Control, g: String) -> void:
	a.draw_style_box(H.boite(ENCRE, TRAIT, 6), SCENE)
	for i in 21:
		a.draw_circle(Vector2(448, 392), 138 - i * 5, Color("526356", 0.052), true, -1, true)
	for x in [198, 696]:
		a.draw_line(Vector2(x, 240), Vector2(x, 503), TRAIT)
		for y in [240, 503]:
			a.draw_circle(Vector2(x, y), 2.7, H.CUIVRE, true, -1, true)
	a.draw_line(Vector2(199, 503), Vector2(696, 503), TRAIT)
	# ombres au sol, aux places des figurines (figurines())
	var n := 1 if g == "art" else (3 if g == "cav" else 5)
	var pas := 431.0 / n
	for i in n:
		a.draw_set_transform(Vector2(447.0 + pas * (i - (n - 1) * 0.5), 510.0 if n == 5 else 497.0), 0, Vector2(1, 0.13))
		a.draw_circle(Vector2.ZERO, pas * 0.45, Color("050e1788"), true, -1, true)
		a.draw_set_transform(Vector2.ZERO)
	if g == "art":
		return
	var hampe := Vector2(460 if g == "inf" else 363, 239)
	a.draw_line(hampe, Vector2(hampe.x, 398 if g == "inf" else 502), Color("b58346"), 3.0, true)
	a.draw_circle(hampe, 4.5, H.OR, true, -1, true)
	Drapeau.au_vent(a, a.tenue, hampe + Vector2(1, 7), 177, 88, a.temps * 3.0)

static func _tete_defile(a: Control) -> float:
	# la tête entre aux trois quarts du champ, la colonne déjà déployée derrière elle
	var vitesse := 70.0 if genre(a) == "cav" else 46.0
	return fmod(a.temps * vitesse + DEFILE.size.x * 0.75, DEFILE.size.x + 1700.0)

static func _enseigne_defile(a: Control) -> void:
	if genre(a) == "art":
		return
	var hampe := Vector2(DEFILE.position.x + _tete_defile(a) - 90, DEFILE.position.y + 250)
	if hampe.x > DEFILE.position.x + 4 and hampe.x < DEFILE.end.x - 200:
		a.draw_line(hampe, hampe + Vector2(0, 300), Color("b58346"), 4.0, true)
		Drapeau.au_vent(a, a.tenue, hampe + Vector2(1, 6), 190, 95, a.temps * 3.0)

# Défilé du régiment au complet (V250 : wsRevue) : l'enseigne et les officiers en tête,
# puis les rangs qui passent de gauche à droite, au pas.
static func defile(a: Control, c: Control, officier: bool, g: String) -> void:
	var marche := Tenues.carte_de(str(a.tenue.base))
	var revue := Tenues.revue_de(str(a.tenue.base))
	var cav := g == "cav"
	var tete := _tete_defile(a)
	var largeur := 230.0 if cav else 190.0
	var sol := DEFILE.position.y + 540.0
	if officier:
		if g != "art":
			var x := DEFILE.position.x + tete - 20
			if x < DEFILE.end.x - largeur * 0.3:
				Tenues.figurine(c, revue, int(a.temps * 6) % 8, 4 if cav else 1, Vector2(x, sol - 30), largeur)
		return
	if g == "art" or marche == "":
		for i in 4:
			var x := DEFILE.position.x + tete - i * 320
			if x > DEFILE.position.x + 120 and x < DEFILE.end.x - 120:
				Tenues.figurine(c, revue, 0, 0, Vector2(x, sol + 60), 300)
		return
	var pose := int(a.temps * (18 if cav else 12))
	for file in (2 if cav else 4):
		for rang in 16:
			var p := Vector2(DEFILE.position.x + tete - 200 - rang * (170 if cav else 95) - file * 20, sol + file * (70 if cav else 44))
			if p.x > DEFILE.position.x + largeur * 0.3 and p.x < DEFILE.end.x - largeur * 0.3:
				Tenues.figurine(c, marche, (pose + rang * 3 + file) % 16, (rang + file) % 4, p, largeur)
