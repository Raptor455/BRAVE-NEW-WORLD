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
	"pris": "L'étendard des %s ennemis est pris.",
	"victoire": "Victoire %s (%d)",
	"defaite": "Défaite %s (%d)",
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
# rendus aux armées. regs : inst.regs ; eng / reste : hommes engagés et restants
# de chaque entrée ; camps : camp de chaque entrée (0 ou 1) ; vainqueur : 0, 1 ou −1 ;
# p : chances de l'attaquant ; lieu : où l'on s'est battu.
static func apres_bataille(monde, regs: Array, eng: Array, reste: Array, camps: Array, vainqueur: int, p: float, lieu: String) -> void:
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
	var nom_lieu := String(Carte.lieu(lieu).get("nom", lieu))
	for i in regs.size():
		var aid := String(regs[i][0])
		var k := int(regs[i][2])
		var a := Troupes.armee(monde, aid)
		if aid == "" or a.is_empty() or k < 0 or k >= a.regiments.size():
			continue
		var u: Dictionary = a.regiments[k]
		var c: int = camps[i]
		var gagne := c == vainqueur
		if float(reste[i]) < 1.0:
			if legendaire(u):
				_etendard_perdu(monde, u, a, lieu, vainqueur)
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
			var hf := (TEXTES.victoire if gagne else TEXTES.defaite) % [_de(nom_lieu), an]
			if tues >= 1.0:
				hf += TEXTES.tues % roundi(tues)
			if gagne and surprise:
				hf += TEXTES.surprise
			g.hf.append(hf)
			while g.hf.size() > HAUTS_FAITS:
				g.hf.pop_front()
		if not etait and int(g.v) >= VICTOIRES and gloire(u) >= GLOIRE:
			_promouvoir(monde, u, a, lieu, jour, i)

static func _promouvoir(monde, u: Dictionary, a: Dictionary, lieu: String, jour: int, i: int) -> void:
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
		"em": _hache(jour, lieu, i * 7 + 53) % EMBLEMES, "d": jour}
	Troupes._avis(monde, String(a.camp), TEXTES.promu % [_nom_regiment(u), String(a.get("nom", "")), n])

static func _etendard_perdu(monde, u: Dictionary, a: Dictionary, lieu: String, vainqueur: int) -> void:
	var camp := String(a.camp)
	Troupes._avis(monde, camp, TEXTES.perdu % surnom(u))
	var l := Carte.lieu(lieu)
	if l.is_empty():
		return
	for aid in Troupes.armees(monde):
		var x := Troupes.armee(monde, aid)
		var pos: Array = monde.DOMAINES["marche"].position(monde, aid)
		if pos.is_empty():
			var ou := Carte.lieu(Troupes.ou_est(monde, aid))
			pos = [] if ou.is_empty() else [float(ou.x), float(ou.y)]
		if pos.is_empty() or Vector2(pos[0] - float(l.x), pos[1] - float(l.y)).length() > ETENDARD_KM:
			continue
		var d := -ETENDARD if String(x.camp) == camp else (ETENDARD if vainqueur >= 0 else 0.0)
		x["moral"] = clampf(float(x.get("moral", TRegles.MORAL_DE_BASE)) + d, 0.0, 100.0)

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
