extends "res://tests/cas.gd"

# L'assaut d'une place joué sur le champ (rattrapage V250, fil T6, BA-121/122) :
# enceinte, portes et brèche ; escalade ; porte enfoncée ; poste de porte tenu
# 12 s ; centre tenu 60 s ; pertes sur le rempart ; l'ordre d'assaut de la
# campagne ouvre la bataille et la place tombe ou tient selon son issue.

const R = preload("res://simulation/bataille_regles.gd")
const P = preload("res://simulation/bataille_pas.gd")
const Murs = preload("res://simulation/bataille_murs.gd")
const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Sieges = preload("res://simulation/sieges.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const SiegesRegles = preload("res://simulation/sieges_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")

func _murs(breche := false, taille := 2) -> Dictionary:
	var t := {"collines": [], "forets": [], "relief": true}
	Murs.batir(t, taille, 7, 1.5, breche, false)
	return R.nouvelle(t, 7, 0.5)

func _jouer(b: Dictionary, s: float) -> void:
	for k in int(s / 0.1):
		P.pas(b, 0.1)

func test_enceinte() -> void:
	var b := _murs(true)
	var m: Dictionary = b.terrain.murs
	verifier(Murs.dans_la_ville(m, m.cx, m.cy), "Le centre est dans la ville")
	verifier(not Murs.dans_la_ville(m, m.cx, Murs.FACE + 50.0), "Le champ de l'assaillant est dehors")
	var portes: Array = m.portes.filter(func(g): return g.genre == "porte")
	egal(portes.size(), 4, "Quatre portes à une grande place :")
	egal(m.portes.filter(func(g): return g.genre == "breche").size(), 1, "Une brèche ouverte par le siège :")
	var sud: Dictionary = portes[0]
	verifier(sud.y > m.cy and Vector2(sud.nx, sud.ny).dot(Vector2(0, -1)) > 0.8, "Une porte face à l'assaillant, ouverte vers le nord")
	# la porte fermée arrête l'assaillant, pas la garnison
	var bl := Murs.barre(m, sud.x, sud.y + 40.0, sud.x, sud.y - 40.0, 0)
	egal(int(bl.get("porte", -2)), 0, "L'assaillant bute sur la porte :")
	verifier(Murs.barre(m, sud.x, sud.y + 40.0, sud.x, sud.y - 40.0, 1).is_empty(), "La garnison passe sa porte")
	var br: Dictionary = m.portes.back()
	verifier(Murs.barre(m, br.x - br.nx * 40.0, br.y - br.ny * 40.0, br.x + br.nx * 40.0, br.y + br.ny * 40.0, 0).is_empty(), "La brèche laisse passer l'assaillant")

# Sans défenseur, des enfants perdus escaladent en 13 s et prennent pied sur le rempart.
func test_escalade() -> void:
	var b := _murs()
	var m: Dictionary = b.terrain.murs
	var x: float = m.cx + 90.0
	var c: Array = R.regiment(b, 0, "enfants", x, Murs.FACE + 30.0)
	R.regiment(b, 1, "mousquet", m.cx - 60.0, m.cy - 60.0)
	for i in c:
		b.carres[i].ordre = R.ordre_marche(x, m.cy, null)
	_jouer(b, 8.0)
	verifier(c.all(func(i): return not Murs.dans_la_ville(m, b.carres[i].x, b.carres[i].y)), "Encore au pied du mur à 8 s")
	_jouer(b, 12.0)
	verifier(c.any(func(i): return Murs.dans_la_ville(m, b.carres[i].x, b.carres[i].y)), "Sur le rempart après l'escalade")
	verifier(b.annonces.any(func(a): return a.k == "murs_rempart"), "Annonce : ils prennent pied")

# L'infanterie de ligne va à la porte et l'enfonce (28 s de coups).
func test_porte_enfoncee() -> void:
	var b := _murs()
	var m: Dictionary = b.terrain.murs
	var sud: Dictionary = m.portes[0]
	var c: Array = R.regiment(b, 0, "piquiers", sud.x + 60.0, sud.y + 160.0)
	var d: Array = R.regiment(b, 1, "mousquet", m.cx, m.cy - 80.0)
	for i in c:
		b.carres[i].ordre = R.ordre_attaque(d[0], false)
	_jouer(b, 30.0)
	verifier(float(sud.pv) < Murs.PORTE_PV, "La porte prend des coups")
	_jouer(b, 40.0)
	verifier(bool(sud.ouverte), "La porte cède")
	verifier(b.annonces.any(func(a): return a.k == "murs_porte"), "Annonce : la porte cède")

# Un carré de l'assaillant entré dans la ville tient le poste d'une porte 12 s : elle s'ouvre.
func test_poste_de_porte() -> void:
	var b := _murs()
	var m: Dictionary = b.terrain.murs
	var g: Dictionary = m.portes[1]
	R.regiment(b, 0, "enfants", g.px, g.py)
	R.regiment(b, 1, "mousquet", m.cx + 400.0, Murs.FACE + 600.0)
	_jouer(b, 6.0)
	verifier(not bool(g.ouverte) and float(g.tenue) > 5.0, "Le poste se tient")
	_jouer(b, 7.0)
	verifier(bool(g.ouverte), "Tenu 12 s : la porte est ouverte")

# Seul au centre de la ville 60 s, l'assaillant la prend : la garnison lâche pied.
func test_centre_tenu() -> void:
	var b := _murs()
	var m: Dictionary = b.terrain.murs
	R.regiment(b, 0, "enfants", m.cx, m.cy)
	var d: Array = R.regiment(b, 1, "mousquet", m.cx + 160.0, m.cy - 40.0)
	_jouer(b, 30.0)
	verifier(not m.prise and float(m.cap) > 25.0, "Le centre se tient : %.1f s" % float(m.cap))
	_jouer(b, 31.0)
	verifier(m.prise, "La ville est prise")
	verifier(d.all(func(i): return b.carres[i].deroute or b.carres[i].mort), "La garnison lâche pied")

# Sur le rempart, les pertes du défenseur sont divisées par la force des murs.
func test_pertes_sur_le_rempart() -> void:
	var b := _murs()
	var m: Dictionary = b.terrain.murs
	var sud: Dictionary = m.portes[0]
	var d: Array = R.regiment(b, 1, "mousquet", sud.x + sud.nx * 12.0, sud.y + sud.ny * 12.0)
	var u: Dictionary = b.carres[d[0]]
	verifier(Murs.sur_rempart(m, u.x, u.y), "Le carré est sur le rempart")
	_proche(Murs.k_pertes(b, u), 1.0 / 1.5, "Pertes ÷ murs :")
	u.y = m.cy
	_proche(Murs.k_pertes(b, u), 1.0, "Dans les rues : pertes normales :")

func _proche(a: float, e: float, nom: String) -> void:
	verifier(absf(a - e) < 1e-6, "%s %f au lieu de %f" % [nom, a, e])

# Partie : l'ordre d'assaut contre Lille (480 hommes de garnison) ouvre la
# bataille sur le champ ; la garnison s'y bat derrière ses murs (×murs, moral +25 %).
func _essai(regiments: Dictionary) -> Array:
	var p := Partie.new(3)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var id := Troupes.creer_armee(p.monde, "fra", "Essai", "lille", regiments)
	for k in 64:
		p.pas()
	var r := p.soumettre(Commande.creer("siege_assaut", "ia:fra", p.monde.tick, {"lieu": "lille"}))
	p.pas()
	return [p, id, r]

func _finir(p) -> void:
	var n := 0
	while not Bataille.en_cours(p.monde).is_empty() and n < 64 * 4:
		p.pas()
		n += 1

func test_assaut_dans_la_partie() -> void:
	var e := _essai({"piquiers": 6, "mousquet": 6})
	var p: Partie = e[0]
	egal(e[2], "", "Assaut ordonné :")
	var en: Array = Bataille.en_cours(p.monde)
	verifier(not en.is_empty(), "La bataille d'assaut s'ouvre")
	if en.is_empty():
		return
	var inst: Dictionary = en[0]
	verifier(inst.has("assaut") and inst.b.terrain.has("murs"), "Sur le champ, avec l'enceinte de Lille")
	var def: Array = inst.b.carres.filter(func(u): return u.camp == 1)
	_proche(float(def[0].mod.d), SiegesRegles.MURS[int(Carte.lieu("lille").taille)], "Défense de la garnison ×murs :")
	verifier(def.all(func(u): return Murs.dans_la_ville(inst.b.terrain.murs, u.x, u.y)), "La garnison est dans ses murs")
	egal(Sieges.garnison(p.monde, "lille"), 0.0, "La garnison est sortie sur ses murs :")
	# reprise exacte de la bataille d'assaut
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(r.has("partie"), "La partie se recharge en plein assaut : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	var copie: Partie = r.partie
	_finir(p)
	_finir(copie)
	egal(Sieges.maitre(copie.monde, "lille"), Sieges.maitre(p.monde, "lille"), "Même issue après reprise :")
	var j: Dictionary = Bataille.journal(p.monde).back()
	if int(j.vainqueur) == 0:
		egal(Sieges.maitre(p.monde, "lille"), "fra", "La place tombe :")
	else:
		egal(Sieges.maitre(p.monde, "lille"), "esp", "La place tient :")
		for k in 64 * 2:
			p.pas()
		verifier(Sieges.garnison(p.monde, "lille") > 0.0, "La garnison rentre dans ses murs")

# Une petite troupe se brise sur les murs : la place tient, la garnison rentre.
func test_assaut_repousse() -> void:
	var e := _essai({"enfants": 1})
	var p: Partie = e[0]
	verifier(not Bataille.en_cours(p.monde).is_empty(), "La bataille d'assaut s'ouvre")
	_finir(p)
	egal(Sieges.maitre(p.monde, "lille"), "esp", "La place tient :")
	for k in 64 * 2:
		p.pas()
	verifier(Sieges.garnison(p.monde, "lille") > 0.0, "La garnison rentre dans ses murs")

# Pendant l'assaut, la garnison est hors de ses murs : un second assaut est refusé
# (sinon il prendrait la place vide pour rien).
func test_second_assaut_refuse() -> void:
	var e := _essai({"piquiers": 2})
	var p: Partie = e[0]
	verifier(not Bataille.en_cours(p.monde).is_empty(), "La bataille d'assaut s'ouvre")
	var r := p.soumettre(Commande.creer("siege_assaut", "ia:fra", p.monde.tick, {"lieu": "lille"}))
	if r == "":
		p.pas()
		r = p.journal.back()["refus"]
	egal(r, Sieges.TEXTES["aux_prises"], "Second assaut :")
	egal(Sieges.maitre(p.monde, "lille"), "esp", "La place n'est pas prise pour rien :")

# La garnison qui se retire rend la place.
func test_retraite_de_la_garnison() -> void:
	var e := _essai({"piquiers": 2})
	var p: Partie = e[0]
	var en: Array = Bataille.en_cours(p.monde)
	if en.is_empty():
		verifier(false, "La bataille d'assaut s'ouvre")
		return
	Bataille.retraite(p.monde, en[0], 1)
	egal(Sieges.maitre(p.monde, "lille"), "fra", "Lille rendue :")

# Prisonniers : la garnison survivante d'une place prise est capturée, le registre le dit.
func test_prisonniers() -> void:
	var e := _essai({"piquiers": 6, "mousquet": 6})
	var p: Partie = e[0]
	_finir(p)
	var j: Dictionary = Bataille.journal(p.monde).back()
	verifier(j.has("assaut"), "Le registre note l'assaut")
	if j.has("assaut") and bool(j.assaut.prise):
		verifier(float(j.assaut.prisonniers) >= 0.0, "Prisonniers comptés : %s" % str(j.assaut.prisonniers))

# Opinion des peuples voisins (shiftOpinion) : +6 au vainqueur, −4 au vaincu,
# pour une nation neutre à moins de 300 km.
func test_opinion_des_voisins() -> void:
	var p := Partie.new(1)
	var N = p.monde.DOMAINES["nations"]
	var e: Dictionary = p.monde.etat.nations
	var f := ""
	var camps := []
	for g in e.attitude:
		var cs: Array = e.attitude[g].keys().filter(func(c): return not N.en_guerre_contre(p.monde, g, c))
		if cs.size() >= 2:
			f = g
			camps = cs
			break
	verifier(f != "", "Une nation neutre envers deux camps")
	if f == "":
		return
	var v: Array = N._terre(f).villages[0]
	var a0 := N.attitude(p.monde, f, camps[0])
	var a1 := N.attitude(p.monde, f, camps[1])
	N.opinion_apres(p.monde, float(v[0]), float(v[1]), camps[0], camps[1])
	_proche(N.attitude(p.monde, f, camps[0]), minf(100.0, a0 + 6.0), "Vainqueur :")
	_proche(N.attitude(p.monde, f, camps[1]), maxf(-100.0, a1 - 4.0), "Vaincu :")
	var b0 := N.attitude(p.monde, f, camps[0])
	N.opinion_apres(p.monde, float(v[0]) + 2000.0, float(v[1]), camps[0], camps[1])
	_proche(N.attitude(p.monde, f, camps[0]), b0, "Trop loin, rien :")
