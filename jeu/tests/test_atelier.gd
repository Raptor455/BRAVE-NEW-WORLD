extends "res://tests/cas.gd"

# Atelier des régiments : tenues normalisées comme dans la V250, prix et délais selon
# l'instruction, registre des modèles, levée sur modèle et reprise après sauvegarde.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Atelier = preload("res://simulation/atelier.gd")
const Economie = preload("res://simulation/economie.gd")
const Temps = preload("res://simulation/temps.gd")
const JOUR := Temps.PAS_PAR_JOUR

func _ordre(p: Partie, type: String, donnees: Dictionary, joueur := "ia:fra") -> String:
	var r := p.soumettre(Commande.creer(type, joueur, p.monde.tick, donnees))
	if r != "":
		return r
	p.pas()
	return p.journal.back()["refus"]

func test_donnees() -> void:
	var d := Atelier.donnees()
	egal(d["corps"].size(), 13, "Corps de l'atelier V250 :")
	egal(d["livrees"].size(), 12, "Livrées :")
	for pays in ["fra", "esp", "ang", "por", "hol", "sue", "dan"]:
		egal(d["patrons"][pays].size(), 8, "Patrons de " + pays + " :")
	egal(d["patrons"]["fra"][0]["name"], "Gardes françaises", "Premier patron :")
	egal(d["patrons"]["fra"][0]["embleme"], "lys", "Lys des gardes :")
	egal(Atelier.corps_du_camp("fra"), ["mousquet", "piquiers", "cuirass", "dragons", "chevleg", "canleg", "canlourd"], "Corps de la France :")

func test_normaliser() -> void:
	var t := Atelier.normaliser("cuirass", {"veste": "#ABCDEF", "bas": "rouge", "coiffe": "chapeau", "initiales": "h4<x>yz",
		"name": "  Les <gris>  ", "train": "vet", "pattern": "damier"})
	egal(t.veste, "#abcdef", "Couleur reprise :")
	egal(t.bas, "#69442f", "Couleur invalide remplacée :")
	egal(t.coiffe, "morion", "Coiffe par défaut des corps cuirassés :")
	egal(t.initiales, "H4X", "Monogramme :")
	egal(t.name, "Les gris", "Nom nettoyé :")
	egal(t.habit, "#abcdef", "Habit de l'officier sur la veste :")
	egal(t.pattern, "damier", "Champ du drapeau :")
	var defaut: Dictionary = Atelier.donnees()["defaut"].duplicate()
	defaut.erase("name")
	var n := Atelier.normaliser("mousquet", {})
	n.erase("name")
	egal(n, defaut, "Tenue par défaut identique à wsPSDesign :")
	var p: Dictionary = Atelier.patrons("fra", "fra", "mousquet")[0].tenue
	egal(p.veste, "#263d73", "Patron des Gardes :")
	verifier(Atelier.patrons("esp", "fra", "mousquet")[0].adapter, "Le tercio espagnol est adapté au corps français")

func test_stats() -> void:
	egal(Atelier.stats({"base": "mousquet", "train": "reg"}), {"hommes": 1200, "genre": "infanterie", "prix": 55, "jours": 20, "moral": 0.0, "moral_depart": 65.0}, "Réguliers :")
	var lev := Atelier.stats({"base": "mousquet", "train": "levee"})
	egal([lev.prix, lev.jours, lev.moral_depart], [44, 15, 55.0], "Levée rapide :")
	var vet := Atelier.stats({"base": "cuirass", "train": "vet"})
	egal([vet.prix, vet.jours, vet.moral_depart], [101, 38, 75.0], "Vétérans :")
	verifier(Atelier.ville_requise({"base": "cuirass", "train": "reg"}), "La cavalerie demande une ville")
	verifier(Atelier.ville_requise({"base": "mousquet", "train": "vet"}), "Les vétérans demandent une ville")
	verifier(not Atelier.ville_requise({"base": "dragons", "train": "levee"}), "Des dragons se lèvent dans un bourg")

func test_registre_et_levee() -> void:
	var p := Partie.new(1)
	var brouillon := Atelier.normaliser("mousquet", {"name": "Bleus de Picardie", "train": "vet", "veste": "#21396c"})
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "tenue": Atelier.normaliser("tercio", {})}), Atelier.TEXTES["corps"], "Pas de tercio en France :")
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "tenue": brouillon}, "ia:esp"), "Ce camp n'est pas le vôtre", "Autre camp :")
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "tenue": brouillon}), "", "Enregistrement :")
	var liste := Atelier.modeles(p.monde, "fra")
	egal(liste.size(), 1, "Un modèle :")
	var id: String = liste[0].id
	egal(liste[0].tenue.veste, "#21396c", "Tenue gardée :")
	egal(_ordre(p, "lever_modele", {"camp": "fra", "lieu": "calais", "modele": id}), Atelier.TEXTES["ville_requise"], "Vétérans dans un bourg :")
	egal(_ordre(p, "lever_modele", {"camp": "fra", "lieu": "bruxelles", "modele": id}), Atelier.TEXTES["tenue"], "Ville étrangère :")
	var avant := Economie.caisse(p.monde, "fra")
	egal(_ordre(p, "lever_modele", {"camp": "fra", "lieu": "amiens", "modele": id}), "", "Levée à Amiens :")
	egal(avant - Economie.caisse(p.monde, "fra"), 74.0, "Prix des vétérans :")
	egal(int(Troupes.levee(p.monde, "amiens").jours), 30, "Délai des vétérans :")
	egal(_ordre(p, "lever_modele", {"camp": "fra", "lieu": "amiens", "modele": id}), Atelier.TEXTES["deja"], "Seconde levée :")
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "tenue": brouillon}), Atelier.TEXTES["nom"], "Nom déjà pris :")
	# Remplacer le modèle pendant la levée : la levée garde la tenue et l'instruction payées.
	var levee_seule := brouillon.duplicate()
	levee_seule.train = "levee"
	levee_seule.name = "Bleus refaits"
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "id": id, "tenue": levee_seule}), "", "Remplacement :")
	egal(Atelier.modeles(p.monde, "fra").size(), 1, "Un seul modèle en service :")
	verifier(Atelier.modeles(p.monde, "fra")[0].id != id, "Nouvel id après remplacement")
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "id": id, "tenue": brouillon}), Atelier.TEXTES["inconnu"], "Modèle déjà remplacé :")
	id = Atelier.modeles(p.monde, "fra")[0].id
	var ancien: String = Troupes.levee(p.monde, "amiens").modele
	egal(Atelier.modele(p.monde, ancien).train, "vet", "La levée garde les vétérans :")
	# Le modèle retiré reste porté par la levée en cours.
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "id": id, "retirer": true}), "", "Retrait :")
	egal(Atelier.modeles(p.monde, "fra").size(), 0, "Registre vide :")
	egal(_ordre(p, "lever_modele", {"camp": "fra", "lieu": "rouen", "modele": id}), Atelier.TEXTES["inconnu"], "Modèle retiré :")
	egal(_ordre(p, "atelier_modele", {"camp": "fra", "id": id, "tenue": brouillon}), Atelier.TEXTES["inconnu"], "Pas de retour d'un modèle retiré :")
	# Reprise exacte après sauvegarde, puis le régiment paraît avec son modèle.
	var r := Sauvegarde.depuis_texte(Sauvegarde.en_texte(p))
	verifier(not r.has("refus"), "Sauvegarde relue : %s" % str(r.get("refus", "")))
	var q: Partie = r.partie
	egal(q.monde.etat["troupes"]["modeles"], p.monde.etat["troupes"]["modeles"], "Modèles après reprise :")
	q.jouer(30 * JOUR)
	var trouve := {}
	for aid in Troupes.armees(q.monde):
		for u in Troupes.armee(q.monde, aid).regiments:
			if str(u.get("modele", "")) == ancien:
				trouve = u
	egal(str(Atelier.tenue_du_regiment(q.monde, trouve).get("name", "")), "Bleus de Picardie", "Régiment levé avec son modèle :")
