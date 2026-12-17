extends RefCounted

# Table de l'écran Compagnie : quatre rubriques (Troupe, Contrats, Caisse, Renom),
# chacune une liste de lignes décrites par des données. Rien ici n'écrit l'état.
#
# D'où vient une valeur : la ligne nomme un domaine et une clé. Le domaine la
# fournit par une fonction statique de son script de simulation :
#   vue_compagnie(monde, id) -> Dictionary   (clé -> valeur prête à montrer)
# Tant qu'un domaine n'a pas cette fonction, sa ligne est grisée et dit pourquoi.
# Domaine "" : la fiche de la compagnie (monde.compagnies, lue par Lecture).

const Monde = preload("res://simulation/monde.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Registre = preload("res://commandes/registre.gd")

# Formats : texte, nombre, or, pourcent, jours, liste (de textes), par_pays ({nom: nombre}).
const RUBRIQUES := [
	{"cle": "troupe", "titre": "Troupe", "lignes": [
		{"cle": "lieu", "libelle": "Lieu", "domaine": "", "format": "texte",
			"aide": "Ville ou village où se tient la compagnie. Les contrats s'y proposent."},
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
}

# Couleurs d'enseigne proposées à la création (texte HTML, comme creer_compagnie).
# Nom donné au joueur pour chaque domaine pas encore branché.
const DOMAINES := {
	"troupes": "les troupes", "ravitaillement": "le ravitaillement", "economie": "l'économie",
	"compagnie": "les règles de la compagnie", "diplomatie": "la diplomatie",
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
		"liste": return ", ".join(PackedStringArray(valeur)) if not valeur.is_empty() else T.vide
		"par_pays":
			var morceaux := PackedStringArray()
			for pays in valeur:
				morceaux.append("%s %+d" % [pays, int(valeur[pays])])
			return "\n".join(morceaux) if not morceaux.is_empty() else T.vide
	return str(valeur)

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
		if rub.has("offres"):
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
