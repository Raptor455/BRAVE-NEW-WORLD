extends RefCounted

# Revue des régiments d'une armée, comme l'ancienne revue des troupes (jeu/revue.gd) :
# un rang par régiment avec sa figurine, son effectif sur le plein, et la part de
# chaque corps (à pied, à cheval, artillerie). Rien n'est écrit dans l'état.

const Regles = preload("res://simulation/troupes_regles.gd")
const LA = preload("res://affichage/lecture_armees.gd")
const FAMILLES := ["pied", "cheval", "artillerie"]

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
		rangs.append({"nom": str(t.get("nom", type)), "hommes": hommes, "plein": int(t.get("hommes", hommes)),
			"famille": f, "planche": "" if f == "artillerie" else LA.rangs([r])[0]})
	var total := 0
	for f in corps:
		total += corps[f]
	return {"prefixe": LA.PREFIXES.get(camp, "emp-"), "rangs": rangs, "corps": corps, "total": total}
