extends "res://tests/cas.gd"

# Écran Nations : une ligne par nation, les tendues d'abord ; le détail donne
# les ordres de la compagnie, grisés avec leur raison quand ils sont refusés ;
# un ordre cliqué part en commande ; la lecture ne change pas l'état.

const Partie = preload("res://simulation/partie.gd")
const Commande = preload("res://commandes/commande.gd")
const Nations = preload("res://simulation/nations.gd")

class FauxPilote:
	var partie
	var joueur := "j1"
	var mode := "compagnie"
	func envoyer(type: String, donnees: Dictionary) -> String:
		return partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)

func _pilote(lieu: String):
	var p := FauxPilote.new()
	p.partie = Partie.new(1607)
	p.partie.soumettre(Commande.creer("creer_compagnie", "j1", 0,
		{"nom": "Compagnie du Saint-Laurent", "couleurs": ["#1f3a8a", "#f2d16b"], "lieu": lieu}), "j1")
	p.partie.pas()
	return p

func _ouvrir(pilote) -> Control:
	var e: Control = load("res://affichage/ecrans/nations.tscn").instantiate()
	e.pilote = pilote
	Engine.get_main_loop().root.add_child(e)
	return e

func _textes(e: Control) -> Array:
	return e.liste.get_children().map(func(n): return n.text)

func test_liste_et_lecture_seule() -> void:
	var p = _pilote("amiens")
	p.partie.monde.etat.nations.armes.pow["ang"] = 0
	var avant: Dictionary = p.partie.monde.vers_dict()
	var e := _ouvrir(p)
	egal(e.compte_boutons(), 1, "Boutons permanents (le ✕) :")
	var t := _textes(e)
	verifier(t.size() >= 33 + 1, "Une ligne par nation : %d" % t.size())
	verifier(t[0].begins_with("Votre parole"), "Réputation en tête : %s" % t[0])
	e._ouvrir("hur")
	t = _textes(e)
	verifier(t.any(func(x): return x.begins_with("Confédération wendat")), "Détail des Wendats")
	var rencontre: Control = e.liste.get_children().filter(func(n): return n.text.begins_with("Les rencontrer"))[0]
	verifier(not rencontre is Button and rencontre.tooltip_text == Nations.TEXTES.trop_loin, "Rencontre grisée avec sa raison")
	egal(p.partie.monde.vers_dict(), avant, "État changé par l'écran :")
	e.free()

func test_ordre_envoye() -> void:
	var p = _pilote("ossossane")
	var e := _ouvrir(p)
	e._ouvrir("hur")
	var b: Button = e.liste.get_children().filter(func(n): return n is Button and n.text.begins_with("Les rencontrer"))[0]
	b.pressed.emit()
	p.partie.pas()
	var id: String = p.partie.monde.etat.compagnie.compagnies.keys()[0]
	egal(Nations.attitude(p.partie.monde, "hur", id), 8.0, "Rencontre faite :")
	e.free()
