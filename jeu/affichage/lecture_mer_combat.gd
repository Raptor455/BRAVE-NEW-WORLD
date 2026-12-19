extends RefCounted

# Ce que l'affichage lit du combat naval (simulation/mer_combat.gd) : conseil de rencontre
# du joueur, résultat d'une bataille, traces de combat, poursuites. Lecture seule.

const Mer = preload("res://simulation/mer.gd")
const Combat = preload("res://simulation/mer_combat.gd")
const R = preload("res://simulation/mer_combat_regles.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")
const T = preload("res://affichage/textes_mer_combat.gd").T

const TRACE_JOURS := 5.0

static func navires_texte(navires: Dictionary) -> String:
	var morceaux := []
	for k in Mer.NAVIRES:
		var n := int(navires.get(k, 0))
		if n > 0:
			morceaux.append("%d %s" % [n, T.navires[k][0 if n == 1 else 1]])
	return ", ".join(morceaux)

static func rang(xp: float) -> String:
	return T.rangs[0 if xp < 25.0 else 1 if xp < 60.0 else 2]

# Fiche d'une flotte au conseil : {nom, navires, allure, amiral, equipages, troupes}.
static func fiche(monde, id: String) -> Dictionary:
	if Combat.Pirates.est_bande(id):
		var b: Dictionary = Combat._p(monde, id)
		return {"nom": b.nom, "navires": navires_texte({"sloop": int(b.n)}),
			"allure": T.km_jour % roundi(Combat.allure(monde, id)), "amiral": "", "equipages": "", "troupes": false,
			"camp": "pirates"}
	var f := Mer.flotte(monde, id)
	var am: Dictionary = f.get("amiral", {})
	var q := String(am.get("qualite", ""))
	return {"nom": f.nom, "navires": navires_texte(f.navires), "allure": T.km_jour % roundi(Combat.allure(monde, id)),
		"amiral": T.amiral % [am.get("nom", "?"), R.TRAITS[q].nom] if R.TRAITS.has(q) else "",
		"equipages": T.equipages % rang(float(f.get("xp", Combat.XP_DEPART))), "troupes": not f.bord.is_empty(),
		"camp": String(f.camp)}

# Rencontre qui attend la décision du joueur (camp), avec tout ce que le conseil affiche ; {} sinon.
static func conseil(monde, camp: String) -> Dictionary:
	if camp == "":
		return {}
	for r in Combat.rencontres(monde):
		var fa := Combat._p(monde, r.a)
		var fb := Combat._p(monde, r.b)
		if fa.is_empty() or fb.is_empty() or (fa.camp != camp and fb.camp != camp):
			continue
		var moi: String = r.a if fa.camp == camp else r.b
		var eux: String = r.b if moi == r.a else r.a
		var init: bool = r.init == moi
		var fm := Combat._p(monde, moi)
		var tempete := false
		for s in Mer.tempetes(monde):
			if pow(fm.x - s.x, 2) + pow(fm.y - s.y, 2) < pow(s.rayon + 20.0, 2):
				tempete = true
		var intro: String = T.intro_moi % [fm.nom, Combat._p(monde, eux).nom, r.zone] if init \
			else T.intro_eux % [Combat._p(monde, eux).nom, fm.nom, r.zone]
		return {"id": r.id, "moi": fiche(monde, moi), "eux": fiche(monde, eux), "intro": intro, "init": init,
			"tempete": tempete, "rapport": R.rapport(Combat._force(monde, moi), Combat._force(monde, eux)),
			"ma_fuite": roundi(Combat.chance_derobade(monde, moi, eux) * 100.0),
			"leur_fuite": roundi(Combat.chance_derobade(monde, eux, moi) * 100.0) if init and not r.autre_veut else -1}
	return {}

# Résultat d'une bataille pour le camp du joueur : {titre, lieu, mes, leurs, texte} ; {} si absente.
static func resultat(monde, id: String, camp: String) -> Dictionary:
	for b in Combat.batailles(monde):
		if b.id != id:
			continue
		var i: int = 0 if b.camps[0] == camp else 1
		var titre: String = T.separees if b.vainqueur < 0 else T.victoire if b.vainqueur == i else T.defaite
		return {"titre": titre, "texte": b.texte, "lieu": b.zone, "mes": b.pertes[i], "leurs": b.pertes[1 - i],
			"gagne": b.vainqueur == i}
	return {}

# Batailles des derniers jours, pour les traces sur la carte : [{p, age}] (age de 0 à 1).
static func traces(monde) -> Array:
	var jour := Temps.jour(monde)
	var r := []
	for b in Combat.batailles(monde):
		var a := (jour - float(b.jour)) / TRACE_JOURS
		if a >= 0.0 and a < 1.0:
			r.append({"p": Lecture.depuis_km(b.x, b.y), "age": a})
	return r

# Poursuites des flottes du camp : [{de, vers}] en unités de carte.
static func poursuites(monde, camp: String) -> Array:
	var r := []
	for id in Mer.flottes(monde):
		var f := Mer.flotte(monde, id)
		if f.camp != camp or String(f.get("poursuite", "")) == "":
			continue
		var c := Combat._p(monde, f.poursuite)
		if not c.is_empty():
			r.append({"de": Lecture.depuis_km(f.x, f.y), "vers": Lecture.depuis_km(c.x, c.y)})
	return r

# Rencontres en attente, pour une marque sur la carte : [p].
static func rencontres(monde) -> Array:
	return Combat.rencontres(monde).map(func(r): return Lecture.depuis_km(r.x, r.y))
