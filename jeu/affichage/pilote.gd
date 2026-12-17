extends RefCounted

# Ce qui relie l'écran à la partie, sans nœud : l'horloge qui convertit
# le temps réel en pas, et l'envoi des ordres du joueur. La scène appelle
# ces fonctions ; seule la partie change l'état, par pas() et par les commandes.

const Partie = preload("res://simulation/partie.gd")
const Horloge = preload("res://simulation/horloge.gd")
const Commande = preload("res://commandes/commande.gd")
const Lecture = preload("res://affichage/lecture.gd")

# Compagnie levée au lancement, en attendant l'écran de création.
const COMPAGNIE_DE_DEPART := {
	"nom": "Compagnie de Picardie",
	"couleurs": ["#1f3a8a", "#f2d16b"],
	"lieu": "amiens",
}

var partie: Partie
var horloge := Horloge.new()
var joueur := "j1"
var dernier_refus := ""

func _init(graine: int = 1607) -> void:
	partie = Partie.new(graine)

# Lance la partie : lève la compagnie du joueur par une commande et joue
# le premier pas pour l'appliquer. L'horloge reste en pause.
func demarrer() -> void:
	if Lecture.compagnie_du_joueur(partie.monde, joueur).is_empty():
		envoyer("creer_compagnie", COMPAGNIE_DE_DEPART)
		partie.pas()

# Avance la partie du temps réel écoulé. Retourne le nombre de pas joués.
func avancer(secondes: float) -> int:
	var n := horloge.ecouler(secondes)
	partie.jouer(n)
	return n

func basculer_pause() -> void:
	horloge.en_pause = not horloge.en_pause

# Vitesses de 1 à 5 pour le joueur, indices 0 à 4 pour l'horloge.
func choisir_vitesse(v: int) -> void:
	horloge.choisir_vitesse(v - 1)

func vitesse() -> int:
	return horloge.vitesse + 1

func vitesse_suivante() -> void:
	choisir_vitesse(vitesse() % Horloge.VITESSES.size() + 1)

# Secondes réelles pour un jour de jeu à la vitesse courante.
func secondes_par_jour() -> float:
	return 1.0 / Horloge.VITESSES[horloge.vitesse]

# Envoie un ordre du joueur pour le pas courant. Retourne "" ou le refus.
func envoyer(type: String, donnees: Dictionary) -> String:
	dernier_refus = partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)
	return dernier_refus


# Refus du dernier ordre de ce joueur, ou "" s'il a été appliqué.
func refus_recent() -> String:
	if dernier_refus != "":
		return dernier_refus
	for i in range(partie.journal.size() - 1, -1, -1):
		if partie.journal[i].commande.joueur == joueur:
			return str(partie.journal[i].refus)
	return ""
