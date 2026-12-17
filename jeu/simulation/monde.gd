extends RefCounted

# État complet de la partie, sans nœud de scène ni interface.
# Tout ce qui compte pour la partie est ici et passe par vers_dict() :
# une sauvegarde rechargée reprend exactement au même point.
# Seules les commandes (dossier commandes/) modifient cet état ;
# l'affichage le lit sans jamais l'écrire.

# Pas de réels dans l'état : entiers (en millièmes si besoin) et textes seulement.
# Le calcul reste identique sur toutes les machines, et JSON ne change pas les types.

const SCHEMA := 1
const Hasard = preload("res://simulation/hasard.gd")

var tick := 0              # pas de temps écoulés depuis le départ
var hasard := Hasard.new()
var prochain_id := 1       # identifiants stables, jamais réutilisés
var compagnies := {}       # id -> {nom, couleurs: [texte, texte], lieu, joueur}

func _init(graine: int = 0) -> void:
	hasard = Hasard.new(graine)

# Nouvel identifiant stable, par exemple « c1 » pour une compagnie.
func nouvel_id(prefixe: String) -> String:
	var id := "%s%d" % [prefixe, prochain_id]
	prochain_id += 1
	return id

# Un pas de temps. Les règles portées (marche, vivres, économie…)
# s'appelleront ici, dans un ordre fixe.
func avancer() -> void:
	tick += 1

func vers_dict() -> Dictionary:
	return {
		"schema": SCHEMA,
		"tick": tick,
		"hasard": hasard.vers_dict(),
		"prochain_id": prochain_id,
		"compagnies": compagnies.duplicate(true),
	}

# Recharge un état écrit par vers_dict(), éventuellement relu depuis JSON
# (les nombres y deviennent des réels : on les remet en entiers).
func charger(d: Dictionary) -> String:
	if int(d.get("schema", 0)) != SCHEMA:
		return "Sauvegarde de schéma %s, attendu %d" % [str(d.get("schema")), SCHEMA]
	tick = int(d.tick)
	hasard.charger(d.hasard)
	prochain_id = int(d.prochain_id)
	compagnies = (d.compagnies as Dictionary).duplicate(true)
	return ""

# JSON relit tous les nombres en réels : remet les nombres entiers en entiers,
# dans tout l'arbre (l'état ne contient pas de réels).
static func entiers(v):
	if v is float and is_equal_approx(v, roundf(v)) and absf(v) < 9.0e15:
		return int(v)
	if v is Array:
		return v.map(func(x): return entiers(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = entiers(v[k])
		return d
	return v
