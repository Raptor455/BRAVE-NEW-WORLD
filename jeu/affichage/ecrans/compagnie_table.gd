extends RefCounted

# Table de l'écran Compagnie : quatre rubriques (Troupe, Contrats, Caisse, Renom),
# chacune une liste de lignes décrites par des données. Rien ici n'écrit l'état.
#
# D'où vient une valeur : la ligne nomme un domaine et une clé. Le domaine la
# fournit par une fonction statique de son script de simulation :
#   vue_compagnie(monde, id) -> Dictionary   (clé -> valeur prête à montrer)
# Tant qu'un domaine n'a pas cette fonction, sa ligne est grisée et dit pourquoi.
# Domaine "" : la fiche de la compagnie (etat.compagnie, lue par Lecture).

const Monde = preload("res://simulation/monde.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Registre = preload("res://commandes/registre.gd")
const Commande = preload("res://commandes/commande.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Regles = preload("res://simulation/compagnie_regles.gd")
const Marche = preload("res://simulation/marche.gd")
const Camp = preload("res://simulation/camp.gd")

# Formats : texte, nombre, or, pourcent, jours, liste (de textes), par_pays ({nom: nombre}).
const RUBRIQUES := [
	{"cle": "troupe", "titre": "Troupe", "lignes": [
		{"cle": "lieu", "libelle": "Lieu", "domaine": "", "format": "texte",
			"aide": "Ville ou village où se tient la compagnie. Les contrats s'y proposent."},
		{"cle": "capitaine", "libelle": "Capitaine", "domaine": "compagnie", "format": "texte",
			"aide": "Le chef de la compagnie et son âge."},
		{"cle": "hommes", "libelle": "Hommes", "domaine": "troupes", "format": "nombre",
			"aide": "Hommes sous l'enseigne, officiers compris."},
		{"cle": "moral", "libelle": "Moral", "domaine": "troupes", "format": "pourcent",
			"aide": "Il baisse quand la solde manque, monte après une victoire."},
		{"cle": "vivres", "libelle": "Vivres", "domaine": "ravitaillement", "format": "jours",
			"aide": "Jours de vivres portés par la compagnie."},
		{"cle": "officiers", "libelle": "Officiers", "domaine": "compagnie", "format": "liste",
			"aide": "Le renom ouvre de nouveaux postes d'officiers."},
	]},
	{"cle": "contrats", "titre": "Contrats", "lignes": [
		{"cle": "contrat", "libelle": "Contrat en cours", "domaine": "compagnie", "format": "texte",
			"aide": "Mission, employeur, prime et jours restants."},
	], "offres": {"domaine": "compagnie", "cle": "offres", "commande": "signer_contrat"}},
	{"cle": "caisse", "titre": "Caisse", "lignes": [
		{"cle": "or", "libelle": "Or", "domaine": "economie", "format": "or",
			"aide": "Or dans la caisse de la compagnie."},
		{"cle": "solde", "libelle": "Solde par semaine", "domaine": "compagnie", "format": "or",
			"aide": "Solde des hommes et des officiers, payée chaque semaine."},
		{"cle": "paie", "libelle": "Prochaine paie", "domaine": "compagnie", "format": "jours",
			"aide": "Sans or le jour de paie, le moral chute et des hommes partent."},
	]},
	{"cle": "renom", "titre": "Renom", "lignes": [
		{"cle": "renom", "libelle": "Renom", "domaine": "compagnie", "format": "nombre",
			"aide": "Monte avec les contrats remplis. Ouvre des postes d'officiers et de meilleures primes."},
		{"cle": "faveur", "libelle": "Faveur des cours", "domaine": "diplomatie", "format": "par_pays",
			"aide": "Faveur de chaque royaume : contrats remplis et services rendus, même sans contrat."},
		{"cle": "carriere", "libelle": "Carrière du capitaine", "domaine": "compagnie", "format": "texte",
			"aide": "Un point de talent tous les deux points d'expérience : un par an, d'autres par contrat rempli."},
		{"cle": "faits", "libelle": "Faits d'armes", "domaine": "compagnie", "format": "texte",
			"aide": "Batailles gagnées et perdues par la troupe, places prises en sa présence."},
	]},
	{"cle": "maison", "titre": "Maison", "lignes": [
		{"cle": "maison", "libelle": "Maison", "domaine": "compagnie", "format": "texte",
			"aide": "Nom, devise et origine de la maison du capitaine, choisis à la création."},
		{"cle": "famille", "libelle": "Famille", "domaine": "camp", "format": "lignes",
			"aide": "La famille du capitaine. Un enfant peut naître tant que l'épouse a moins de 40 ans."},
		{"cle": "heritier", "libelle": "Héritier", "domaine": "camp", "format": "texte",
			"aide": "Qui prendra la tête de la compagnie à la mort du capitaine : renom ×0,8, ×0,6 sous régence."},
		{"cle": "camp", "libelle": "Camp", "domaine": "camp", "format": "texte",
			"aide": "Le camp de base, hors des villes : 40 or pour l'installer ou le déménager."},
		{"cle": "batiments", "libelle": "Bâtiments", "domaine": "camp", "format": "liste",
			"aide": "Un seul chantier à la fois, payé d'avance."},
		{"cle": "chantier", "libelle": "Chantier", "domaine": "camp", "format": "texte",
			"aide": "Le chantier avance d'un jour par jour, que la compagnie soit là ou non."},
		{"cle": "entretien", "libelle": "Entretien par semaine", "domaine": "camp", "format": "or",
			"aide": "Sans entretien, aucun bâtiment ne fait effet ; après 4 semaines, le plus cher est perdu."},
	]},
]

const T := {
	"fermer_aide": "Fermer (Échap)",
	"vide": "—",
	"attend": "Pas encore en jeu : arrive avec %s.",
	"offres": "Offres à %s",
	"sans_offre": "Aucune offre dans ce lieu pour l'instant.",

	"signer": "Signer",
	"signer_attend": "La signature arrive avec la commande « %s ».",
	"or": "%d or",
	"jours": "%d jours",
	"pourcent": "%d %%",
	# Création
	"creation": "Lever une compagnie",
	"creation_aide": "Votre compagnie franche de 1607 : un nom, deux couleurs pour l'enseigne, une ville où lever les hommes.",
	"nom": "Nom",
	"nom_defaut": "Compagnie franche",
	"fond": "Couleur du fond",
	"filet": "Couleur du filet",
	"lieu_depart": "Lieu de départ",
	"lever": "Lever la compagnie",
	"refus": "Refusé : %s",
	"capitaine": "Nom du capitaine",
	"age": "Âge (18 à 60)",
	"maison_nom": "Nom de la maison",
	"devise": "Devise",
	"origine": "Origine",
	"famille_depart": "Situation familiale",
	"familles": [["Un fils de 6 ans", 1], ["Sans enfant", 0], ["Trois enfants · 42 ans au moins", 3]],
	# Actions (ancien jeu, bloc 233 : Ma compagnie, Intendance, Ordre de mission)
	"centrer": "Ma compagnie",
	"centrer_aide": "Recentrer la carte sur la troupe.",
	"recruter": "Recruter %d hommes · %d or",
	"recruter_aide": "Les volontaires viennent de la ville où la compagnie fait halte. 1 or par homme.",
	"vivres": "Acheter jusqu'à %d jours de vivres · %d or",
	"vivres_aide": "Au marché de la ville où la compagnie fait halte, dans la limite des bagages.",
	"engager": "Engager : %s · %d or",
	"marcher": "Marcher vers l'objectif · %s",
	"marcher_aide": "Ordre de marche vers le lieu du contrat ; le temps reprend.",
	"sur_place": "La compagnie est sur l'objectif",
	"en_route": "La compagnie marche déjà vers l'objectif",
	"cible_perdue": "Cible perdue",
	"trajet": "%d km · %d jours",
	"rompre": "Rompre · −2 de renom",
	"talent": "Apprendre : %s (%d / %d)",
	"talent_gestion": "Gestion",
	"talent_cour": "Cour",
	"talent_gestion_aide": "Chaque rang retire 1 or à la solde de la semaine.",
	"talent_cour_aide": "Chaque rang ajoute 2 or aux primes des contrats.",
	"rompre_aide": "La prime revient à l'employeur ; les officiers perdent confiance.",
	"confirmer": "Confirmer : rompre le contrat",
	"dispersee": "Rallier les survivants",
	"dispersee_aide": "Votre compagnie a été dispersée. Quelques fidèles attendent à %s. Vous avez perdu votre renom.",
	"rallier": "Rassembler les hommes",
	"installer": "Installer le camp ici · %d or",
	"demenager": "Déménager le camp ici · %d or",
	"camp_aide": "Hors des villes et des provinces en guerre.",
	"construire": "Bâtir : %s · %d or, %d jours",
	"designer": "Désigner héritier : %s",
	"designer_aide": "Un parent majeur ; sans désignation, l'aîné des fils puis des filles.",
}

# Couleurs d'enseigne proposées à la création (texte HTML, comme creer_compagnie).
# Nom donné au joueur pour chaque domaine pas encore branché.
const DOMAINES := {
	"troupes": "les troupes", "ravitaillement": "le ravitaillement", "economie": "l'économie",
	"compagnie": "les règles de la compagnie", "diplomatie": "la diplomatie", "camp": "le camp",
}

const COULEURS := [
	["Bleu de France", "#1f3a8a"], ["Or", "#f2d16b"], ["Gueules", "#9b1c1c"],
	["Sinople", "#2f5d34"], ["Argent", "#efe8d6"], ["Sable", "#1b1b1b"],
	["Orangé", "#c8641e"], ["Pourpre", "#5b2a6e"],
]
const LIEU_DEFAUT := "amiens"

# Villes d'Europe où lever une compagnie : les villes et capitales de lieux.json
# (taille 2 ou 3) entre l'Atlantique et la Moscovie, triées par nom.
static func lieux_depart() -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://donnees/1607/lieux.json"))
	var liste := []
	if d is Dictionary:
		for l in d.get("lieux", []):
			if l.genre == "v" and int(l.taille) >= 2 and l.lon > -11 and l.lon < 35 and l.lat > 35:
				liste.append({"id": l.id, "nom": l.nom})
	liste.sort_custom(func(a, b): return a.nom.naturalnocasecmp_to(b.nom) < 0)
	return liste

static func _vue(domaine: String, monde, id: String):
	var s = Monde.DOMAINES.get(domaine)
	if s == null:
		return null
	for m in s.get_script_method_list():
		if m.name == "vue_compagnie":
			return s.call("vue_compagnie", monde, id)
	return null

static func formater(valeur, format: String) -> String:
	if valeur == null:
		return T.vide
	match format:
		"or": return T.or % int(valeur)
		"jours": return T.jours % int(valeur)
		"pourcent": return T.pourcent % int(valeur)
		"nombre": return str(int(valeur))
		"lignes": return "\n".join(PackedStringArray(valeur)) if not valeur.is_empty() else T.vide
		"liste": return ", ".join(PackedStringArray(valeur)) if not valeur.is_empty() else T.vide
		"par_pays":
			var morceaux := PackedStringArray()
			for pays in valeur:
				morceaux.append("%s %+d" % [pays, int(valeur[pays])])
			return "\n".join(morceaux) if not morceaux.is_empty() else T.vide
	return str(valeur)

static func _refus(monde, joueur: String, type: String, donnees: Dictionary) -> String:
	var r = Registre.regle(type)
	if r == null:
		return "?"
	var v = r.refus(monde, Commande.creer(type, joueur, monde.tick, donnees))
	return "?" if v == null else str(v)

static func _action(monde, joueur: String, texte: String, aide: String, type: String, donnees := {}, confirmer := "") -> Dictionary:
	return {"texte": texte, "aide": aide, "type": type, "donnees": donnees, "confirmer": confirmer,
		"refus": "" if type == "centrer" else _refus(monde, joueur, type, donnees)}

# Boutons d'une rubrique : [{texte, aide, type (commande, ou « centrer »), donnees, refus, confirmer}].
# Le refus est celui que la règle opposerait maintenant ; l'état n'est pas touché.
static func actions(monde, joueur: String, rubrique: String) -> Array:
	var c := Lecture.compagnie_du_joueur(monde, joueur)
	if c.is_empty():
		return []
	var id: String = c.id
	if Compagnie.dispersee(monde, id):
		return [_action(monde, joueur, T.rallier, T.dispersee_aide % Lecture.lieu(str(c.origine)).get("nom", c.origine), "rallier")]
	var l := []
	match rubrique:
		"troupe":
			l.append(_action(monde, joueur, T.centrer, T.centrer_aide, "centrer", {"armee": c.armee}))
			var n := Compagnie.recrues_possibles(monde, id)
			l.append(_action(monde, joueur, T.recruter % [n, n], T.recruter_aide, "recruter"))
			l.append(_action(monde, joueur, T.vivres % [Compagnie.VIVRES_JOURS, Compagnie.prix_vivres(monde, id)], T.vivres_aide, "acheter_vivres"))
			for k in Regles.OFFICIERS:
				if c.officiers.any(func(o): return o[0] == k):
					continue
				var o: Dictionary = Regles.OFFICIERS[k]
				l.append(_action(monde, joueur, T.engager % [o.role, o.prix], "%s. %s" % [o.nom, o.texte],
					"engager_officier", {"officier": k}))
		"contrats":
			if c.contrat.is_empty():
				return l
			var vers := Compagnie.objectif(monde, id)
			var d := {"armee": c.armee, "vers": vers}
			var a := _action(monde, joueur, T.marcher % T.cible_perdue, T.marcher_aide, "marcher", d)
			if vers == "":
				a.refus = T.cible_perdue
			elif Compagnie.ici(monde, id) == vers:
				a.texte = T.marcher % Lecture.lieu(vers).get("nom", vers)
				a.refus = T.sur_place
			elif Marche.en_marche(monde, c.armee) and Marche.destination(monde, c.armee) == vers:
				a.texte = T.marcher % Lecture.lieu(vers).get("nom", vers)
				a.refus = T.en_route
			else:
				var ap := Marche.apercu(monde, c.armee, vers)
				if not ap.has("refus"):
					a.texte = T.marcher % (T.trajet % [roundi(float(ap.km)), ceili(float(ap.jours))])
			l.append(a)
			l.append(_action(monde, joueur, T.rompre, T.rompre_aide, "rompre_contrat", {}, T.confirmer))
		"renom":
			if int(Compagnie.fiche(monde, id).get("points", 0)) < 1:
				return l
			for k in Compagnie.TALENTS:
				l.append(_action(monde, joueur, T.talent % [T["talent_" + k], Compagnie.talent(c, k), Compagnie.TALENT_MAX],
					T["talent_" + k + "_aide"], "apprendre_talent", {"talent": k}))
		"maison":
			var m := Camp.maison(monde, id)
			if m.is_empty():
				return l
			var k: Dictionary = m.camp
			l.append(_action(monde, joueur, (T.installer if k.is_empty() else T.demenager) % Camp.INSTALLATION,
				T.camp_aide, "installer_camp" if k.is_empty() else "demenager_camp"))
			if not k.is_empty() and k.chantier == "":
				for b in Camp.BATIMENTS:
					if not k.batiments.has(b):
						var x: Dictionary = Camp.BATIMENTS[b]
						l.append(_action(monde, joueur, T.construire % [Camp.TEXTES.batiment[b], x.prix, x.jours], "",
							"construire", {"batiment": b}))
			var f: Dictionary = m.famille
			for mid in f.membres:
				if mid != f.designe and Camp.refus_designation(monde, id, mid) == "":
					l.append(_action(monde, joueur, T.designer % f.membres[mid].nom, T.designer_aide,
						"designer_heritier", {"membre": mid}))
	return l

# Ce que montre l'écran pour la compagnie du joueur. Copie : l'état n'est pas touché.
# {compagnie, rubriques: [{cle, titre, lignes: [{libelle, texte, aide, grise}],
#  offres: null | {titre, liste: [{id, texte, aide}], grise, aide, commande, signable}}]}
static func lire(monde, joueur: String) -> Dictionary:
	var c := Lecture.compagnie_du_joueur(monde, joueur)
	var r := {"compagnie": c, "rubriques": []}
	if c.is_empty():
		return r
	var vues := {"": {"lieu": Lecture.lieu(str(c.lieu)).get("nom", str(c.lieu))}}
	for rub in RUBRIQUES:
		var sortie := {"cle": rub.cle, "titre": rub.titre, "lignes": [], "offres": null}
		for l in rub.lignes:
			if not vues.has(l.domaine):
				vues[l.domaine] = _vue(l.domaine, monde, c.id)
			var vue = vues[l.domaine]
			var grise: bool = vue == null
			sortie.lignes.append({
				"libelle": l.libelle,
				"texte": formater(null if grise else vue.get(l.cle), l.format),
				"aide": (T.attend % DOMAINES.get(l.domaine, l.domaine)) if grise else l.aide,
				"grise": grise,
			})
		# Un contrat à la fois : avec un contrat en cours, l'ordre de mission remplace les offres.
		if rub.has("offres") and c.get("contrat", {}).is_empty():
			var o: Dictionary = rub.offres
			if not vues.has(o.domaine):
				vues[o.domaine] = _vue(o.domaine, monde, c.id)
			var vue = vues[o.domaine]
			sortie.offres = {
				"titre": T.offres % vues[""].lieu,
				"liste": [] if vue == null else vue.get(o.cle, []),
				"grise": vue == null,
				"aide": (T.attend % DOMAINES.get(o.domaine, o.domaine)) if vue == null else T.sans_offre,
				"commande": o.commande,
				"signable": Registre.connait(o.commande),
			}
		r.rubriques.append(sortie)
	return r
