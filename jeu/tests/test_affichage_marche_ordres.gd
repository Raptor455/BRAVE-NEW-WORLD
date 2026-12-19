extends "res://tests/cas.gd"

# Fiche d'armée : lignes du camp, de l'ordre de marche, de l'embuscade et du
# refus (affichage/lecture_marche_ordres.gd), sans écran.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const L = preload("res://affichage/lecture_marche_ordres.gd")
const T = preload("res://affichage/textes_marche_ordres.gd").T
const Fiche = preload("res://affichage/lecture_fiche_armee.gd")

var _envois := []

func _envoyer(type: String, d: Dictionary) -> String:
	_envois.append([type, d])
	return ""

func _textes(lignes: Array) -> Array:
	return lignes.map(func(l): return l[0] if l is Array else l)

func test_en_ville_puis_en_campagne() -> void:
	var p := Partie.new(1)
	var id := Troupes.creer_armee(p.monde, "fra", "Essai", "paris", {"piquiers": 1})
	p.pas()
	var l := L.lignes(p.monde, "ia:fra", id, _envoyer)
	var t := _textes(l)
	egal(Fiche.fiche(p.monde, "ia:fra", id).repos, 20.0, "Repos en ville amie :")
	verifier(not T.camp in t, "Pas de camp à Paris")
	verifier(T.embuscade_non in t, "Pas d'embuscade en plaine")
	verifier(T.ordre_titre % T.ordres[""] in t, "En colonne")
	egal(L.lignes(p.monde, "ia:esp", id, _envoyer), [], "Armée d'un autre :")
	# En rase campagne, le bouton du camp paraît et envoie la commande.
	p.soumettre(Commande.creer("marcher", "ia:fra", p.monde.tick, {"armee": id, "vers": "amiens"}))
	p.jouer(64 * 2)
	p.soumettre(Commande.creer("halte", "ia:fra", p.monde.tick, {"armee": id}))
	p.pas()
	l = L.lignes(p.monde, "ia:fra", id, _envoyer)
	t = _textes(l)
	verifier(Fiche.fiche(p.monde, "ia:fra", id).camp_possible, "Camp possible en campagne")
	var camp: Array = l[t.find(T.camp)]
	camp[2].call()
	egal(_envois.back(), ["camper", {"armee": id}], "Commande du camp :")
	var refus: Array = l[t.find(T.refus)]
	refus[2].call()
	egal(_envois.back(), ["refuser_bataille", {"armee": id, "oui": true}], "Commande du refus :")
	# Camp établi : la fiche montre l'état du camp et le repos de 6, puis 15.
	p.soumettre(Commande.creer("camper", "ia:fra", p.monde.tick, {"armee": id}))
	p.pas()
	egal(Fiche.fiche(p.monde, "ia:fra", id).repos, 6.0, "Repos pendant les travaux :")
	t = _textes(L.lignes(p.monde, "ia:fra", id, _envoyer))
	verifier(T.repos_travaux in t and not T.camp in t, "Camp en travaux, plus de bouton")
	p.jouer(64 * 2)
	egal(Fiche.fiche(p.monde, "ia:fra", id).repos, 15.0, "Repos au camp prêt :")
