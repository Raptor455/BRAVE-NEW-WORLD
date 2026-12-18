extends Node2D

# Plaques des noms de lieux : à quel zoom un lieu apparaît, la taille de son nom,
# où poser sa plaque sans rien recouvrir. Le dessin est fait par le calque
# affichage/calques/20_villes.gd, qui se sert de ces règles.
#
# La scène de partie crée encore ce nœud : tant qu'elle ne charge pas elle-même
# les calques (chantier AF-0), il installe celui des villes à sa place.

const CALQUE := "res://affichage/calques/20_villes.gd"
const GROUPE := "calque_villes"

# Zoom d'apparition : lieux de lieux.json par taille (0 à 3), autres lieux par dessin.
# Sous 0,7 (Europe entière) seules les capitales restent.
const SEUIL_TAILLE := [2.2, 1.3, 0.7, 0.0]
const SEUIL_FORME := {"ville": 1.55, "pont": 3.25, "bourg": 3.6, "village": 5.4, "domaine": 6.8}
const SEUIL_FONDE := 1.3
# Zones de l'interface où l'on ne dessine pas : barre du haut, avis de pause, boutons de carte.
const INTERDITS := [Rect2(0, 0, 1600, 62), Rect2(690, 0, 220, 95), Rect2(1480, 630, 120, 270)]
const CADRE := Rect2(6, 62, 1588, 832)
const ECART := 4.0   # entre un dessin et sa plaque ; en dessous, la plaque buterait sur son propre dessin

var terrain
var pions          # pions.gd : leurs étiquettes passent avant les noms

# Rectangles déjà pris à l'écran, rangés par bandes pour ne comparer que les voisins.
class Obstacles:
	var lignes := {}
	func append(r: Rect2) -> void:
		for y in range(floori(r.position.y / 48.0), floori(r.end.y / 48.0) + 1):
			if not lignes.has(y):
				lignes[y] = []
			lignes[y].append(r)
	func append_array(rectangles: Array) -> void:
		for r in rectangles:
			append(r)
	func possible(rect: Rect2, dans_le_cadre := true) -> bool:
		if dans_le_cadre and not CADRE.encloses(rect):
			return false
		for y in range(floori(rect.position.y / 48.0), floori(rect.end.y / 48.0) + 1):
			for r in lignes.get(y, []):
				if r.intersects(rect):
					return false
		return true

func _ready() -> void:
	_installer_le_calque.call_deferred()

func _installer_le_calque() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	# La scène a déjà son calque des villes (chargé par elle, chantier AF-0) : ne pas le doubler.
	for frere in get_parent().get_children():
		if frere.is_in_group(GROUPE):
			return
	var calque: Node2D = load(CALQUE).new()
	calque.terrain = terrain
	calque.scene = get_parent()
	calque.pilote = get_parent().get("pilote")
	add_sibling(calque)

static func seuil(n: Dictionary) -> float:
	if n.get("fonde", false):
		return SEUIL_FONDE
	return SEUIL_TAILLE[clampi(n.taille, 0, 3)] if n.majeur else SEUIL_FORME.get(n.forme, 6.8)

# Le nom s'écrit un peu après le dessin pour les petits lieux, comme dans l'ancien jeu.
static func nom_visible(n: Dictionary, zoom: float) -> bool:
	return n.majeur or n.get("fonde", false) or zoom >= seuil(n) * 1.15

# Plaque claire pour les villes ; les bourgs et villages ont leur nom écrit sur la carte.
static func sur_plaque(n: Dictionary) -> bool:
	return n.majeur or n.forme == "ville" or n.get("fonde", false)

static func corps(n: Dictionary) -> int:
	if n.majeur:
		return 21 if n.capitale else (17 if n.taille >= 2 else 15)
	return 16 if n.forme == "ville" else 14

# Place la plaque (largeur × hauteur) autour du dessin : dessous, à droite, à gauche,
# dessus. Rend le premier emplacement libre et le réserve ; Rect2() s'il n'y en a pas.
static func placer(p: Vector2, dessin: Rect2, taille: Vector2, pris: Obstacles) -> Rect2:
	var m := taille * 0.5
	for o in [Vector2(p.x - m.x, dessin.end.y + ECART), Vector2(dessin.end.x + ECART, p.y - m.y),
			Vector2(dessin.position.x - ECART - taille.x, p.y - m.y), Vector2(p.x - m.x, dessin.position.y - ECART - taille.y)]:
		var r := Rect2(o.round(), taille)
		if pris.possible(r.grow(2)):
			pris.append(r.grow(2))
			return r
	return Rect2()
