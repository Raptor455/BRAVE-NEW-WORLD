extends RefCounted

# La partie qui fait foi : l'état du monde, la file des commandes reçues
# et le journal de celles appliquées ou refusées. En solo comme à plusieurs,
# l'affichage soumet des commandes et lit l'état ; seul pas() le change.
# Même graine et mêmes commandes donnent toujours le même état.

const Monde = preload("res://simulation/monde.gd")
const Commande = preload("res://commandes/commande.gd")
const Registre = preload("res://commandes/registre.gd")

var monde := Monde.new()
var file: Array = []      # commandes en attente, dans l'ordre d'arrivée
var journal: Array = []   # {commande, refus} de chaque commande traitée

func _init(graine: int = 0) -> void:
	monde = Monde.new(graine)

# Reçoit une commande. Retourne "" si elle est acceptée en file,
# sinon la raison du refus. Une commande prévue pour un pas déjà joué
# est périmée : elle est refusée, jamais appliquée en retard.
# « joueur » est fixé par la partie qui fait foi (le client connecté),
# jamais cru sur la parole de l'émetteur.
func soumettre(c: Commande, joueur := "") -> String:
	if joueur != "":
		c.joueur = joueur
	if c.tick < monde.tick:
		return "Commande périmée : prévue au pas %d, partie au pas %d" % [c.tick, monde.tick]
	if not Registre.connait(c.type):
		return "Commande inconnue : %s" % c.type
	file.append(c)
	return ""

# Joue un pas : applique les commandes prévues pour ce pas, puis avance.
func pas() -> void:
	appliquer_file()
	monde.avancer()

# Applique tout de suite les commandes prévues pour le pas courant, sans
# avancer. Même résultat que de les laisser au prochain pas (elles passent
# avant les règles du pas, dans l'ordre d'arrivée) : sert pendant la pause.
func appliquer_file() -> void:
	var restantes: Array = []
	for c in file:
		if c.tick == monde.tick:
			journal.append({"commande": c.vers_dict(), "refus": Registre.appliquer(monde, c)})
		else:
			restantes.append(c)
	file = restantes

func jouer(n: int) -> void:
	for i in n:
		pas()

func vers_dict() -> Dictionary:
	var attente: Array = []
	for c in file:
		attente.append(c.vers_dict())
	return {"monde": monde.vers_dict(), "file": attente, "journal": journal.duplicate(true)}

func charger(d: Dictionary) -> String:
	var refus := monde.charger(d.monde)
	if refus != "":
		return refus
	file.clear()
	for cd in d.file:
		var c := Commande.new()
		if c.charger(cd) != "":
			return "Commande en attente illisible"
		file.append(c)
	journal = (d.journal as Array).duplicate(true)
	return ""
