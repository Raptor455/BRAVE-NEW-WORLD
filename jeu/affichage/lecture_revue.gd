extends RefCounted

# Revue des régiments d'une armée, comme l'ancienne revue des troupes (jeu/revue.gd) :
# un rang par régiment avec sa figurine, son effectif sur le plein, et la part de
# chaque corps (à pied, à cheval, artillerie). Rien n'est écrit dans l'état.

const Regles = preload("res://simulation/troupes_regles.gd")
const LA = preload("res://affichage/lecture_armees.gd")
const FAMILLES := ["pied", "cheval", "artillerie"]
const Fiche = preload("res://affichage/lecture_fiche_armee.gd")

static func famille(type: String) -> String:
	var genre := str(Regles.type_de(type).get("genre", "infanterie"))
	return "cheval" if genre.begins_with("cavalerie") else ("artillerie" if genre == "artillerie" else "pied")

# {prefixe, rangs: [{nom, hommes, plein, famille, planche}], corps: {famille: hommes}, total}
static func revue(regiments: Array, camp: String) -> Dictionary:
	var rangs := []
	var corps := {"pied": 0, "cheval": 0, "artillerie": 0}
	for r in regiments:
		var type := str(r.get("type", ""))
		var t := Regles.type_de(type)
		var f := famille(type)
		var hommes := roundi(float(r.get("hommes", 0)))
		corps[f] += hommes
		# un régiment légendaire passe en revue sous son surnom (bloc 072)
		var leg := str(r.get("lg", {}).get("leg", {}).get("n", ""))
		rangs.append({"nom": leg if leg != "" else str(t.get("nom", type)), "legende": leg != "", "hommes": hommes, "plein": int(t.get("hommes", hommes)),
			"famille": f, "planche": "" if f == "artillerie" else LA.rangs([r])[0]})
	var total := 0
	for f in corps:
		total += corps[f]
	return {"prefixe": LA.PREFIXES.get(camp, "emp-"), "rangs": rangs, "corps": corps, "total": total}

# Revue plein écran d'une armée (jeu/revue.gd, dessiner) : la revue des régiments plus
# l'en-tête (nom, où, effectif, moral, vivres) et la fiche (fatigue, allure, repos).
# {} si l'armée n'existe plus.
static func complete(monde, joueur: String, id: String) -> Dictionary:
	var a := LA.Lecture.Troupes.armee(monde, id)
	if a.is_empty():
		return {}
	var f := Fiche.fiche(monde, joueur, id)
	var r := revue(a.regiments, str(a.camp))
	for i in r.rangs.size():
		r.rangs[i]["kmj"] = f.km_jour[i] if i < f.km_jour.size() else 0.0
	var vers := LA.Lecture.Marche.destination(monde, id)
	r.merge({"id": id, "camp": str(a.camp), "nom": str(a.nom), "hommes": r.total,
		"moral": int(LA.Lecture.Troupes.moral(monde, id)),
		"vivres": Fiche.Ravitaillement.jours(monde, id), "fatigue": f.fatigue, "forcee": f.forcee,
		"en_marche": f.en_marche, "repos": int(f.repos), "camp_fortifie": f.camp, "camp_possible": f.camp_possible, "base": f.base,
		"ou": str(LA.Lecture.lieu(LA.Lecture.Troupes.ou_est(monde, id)).get("nom", "")),
		"vers": str(LA.Lecture.lieu(vers).get("nom", "")) if vers != "" else "",
		"date": LA.Lecture.Temps.date_texte(monde)})
	return r
