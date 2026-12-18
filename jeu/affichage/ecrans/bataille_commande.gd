extends RefCounted

# Commandement de la bataille à l'écran, repris des entrées de l'ancien écran
# (jeu/bataille.gd : gerer, choisir, groupe_numero, posture, ordre) : sélection
# au clic ou au cadre (Maj ajoute), groupes Ctrl + 1 à 9, ordres au clic droit
# (marcher, ou attaquer le carré ennemi visé), touches H (hérisson), G (mode de
# feu), C (caracole), Retour arrière (halte), A (tous). Les ordres partent par
# la commande « ordonner_bataille » ; rien n'écrit l'instance ici.

const T = preload("res://affichage/ecrans/textes_bataille.gd").T

# Boutons du volet : [ordre, mode ou forme, texte]. Trois par ligne.
const BOUTONS := [
	["formation", "ligne", "Ligne"], ["formation", "deux_lignes", "Deux lignes"], ["formation", "colonne", "Colonne"],
	["formation", "croissant", "Croissant"], ["formation", "coin", "Coin"], ["halte", "", "Halte"],
	["tenue", "tenir", "Tenir"], ["tenue", "pousser", "Pousser"], ["tenue", "repli", "Repli"],
	["feu", "roul", "Feu roulant"], ["feu", "salve", "Salve"], ["feu", "hold", "Feu retenu"],
	["herisson", "", "Hérisson  H"], ["creuser", "", "Retrancher"], ["caracole", "", "Caracole  C"],
]
const CYCLE_FEU := ["roul", "salve", "hold"]

var ecran                  # l'écran de bataille
var groupes := {}          # 1 à 9 -> [regs]
var avis := ""
var avis_t := 0.0
var cadre_debut := Vector2.ZERO
var cadre := false
var marque := Vector2.ZERO # dernier point d'ordre, en mètres
var marque_t := -9.0

func _init(e) -> void:
	ecran = e

func commande() -> bool:
	return ecran.commande_en_cours()

func envoyer(ordre: String, extra := {}) -> String:
	var d := {"armee": ecran.armee_du_joueur(), "ordre": ordre, "regs": ecran.selection.duplicate()}
	d.merge(extra, true)
	var r: String = ecran.pilote.essayer("ordonner_bataille", d)
	if r != "":
		dire(r)
	return r

func dire(s: String) -> void:
	avis = s
	avis_t = 3.0

func bouton(i: int) -> void:
	var b: Array = BOUTONS[i]
	match b[0]:
		"formation": envoyer("formation", {"forme": b[1]})
		"tenue", "feu": envoyer(b[0], {"mode": b[1]})
		_: envoyer(b[0])

# Prendre ou rendre le commandement du camp du joueur.
# Pendant le placement, le même bouton lance la bataille.
func basculer_commandement() -> void:
	if commande() and ecran.en_placement():
		envoyer("lancer")
	else:
		envoyer("commandement", {"mode": "auto" if commande() else "joueur"})

func choisir(regs: Array, ajouter: bool) -> void:
	if not ajouter:
		ecran.selection.clear()
	for r in regs:
		if ajouter and r in ecran.selection and regs.size() == 1:
			ecran.selection.erase(r)
		elif not r in ecran.selection:
			ecran.selection.append(r)

func tous() -> void:
	choisir(ecran.regs.filter(func(f): return f.actifs > 0).map(func(f): return f.reg), false)

# Souris dans le champ. Rend vrai si l'événement est pris.
func souris(e: InputEvent) -> bool:
	if not commande():
		return false
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				cadre = true
				cadre_debut = e.position
			elif cadre:
				cadre = false
				if cadre_debut.distance_to(e.position) < 6.0:
					var r: int = ecran.reg_sous(e.position, ecran.notre)
					choisir([r] if r >= 0 else [], e.shift_pressed)
				else:
					choisir(ecran.regs_dans(Rect2(cadre_debut, e.position - cadre_debut).abs()), e.shift_pressed)
			return true
		if e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			if ecran.selection.is_empty():
				dire(T.rien_choisi)
				return true
			var cible: int = ecran.carre_sous(e.position, 1 - ecran.notre)
			marque = ecran.metres(e.position)
			marque_t = 0.0
			if ecran.en_placement():
				envoyer("placer", {"x": marque.x, "y": marque.y})
			elif cible >= 0:
				envoyer("attaque", {"cible": cible})
			else:
				envoyer("marche", {"x": marque.x, "y": marque.y})
			return true
	return false

# Touches propres à la bataille ; les autres (Espace, Échap, vitesses) restent à la scène.
func touche(e: InputEventKey) -> bool:
	if not commande():
		return false
	var n := 0
	if e.keycode >= KEY_1 and e.keycode <= KEY_9:
		n = e.keycode - KEY_0
	elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
		n = e.physical_keycode - KEY_0   # rangée des chiffres en AZERTY
	if n > 0:
		if e.ctrl_pressed or e.meta_pressed:
			if ecran.selection.is_empty():
				groupes.erase(n)
				dire(T.groupe_libre % n)
			else:
				groupes[n] = ecran.selection.duplicate()
				dire(T.groupe_pris % n)
			return true
		if groupes.has(n):
			choisir(groupes[n].filter(func(r): return ecran.regs.any(func(f): return f.reg == r and f.actifs > 0)), e.shift_pressed)
			return true
		return false   # 1, 2, 3 sans groupe : les vitesses de la scène
	match e.keycode:
		KEY_H: envoyer("herisson")
		KEY_C: envoyer("caracole")
		KEY_BACKSPACE: envoyer("halte")
		KEY_A: tous()
		KEY_G: envoyer("feu", {"mode": CYCLE_FEU[(CYCLE_FEU.find(ecran.feu_choisi()) + 1) % 3]})
		_: return false
	return true
