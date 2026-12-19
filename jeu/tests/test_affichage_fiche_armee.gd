extends "res://tests/cas.gd"

# Fiche d'une armée (chantier O1) : allures, halte, bagages, discipline, congés,
# convois depuis les dépôts ; la touche I et le second clic l'ouvrent.

const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Fiche = preload("res://affichage/lecture_fiche_armee.gd")
const Ecran = preload("res://affichage/ecrans/armees.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Marche = preload("res://simulation/marche.gd")

func _france() -> Pilote:
	var p := Pilote.new(1607)
	p.demarrer()
	p.partie.monde.etat.diplomatie.maitres["fra"] = p.joueur
	p.mode = "couronne"
	return p

func _armee(p: Pilote) -> String:
	return str(Lecture.armees_du_camp(p.partie.monde, "fra").filter(func(a): return not a.place)[0].id)

func test_lecture_ne_change_rien() -> void:
	var p := _france()
	var avant: Dictionary = p.partie.vers_dict()
	var f := Fiche.fiche(p.partie.monde, p.joueur, _armee(p))
	egal(p.partie.vers_dict(), avant, "État après lecture :")
	var cles: Array = f.actions.map(func(x): return x.cle)
	for k in ["normale", "forcee", "laisser_bagages", "conges"]:
		verifier(k in cles, "Action %s (%s)" % [k, cles])
	verifier(f.base >= 12 and f.base <= 38, "Allure de base du plus lent : %d" % f.base)
	egal(f.km_jour.size(), Troupes.armee(p.partie.monde, _armee(p)).regiments.size(), "Une allure par régiment :")

func test_conges_et_bagages() -> void:
	var p := _france()
	var monde = p.partie.monde
	var id := _armee(p)
	Marche.armee(monde, id).fatigue = 30.0
	egal(p.essayer("accorder_conges", {"armee": id}), "", "Congés :")
	p.partie.jouer(1)
	verifier(Marche.fatigue(monde, id) <= 18.5, "Fatigue −12 : %.1f" % Marche.fatigue(monde, id))
	verifier(Troupes.refus_conges(monde, p.joueur, {"armee": id}) != "", "Une fois par mois seulement")
	egal(p.essayer("bagages", {"armee": id, "avec": false}), "", "Laisser les bagages :")
	p.partie.jouer(1)
	var f := Fiche.fiche(monde, p.joueur, id)
	verifier(f.actions.any(func(x): return x.cle == "prendre_bagages"), "Reprendre les bagages proposé")

func test_mutinerie() -> void:
	var p := _france()
	var monde = p.partie.monde
	var id := _armee(p)
	Troupes.armee(monde, id).mutinee = true
	var f := Fiche.fiche(monde, p.joueur, id)
	var cles: Array = f.actions.map(func(x): return x.cle)
	verifier("prime" in cles and "exemple" in cles and not "conges" in cles, "Prime et exemple (%s)" % [cles])

func test_ecran_fiche_et_voisines() -> void:
	var p := _france()
	var e := Ecran.new()
	e.pilote = p
	e._ready()
	var ids: Array = Lecture.armees_du_camp(p.partie.monde, "fra").filter(func(a): return not a.place).map(func(a): return a.id)
	e.ouvrir_armee(ids[0])
	egal(e.armee, ids[0], "Fiche ouverte :")
	verifier(e.liste.get_child_count() > 10, "Lignes de la fiche : %d" % e.liste.get_child_count())
	e._voisine(1)
	egal(e.armee, ids[1 % ids.size()], "Armée suivante :")
	e._voisine(-1)
	egal(e.armee, ids[0], "Armée précédente :")
	e.fermer_detail()
	egal(e.armee, "", "Retour à la liste :")
	e.free()

# Revue plein écran (touche I) : filtres par corps, parcours des rangs, allures.
func test_revue_plein_ecran() -> void:
	var p := _france()
	var id := _armee(p)
	var r = load("res://affichage/ecrans/revue.gd").new()
	r.pilote = p
	r.armee = id
	r._ready()
	egal(r.index, 0, "Premier rang en parade :")
	var cheval: Array = r.groupe(2)
	verifier(not cheval.is_empty(), "Sully a de la cavalerie")
	r.agir("corps:2")
	egal(r.index, cheval[0], "Filtre à cheval : premier cavalier :")
	r.agir("bas")
	egal(r.index, cheval[mini(1, cheval.size() - 1)], "↓ : rang suivant du corps :")
	egal(r.agir("forcee"), "", "Marche forcée depuis la revue :")
	p.partie.jouer(1)
	r.relire()
	egal(r.u.forcee, true, "Allure forcée lue :")
	r.free()
