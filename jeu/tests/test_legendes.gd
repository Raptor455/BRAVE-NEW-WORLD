extends "res://tests/cas.gd"

# Régiments légendaires (rattrapage V250, fil T6, BA-90) : compte des batailles,
# promotion à 5 de gloire et 2 victoires, surnom tiré du lieu, +8 % dans les
# chances, moral +20 % sur le champ, déroute qui ébranle les voisins, étendard perdu.

const Legendes = preload("res://simulation/legendes.gd")
const Partie = preload("res://simulation/partie.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Bataille = preload("res://simulation/bataille.gd")
const R = preload("res://simulation/bataille_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _armee(p: Partie, camp := "fra", lieu := "amiens") -> String:
	return Troupes.creer_armee(p.monde, camp, "Essai", lieu, {"mousquet": 2})

# Deux victoires écrasantes : le premier régiment devient légendaire.
func _inst(regs: Array, ids: Array) -> Dictionary:
	var l := Carte.lieu("corbie")
	return {"regs": regs, "p": 0.5, "lieu": "corbie", "centre": [float(l.x), float(l.y)], "ids": ids}

func _victoires(p: Partie, a: String, n: int) -> void:
	var regs := [[a, [], 0, "mousquet"], [a, [], 1, "mousquet"], ["", [], 0, "piquiers"]]
	for i in n:
		Legendes.apres_bataille(p.monde, _inst(regs, [[a], []]), [1200.0, 1200.0, 4000.0], [1150.0, 1150.0, 0.0], [0, 0, 1], 0)

func test_promotion() -> void:
	var p := Partie.new(1)
	var a := _armee(p)
	_victoires(p, a, 1)
	var u: Dictionary = Troupes.armee(p.monde, a).regiments[0]
	egal(int(u.lg.b), 1, "Une bataille :")
	egal(int(u.lg.v), 1, "Une victoire :")
	verifier(absf(float(u.lg.k) - 2000.0) < 1e-6, "Ennemis tués, partagés selon la force : %f" % float(u.lg.k))
	verifier(not Legendes.legendaire(u), "Pas encore légendaire après une victoire")
	_victoires(p, a, 1)
	verifier(Legendes.legendaire(u), "Légendaire : gloire %.2f, 2 victoires" % Legendes.gloire(u))
	verifier(Legendes.surnom(u).begins_with("Les ") and Legendes.surnom(u).ends_with("de Corbie"), "Surnom tiré du lieu : %s" % Legendes.surnom(u))
	var v: Dictionary = Troupes.armee(p.monde, a).regiments[1]
	verifier(Legendes.surnom(v) != Legendes.surnom(u), "Deux surnoms différents")
	verifier(p.monde.etat.troupes.avis.any(func(x): return str(x.texte).contains(Legendes.surnom(u))), "La nouvelle est annoncée")
	verifier(u.lg.hf.size() == 2 and Legendes.haut_fait(u.lg.hf[0]).begins_with("Victoire de Corbie (1607) : 2"), "Hauts faits : %s" % Legendes.haut_fait(u.lg.hf[0]))

func test_bonus_et_moral() -> void:
	var p := Partie.new(1)
	var a := _armee(p)
	var avant := Bataille.veterans(p.monde, [a])
	_victoires(p, a, 2)
	var u: Dictionary = Troupes.armee(p.monde, a).regiments[0]
	verifier(absf(Legendes.bonus(p.monde, [a]) - 1.08) < 1e-6, "+8 % pour une armée toute légendaire")
	verifier(Bataille.veterans(p.monde, [a]) > avant * 1.07, "Les chances le comptent")
	var m := Bataille._mod_regiment(p.monde, {"a": 1.0, "d": 1.0, "m": 1.0, "s": 1.0}, u, "fra", false, false)
	var m0 := Bataille._mod_regiment(p.monde, {"a": 1.0, "d": 1.0, "m": 1.0, "s": 1.0}, {"type": "mousquet", "hommes": 1200.0}, "fra", false, false)
	verifier(absf(float(m.m) / float(m0.m) - 1.2) < 0.01, "Moral +20 % sur le champ")

# Anéanti, il perd son étendard : son camp vacille alentour.
func test_etendard_perdu() -> void:
	var p := Partie.new(1)
	var a := _armee(p, "fra", "corbie")
	var b := _armee(p, "fra", "corbie")
	_victoires(p, a, 2)
	var m0 := float(Troupes.armee(p.monde, b).moral)
	Legendes.apres_bataille(p.monde, _inst([[a, [], 0, "mousquet"], ["", [], 0, "piquiers"]], [[a, b], []]), [1200.0, 4000.0], [0.0, 3000.0], [0, 1], 1)
	verifier(absf(float(Troupes.armee(p.monde, b).moral) - (m0 - 8.0)) < 1e-6, "−8 de moral à l'armée voisine")

# Sur le champ, sa déroute ébranle les voisins et s'annonce.
func test_deroute_sur_le_champ() -> void:
	var b := R.nouvelle({}, 3, 0.5)
	var c: Array = R.regiment(b, 0, "mousquet", 1700.0, 1200.0)
	var v: Array = R.regiment(b, 0, "mousquet", 1900.0, 1200.0)
	for i in c:
		b.carres[i]["leg"] = {"n": "Les Lions de Corbie", "c": 0}
	var m0: float = b.carres[v[0]].moral
	for i in c:
		R.deroute(b, b.carres[i])
	verifier(b.carres[v[0]].moral < m0 - 1.0, "Les voisins vacillent")
	verifier(b.get("annonces", []).any(func(x): return x.k == "legende"), "Annonce : ils plient")

# Une vraie bataille de la partie tient le compte ; une retraite au conseil, non.
func test_dans_la_partie() -> void:
	var p := Partie.new(1)
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "esp")] = "guerre"
	var a := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 4, "piquiers": 4})
	var e := Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"tercio": 1})
	var n := 0
	while Bataille.journal(p.monde).is_empty() and n < 64 * 3:
		p.pas()
		n += 1
	verifier(not Bataille.journal(p.monde).is_empty(), "La bataille se livre")
	var lg: Dictionary = Troupes.armee(p.monde, a).regiments[0].get("lg", {})
	egal(int(lg.get("b", 0)), 1, "Une bataille au compte :")
	var b := Troupes.creer_armee(p.monde, "fra", "Essai", "reims", {"mousquet": 1})
	var inst := Bataille.ouvrir(p.monde, [[b], [Troupes.creer_armee(p.monde, "esp", "Essai", "reims", {"mousquet": 1})]])
	Bataille.retraite(p.monde, inst, 1)
	egal(int(Troupes.armee(p.monde, b).regiments[0].get("lg", {}).get("b", 0)), 0, "Une retraite ne compte pas :")
