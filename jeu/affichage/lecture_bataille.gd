extends RefCounted

# Lecture d'une bataille pour son écran : qui le joueur y commande, la liste
# des régiments d'un camp, le bilan final. Ne modifie jamais l'instance.

const Types = preload("res://simulation/bataille_types.gd")
const Troupes = preload("res://simulation/troupes.gd")
const TB = preload("res://affichage/ecrans/textes_bataille.gd").T

# Camp (0 ou 1) que le joueur commande dans cette bataille, -1 s'il la regarde.
static func camp_du_joueur(monde, inst: Dictionary, joueur: String) -> int:
	for camp in 2:
		for aid in inst.ids[camp]:
			if Troupes.commande_par(monde, joueur, str(Troupes.armee(monde, str(aid)).get("camp", ""))):
				return camp
	return -1

# Régiments d'un camp : [{reg, nom, type, genre, carres, hommes, engages, moral, actifs}].
# reg est le numéro du premier carré ; moral est la moyenne des carrés en ligne.
static func regiments(inst: Dictionary, camp: int) -> Array:
	var b: Dictionary = inst.b
	var liste := []
	var par_type := {}
	for r in inst.regs:
		var ids: Array = r[1]
		if ids.is_empty() or int(b.carres[int(ids[0])].camp) != camp:
			continue
		var type := str(b.carres[int(ids[0])].type)
		par_type[type] = int(par_type.get(type, 0)) + 1
		var f := {"reg": int(ids[0]), "type": type, "rang": par_type[type], "carres": ids,
			"genre": str(Types.TYPES.get(type, {}).get("genre", "inf")),
			"hommes": 0.0, "engages": 0.0, "moral": 0.0, "actifs": 0}
		for i in ids:
			var u: Dictionary = b.carres[int(i)]
			f.engages += float(u.engages)
			if u.mort or u.sorti:
				continue
			f.hommes += float(u.hommes)
			if not u.deroute:
				f.actifs += 1
				f.moral += float(u.moral)
		f.moral = f.moral / f.actifs if f.actifs > 0 else 0.0
		liste.append(f)
	for f in liste:
		var nom := str(Types.Textes.NOMS.get(f.type, f.type))
		f["nom"] = TB.numero % [nom, f.rang] if par_type[f.type] > 1 else nom
	return liste

# Bilan d'un camp, bataille en cours ou finie : {engages, restants, pertes, deroute}.
static func bilan(inst: Dictionary, camp: int) -> Dictionary:
	var r := {"engages": 0.0, "restants": 0.0, "deroute": 0.0}
	for u in inst.b.carres:
		if int(u.camp) != camp:
			continue
		r.engages += float(u.engages)
		if not u.mort:
			r.restants += float(u.hommes)
			if u.deroute or u.sorti:
				r.deroute += float(u.hommes)
	r["pertes"] = r.engages - r.restants
	return r
