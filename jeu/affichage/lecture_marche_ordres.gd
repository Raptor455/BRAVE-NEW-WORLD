extends RefCounted

# Lignes de la fiche d'armée pour le camp, l'ordre de marche, l'embuscade et le
# refus de la bataille (revue.gd de la V250 : « Halte et repos », « Établir un
# camp » ; commandement150 : « Ordre de marche »). Lit la simulation, n'écrit
# rien : chaque bouton appelle envoyer(type, données), qui passe par le pilote.
# Format des lignes : celui de fenetre.gd ([texte, aide, action, couleur, taille]).

const Marche = preload("res://simulation/marche.gd")
const Ordres = preload("res://simulation/marche_ordres.gd")
const Troupes = preload("res://simulation/troupes.gd")
const H = preload("res://affichage/theme.gd")
const T = preload("res://affichage/textes_marche_ordres.gd").T

# [] si l'armée n'est pas aux ordres du joueur (ou si c'est une garnison).
# Se place sous « Allure et repos » de la fiche (lecture_fiche_armee.gd).
static func lignes(monde, joueur: String, id: String, envoyer: Callable) -> Array:
	if Marche.refus_ordre(monde, joueur, id) != "":
		return []
	var l := []
	var d := {"armee": id}
	match Ordres.camp(monde, id):
		"travaux":
			l.append([T.repos_travaux, "", null, Color(H.IVOIRE, 0.7)])
		"pret":
			l.append([T.repos_pret, "", null, Color(H.IVOIRE, 0.7)])
		_:
			if Ordres.refus_camper(monde, joueur, id) == "":
				l.append([T.camp, T.camp_aide, envoyer.bind("camper", d)])
	var o := Ordres.ordre(monde, id)
	l.append([T.ordre_titre % T.ordres[o], T.ordres_aide[o], null, H.OR, 20])
	for k in Ordres.ORDRES:
		if k != o:
			l.append([T.passer % [T.ordres[k], T.ordres_court[k]], T.ordres_aide[k],
				envoyer.bind("ordre_de_marche", {"armee": id, "ordre": k})])
	l.append([T.guet_titre, "", null, H.OR, 20])
	if Ordres.embuscade(monde, id):
		l.append([T.embuscade_on, T.embuscade_aide, envoyer.bind("embuscade", {"armee": id, "oui": false})])
	elif Ordres.refus_embuscade(monde, joueur, id, true) == "":
		l.append([T.embuscade, T.embuscade_aide, envoyer.bind("embuscade", {"armee": id, "oui": true})])
	else:
		l.append([T.embuscade_non, "", null, Color(H.PALE, 0.8), 14])
	var r := Ordres.refuse(monde, id)
	l.append([T.refus_on if r else T.refus, T.refus_aide, envoyer.bind("refuser_bataille", {"armee": id, "oui": not r})])
	# Éclaireurs : partir maintenant, ou mission « Surveiller les environs » (commandement150).
	var delai := Ordres.refus_eclaireurs(monde, joueur, id)
	if delai == "":
		l.append([T.eclaireurs, T.eclaireurs_aide, envoyer.bind("eclaireurs", d)])
	else:
		l.append([T.eclaireurs_non % delai, "", null, Color(H.PALE, 0.8), 14])
	var v := Ordres.surveille(monde, id)
	l.append([T.veille_on if v else T.veille, T.veille_aide, envoyer.bind("surveiller", {"armee": id, "oui": not v})])
	return l
