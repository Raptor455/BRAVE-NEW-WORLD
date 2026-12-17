extends RefCounted

# Horloge temps réel avec pause, à pas fixes, comme chez Paradox.
# Elle convertit le temps réel écoulé en nombre de pas de simulation ;
# la simulation, elle, n'avance que par pas entiers, donc elle reste
# identique quelle que soit la cadence d'image.
#
# Pas de temps : 1/64 de jour, comme la V250 (deplacement.gd) et les
# références du cahier docs/regles/temps.md. 1/64 est exact en virgule
# flottante : le jour d'un pas tombe juste, sans dérive d'arrondi.

const Temps = preload("res://simulation/temps.gd")

const PAS_PAR_JOUR := Temps.PAS_PAR_JOUR
# Multiplicateurs de l'ancien jeu (×1, ×2, ×4, ×10), plus un ×30 pour
# laisser filer les saisons. À ×1, un jour dure 18 secondes réelles.
const VITESSES := [1.0, 2.0, 4.0, 10.0, 30.0]
const PAS_MAX_PAR_APPEL := 10 * PAS_PAR_JOUR   # évite l'emballement après un gel

var en_pause := true
var vitesse := 0   # indice dans VITESSES
var _reste := 0.0

func choisir_vitesse(indice: int) -> void:
	vitesse = clampi(indice, 0, VITESSES.size() - 1)

# Nombre de pas à jouer pour « secondes » de temps réel.
func ecouler(secondes: float) -> int:
	if en_pause:
		return 0
	_reste += secondes * VITESSES[vitesse] * PAS_PAR_JOUR / Temps.SECONDES_PAR_JOUR
	var n := mini(floori(_reste), PAS_MAX_PAR_APPEL)
	_reste = minf(_reste - n, 1.0)
	return n

static func jour(tick: int) -> float:
	return Temps.jour_du_pas(tick)
