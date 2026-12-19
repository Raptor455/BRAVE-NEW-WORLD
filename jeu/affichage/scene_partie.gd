extends Node2D

# Scène de la nouvelle partie : la carte de 1607, le temps qui passe avec
# pause et cinq vitesses, la barre du haut et les pions des compagnies.
# Elle lit l'état et envoie des commandes ; elle n'écrit jamais l'état.
# godot --path jeu res://affichage/partie.tscn

const Carte = preload("res://terrain.gd")
const Pilote = preload("res://affichage/pilote.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Raccourcis = preload("res://affichage/raccourcis.gd")
const Pions = preload("res://affichage/pions.gd")
const Noms = preload("res://affichage/noms.gd")
const T = preload("res://affichage/textes.gd").T
const TD = preload("res://affichage/textes_depart.gd").T

const ZOOM_DEPART := 3.0
const EUROPE := Vector2(0, 0)     # Paris, centre des coordonnées de la carte
const ZOOM_EUROPE := 0.5
const PAS_ZOOM := 1.45

var pilote := Pilote.new()
var terrain := Carte.new()
var pions := Pions.new()
var noms := Noms.new()
var interface := Interface.new()
var _glisse := false
var _appui := Vector2.INF   # où le bouton gauche a été pressé (un clic, pas un glissé)
var _pions_lus := -1000
var _camp_vu := ""   # dernier camp du joueur (compagnie ou couronne) sur lequel la carte s'est centrée
var _partie_vue = null   # partie affichée : une nouvelle partie ou un chargement remet la scène à zéro
const ZOOM_COURONNE := 3.0   # cadrage de la V250 sur la capitale (« Campagne ×3,0 »)
var calque := CanvasLayer.new()
var ecran: Node = null     # écran ouvert (gouvernement, diplomatie…), un seul à la fois
var _batailles_vues := {}  # clés des batailles déjà annoncées
var calques: Array = []    # calques autonomes de res://affichage/calques, du dessous au dessus
const DOSSIER_CALQUES := "res://affichage/calques"

func _ready() -> void:
	add_child(terrain)
	if terrain.geo.disponibles:
		# Le voile d'exploration attend le domaine de la vision : carte entière visible.
		terrain.voile.visible = false
		terrain.geo.tout_reveler()
	else:
		var erreur := Label.new()
		erreur.text = T.carte_absente
		erreur.position = Vector2(175, 320)
		erreur.add_theme_font_size_override("font_size", 25)
		add_child(erreur)
	noms.terrain = terrain
	noms.pions = pions
	add_child(noms)
	pions.terrain = terrain
	add_child(pions)
	charger_calques(DOSSIER_CALQUES)
	add_child(calque)
	interface.mode = pilote.mode
	calque.add_child(interface)
	interface.action.connect(agir)
	# Au lancement, l'écran de départ choisit une puissance ou un capitaine ;
	# sans lui, l'écran Compagnie crée la compagnie (formulaire).
	var choix := ResourceLoader.exists(Interface.chemin_ecran("depart"))
	var formulaire := ResourceLoader.exists(Interface.chemin_ecran("gouvernement", "compagnie"))
	pilote.demarrer(not (choix or formulaire))
	_partie_vue = pilote.partie
	var c := Lecture.compagnie_du_joueur(pilote.partie.monde, pilote.joueur)
	var l := Lecture.lieu(str(c.get("lieu", "")))
	if not l.is_empty():
		terrain.situer(l.p, ZOOM_DEPART)
		interface.annoncer(T.compagnie_creee % [c.nom, l.nom])
	else:
		terrain.situer(EUROPE, ZOOM_EUROPE if choix else ZOOM_DEPART)
		if pilote.refus_recent() != "":
			interface.annoncer(T.refus % pilote.refus_recent())
		if choix:
			ouvrir_ecran("depart")
		elif formulaire:
			ouvrir_ecran("gouvernement")
	rafraichir()

func _process(dt: float) -> void:
	if pilote.partie != _partie_vue:
		_partie_changee()
	# Un écran de bataille ouvert sur une bataille en cours ralentit la campagne.
	pilote.ralenti = is_instance_valid(ecran) and ecran.has_method("en_cours") and ecran.en_cours()
	pilote.avancer(dt)
	_veiller_dispersion()
	_nouvelles_batailles(pilote.partie.monde, Lecture.camp_du_joueur(pilote.partie.monde, pilote.joueur, pilote.mode))
	terrain.avancer(dt)
	rafraichir()

func rafraichir() -> void:
	var monde = pilote.partie.monde
	var c := Lecture.compagnie_du_joueur(monde, pilote.joueur)
	var camp := Lecture.camp_du_joueur(monde, pilote.joueur, pilote.mode)
	interface.montrer({
		"compagnie": c,
		"tresor": Lecture.tresor(monde, camp),
		"nom_du_camp": Lecture.nom_du_camp(monde, camp),
		"date": Lecture.date(monde),
		"pause": pilote.horloge.en_pause,
		"vitesse": pilote.vitesse(),
		"secondes_par_jour": pilote.secondes_par_jour(),
		"mode": pilote.mode,
		"couronne": camp if pilote.mode == "couronne" else "",
		"score": _score(monde, camp),
		"alertes": _alertes(monde, camp),
	})
	# L'avis du bas passe à droite du volet d'un écran ouvert.
	interface.avis.position.x = 470.0 if is_instance_valid(ecran) else 20.0
	# Les pions se relisent quatre fois par seconde : la marche est lente à l'écran.
	# Les pions se relisent à chaque image (marche sans à-coup) ; la mer quatre fois par seconde.
	var t := Time.get_ticks_msec()
	var camp_change := camp != pions.camp
	pions.camp = camp
	pions.montrer(Lecture.pions(monde))
	if t >= _pions_lus + 250 or camp_change:
		_pions_lus = t
		pions.montrer_mer(Lecture.flottes(monde), Lecture.tempetes(monde))
	# Centrer la carte sur la compagnie du joueur quand elle apparaît, ou sur
	# la capitale de la couronne qu'il prend.
	if camp != _camp_vu:
		_camp_vu = camp
		if pilote.mode == "couronne":
			var cap := Lecture.lieu(str(Lecture.Donnees.lire("puissances").get("puissances", {}).get(camp, {}).get("capitale", "")))
			if not cap.is_empty():
				terrain.situer(cap.p, ZOOM_COURONNE)
				interface.annoncer(TD.debut_couronne % Lecture.nom_du_camp(monde, camp), 8.0)
		else:
			var l := Lecture.lieu(str(c.get("lieu", "")))
			if not l.is_empty():
				terrain.situer(l.p, ZOOM_DEPART)

# Score des buts de la couronne jouée (« Buts 3 · F3 » de la V250), -1 en capitaine.
func _score(monde, camp: String) -> int:
	if pilote.mode != "couronne":
		return -1
	var jour := floori(preload("res://simulation/temps.gd").jour(monde))
	if _score_lu[0] != jour or _score_lu[1] != camp:
		_score_lu = [jour, camp, int(preload("res://simulation/buts.gd").etat(monde, camp).get("score", -1))]
	return _score_lu[2]
var _score_lu := [-1, "", -1]

# Onglets du Gouvernement qui attendent le joueur (losange sur l'écu, « Décision · F8 »),
# relus une fois par jour de la partie (64 pas par jour : relire à chaque pas coûte).
var _alertes_lues := [-1, "", []]
func _alertes(monde, camp: String) -> Array:
	if pilote.mode != "couronne":
		return []
	var jour := floori(preload("res://simulation/temps.gd").jour(monde))
	if _alertes_lues[0] != jour or _alertes_lues[1] != camp:
		var a: Dictionary = preload("res://affichage/ecrans/lecture_gouvernement.gd").alertes(monde, camp)
		_alertes_lues = [jour, camp, a.keys().filter(func(k): return a[k])]
	return _alertes_lues[2]

# Compagnie dispersée (plus d'armée) : le temps s'arrête, comme dans la V250.
var _armee_compagnie := ""
func _veiller_dispersion() -> void:
	var c := Lecture.compagnie_du_joueur(pilote.partie.monde, pilote.joueur)
	var a := str(c.get("armee", ""))
	if _armee_compagnie != "" and a == "" and not c.is_empty():
		pilote.horloge.en_pause = true
		interface.annoncer(T.compagnie_dispersee, 8.0)
	_armee_compagnie = a

# Nouvelle partie (écran de départ) ou partie chargée : on oublie ce qui
# venait de l'ancienne (batailles annoncées, armée choisie, camp centré).
func _partie_changee() -> void:
	_partie_vue = pilote.partie
	_batailles_vues.clear()
	_camp_vu = ""
	_armee_compagnie = ""
	pions.choisir("")

func agir(nom: String) -> void:
	match nom:
		"pause": pilote.basculer_pause()
		"vitesse": pilote.vitesse_suivante()
		"plus": terrain.pointer(Carte.MILIEU, PAS_ZOOM)
		"moins": terrain.pointer(Carte.MILIEU, 1.0 / PAS_ZOOM)
		"europe": terrain.situer(EUROPE, ZOOM_EUROPE)
		"vues", "chercher": ouvrir_ecran(nom)
		_: _entree(nom)
	rafraichir()

# Entrée de la V250 (barre, rangées, touche) : un écran, un outil de carte ou
# une fonction de la scène ; celle qui n'existe pas encore dit qui l'apporte.
func _entree(nom: String) -> void:
	var e := Raccourcis.entree(nom)
	if not Raccourcis.disponible(nom, pilote.mode):
		interface.annoncer(Raccourcis.aide(nom, pilote.mode))
		return
	match e[2]:
		"ecran":
			ouvrir_ecran(e[3])
		"outil":
			for o in get_tree().get_nodes_in_group("outils_carte"):
				var avis: String = o.action(e[3])
				if avis != "":
					interface.annoncer(avis)
		"scene":
			match e[3]:
				"batailles": batailles()
				"compagnies": contrats()
				"missions": etat_major("missions")
				"aide":
					for c in calques:
						if c.name == "95_aide":
							c.basculer(not c.ouverte)

# Ouvre l'écran affichage/ecrans/<nom>.tscn, un seul à la fois ;
# un second clic sur le même bouton le referme. L'écran reçoit le pilote.
func ouvrir_ecran(nom: String) -> void:
	var chemin := Interface.chemin_ecran(nom, pilote.mode)
	var deja := is_instance_valid(ecran) and ecran.scene_file_path == chemin
	fermer_ecran()
	if deja or not ResourceLoader.exists(chemin):
		return
	ecran = load(chemin).instantiate()
	if "pilote" in ecran:
		ecran.pilote = pilote
	if ecran.has_signal("ferme"):
		ecran.ferme.connect(_ecran_ferme.bind(ecran))
	# Un écran peut en ouvrir un autre (le Menu ouvre Colonies, Nations…).
	if ecran.has_signal("ouvrir"):
		ecran.ouvrir.connect(ouvrir_ecran, CONNECT_DEFERRED)
	calque.add_child(ecran)

# B : la bataille en cours s'il y en a (B la referme), sinon le registre des
# batailles passées, comme le bouton « Batailles · B » de la V250.
func batailles() -> void:
	if not Lecture.batailles(pilote.partie.monde).is_empty() or (is_instance_valid(ecran) and ecran.has_method("en_cours")):
		ouvrir_bataille()
	else:
		ouvrir_ecran("batailles")

# C : en couronne l'écran Compagnies ; en capitaine l'écran Compagnie, rubrique Contrats (« Contrats · C » de la V250).
func contrats() -> void:
	if pilote.mode != "compagnie":   # Compagnies · C en couronne : les compagnies libres (T10)
		ouvrir_ecran("compagnies")
		return
	if not (is_instance_valid(ecran) and ecran.scene_file_path == Interface.chemin_ecran("gouvernement", pilote.mode)):
		ouvrir_ecran("gouvernement")
	if is_instance_valid(ecran) and ecran.has_method("choisir"):
		ecran.choisir("contrats")

# Maj+R : revenir au départ de la session, après confirmation (Menu).
func revenir_au_depart() -> void:
	if not (is_instance_valid(ecran) and ecran.has_method("demander_depart")):
		ouvrir_ecran("menu")
	if is_instance_valid(ecran) and ecran.has_method("demander_depart"):
		ecran.demander_depart()

# État-major (F10) ou missions (W) de l'armée choisie sur la carte (V250).
func etat_major(onglet: String) -> void:
	if not (is_instance_valid(ecran) and ecran.has_method("choisir") and "armee" in ecran):
		ouvrir_ecran("etat_major")
	if is_instance_valid(ecran) and ecran.has_method("choisir"):
		if pions.choisi != "":
			ecran.armee = pions.choisi
		ecran.choisir(onglet)

# Une bataille qui s'ouvre : celle du joueur s'affiche, les autres s'annoncent (B).
func _nouvelles_batailles(monde, camp: String) -> void:
	for e in Lecture.batailles(monde):
		if _batailles_vues.has(e.cle):
			continue
		_batailles_vues[e.cle] = true
		if camp != "" and camp in e.camps:
			ouvrir_bataille(e.cle)
			continue
		var noms := [Lecture.nom_du_camp(monde, e.camps[0]), Lecture.nom_du_camp(monde, e.camps[1])]
		interface.annoncer(T.bataille_ouverte % [e.lieu, noms[0], noms[1]] if e.lieu != ""
			else T.bataille_ouverte_sans_lieu % noms, 6.0)

# Ouvre l'écran de bataille sur la bataille « cle » (la dernière ouverte si vide) ;
# sans clé, un écran de bataille déjà ouvert se referme (B une seconde fois).
func ouvrir_bataille(cle := "") -> void:
	var toutes := Lecture.batailles(pilote.partie.monde)
	if cle == "" and is_instance_valid(ecran) and ecran.has_method("en_cours"):
		fermer_ecran()
		return
	if cle == "":
		if toutes.is_empty():
			return
		cle = toutes.back().cle
	fermer_ecran()
	ecran = load(Interface.chemin_ecran("bataille")).instantiate()
	ecran.pilote = pilote
	ecran.cle = cle
	ecran.ferme.connect(_ecran_ferme.bind(ecran))
	calque.add_child(ecran)

# Ferme l'écran ouvert, s'il y en a un.
func fermer_ecran() -> void:
	if is_instance_valid(ecran):
		ecran.queue_free()
	ecran = null

# L'écran s'est fermé lui-même (signal « ferme », puis queue_free de son côté).
func _ecran_ferme(qui: Node) -> void:
	if ecran == qui:
		ecran = null

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: agir("pause")
			KEY_1, KEY_2, KEY_3: pilote.choisir_vitesse(e.keycode - KEY_0)
			KEY_KP_1, KEY_KP_2, KEY_KP_3: pilote.choisir_vitesse(e.keycode - KEY_KP_0)
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL: agir("plus")
			KEY_MINUS, KEY_KP_SUBTRACT: agir("moins")
			KEY_A: agir("europe")
			KEY_F10: etat_major("regiments")
			KEY_M: agir("vues")
			KEY_F: if e.ctrl_pressed: agir("chercher")
			KEY_R when e.shift_pressed: revenir_au_depart()
			KEY_ESCAPE:
				if is_instance_valid(ecran):
					fermer_ecran()
				else:
					agir("menu")
			_:
				if Raccourcis.TOUCHES.has(e.keycode) and not e.ctrl_pressed:
					agir(Raccourcis.TOUCHES[e.keycode])
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Pas de 1,25 par cran, modulé par le pavé tactile (factor), comme l'ancien jeu.
		var crans: float = e.factor if e.factor > 0.0 else 1.0
		terrain.pointer(e.position, pow(1.25, crans if e.button_index == MOUSE_BUTTON_WHEEL_UP else -crans))
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE:
		_glisse = e.pressed     # le bouton central glisse la carte, sans jamais cliquer
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_glisse = e.pressed
		if e.pressed:
			_appui = e.position
		elif _appui.distance_to(e.position) < 6.0:
			cliquer(e.position, false)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		cliquer(e.position, true)
	elif e is InputEventMouseMotion and _glisse:
		terrain.centre -= e.relative / terrain.zoom
		terrain.ajuster()

# Seul point d'entrée des clics sur la carte. Clic gauche : choisir une armée
# ou une flotte du joueur (ou rien). Clic droit : l'envoyer là, une flotte vers
# le port proche ou le point en mer, une armée vers le lieu proche.
func cliquer(s: Vector2, droit: bool) -> void:
	# Les calques voient le clic d'abord, celui du dessus en premier ; vrai = clic pris.
	for i in range(calques.size() - 1, -1, -1):
		if calques[i].has_method("clic") and calques[i].clic(s, droit) == true:
			return
	var monde = pilote.partie.monde
	if not droit:
		var sous := pions.pion_sous(s, pions.camp) if pions.camp != "" else ""
		pions.choisir(sous)
		if sous != "":
			interface.annoncer(T.choisie % _nom_pion(sous))
		return
	var id := pions.choisi
	if id == "":
		# Une seule armée au joueur : le clic droit l'envoie sans la choisir d'abord.
		var miennes: Array = Lecture.armees_du_camp(monde, pions.camp) if pions.camp != "" else []
		if miennes.size() != 1:
			interface.annoncer(T.choisir_d_abord)
			return
		id = str(miennes[0].id)
		pions.choisir(id)
	var p := terrain.carte(s)
	var rayon := 40.0 / terrain.zoom
	var r := ""
	var vers := ""
	if not Lecture.Mer.flotte(monde, id).is_empty():
		var but := Lecture.but_en_mer(p, rayon)
		vers = Lecture.lieu(str(but.get("port", ""))).get("nom", T.en_mer)
		r = pilote.essayer("mer_naviguer", but.merged({"flotte": id}))
	else:
		var l := Lecture.lieu_proche(p, rayon)
		if l == "":
			interface.annoncer(T.aucun_lieu)
			return
		vers = Lecture.lieu(l).nom
		r = pilote.essayer("marcher", {"armee": id, "vers": l})
	interface.annoncer(T.refus % r if r != "" else T.ordre_donne % vers
		+ (T.espace_pour_lancer if pilote.horloge.en_pause else ""))

# Nom affiché d'une armée ou d'une flotte du joueur.
func _nom_pion(id: String) -> String:
	for z in pions.zones():
		if z.p.id == id:
			return str(z.p.get("nom", id))
	return id

# Charge les calques autonomes : chaque script .gd du dossier, dans l'ordre
# alphabétique (le dernier se dessine au-dessus), reçoit terrain, pilote et
# scene s'il déclare ces variables. Contrat : affichage/calques/LISEZMOI.md.
func charger_calques(dossier: String) -> void:
	var noms_fichiers := []
	for f in DirAccess.get_files_at(dossier):
		var n := f.trim_suffix(".remap")
		if n.ends_with(".gd") and not n in noms_fichiers:
			noms_fichiers.append(n)
	noms_fichiers.sort()
	for n in noms_fichiers:
		var script = load(dossier.path_join(n))
		if not script is GDScript or not script.can_instantiate():
			push_error("Calque illisible : %s" % n)
			continue
		var c = script.new()
		if not c is Node:
			push_error("Un calque doit être un nœud : %s" % n)
			continue
		c.name = n.get_basename()
		for cle in ["terrain", "pilote", "scene"]:
			if cle in c:
				c.set(cle, self if cle == "scene" else get(cle))
		add_child(c)
		calques.append(c)
