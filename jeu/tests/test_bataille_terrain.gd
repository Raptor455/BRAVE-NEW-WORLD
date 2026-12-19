extends "res://tests/cas.gd"

# Terrain et commandement dans la bataille (rattrapage V250, fil T6) : cours d'eau,
# gués, ponts, marais et pente tirés de la carte ; brume, vue et surprise ;
# chaîne de commandement ; renforts en cours de bataille ; plan de l'IA ;
# guerriers sous les arbres ; lignes de siège.

const R = preload("res://simulation/bataille_regles.gd")
const P = preload("res://simulation/bataille_pas.gd")
const Auto = preload("res://simulation/bataille_auto.gd")
const Champ = preload("res://simulation/bataille_champ.gd")
const Chefs = preload("res://simulation/bataille_chefs.gd")
const Carte = preload("res://simulation/carte.gd")
const Partie = preload("res://simulation/partie.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

# Un fleuve est-ouest au milieu du champ, avec un gué en x = 1700.
func _champ_a_gue() -> Dictionary:
	var pts := []
	for i in 45:
		pts.append([-100.0 + i * 80.0, 1000.0])
	return {"collines": [], "forets": [], "relief": true, "marais": [{"x": 600.0, "y": 1300.0, "r": 150.0}],
		"riviere": {"nom": "la Somme", "o": 4, "hw": 16.0, "pts": pts,
			"passages": [{"x": 1700.0, "y": 1000.0, "a": 0.0, "k": "gue", "w": 120.0}]}}

func _jouer(b: Dictionary, s: float) -> void:
	for k in int(s / 0.1):
		P.pas(b, 0.1)

# La carte donne le cours d'eau : la Loire à Orléans, franchie par un pont.
func test_fleuve_de_la_carte() -> void:
	var l := Carte.lieu("orleans")
	var t := {"collines": [], "forets": []}
	Champ.garnir(t, [float(l.x), float(l.y)], [0.0, -1.0], 5, "plaine")
	verifier(t.has("riviere"), "Un cours d'eau passe à Orléans")
	if not t.has("riviere"):
		return
	verifier(String(t.riviere.nom).contains("Loire"), "C'est la Loire : " + String(t.riviere.nom))
	verifier(t.riviere.passages.size() >= 2, "Au moins deux passages : " + str(t.riviere.passages))
	var tv := {"collines": [], "forets": []}
	Champ.garnir(tv, [float(l.x), float(l.y)], [0.0, -1.0], 5, "plaine", true)
	verifier(tv.riviere.passages.any(func(c): return c.k == "pont"), "La ville a son pont")
	verifier(not t.chemins.is_empty(), "Les routes de la carte traversent le champ")
	# une grande route qui franchit l'eau : un pont ; une piste : un gué
	var riv: Dictionary = _champ_a_gue().riviere
	var ps := Champ._passages(riv, [{"p": [1000.0, 1500.0, 1000.0, 500.0], "gros": true, "a": "", "b": ""},
		{"p": [2500.0, 1500.0, 2500.0, 500.0], "gros": false, "a": "", "b": ""}], [0.0, 0.0], 5)
	verifier(ps.any(func(c): return c.k == "pont" and c.x == 1000.0), "Pont sur la grande route : " + str(ps))
	verifier(ps.any(func(c): return c.k == "gue" and c.x == 2500.0), "Gué sur la piste")
	var t2 := {"collines": [], "forets": []}
	Champ.garnir(t2, [float(l.x), float(l.y)], [0.0, -1.0], 5, "plaine")
	egal(t2, t, "Même graine, même champ :")
	var b := Carte.lieu("briancon")
	var t3 := {"collines": [], "forets": []}
	Champ.garnir(t3, [float(b.x), float(b.y)], [0.0, -1.0], 5, "montagne")
	egal(t3.marais, [], "Pas de marais en montagne :")

# Gué, marais, pente : les multiplicateurs des pertes du bloc 023.
func test_gue_marais_pente() -> void:
	var b := R.nouvelle(_champ_a_gue(), 3, 0.5)
	var e := R.carre_seul(b, 1, "mousquet", 1700.0, 1000.0, PI / 2.0)
	egal(Champ.k_pertes(b, e), 1.3, "Dans l'eau du gué :")
	e.y = 1300.0
	e.x = 600.0
	egal(Champ.k_pertes(b, e), 1.15, "Au marais :")
	var c := {"collines": [{"x": 2400.0, "y": 600.0, "r": 200.0}], "forets": [], "relief": true}
	var b2 := R.nouvelle(c, 3, 0.5)
	var haut := R.carre_seul(b2, 0, "piquiers", 2400.0, 600.0, PI / 2.0)
	var bas := R.carre_seul(b2, 1, "piquiers", 2400.0, 860.0, -PI / 2.0)
	b2._mel = haut.id
	egal(Champ.k_pertes(b2, bas), 1.18, "Frapper vers le bas, plafonné à +18 % :")
	b2._mel = bas.id
	egal(Champ.k_pertes(b2, haut), 1.0 - 0.12, "Frapper vers le haut, plafonné à −12 % :")

# L'eau arrête : on passe par le gué, lentement ; un fuyard qui s'y jette s'y noie.
func test_passer_par_le_gue() -> void:
	var b := R.nouvelle(_champ_a_gue(), 3, 0.5)
	var u := R.carre_seul(b, 0, "mousquet", 1000.0, 1250.0, -PI / 2.0)
	u.ordre = R.ordre_marche(1000.0, 750.0)
	var au_gue := false
	var dans_l_eau_ailleurs := false
	for k in 3000:
		P.pas(b, 0.1)
		if Champ.dans_l_eau(b, u.x, u.y):
			if absf(u.x - 1700.0) < 80.0:
				au_gue = true
			else:
				dans_l_eau_ailleurs = true
		if u.ordre == null:
			break
	verifier(au_gue, "Le carré a traversé au gué")
	verifier(not dans_l_eau_ailleurs, "Il n'est jamais entré dans l'eau hors du gué")
	verifier(u.y < 800.0, "Il arrive sur l'autre rive : y = %.0f" % u.y)
	var f := R.carre_seul(b, 1, "mousquet", 1000.0, 1000.0, PI / 2.0)
	f.deroute = true
	var h0: float = f.hommes
	_jouer(b, 1.0)
	verifier(f.mort or f.hommes < h0, "Le fuyard tombé à l'eau perd des hommes")

# Brume : on ne voit l'ennemi qu'à 280 m ; on ne tire que sur ce qu'on voit.
func test_brume_et_vue() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	b["vue"] = true
	b["brume"] = true
	var t := R.carre_seul(b, 0, "mousquet", 1700.0, 1300.0, -PI / 2.0)
	var loin := R.carre_seul(b, 1, "mousquet", 1700.0, 900.0, PI / 2.0)
	Champ.voir(b, 0.1)
	verifier(not loin.vu, "À 400 m dans la brume, l'ennemi est caché")
	verifier(R.choisir_cible(b, t, R.T(t).tir) == null, "Pas de tir sur un ennemi caché")
	loin.y = 1100.0
	b.vue_t = 0.0
	Champ.voir(b, 0.1)
	verifier(loin.vu, "À 200 m, il est vu")
	b.brume = false
	loin.y = 600.0
	b.vue_t = 0.0
	Champ.voir(b, 0.1)
	verifier(loin.vu, "Par temps clair, on voit partout hors des bois")

# Surprise : un carré caché qui arrive au contact retire 18 de moral.
func test_surprise() -> void:
	var b := R.nouvelle({"collines": [], "forets": [{"x": 1700.0, "y": 960.0, "r": 120.0}]}, 3, 0.5)
	b["vue"] = true
	var a := R.carre_seul(b, 1, "chevleg", 1700.0, 960.0, PI / 2.0)
	var v := R.carre_seul(b, 0, "mousquet", 1700.0, 1160.0, -PI / 2.0)
	Champ.voir(b, 0.1)
	verifier(not a.vu, "La cavalerie dans le bois n'est pas vue à 200 m")
	a.ordre = R.ordre_attaque(v.id, true)
	var m0 := -1.0
	for k in 200:
		var avant: float = v.moral
		P.pas(b, 0.1)
		if a.get("surprise", false):
			m0 = avant
			break
	verifier(a.get("surprise", false), "La charge sort du bois par surprise")
	verifier(m0 - v.moral >= Champ.SURPRISE - 0.01, "La victime perd au moins 18 de moral : %.1f" % (m0 - v.moral))
	verifier(b.annonces.any(func(x): return x.k == "surprise"), "La surprise est annoncée")

# Chaîne de commandement : près du général, un carré engagé tient mieux ; si le
# général tombe, son armée vacille, et tout le camp si c'est le chef.
func test_chaine_de_commandement() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	var g := R.regiment(b, 0, "cuirass", 1700.0, 1200.0)
	var r := R.regiment(b, 0, "mousquet", 1800.0, 1200.0)
	var autre := R.regiment(b, 0, "mousquet", 2600.0, 1200.0)
	Chefs.installer(b, [{"camp": 0, "carres": g + r, "st": 2, "chef": true, "nom": "Sully", "gid": "g1"}])
	egal(b.chefs[0].carre, g[0], "Le général chevauche avec sa cavalerie :")
	var u: Dictionary = b.carres[r[0]]
	u.moral = 50.0
	u.sous_feu = 5.0
	Chefs.pas(b, 1.0)
	verifier(is_equal_approx(u.moral, 50.0 + 0.35 + 0.1), "Près de lui, +0,45 de moral par seconde : %.2f" % u.moral)
	for i in g:
		b.carres[i].mort = true
	var m_autre: float = b.carres[autre[0]].moral
	var m_r: float = u.moral
	Chefs.pas(b, 0.1)
	verifier(b.chefs[0].tombe and b.chefs[0].tue, "Le général est tombé")
	verifier(is_equal_approx(u.moral, m_r - 15.0), "Son armée perd 15 de moral")
	verifier(is_equal_approx(b.carres[autre[0]].moral, m_autre - 10.0), "Le reste du camp perd 10 (c'est le chef)")
	egal(Chefs.bilan(b), {"tues": ["g1"], "fuis": []}, "Bilan rendu à la campagne :")

# Renforts : ils attendent hors du champ, entrent à leur heure par le bord face à
# leur position, et une armée qui attend des renforts ne lâche pas pied.
func test_renforts_sur_le_champ() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	R.regiment(b, 0, "mousquet", 1700.0, 1250.0)
	R.regiment(b, 1, "mousquet", 1700.0, 750.0)
	Chefs.attendre(b, 0, 5.0, 3500.0, 1000.0, "a2", "Armée de Picardie", [{"type": "cuirass", "hommes": 300.0, "k": 0, "mod": {"a": 1.0, "d": 1.0, "m": 1.0, "s": 1.0}}],
		{"st": 1, "nom": "Biron", "gid": "g2"})
	var n0: int = b.carres.size()
	verifier(Chefs.en_route(b, 0), "Le camp 0 attend des renforts")
	_jouer(b, 4.0)
	egal(b.carres.size(), n0, "Rien n'entre avant l'heure :")
	_jouer(b, 1.5)
	verifier(b.carres.size() > n0, "Les renforts entrent à 5 s")
	var c: Dictionary = b.carres[n0]
	verifier(c.x > 2900.0, "Par le bord droit, face à leur armée : x = %.0f" % c.x)
	verifier(b.entres.size() == 1 and String(b.entres[0][0]) == "a2", "Le régiment entré est rendu à la campagne")
	verifier(b.chefs.any(func(o): return o.gid == "g2"), "Leur général les accompagne")
	verifier(b.annonces.any(func(x): return x.k == "renforts"), "L'arrivée est annoncée")

# Dans la campagne : une armée amie à quelques kilomètres rejoint la bataille en cours.
func test_renforts_dans_la_campagne() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "corbie", {"tercio": 2})
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "amiens", {"mousquet": 2})
	p.pas()
	Marche.marcher(p.monde, a, "corbie")
	var n := 0
	while Bataille.en_cours(p.monde).is_empty() and n < 64 * 3:
		p.pas()
		n += 1
	var inst: Dictionary = Bataille.en_cours(p.monde)[0] if not Bataille.en_cours(p.monde).is_empty() else {}
	verifier(not inst.is_empty(), "La bataille s'ouvre")
	if inst.is_empty():
		return
	verifier(inst.b.get("vue", false), "Bataille de campagne : vue et terrain de la carte")
	var r := Troupes.creer_armee(p.monde, "fra", "Renfort", "corbie", {"cuirass": 1})
	p.pas()
	verifier(r in inst.ids[0], "L'armée arrivée à Corbie rejoint la bataille")
	verifier(not inst.b.get("attente", []).is_empty() or inst.regs.any(func(g): return g[0] == r), "Elle est en route vers le champ")
	verifier(not Marche.en_marche(p.monde, r), "Elle est tenue par la bataille")

# Plan de l'IA : plus faible, elle tient ; nettement plus forte, elle attaque ; une
# réserve reste en arrière.
func test_plan_de_l_ia() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	b["vue"] = true
	for i in 5:
		R.regiment(b, 1, "mousquet", 1300.0 + i * 100.0, 750.0)
	R.regiment(b, 0, "mousquet", 1700.0, 1250.0)
	Champ.voir(b, 0.1)
	Auto.ordres_ia(b, 1, "attaquer")
	egal(b.ia[1].plan, "attaquer", "Cinq contre un : elle attaque :")
	verifier(b.carres.any(func(u): return u.camp == 1 and u.get("reserve", false)), "Un régiment sur quatre en réserve")
	Auto.ordres_ia(b, 0, "attaquer")
	egal(b.ia[0].plan, "tenir", "Un contre cinq : il tient :")

# Guerriers amérindiens : plus forts sous les arbres dans les chances.
func test_guerriers_en_foret() -> void:
	var p := Partie.new(1)
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "quebec", {"guerriers": 2})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "quebec", {"mousquet": 1})
	p.pas()
	var inst := Bataille.ouvrir(p.monde, [[a], [e]])
	egal(inst.nature, "foret", "Québec est en forêt :")
	var c_foret := Bataille.chances(p.monde, inst)
	inst.nature = "plaine"
	var c_plaine := Bataille.chances(p.monde, inst)
	verifier(c_foret > c_plaine, "Les guerriers ont plus de chances en forêt : %.3f > %.3f" % [c_foret, c_plaine])

# Une bataille avec cours d'eau, chefs et renforts se sauvegarde et reprend à l'identique.
func test_reprise() -> void:
	var b := R.nouvelle(_champ_a_gue(), 9)
	b["vue"] = true
	b["brume"] = true
	var g := R.regiment(b, 0, "cuirass", 1500.0, 1250.0)
	R.regiment(b, 1, "piquiers", 1700.0, 750.0)
	Chefs.installer(b, [{"camp": 0, "carres": g, "st": 1, "chef": true, "nom": "X", "gid": "gx"}])
	Chefs.attendre(b, 1, 8.0, 1700.0, -500.0, "e2", "Y", [{"type": "mousquet", "hommes": 600.0, "k": 0, "mod": {}}])
	for k in 50:
		if k % 10 == 0:
			for camp in 2:
				Auto.ordres_ia(b, camp, "attaquer")
		P.pas(b, 0.1)
	var copie := R.charger(JSON.parse_string(JSON.stringify(R.vers_dict(b), "", true, true)))
	for k in 100:
		if k % 10 == 0:
			for camp in 2:
				Auto.ordres_ia(b, camp, "attaquer")
				Auto.ordres_ia(copie, camp, "attaquer")
		P.pas(b, 0.1)
		P.pas(copie, 0.1)
	egal(copie.carres.size(), b.carres.size(), "Mêmes carrés (renforts entrés) :")
	var ecart := 0.0
	for i in b.carres.size():
		ecart = maxf(ecart, absf(float(b.carres[i].x) - float(copie.carres[i].x)) + absf(float(b.carres[i].hommes) - float(copie.carres[i].hommes)))
	verifier(ecart < 0.001, "Même suite après reprise (écart %.4f)" % ecart)

# Doctrines : à forces un peu supérieures (×1,2) sur une colline, la doctrine
# « ligne » tient, « élan » attaque.
func test_doctrines() -> void:
	for x in [["ligne", "tenir"], ["elan", "attaquer"]]:
		var b := R.nouvelle({}, 3, 0.5)
		b["vue"] = true
		b["doctrines"] = ["libre", x[0]]
		for i in 6:
			R.regiment(b, 1, "mousquet", 1450.0 + i * 100.0, 750.0)
		for i in 5:
			R.regiment(b, 0, "mousquet", 1500.0 + i * 100.0, 1250.0)
		Champ.voir(b, 0.1)
		Auto.ordres_ia(b, 1, "tenir")
		egal(b.ia[1].plan, x[1], "Doctrine %s :" % x[0])

# Tirailleurs en écran : devant la ligne, puis derrière les ailes quand l'ennemi approche.
func test_ecran_de_tirailleurs() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	b["vue"] = true
	for i in 4:
		R.regiment(b, 1, "mousquet", 1550.0 + i * 100.0, 750.0)
	var t: Array = R.regiment(b, 1, "enfants", 1700.0, 700.0)
	var e: Array = R.regiment(b, 0, "mousquet", 1700.0, 1400.0)
	Champ.voir(b, 0.1)
	Auto.ordres_ia(b, 1, "attaquer")
	var o = b.carres[t[0]].ordre
	verifier(o != null and o.type == "marche" and o.y > 800.0, "Les tirailleurs passent devant la ligne")
	for i in t:
		b.carres[i].y = 845.0     # arrivés devant la ligne
	for i in e:
		b.carres[i].y = 940.0
	Champ.voir(b, 0.1)
	Auto.ordres_ia(b, 1, "attaquer")
	o = b.carres[t[0]].ordre
	verifier(o != null and o.type == "marche" and o.y < 750.0, "L'ennemi approche : ils se replient derrière")
