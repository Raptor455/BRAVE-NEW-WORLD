extends RefCounted

# Hasard à graine de la simulation : même graine et mêmes appels donnent
# les mêmes tirages, sur toutes les machines. Aucune règle n'utilise randi()
# ni randf() du moteur directement. L'état passe en texte dans la sauvegarde,
# car JSON ne garde pas les entiers de 64 bits.

var _rng := RandomNumberGenerator.new()

func _init(graine: int = 0) -> void:
	_rng.seed = graine

# Entier entre a et b inclus.
func entier(a: int, b: int) -> int:
	return _rng.randi_range(a, b)

# Réel entre 0 et 1.
func reel() -> float:
	return _rng.randf()

func vers_dict() -> Dictionary:
	return {"graine": str(_rng.seed), "etat": str(_rng.state)}

func charger(d: Dictionary) -> void:
	_rng.seed = String(d.graine).to_int()
	_rng.state = String(d.etat).to_int()
