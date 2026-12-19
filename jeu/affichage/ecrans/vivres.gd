extends "res://affichage/ecrans/fenetre.gd"

# Greniers du royaume (touche X), repris de greniers.gd et de la page « vivres »
# de la V250 : les marchés de la couronne du plus menacé au mieux pourvu, leurs jours
# de grains à la clôture en trois tons (pénurie, moins de 30 jours, 30 jours ou plus),
# l'histogramme des réserves et les vivres des armées en campagne. Le calque
# 55_greniers pose les mêmes pastilles sur la carte tant que l'écran est ouvert.
# Lit lecture_vivres.gd ; la seule commande est la priorité d'une ville (decider_marche).

signal ouvrir(nom: String)

const TV = preload("res://affichage/ecrans/textes_vivres.gd").T
const LV = preload("res://affichage/lecture_vivres.gd")
const L = preload("res://affichage/ecrans/couronnes_lecture.gd")
const Marches = preload("res://simulation/couronne_marches.gd")

var greniers := true   # lu par le calque 55_greniers
var marche := ""       # marché dont la fiche est ouverte, "" sinon
var _p := ""
var _signable := false

func construire() -> void:
	actes.visible = false

func _couronne() -> void:
	var c := L.couronne_montree(monde(), joueur(), mode())
	_p = c.id
	_signable = c.joueur

# Marchés lus pour la carte (même liste que l'écran).
func marches() -> Array:
	_couronne()
	return LV.marches(monde(), _p)

func montrer_liste() -> void:
	marche = ""
	titre.text = TV.titre
	var liste_m := marches()
	if liste_m.is_empty():
		ajouter([TV.sans_marche, "", null, Color(ENCRE, 0.7)])
		return
	var b := LV.bilan(liste_m)
	intertitre(TV.entete % [b.marches, b.sous_seuil])
	if b.penuries:
		ajouter([TV.penuries % b.penuries, "", null, LV.PENURIE])
	ajouter([{"dessin": "res://affichage/ecrans/histogramme_greniers.gd", "valeurs": b}])
	intertitre(TV.armees)
	var armees := LV.armees(monde(), _p)
	if armees.is_empty():
		ajouter([TV.aucune_armee, "", null, Color(ENCRE, 0.6), 15])
	for a in armees:
		ajouter([TV.armee % [a.nom, a.jours, (TV.affamee if a.affamee else "") + ("" if a.bagages else TV.sans_bagages)],
			"", null, LV.PENURIE if a.affamee else (LV.FRAGILE if a.jours < LV.SEUIL else ENCRE)])
	intertitre(TV.marches)
	for v in liste_m:
		ajouter([_ligne(v), TV.etat[v.etat], choisir_marche.bind(v.id), LV.couleur(v)])
	ajouter([TV.note, "", null, Color(ENCRE, 0.55), 15])

func _ligne(v: Dictionary) -> String:
	return TV.ligne % [TV.priorite if v.priorite else "", v.nom, (TV.jours % v.jours) + (TV.siege if v.siege else "")]

func _q(q) -> String:
	return ("%.1f" % (float(q) / 10.0)).replace(".", ",")

# Fiche d'un marché (clic dans la liste ou sur sa pastille de la carte).
func choisir_marche(id: String) -> void:
	var liste_m := marches()
	var i := liste_m.map(func(v): return v.id).find(id)
	if i < 0:
		return
	var v: Dictionary = liste_m[i]
	var lignes := [[TV.fiche % v.nom, "", null, OR, 20], [TV.etat[v.etat], "", null, LV.couleur(v)],
		[TV.reserves % v.jours, "", null, LV.couleur(v)]]
	for g in 3:
		lignes.append([TV.bien % [Marches.TEXTES.biens[g], _q(v.stock[g]), _q(v.besoin[g]), _q(v.prod[g]),
			TV.manque % _q(v.manque[g]) if v.manque[g] else ""], "", null, LV.PENURIE if v.manque[g] else ENCRE])
	if v.siege:
		lignes.append([TV.siege.trim_prefix(" · ").capitalize(), "", null, LV.PENURIE])
	if _signable:
		lignes.append([TV.retirer_priorite if v.priorite else TV.donner_priorite, "", _priorite.bind(v.id), OR])
	lignes.append([TV.conseil, TV.conseil_aide, func(): ouvrir.emit("gouvernement"), OR])
	if i > 0:
		lignes.append([TV.precedente, liste_m[i - 1].nom, choisir_marche.bind(liste_m[i - 1].id)])
	if i < liste_m.size() - 1:
		lignes.append([TV.suivante, liste_m[i + 1].nom, choisir_marche.bind(liste_m[i + 1].id)])
	ouvrir_detail(lignes)
	marche = id

func _priorite(id: String) -> void:
	if pilote != null:
		pilote.essayer("decider_marche", {"puissance": _p, "ordre": {"action": "priorite", "id": id}})
	choisir_marche(id)

func fermer_detail() -> void:
	marche = ""
	super.fermer_detail()
