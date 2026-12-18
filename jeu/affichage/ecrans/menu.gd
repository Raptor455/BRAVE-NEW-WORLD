extends "res://affichage/ecrans/fenetre.gd"

# Écran Menu (bouton ☰, Échap) : sauvegarder, charger, et les fenêtres qui ne
# tiennent pas dans les 11 boutons de la carte (Colonies, Nations, Commerce,
# Marine, Batailles…). Une fenêtre n'apparaît dans la liste que si sa scène
# affichage/ecrans/<nom>.tscn existe : un chantier ajoute son écran sans
# toucher à ce fichier, en le nommant dans FENETRES.

signal ouvrir(nom: String)

const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const CHEMIN := "user://sauvegardes/partie.json"

const TM := {
	"titre": "Menu",
	"sauver": "Sauvegarder la partie",
	"sauver_aide": "Écrit la partie complète ; elle reprend exactement au même point.",
	"sauve": "Partie sauvegardée.",
	"charger": "Charger la dernière sauvegarde",
	"charger_aide": "Reprend la partie sauvegardée.",
	"charge": "Partie chargée.",
	"aucune": "Aucune sauvegarde pour l'instant.",
	"fenetres": "Fenêtres",
	"quitter": "Quitter le jeu",
	"quitter_aide": "Ferme le jeu sans sauvegarder.",
}

# Ordre d'affichage ; seules les fenêtres dont la scène existe sont montrées.
const FENETRES := [
	["depart", "Nouvelle partie", "Jouer une puissance ou un capitaine, choisir la difficulté (F4)."],
	["colonies", "Colonies", "Vos établissements d'Amérique : fonder, ravitailler, fortifier."],
	["nations", "Nations amérindiennes", "Peuples voisins, accords, tension et commerce."],
	["commerce", "Commerce", "Zones commerciales, routes et convois."],
	["marine", "Marine", "Flottes, ports, embarquer et débarquer."],
	["batailles", "Batailles", "Batailles en cours et passées."],
	["buts", "Buts", "Objectifs et score."],
]

var _message := ""

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func montrer_liste() -> void:
	titre.text = TM.titre
	if _message != "":
		ajouter(_message)
	ajouter([TM.sauver, TM.sauver_aide, sauvegarder])
	ajouter([TM.charger, TM.charger_aide, charger])
	var presentes := FENETRES.filter(func(f): return ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % f[0]))
	if not presentes.is_empty():
		intertitre(TM.fenetres)
		for f in presentes:
			ajouter([f[1], f[2], ouvrir.emit.bind(f[0])])
	ajouter([TM.quitter, TM.quitter_aide, func(): get_tree().quit()])

func sauvegarder() -> void:
	if pilote == null:
		return
	_message = TM.sauve if Sauvegarde.ecrire(pilote.partie, CHEMIN) == OK else str(error_string(FileAccess.get_open_error()))
	rafraichir()

func charger() -> void:
	if pilote == null:
		return
	var r := Sauvegarde.lire(CHEMIN)
	if r.has("partie"):
		pilote.partie = r.partie
		_message = TM.charge
	else:
		_message = TM.aucune if not FileAccess.file_exists(CHEMIN) else str(r.refus)
	rafraichir()
