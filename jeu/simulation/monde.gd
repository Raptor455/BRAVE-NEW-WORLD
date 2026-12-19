extends RefCounted

# État complet de la partie, sans nœud de scène ni interface.
# Tout ce qui compte pour la partie est ici et passe par vers_dict() :
# une sauvegarde rechargée reprend exactement au même point.
# Seules les commandes (dossier commandes/) modifient cet état ;
# l'affichage le lit sans jamais l'écrire.

# Chaque domaine (temps, carte, marche…) a son script dans simulation/ et range
# son état dans etat[domaine]. Entiers, réels, textes, booléens, listes et
# dictionnaires seulement (pas de Vector2 ni d'objet) : la sauvegarde les garde
# exactement, réels compris au bit près. La partie qui fait foi calcule seule,
# les autres machines reçoivent l'état : pas besoin d'arithmétique entière.

const SCHEMA := 3
const Hasard = preload("res://simulation/hasard.gd")

# Ordre fixe des domaines à chaque pas. Fichier tenu par l'intégration.
const DOMAINES := {
	"depart": preload("res://simulation/depart.gd"),
	"temps": preload("res://simulation/temps.gd"),
	"carte": preload("res://simulation/carte.gd"),
	"diplomatie": preload("res://simulation/diplomatie.gd"),
	"ia": preload("res://simulation/ia.gd"),
	"troupes": preload("res://simulation/troupes.gd"),
	"marche": preload("res://simulation/marche.gd"),
	"mer": preload("res://simulation/mer.gd"),
	"ravitaillement": preload("res://simulation/ravitaillement.gd"),
	"lignes": preload("res://simulation/lignes.gd"),
	"economie": preload("res://simulation/economie.gd"),
	"commerce": preload("res://simulation/commerce.gd"),
	"couronne": preload("res://simulation/couronne.gd"),
	"compagnie": preload("res://simulation/compagnie.gd"),
	"libres": preload("res://simulation/libres.gd"),
	"camp": preload("res://simulation/camp.gd"),
	"colonisation": preload("res://simulation/colonisation.gd"),
	"nations": preload("res://simulation/nations.gd"),
	"sieges": preload("res://simulation/sieges.gd"),
	"controle": preload("res://simulation/controle.gd"),
	"exploration": preload("res://simulation/exploration.gd"),
	"bataille": preload("res://simulation/bataille.gd"),
	"buts": preload("res://simulation/buts.gd"),
	"quebec": preload("res://simulation/quebec.gd"),
}

var tick := 0              # pas de temps écoulés depuis le départ
var hasard := Hasard.new()
var prochain_id := 1       # identifiants stables, jamais réutilisés
var etat := {}             # domaine -> son état

func _init(graine: int = 0) -> void:
	hasard = Hasard.new(graine)
	for d in DOMAINES:
		DOMAINES[d].preparer(self)

# Nouvel identifiant stable, par exemple « c1 » pour une compagnie.
func nouvel_id(prefixe: String) -> String:
	var id := "%s%d" % [prefixe, prochain_id]
	prochain_id += 1
	return id

# Un pas de temps. Les règles portées (marche, vivres, économie…)
# s'appelleront ici, dans un ordre fixe.
func avancer() -> void:
	for d in DOMAINES:
		DOMAINES[d].pas(self)
	tick += 1

func vers_dict() -> Dictionary:
	return {
		"schema": SCHEMA,
		"tick": tick,
		"hasard": hasard.vers_dict(),
		"prochain_id": prochain_id,
		"etat": etat.duplicate(true),
	}

# Recharge un état écrit par vers_dict().
func charger(d: Dictionary) -> String:
	if int(d.get("schema", 0)) != SCHEMA:
		return "Sauvegarde de schéma %s, attendu %d" % [str(d.get("schema")), SCHEMA]
	tick = int(d.tick)
	hasard.charger(d.hasard)
	prochain_id = int(d.prochain_id)
	etat = (d.etat as Dictionary).duplicate(true)
	# Un domaine peut refuser une sauvegarde faite avec d'autres données
	# (par exemple une autre version des données de 1607).
	for nom in DOMAINES:
		if DOMAINES[nom].has_method("verifier_donnees"):
			var refus: String = DOMAINES[nom].verifier_donnees(self)
			if refus != "":
				return refus
	return ""
