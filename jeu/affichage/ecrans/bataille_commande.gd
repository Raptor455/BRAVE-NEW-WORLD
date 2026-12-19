extends RefCounted

# Commandement de la bataille à l'écran, repris des entrées de l'ancien écran
# (jeu/bataille.gd : gerer, choisir, groupe_numero, posture, ordre) : sélection
# au clic ou au cadre (Maj ajoute), groupes Ctrl + 1 à 9, ordres au clic droit
# (marcher, ou attaquer le carré ennemi visé), touches H (hérisson), G (mode de
# feu), C (caracole), B (retrancher), Retour arrière (halte), A (tous), Alt + 1 à 3
# (vitesses). Les ordres partent par la commande « ordonner_bataille » ; rien
# n'écrit l'instance ici.

const T = preload("res://affichage/ecrans/textes_bataille.gd").T

# Boutons du volet : [ordre, mode ou forme, texte]. Trois par ligne. Les
# formations demandent deux régiments au moins, comme dans l'ancien écran.
const BOUTONS := [
	["formation", "ligne", "Ligne"], ["formation", "deux_lignes", "Deux rangs"], ["formation", "trois_lignes", "Trois rangs"],
	["formation", "croissant", "Croissant"], ["formation", "tenaille", "Tenaille"], ["formation", "coin", "Coin"],
	["formation", "damier", "Damier"], ["formation", "orbe", "Orbe"], ["formation", "colonne", "Colonne"],
	["tenue", "tenir", "Tenir"], ["tenue", "pousser", "Pousser"], ["tenue", "repli", "Repli"],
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
var front := false         # clic droit enfoncé : un front se trace s'il glisse
var front_debut := Vector2.ZERO
const GLISSE_MIN := 12.0   # pixels avant qu'un clic droit devienne un front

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

# Ordres spéciaux de la barre du bas (clés de l'ancien écran).
func manoeuvre(cle: String) -> void:
	match cle:
		"h": envoyer("herisson")
		"dig": envoyer("creuser")
		"carac": envoyer("caracole")
		_: envoyer("feu", {"mode": cle})

# Groupe n : Ctrl (ou « memoriser ») l'affecte ou le vide, sinon le rappelle
# (Maj ajoute) ; chaque cas a son avis, comme l'ancien écran (groupe_numero).
func groupe(n: int, memoriser: bool, ajouter: bool) -> void:
	if memoriser:
		if ecran.selection.is_empty():
			groupes.erase(n)
			dire(T.groupe_libre % n)
		else:
			groupes[n] = ecran.selection.duplicate()
			dire(T.groupe_rappel % [n, n])
	elif groupes.has(n):
		var dispo: Array = groupes[n].filter(func(r): return ecran.regs.any(func(f): return f.reg == r and f.actifs > 0))
		if dispo.is_empty():
			dire(T.groupe_indispo % [n, n])
		else:
			choisir(dispo, ajouter)
			ecran.panneau.montrer(dispo[0])
			dire((T.groupe_ajoute if ajouter else T.groupe_rappele) % n)
	else:
		dire(T.groupe_vide % [n, n])

func bouton(i: int) -> void:
	var b: Array = BOUTONS[i]
	match b[0]:
		"formation": envoyer("formation", {"forme": b[1]})
		# Recliquer la posture allumée rend le comportement habituel.
		"tenue": envoyer("tenue", {"mode": "" if ecran.tenue_choisie() == b[1] else b[1]})
		"feu": envoyer("feu", {"mode": b[1]})
		_: envoyer(b[0])

# Prendre ou rendre le commandement du camp du joueur.
func basculer_commandement() -> void:
	var prendre := not commande()
	envoyer("commandement", {"mode": "joueur" if prendre else "auto"})
	# Bataille pas encore lancée : la pause pour le placement, jusqu'à « Lancer ».
	if prendre and float(ecran.inst().b.temps) <= 0.0 and not ecran.pilote.horloge.en_pause:
		ecran.pilote.basculer_pause()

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
			front = true
			front_debut = e.position
			return true
		if e.button_index == MOUSE_BUTTON_RIGHT and front:
			front = false
			ordre_droit(front_debut, e.position)
			return true
	return false

# Clic droit relâché : glissé, il trace un front (sa longueur fait la largeur,
# la face est perpendiculaire, vers la gauche du tracé : de gauche à droite on
# fait face au nord) ; sinon marche, ou attaque du carré ennemi visé (au
# placement, une marche : on ne tire qu'après « Lancer »).
func ordre_droit(p0: Vector2, p1: Vector2) -> void:
	if p0.distance_to(p1) >= GLISSE_MIN:
		var a: Vector2 = ecran.metres(p0)
		var b: Vector2 = ecran.metres(p1)
		var d := b - a
		marque = (a + b) / 2.0
		marque_t = 0.0
		envoyer("marche", {"x": marque.x, "y": marque.y, "largeur": d.length(), "face": atan2(-d.x, d.y)})
		return
	var cible: int = -1 if ecran.placement() else ecran.carre_sous(p1, 1 - ecran.notre)
	marque = ecran.metres(p1)
	marque_t = 0.0
	if cible >= 0:
		envoyer("attaque", {"cible": cible})
	else:
		envoyer("marche", {"x": marque.x, "y": marque.y})

# Touches propres à la bataille ; les autres (Espace, Échap, vitesses) restent à la scène.
func touche(e: InputEventKey) -> bool:
	if not commande():
		return false
	var n := 0
	if e.keycode >= KEY_1 and e.keycode <= KEY_9:
		n = e.keycode - KEY_0
	elif e.keycode >= KEY_KP_1 and e.keycode <= KEY_KP_9:
		n = e.keycode - KEY_KP_0          # pavé numérique
	elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
		n = e.physical_keycode - KEY_0   # rangée des chiffres en AZERTY
	if n > 0:
		var affecter: bool = e.ctrl_pressed or e.meta_pressed
		# 1, 2, 3 : vitesses de bataille sans groupe, ou toujours avec Alt.
		if n <= 3 and not affecter and not e.shift_pressed and (e.alt_pressed or not groupes.has(n)):
			ecran.pilote.choisir_vitesse(n)
		elif not e.alt_pressed and (affecter or groupes.has(n) or not e.shift_pressed):
			groupe(n, affecter, e.shift_pressed)
		return true
	if e.ctrl_pressed or e.meta_pressed or e.alt_pressed:
		return false
	match e.keycode:
		KEY_H: envoyer("herisson")
		KEY_C: envoyer("caracole")
		KEY_B: envoyer("creuser")
		KEY_BACKSPACE: envoyer("halte")
		KEY_A: tous()
		KEY_G: envoyer("feu", {"mode": CYCLE_FEU[(CYCLE_FEU.find(ecran.feu_choisi()) + 1) % 3]})
		_: return false
	return true
