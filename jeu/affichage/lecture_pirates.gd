extends RefCounted

# Lecture des pirates pour l'affichage (carte, fiches, écran Commerce) : ne modifie rien.

const Mer = preload("res://simulation/mer.gd")
const Pirates = preload("res://simulation/pirates.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")
const T = preload("res://affichage/textes_mer_combat.gd").T

const MODES := {"home": "home", "rove": "rove", "hunt": "hunt", "raid": "raid", "flee": "flee"}

# Bandes que le camp voit (une de ses flottes à portée de vigie) ou a vues récemment :
# [{id, p, n, nom, groupe, vue (en vue maintenant), age (jours depuis), mode}].
static func bandes(monde, camp: String) -> Array:
	var r := []
	if camp == "":
		return r
	var fl: Dictionary = Mer.flottes(monde)
	var vus := Pirates.vus(monde, camp)
	var jour := floorf(Temps.jour(monde))
	for id in Pirates.bandes(monde):
		var b: Dictionary = Pirates.bandes(monde)[id]
		var en_vue := false
		for f_id in fl:
			var f: Dictionary = fl[f_id]
			if f.camp == camp and pow(f.x - b.x, 2) + pow(f.y - b.y, 2) < Pirates.VUE_KM * Pirates.VUE_KM:
				en_vue = true
				break
		if en_vue:
			r.append({"id": id, "p": Lecture.depuis_km(b.x, b.y), "n": int(b.n), "nom": b.nom, "groupe": b.groupe,
				"vue": true, "age": 0, "mode": b.mode})
		elif vus.has(id):
			var s: Dictionary = vus[id]
			r.append({"id": id, "p": Lecture.depuis_km(s.x, s.y), "n": int(s.n), "nom": b.nom, "groupe": b.groupe,
				"vue": false, "age": int(jour - float(s.jour)), "mode": ""})
	return r

# Repaires connus du camp : [{groupe, p, site, chef, mort, garnison, bandes, retour}].
static func repaires(monde, camp: String) -> Array:
	var r := []
	for g in Pirates.repaires(monde):
		var x: Dictionary = Pirates.repaires(monde)[g]
		if camp == "" or not x.connu.has(camp):
			continue
		var n := 0
		for id in Pirates.bandes(monde):
			if Pirates.bandes(monde)[id].groupe == g:
				n += 1
		r.append({"groupe": g, "p": Lecture.depuis_km(x.x, x.y), "site": x.site, "chef": x.chef, "mort": bool(x.mort),
			"garnison": int(x.garnison), "bandes": n, "retour": float(x.retour)})
	return r

# Fiche d'une bande (clic sur la carte).
static func fiche_bande(monde, camp: String, id: String) -> Array:
	for b in bandes(monde, camp):
		if b.id != id:
			continue
		var g: Dictionary = Pirates.GROUPES[b.groupe]
		if b.vue:
			return [b.nom, T.bande_vue % [b.n, g.nom], T.pirates_modes.get(b.mode, ""), T.bande_aide]
		return [b.nom, T.bande_signalee % [b.age, T.dizaine if b.n > 10 else T.quelques], T.bande_aide]
	return []

static func fiche_repaire(monde, camp: String, groupe: String) -> Array:
	for r in repaires(monde, camp):
		if r.groupe != groupe:
			continue
		var g: Dictionary = Pirates.GROUPES[groupe]
		if r.mort:
			return [T.ruines % Pirates._de(r.site), T.mer_sure % Temps.texte_date(r.retour)]
		return [T.repaire % Pirates._de(r.site), T.repaire_ligne % [g.nom, r.chef, r.bandes, r.garnison], T.repaire_aide]
	return []

# Les trois groupes pour l'écran Commerce : [{nom, etat, p (Vector2 ou null)}].
static func groupes(monde, camp: String) -> Array:
	var r := []
	var jour := floorf(Temps.jour(monde))
	for g in Pirates.GROUPES:
		var x: Dictionary = Pirates.repaires(monde).get(g, {})
		var nom: String = Pirates.GROUPES[g].nom
		nom = nom.substr(0, 1).to_upper() + nom.substr(1)
		if x.is_empty() or x.mort:
			r.append({"nom": nom, "etat": T.mer_sure % Temps.texte_date(float(x.get("retour", 0.0))), "p": null})
			continue
		var n := 0
		var vu := {}
		for id in Pirates.bandes(monde):
			if Pirates.bandes(monde)[id].groupe != g:
				continue
			n += 1
			var s: Dictionary = Pirates.vus(monde, camp).get(id, {})
			if not s.is_empty() and (vu.is_empty() or float(s.jour) > float(vu.jour)):
				vu = s
		var connu: bool = x.connu.has(camp)
		var e: String = T.groupe_etat % [n, x.chef, x.site if connu else T.inconnu]
		if not vu.is_empty():
			e += T.vus_il_y_a % int(jour - float(vu.jour))
		var p = Lecture.depuis_km(x.x, x.y) if connu else (Lecture.depuis_km(vu.x, vu.y) if not vu.is_empty() else null)
		r.append({"nom": nom, "etat": e, "p": p})
	return r
