extends RefCounted

# Horloge temps réel avec pause, à pas fixes, comme chez Paradox.
# Elle convertit le temps réel écoulé en nombre de pas de simulation ;
# la simulation, elle, n'avance que par pas entiers, donc elle reste
# identique quelle que soit la cadence d'image.

const PAS_PAR_JOUR := 24                       # un pas = une heure de jeu
const VITESSES := [0.5, 1.0, 2.0, 4.0, 8.0]   # jours de jeu par seconde réelle
const PAS_MAX_PAR_APPEL := 240                 # évite l'emballement après un gel

var en_pause := true
var vitesse := 1   # indice dans VITESSES
var _reste := 0.0

func choisir_vitesse(indice: int) -> void:
	vitesse = clampi(indice, 0, VITESSES.size() - 1)

# Nombre de pas à jouer pour « secondes » de temps réel.
func ecouler(secondes: float) -> int:
	if en_pause:
		return 0
	_reste += secondes * VITESSES[vitesse] * PAS_PAR_JOUR
	var n := mini(floori(_reste), PAS_MAX_PAR_APPEL)
	_reste = minf(_reste - n, 1.0)
	return n

static func jour(tick: int) -> float:
	return float(tick) / PAS_PAR_JOUR
