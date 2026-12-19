extends RefCounted

# Régiments légendaires (bloc 072 de la campagne et bloc 019 de la bataille de
# l'ancien jeu). Chaque régiment tient le compte de ses batailles, victoires,
# ennemis tués et hauts faits : u.lg = {b, v, k, x, hf: [textes], leg}.
# Gloire = victoires + ennemis tués / effectif plein (300 au moins) + victoires
# contre toute attente. À 5 de gloire et 2 victoires, il devient légendaire :
# un surnom tiré du lieu, un étendard à lui (leg = {n, c, em, d}).
#   - dans les chances d'une bataille : +8 % (pondéré par les hommes) ;
#   - sur le champ : moral +20 % ; sa déroute ébranle ses voisins (−6 de moral
#     partagé entre ses carrés, à 260 m) ;
#   - anéanti, son étendard est perdu : −8 de moral à son camp, +8 au vainqueur,
#     pour les armées à moins de 30 km.
# Les ennemis tués d'une bataille sont les pertes adverses partagées selon la
# force de chaque régiment (l'ancien jeu prenait les morts du champ quand il les
# avait, cette estimation sinon).

const Troupes = preload("res://simulation/troupes.gd")
const TRegles = preload("res://simulation/troupes_regles.gd")
const Carte = preload("res://simulation/carte.gd")
const Temps = preload("res://simulation/temps.gd")

const GLOIRE := 5.0
const VICTOIRES := 2
const BONUS := 1.08
const MORAL := 1.2
const ETENDARD := 8.0
const ETENDARD_KM := 30.0
const HAUTS_FAITS := 6

const SURNOMS := {
	"inf": ["Vieilles Bandes", "Invaincus", "Inébranlables", "Lions", "Loups", "Bandes noires", "Sangliers", "Enfants de la guerre"],
	"cav": ["Cuirasses", "Éperons d'or", "Faucons", "Foudres", "Cornettes blanches", "Aigles"],
	"lcav": ["Coureurs", "Faucons", "Batteurs d'estrade", "Loups", "Argoulets"],
	"skirm": ["Frelons", "Guêpes", "Éperviers", "Enfants perdus", "Chasseurs"],
	"art": ["Tonnerres", "Bouches à feu", "Foudres", "Maîtres canonniers"],
}
const COULEURS := [["8b1e1e", "e8c46a"], ["1f3b6b", "e8e1cc"], ["2d5a2d", "e8c46a"], ["5a1f5a", "e8c46a"],
	["6b4a1f", "f3e4b8"], ["1a1a1a", "c9302c"], ["a8761c", "2a1a0a"], ["e8e1cc", "8b1e1e"]]
const EMBLEMES := 8

const TEXTES := {
	"promu": "Le régiment %s de %s devient légendaire : %s. Il reçoit son étendard (+8 %% au combat, moral +20 %% sur le terrain).",
	"perdu": "%s sont anéantis : leur étendard est perdu.",
	"pris": "L'étendard des %s est pris !",
	"promu_ennemi": "L'ennemi a ses héros : un régiment de %s devient légendaire, %s.",
	"victoire": "Victoire%s (%d)",
	"defaite": "Défaite%s (%d)",
	"tues": " : %d ennemis tués",
	"surprise": " — contre toute attente",
}

static func legendaire(u: Dictionary) -> bool:
	return u.get("lg", {}).has("leg")

static func gloire(u: Dictionary) -> float:
	var g: Dictionary = u.get("lg", {})
	if g.is_empty():
		return 0.0
	var plein := maxf(300.0, float(TRegles.type_de(String(u.get("type", ""))).get("hommes", 300)))
	return float(g.get("v", 0)) + float(g.get("k", 0.0)) / plein + float(g.get("x", 0))

# Surnom d'un régiment légendaire ("" sinon).
static func surnom(u: Dictionary) -> String:
	return String(u.get("lg", {}).get("leg", {}).get("n", ""))

# Multiplicateur des chances d'un camp : +8 % par régiment légendaire, pondéré par les hommes.
static func bonus(monde, ids_camp: Array) -> float:
	var w := 0.0
	var s := 0.0
	for aid in ids_camp:
		for u in Troupes.armee(monde, aid).get("regiments", []):
			w += float(u.hommes)
			s += float(u.hommes) * (BONUS if legendaire(u) else 1.0)
	return s / w if w > 0.0 else 1.0

# Bilan d'une bataille, régiment par régiment, avant que les hommes ne soient
# rendus aux armées. eng / reste : hommes engagés et restants de chaque entrée de
# inst.regs ; camps : camp de chaque entrée (0 ou 1) ; vainqueur : 0, 1 ou −1.
# Lit inst.p (chances de l'attaquant au départ), inst.lieu, inst.centre, inst.ids.
static func apres_bataille(monde, inst: Dictionary, eng: Array, reste: Array, camps: Array, vainqueur: int) -> void:
	var regs: Array = inst.regs
	var p := float(inst.get("p", 0.5))
	var lieu := String(inst.get("lieu", ""))
	var pertes := [0.0, 0.0]
	var force := [0.0, 0.0]
	var poids := []
	for i in regs.size():
		pertes[camps[i]] += maxf(0.0, eng[i] - reste[i])
		var w := float(eng[i]) * float(TRegles.type_de(String(regs[i][3])).get("prix", 1))
		poids.append(w)
		force[camps[i]] += w
	var surprise := vainqueur == 0 and p < 0.35 or vainqueur == 1 and p > 0.65
	var jour := int(Temps.jour(monde))
	var an := int(Temps.calendrier(jour)["annee"])
	for i in regs.size():
		var aid := String(regs[i][0])
		var k := int(regs[i][2])
		var a := Troupes.armee(monde, aid)
		if aid == "" or a.is_empty() or k < 0 or k >= a.regiments.size() \
				or String(a.regiments[k].get("type", "")) != String(regs[i][3]):
			continue
		var u: Dictionary = a.regiments[k]
		var c: int = camps[i]
		var gagne := c == vainqueur
		if float(reste[i]) < 1.0:
			if legendaire(u):
				etendard_perdu(monde, inst, surnom(u), String(a.camp), c)
			continue
		var tues: float = pertes[1 - c] * poids[i] / force[c] if force[c] > 0.0 else 0.0
		var g: Dictionary = u.get_or_add("lg", {"b": 0, "v": 0, "k": 0.0, "x": 0, "hf": []})
		var etait := legendaire(u)
		g.b = int(g.b) + 1
		if gagne:
			g.v = int(g.v) + 1
			if surprise:
				g.x = int(g.get("x", 0)) + 1
		g.k = float(g.k) + tues
		var plein := float(TRegles.type_de(String(u.get("type", ""))).get("hommes", 300))
		if gagne or tues >= maxf(150.0, plein * 0.4):
			# haut fait gardé en données, rédigé à la lecture (haut_fait)
			g.hf.append({"g": gagne, "l": lieu, "an": an, "k": roundi(tues), "s": gagne and surprise})
			while g.hf.size() > HAUTS_FAITS:
				g.hf.pop_front()
		if not etait and int(g.v) >= VICTOIRES and gloire(u) >= GLOIRE:
			_promouvoir(monde, inst, u, a, c, jour, i)

# Les régiments légendaires d'armées qui vont disparaître (repli impossible,
# garnison rendue) : [[surnom, camp, côté]] relevés avant les replis.
static func a_perdre(monde, inst: Dictionary, camp_vaincu: int) -> Array:
	var r := []
	for aid in inst.ids[camp_vaincu]:
		var a := Troupes.armee(monde, aid)
		for u in a.get("regiments", []):
			if legendaire(u):
				r.append([aid, surnom(u), String(a.camp)])
	return r

# Un haut fait en clair : « Victoire de Corbie (1607) : 1 200 ennemis tués — contre toute attente ».
static func haut_fait(h: Dictionary) -> String:
	var ou := _de(String(Carte.lieu(String(h.get("l", ""))).get("nom", "")))
	var t := (TEXTES.victoire if bool(h.get("g", false)) else TEXTES.defaite) % [(" " + ou) if ou != "" else "", int(h.get("an", 0))]
	if int(h.get("k", 0)) >= 1:
		t += TEXTES.tues % int(h.k)
	if bool(h.get("s", false)):
		t += TEXTES.surprise
	return t

static func _promouvoir(monde, inst: Dictionary, u: Dictionary, a: Dictionary, c: int, jour: int, i: int) -> void:
	var lieu := String(inst.get("lieu", ""))
	var genre := String(TRegles.type_de(String(u.get("type", ""))).get("genre", "inf"))
	var noms: Array = SURNOMS.get(genre, SURNOMS.inf)
	var pris := {}
	for aid in Troupes.armees(monde):
		for x in Troupes.armee(monde, aid).regiments:
			if legendaire(x):
				pris[surnom(x)] = true
	var place := String(Carte.lieu(lieu).get("nom", ""))
	var n := ""
	for j in 20:
		var nm: String = noms[_hache(jour, lieu, i * 7 + j) % noms.size()]
		var essai := "Les %s %s" % [nm, _de(place)] if place != "" else "Les " + nm
		if not pris.has(essai):
			n = essai
			break
	if n == "":
		n = "Les %s %d" % [noms[0], pris.size() + 1]
	u.lg["leg"] = {"n": n, "c": _hache(jour, lieu, i * 7 + 31) % COULEURS.size(),
		"em": 1 + _hache(jour, lieu, i * 7 + 53) % (EMBLEMES - 1), "d": jour}
	var texte: String = TEXTES.promu % [_nom_regiment(u), String(a.get("nom", "")), n]
	Troupes._avis(monde, String(a.camp), texte)
	# l'adversaire qui l'a vu à l'œuvre l'apprend aussi
	for cs in _camps_de(monde, inst.ids[1 - c]):
		if cs != String(a.camp):
			Troupes._avis(monde, cs, TEXTES.promu_ennemi % [String(a.get("nom", "")), n])

# Étendard perdu : son camp le sait, le vainqueur l'a pris ; à moins de 30 km du
# champ, les armées de son camp perdent 8 de moral, celles qui l'ont battu en gagnent 8.
static func etendard_perdu(monde, inst: Dictionary, nom: String, camp: String, cote: int) -> void:
	Troupes._avis(monde, camp, TEXTES.perdu % nom)
	var vainqueurs: Array = inst.ids[1 - cote]
	for cs in _camps_de(monde, vainqueurs):
		Troupes._avis(monde, cs, TEXTES.pris % nom)
	var centre: Array = inst.get("centre", [])
	if centre.size() != 2:
		return
	for aid in Troupes.armees(monde):
		var x := Troupes.armee(monde, aid)
		var d := 0.0
		if String(x.camp) == camp:
			d = -ETENDARD
		elif aid in vainqueurs:
			d = ETENDARD
		else:
			continue
		var pos: Array = monde.DOMAINES["marche"].position(monde, aid)
		if pos.is_empty():
			var ou := Carte.lieu(Troupes.ou_est(monde, aid))
			pos = [] if ou.is_empty() else [float(ou.x), float(ou.y)]
		if pos.is_empty() or Vector2(pos[0] - float(centre[0]), pos[1] - float(centre[1])).length() > ETENDARD_KM:
			continue
		x["moral"] = clampf(float(x.get("moral", TRegles.MORAL_DE_BASE)) + d, 0.0, 100.0)

static func _camps_de(monde, ids: Array) -> Array:
	var r := []
	for aid in ids:
		var cs := String(Troupes.armee(monde, aid).get("camp", ""))
		if cs != "" and not cs in r:
			r.append(cs)
	return r

static func _nom_regiment(u: Dictionary) -> String:
	var l: Dictionary = u.get("livret", {})
	if l.has("numero"):
		return "n° %s" % str(l.numero)
	return String(TRegles.type_de(String(u.get("type", ""))).get("nom", u.get("type", "")))

# « de Lille », « d'Arras ».
static func _de(nom: String) -> String:
	if nom == "":
		return ""
	return ("d'" if nom.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u", "é", "è", "h"] else "de ") + nom

static func _hache(jour: int, lieu: String, n: int) -> int:
	return absi(hash("%d|%s|%d" % [jour, lieu, n])) & 0x7FFFFFFF
