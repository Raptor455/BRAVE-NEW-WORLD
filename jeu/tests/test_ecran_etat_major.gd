extends "res://tests/cas.gd"

# Écran État-major (F10) : portrait du chef et six onglets comme la V250 ;
# neuf boutons permanents (✕, onglets, ‹ ›) ; la lecture ne change pas l'état ; les ordres passent
# par les commandes.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Portraits = preload("res://affichage/portraits.gd")

class FauxPilote:
	var partie
	var joueur := "j1"
	var mode := "couronne"
	func essayer(type: String, donnees: Dictionary) -> String:
		var r: String = partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)
		if r == "":
			partie.pas()
			r = partie.journal.back()["refus"]
		return r

func _pilote():
	var p := FauxPilote.new()
	p.partie = Partie.new(1607)
	p.partie.monde.etat.diplomatie.maitres["fra"] = "j1"
	return p

func _textes(e: Control) -> String:
	var t := ""
	for n in e.liste.get_children():
		if n is Label or n is Button:
			t += n.text + "\n"
	return t

func test_ecran_de_sully() -> void:
	var p = _pilote()
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e: Control = load("res://affichage/ecrans/etat_major.tscn").instantiate()
	e.pilote = p
	Engine.get_main_loop().root.add_child(e)
	egal(e.compte_boutons(), 9, "Boutons permanents (✕, six onglets, ‹ ›) :")
	verifier(e.titre.text.begins_with("Sully"), "Titre : %s" % e.titre.text)
	var attendus := {"regiments": "Mousquetaires", "officiers": "Recruter un second", "transferts": "Aucune armée amie",
		"recruter": "Paris · file libre", "missions": "Défendre · Île-de-France", "service": "Mobiliser 100 hommes"}
	for o in attendus:
		e.choisir(o)
		verifier(_textes(e).contains(attendus[o]), "Onglet %s : %s absent" % [o, attendus[o]])
	egal(p.partie.monde.vers_dict(), avant, "État changé par la lecture :")
	e.choisir("officiers")
	e._ordre("etat_major", {"armee": e.armee, "acte": "second", "general": ""})
	e.rafraichir()
	verifier(_textes(e).contains("Ier corps · Bassompierre"), "Le second paraît")
	e.choisir("regiments")
	verifier(not _textes(e).contains("Glisser un régiment vers"), "Cibles cachées hors du glisser")
	e.cibles_visibles = true
	e.rafraichir()
	# Glisser le premier régiment sur « → Ier corps » (commandement150.gd).
	var cibles: Array = e._prevues.filter(func(l): return l is Array and l.size() > 5 and l[5].has("deposer"))
	verifier(_textes(e).contains("Glisser un régiment vers"), "Cibles du glisser-déposer")
	var vers_ier: Array = cibles.filter(func(l): return l[0].contains("Ier corps"))
	verifier(not vers_ier.is_empty(), "Cible du Ier corps")
	var pris := {"armee": e.armee, "regiment": 0}
	if not vers_ier.is_empty():
		verifier(vers_ier[0][5].accepte.call(pris), "Le Ier corps accepte le régiment")
		verifier(not cibles[0][5].accepte.call(pris), "Son corps actuel le refuse")
		vers_ier[0][5].deposer.call(pris)
	egal(int(Troupes.armee(p.partie.monde, e.armee).regiments[0].get("corps", 0)), 1, "Régiment déposé au Ier corps :")
	var fleche := InputEventKey.new()
	fleche.keycode = KEY_RIGHT
	fleche.pressed = true
	e._unhandled_key_input(fleche)
	egal(e.onglet, "officiers", "→ passe à la rubrique suivante :")
	e.choisir("regiments")
	e._ouvrir("regiment", 0)
	e._ordre("service", {"armee": e.armee, "acte": "exercer", "regiment": 0})
	e.rafraichir()
	egal(Troupes.armee(p.partie.monde, e.armee).regiments[0].get("xp", 0), 1.0, "Exercice fait :")
	e._changer(1)
	verifier(not e.titre.text.begins_with("Sully"), "Chef suivant")
	e.free()

func test_portrait() -> void:
	var t := Portraits.texture("Ambrogio Spinola", "esp", 3, false)
	verifier(t != null and t.get_width() == 320, "Portrait rendu à l'échelle 2")
	verifier(Portraits.texture("Ambrogio Spinola", "esp", 3, false) == t, "Gardé en cache")
