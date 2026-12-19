extends RefCounted

# Ce qui relie l'écran à la partie, sans nœud : l'horloge qui convertit
# le temps réel en pas, et l'envoi des ordres du joueur. La scène appelle
# ces fonctions ; seule la partie change l'état, par pas() et par les commandes.

const Partie = preload("res://simulation/partie.gd")
const Horloge = preload("res://simulation/horloge.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Temps = preload("res://simulation/temps.gd")
const Couronne = preload("res://simulation/couronne.gd")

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
var graine := 1607
# Ce que commande le joueur : « couronne » s'il tient une couronne, sinon
# « compagnie ». Tiré de l'état, il suit une sauvegarde rechargée.
var mode: String:
	get:
		return "couronne" if Couronne.puissance_du_joueur(partie.monde, joueur) != "" else "compagnie"
	set(_v):
		push_error("pilote.mode se lit dans l'état : prendre une couronne (prendre_couronne)")

func _init(g: int = 1607) -> void:
	graine = g
	partie = Partie.new(graine)

# Vrai si la partie a commencé : temps écoulé, compagnie levée ou couronne prise.
func partie_engagee() -> bool:
	return partie.monde.tick > 0 or mode == "couronne" \
		or not Lecture.compagnie_du_joueur(partie.monde, joueur).is_empty()

# Remplace la partie par une partie neuve de 1607, en pause (écran de départ).
# Même graine : le scénario de 1607 repart à l'identique. En solo seulement :
# une partie à plusieurs se remplacera par le serveur qui fait foi.
func nouvelle_partie() -> void:
	partie = Partie.new(graine)
	horloge = Horloge.new()
	dernier_refus = ""
	ralenti = false
	_reste_vu = 0.0

# Départ choisi à l'écran de départ : « couronne » (prend la puissance) ou
# « compagnie » (le formulaire lèvera la compagnie), puis la difficulté.
# Retourne "" ou le refus.
func commencer(choix_mode: String, puissance: String, difficulte: String) -> String:
	var r := ""
	if choix_mode == "couronne":
		r = envoyer("prendre_couronne", {"puissance": puissance})
	if r == "":
		r = envoyer("choisir_difficulte", {"niveau": difficulte})
	return r

# Lance la partie. Sans écran de création, lève d'office la compagnie de
# départ. L'horloge reste en pause.
func demarrer(lever_d_office := true) -> void:
	if lever_d_office and Lecture.compagnie_du_joueur(partie.monde, joueur).is_empty():
		lever_compagnie(COMPAGNIE_DE_DEPART)

# Lève la compagnie du joueur ({nom, couleurs, lieu}) et joue un pas pour
# appliquer l'ordre tout de suite, même en pause. Retourne "" ou le refus.
func lever_compagnie(donnees: Dictionary) -> String:
	var r := envoyer("creer_compagnie", donnees)
	if r == "":
		partie.pas()
		r = refus_recent()
	return r

# Pendant qu'on regarde une bataille en cours (écran de bataille), la campagne
# ralentit : un pas par seconde à la vitesse 1, soit dix secondes de bataille.
# La simulation reste la même, seule la cadence change.
const SECONDES_PAR_PAS_VU := 1.0
# Vitesses d'une bataille commandée (secondes de bataille par seconde), comme l'ancien écran.
const VITESSES_BATAILLE := [1.0, 8.0, 40.0]
const Bataille = preload("res://simulation/bataille.gd")
var ralenti := false
var _reste_vu := 0.0

# Avance la partie du temps réel écoulé. Retourne le nombre de pas joués.
func avancer(secondes: float) -> int:
	if ralenti:
		if horloge.en_pause:
			return 0
		# Bataille commandée par le joueur : la campagne s'arrête, seule la
		# bataille avance, une seconde de bataille par seconde à ×1.
		if Bataille.une_commandee(partie.monde):
			_reste_vu += secondes * VITESSES_BATAILLE[vitesse() - 1]
			var s := mini(floori(_reste_vu), 10)   # ×40 tient à 60 images/s ; pas de gel après un à-coup
			_reste_vu = minf(_reste_vu - s, 10.0)
			for i in s:
				partie.appliquer_file()
				Bataille.pas_commandees(partie.monde)
			return 0
		_reste_vu += secondes * Horloge.VITESSES[horloge.vitesse] / SECONDES_PAR_PAS_VU
		var k := mini(floori(_reste_vu), 2)
		_reste_vu = minf(_reste_vu - k, 1.0)
		partie.jouer(k)
		return k
	var n := horloge.ecouler(secondes)
	partie.jouer(n)
	return n

func basculer_pause() -> void:
	horloge.en_pause = not horloge.en_pause

# Trois vitesses pour le joueur (décision de Baptiste, comme la maquette :
# ×1, ×4, ×10). Elles prennent la plus lente, celle du milieu et la plus
# rapide de l'horloge, quel que soit son nombre de vitesses.
const NIVEAUX := 3

static func indice_horloge(v: int) -> int:
	return roundi((clampi(v, 1, NIVEAUX) - 1) * (Horloge.VITESSES.size() - 1) / float(NIVEAUX - 1))

func choisir_vitesse(v: int) -> void:
	horloge.choisir_vitesse(indice_horloge(v))

func vitesse() -> int:
	for v in range(1, NIVEAUX + 1):
		if indice_horloge(v) >= horloge.vitesse:
			return v
	return NIVEAUX

func vitesse_suivante() -> void:
	choisir_vitesse(vitesse() % NIVEAUX + 1)

# Secondes réelles pour un jour de jeu à la vitesse courante.
func secondes_par_jour() -> float:
	var temps: Script = Temps
	var base: float = temps.get_script_constant_map().get("SECONDES_PAR_JOUR", 1.0)
	return base / Horloge.VITESSES[horloge.vitesse]

# Envoie un ordre du joueur pour le pas courant. Retourne "" ou le refus.
# En pause, l'ordre s'applique tout de suite (comme dans EU4) : les écrans
# le montrent sans attendre la reprise.
func envoyer(type: String, donnees: Dictionary) -> String:
	dernier_refus = partie.soumettre(Commande.creer(type, joueur, partie.monde.tick, donnees), joueur)
	if dernier_refus == "" and horloge.en_pause:
		partie.appliquer_file()
		dernier_refus = refus_recent()
	return dernier_refus


# Comme envoyer, mais rend tout de suite le refus que la règle opposerait
# à cet ordre maintenant (lecture seule), sans attendre le pas suivant.
func essayer(type: String, donnees: Dictionary) -> String:
	var r = Registre.regle(type)
	if r != null:
		var avant = r.refus(partie.monde, Commande.creer(type, joueur, partie.monde.tick, donnees))
		if avant == null or str(avant) != "":
			dernier_refus = str(avant) if avant != null else "?"
			return dernier_refus
	return envoyer(type, donnees)

# Refus du dernier ordre de ce joueur, ou "" s'il a été appliqué.
func refus_recent() -> String:
	if dernier_refus != "":
		return dernier_refus
	for i in range(partie.journal.size() - 1, -1, -1):
		if partie.journal[i].commande.joueur == joueur:
			return str(partie.journal[i].refus)
	return ""
