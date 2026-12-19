extends Node2D

# Calque de la sélection et des ordres. Clic gauche sur une armée ou une flotte
# du joueur : elle est choisie (anneau, panneau du bas). Clic droit sur la carte :
# le trajet se trace avec ses étapes « J+n » et le bandeau « Ordre de marche »
# attend Entrée (confirmer) ou Échap (annuler). Q : marche forcée, H : halte,
# F : suivre, I : état de l'armée. Le calque lit l'état et n'agit que par pilote.essayer.
# Contrat des calques : la scène donne terrain, pilote, scene et propose les clics à clic().

const Lecture = preload("res://affichage/lecture.gd")
const Ordres = preload("res://affichage/lecture_ordres.gd")
const Panneau = preload("res://affichage/panneau_armees.gd")
const T = preload("res://affichage/textes_ordres.gd").T
const Geo = preload("res://geographie.gd")

const OR := Color("e9c184")
const MENTHE := Color("a5f6db")
const NUIT := Color("09171f")
const AMBRE := Color("f0a95b")
const GRAND_LARGE := 0.45     # cadrage « Grand large » : l'océan autour de la flotte
const RAYON_CLIC := 90.0      # en pixels : un clic droit près d'un port y mène la flotte
const RAYON_VILLE := 18.0     # en pixels : un clic droit sur une ville la vise, ailleurs c'est le point libre

var terrain
var pilote
var scene
var panneau := Panneau.new()
var projet := {}
var suivre := false
var avertissement := false   # trajet hors de ses terres : Entrée une seconde fois confirme le risque
var _centre_suivi := Vector2.INF
var _forcee_voulue := false
var _survol := ""
var _vu := []
var _liste: Array = []      # armées et flottes du joueur, relues à chaque pas de la partie
var _tick := -1             # pas de la partie et version des pions lus en dernier
var _souris := Vector2.INF

func _ready() -> void:
	panneau.choisir.connect(choisir_dans_liste)
	panneau.action.connect(agir)
	if scene != null and "calque" in scene:
		scene.calque.add_child(panneau)
		scene.calque.move_child(panneau, 0)   # sous la barre et les écrans
	else:
		add_child(panneau)

# Le panneau vit dans la couche d'interface : il part avec le calque.
func _exit_tree() -> void:
	if is_instance_valid(panneau):
		panneau.queue_free()

func _monde():
	return pilote.partie.monde

func _camp() -> String:
	return Lecture.camp_du_joueur(_monde(), pilote.joueur, pilote.mode)

func choisi() -> String:
	return str(scene.pions.choisi) if scene != null else ""

# Une ligne de la liste, comme l'ancien jeu (campagne.gd, selection) : le premier clic
# choisit et centre la carte (zoom 3 au moins), le second recentre et ouvre l'État-major.
func choisir_dans_liste(id: String) -> void:
	choisir(id)
	var p := Ordres.position(_monde(), id)
	if p != Vector2.INF:
		terrain.situer(p, maxf(3.0, terrain.zoom))

# Choisit une armée ou une flotte ; choisir une seconde fois une armée ouvre son
# État-major (campagne.gd:706-708, « major160 »), une flotte centre la carte sur elle.
func choisir(id: String) -> void:
	if id != "" and id == choisi():
		if not Ordres.est_flotte(_monde(), id):
			if scene.has_method("etat_major"):
				scene.etat_major("regiments")
			else:
				ouvrir_fiche(id)
			return
		situer(id)
		return
	projet = {}
	suivre = false
	scene.pions.choisir(id)

# Clic proposé par la scène. Vrai : le calque l'a pris.
func clic(position: Vector2, droit: bool) -> bool:
	if not droit:
		var sous: String = _pion_sous(position, _camp()) if _camp() != "" else ""
		if sous != "":
			choisir(sous)
			return true
		if projet.is_empty():
			return false
		agir("annuler")
		return true
	var id := choisi()
	if id == "":
		# Une seule armée ou flotte au joueur : le clic droit la prend sans la choisir d'abord.
		# Plusieurs : on demande de choisir, sans laisser la scène donner un ordre direct.
		var miennes := Ordres.liste(_monde(), _camp())
		if miennes.is_empty():
			return false
		if miennes.size() > 1:
			_dire(T.choisir_d_abord)
			return true
		id = str(miennes[0].id)
		scene.pions.choisir(id)
	_forcee_voulue = Ordres.forcee(_monde(), id)
	# Un écran ouvert (fiche de lieu, compagnie…) cacherait le bandeau et Entrée : on le ferme.
	if is_instance_valid(scene.ecran):
		scene.fermer_ecran()
	proposer(id, _vise(position))
	return true

# Point visé par un clic droit : un lieu dessiné par le calque des villes (bourg, hameau,
# col, ville, ou sa plaque de nom) est visé en son centre, nommé (campagne.gd:719-723) ;
# sinon le point de la carte sous le clic.
func _vise(position: Vector2) -> Vector2:
	if scene != null and scene.get("calques") != null:
		for c in scene.calques:
			if c != self and c.get("poses") != null and c.has_method("lieu_sous"):
				var l: Dictionary = Lecture.lieu(c.lieu_sous(position))
				if not l.is_empty():
					return l.p
	return terrain.carte(position)

# Prépare le trajet vers un point de la carte, sans rien ordonner encore ; le temps
# s'arrête pendant qu'on le prépare (campagne.gd:323). « via » : ville étape.
# « relire » : même cible et même allure (pas de la partie) : la variante déjà trouvée est gardée.
func proposer(id: String, p: Vector2, via := "", relire := false) -> void:
	# Un point libre dans l'inconnu se refuse, comme l'ancien jeu (itineraires.cjs:157-158) :
	# le voile d'exploration (geo.revele) tient la carte de départ et les reconnaissances.
	var geo = terrain.get("geo")
	if not Ordres.est_flotte(_monde(), id) and geo != null and geo.disponibles and not geo.revele(Geo.km(p)) \
			and Lecture.lieu_proche(p, RAYON_VILLE / terrain.zoom) == "":
		_dire(T.refus % T.hors_zone_connue)
		projet = {}
		return
	if projet.is_empty() and not pilote.horloge.en_pause:
		pilote.basculer_pause()
	if not relire:
		avertissement = false
	var avant := projet
	projet = Ordres.projet(_monde(), pilote.joueur, id, p, RAYON_CLIC / terrain.zoom, _forcee_voulue,
		RAYON_VILLE / terrain.zoom, via, not relire)
	if relire and avant.has("comparaison") and not projet.has("refus") and not projet.has("comparaison"):
		projet.comparaison = avant.comparaison
	if projet.has("refus"):
		_dire(T.refus % projet.refus)
		projet = {}
	else:
		projet.cible = p

# Ville de « Préparer la marche vers… » pour une armée à l'arrêt (V250 : Paris) :
# la capitale du camp, ou celle du pays du contrat d'une compagnie ; rien si
# l'armée y est déjà ou marche.
func vers_capitale(id: String) -> String:
	var monde = _monde()
	if id == "" or Ordres.est_flotte(monde, id) or Lecture.Marche.en_marche(monde, id):
		return ""
	var pays := _camp()
	var fiche: Dictionary = Lecture.Compagnie.fiche(monde, pays)
	if not fiche.is_empty():
		pays = str(fiche.get("contrat", {}).get("pays", ""))
	var cap := str(Lecture.Donnees.lire("puissances").get("puissances", {}).get(pays, {}).get("capitale", ""))
	if cap == "" or Lecture.lieu(cap).is_empty() or Lecture.Troupes.ou_est(monde, id) == cap:
		return ""
	return cap

# Port où la flotte choisie mouille, s'il a un chantier où le joueur peut armer ("" sinon).
func chantier_ici(id: String) -> String:
	if id == "" or not Ordres.est_flotte(_monde(), id):
		return ""
	var port := str(Lecture.Mer.flotte(_monde(), id).get("port", ""))
	if port == "" or Lecture.Mer.refus_acheter(_monde(), pilote.joueur, {"port": port, "navires": {"flute": 1}}) != "":
		return ""
	return port

func situer(id: String) -> void:
	var p := Ordres.position(_monde(), id)
	if p != Vector2.INF:
		terrain.situer(p, terrain.zoom)

# Fiche de l'armée dans l'écran Armées (second clic sur l'armée choisie).
func ouvrir_fiche(id: String) -> void:
	var e = scene.ecran if is_instance_valid(scene.ecran) else null
	if e == null or not e.has_method("ouvrir_armee"):
		scene.ouvrir_ecran("armees")
		e = scene.ecran if is_instance_valid(scene.ecran) else null
	if e == null or not e.has_method("ouvrir_armee"):
		return
	if not e.situer.is_connected(situer):
		e.situer.connect(situer)
	e.ouvrir_armee(id)

# Revue des troupes plein écran (touche I, revue.gd et campagne.gd:449-456).
func ouvrir_revue(id: String) -> void:
	if id == "":
		return
	if is_instance_valid(scene.ecran) and "armee" in scene.ecran and scene.ecran.has_method("relire"):
		scene.fermer_ecran()
	scene.ouvrir_ecran("revue")
	if is_instance_valid(scene.ecran) and scene.ecran.has_method("relire"):
		scene.ecran.armee = id
		scene.ecran.relire()

func agir(nom: String) -> void:
	if nom == "atelier":
		scene.ouvrir_ecran("atelier")
		return
	var id := choisi()
	if id == "":
		return
	var flotte := Ordres.est_flotte(_monde(), id)
	match nom:
		"annuler":
			projet = {}
		"revue":
			if not flotte:
				ouvrir_revue(id)
		"variante":
			if projet.has("comparaison"):
				proposer(id, projet.cible, str(projet.comparaison.via))
		"confirmer":
			if projet.is_empty():
				return
			if projet.get("etranger", false) and not avertissement:
				avertissement = true
				return
			var r: String = pilote.essayer(projet.ordre, projet.donnees)
			if r == "" and not flotte and projet.forcee != Ordres.forcee(_monde(), id):
				r = pilote.essayer("marche_forcee", {"armee": id, "oui": projet.forcee})
			_dire(T.refus % r if r != "" else T.en_route % [projet.nom, projet.arrivee]
				+ (T.espace_pour_lancer if pilote.horloge.en_pause else ""))
			projet = {}
		"forcee":
			if flotte:
				return
			if projet.is_empty():
				var r: String = pilote.essayer("marche_forcee", {"armee": id, "oui": not Ordres.forcee(_monde(), id)})
				if r != "":
					_dire(T.refus % r)
			else:
				_forcee_voulue = not _forcee_voulue
				proposer(id, projet.cible, str(projet.get("via", "")))
		"halte":
			if flotte:
				var rf: String = pilote.essayer("mer_halte", {"flotte": id})
				_dire(T.refus % rf if rf != "" else T.halte_faite % _nom(id))
				return
			var r: String = pilote.essayer("halte", {"armee": id})
			_dire(T.refus % r if r != "" else T.halte_faite % _nom(id))
		"suivre":
			suivre = not suivre
		"capitale":
			var cap := vers_capitale(id)
			if cap != "":
				proposer(id, Lecture.lieu(cap).p)
		"escadres":
			scene.ouvrir_ecran("armees")
			if is_instance_valid(scene.ecran) and scene.ecran.has_method("ouvrir_flotte"):
				scene.ecran.ouvrir_flotte(id)
		"grand_large":
			var pf := Ordres.position(_monde(), id)
			if pf != Vector2.INF:
				terrain.situer(pf, GRAND_LARGE)
				_dire(T.grand_large_avis)
		"chantier":
			# Chantier du port : « Armer des navires » de l'écran Armées (marine.gd:440).
			scene.ouvrir_ecran("armees")
			var port := chantier_ici(id)
			if port != "" and is_instance_valid(scene.ecran) and scene.ecran.has_method("ouvrir_chantier"):
				scene.ecran.ouvrir_chantier([port])
		"pause":
			scene.agir("pause")
			_centre_suivi = Vector2.INF
			if suivre and terrain.zoom < 3.0:
				terrain.situer(terrain.centre, 3.0)

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo) or e.ctrl_pressed or choisi() == "" \
			or (scene != null and is_instance_valid(scene.ecran)):
		return
	var nom := ""
	match e.keycode:
		KEY_ENTER, KEY_KP_ENTER: nom = "confirmer" if not projet.is_empty() else ""
		KEY_ESCAPE: nom = "annuler" if not projet.is_empty() else ("suivre" if suivre else "")
		KEY_TAB: nom = "variante" if projet.has("comparaison") else ""
		KEY_Q: nom = "forcee"
		KEY_H: nom = "halte"
		KEY_F: nom = "suivre"
		KEY_I:
			if choisi() != "" and not Ordres.est_flotte(_monde(), choisi()):
				ouvrir_revue(choisi())
				get_viewport().set_input_as_handled()
				return
	if nom != "":
		agir(nom)
		get_viewport().set_input_as_handled()

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris = e.position
		# Glisser la carte arrête le suivi, comme la molette.
		if suivre and e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE) and e.relative.length() > 2.0:
			suivre = false
	elif suivre and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		suivre = false

func _process(_dt: float) -> void:
	if terrain == null or pilote == null or scene == null:
		return
	var monde = _monde()
	var id := choisi()
	# Liste et projet ne changent qu'avec la partie : on les relit à chaque pas, pas à chaque image.
	# Une flotte armée ou une armée levée en pause ne fait pas avancer le pas : la liste des pions le dit.
	var cle: int = monde.tick * 100000 + int(scene.pions.revision)
	if cle != _tick:
		_tick = cle
		_liste = Ordres.liste(monde, _camp())
		if not projet.is_empty() and id != "":
			proposer(id, projet.cible, str(projet.get("via", "")), true)
	var liste := _liste
	if id != "" and not liste.any(func(a): return a.id == id):
		scene.pions.choisir("")
		projet = {}
		id = ""
	# Suivre la position dessinée ; un glissement ou la molette (la carte a bougé
	# sans nous) rendent la main (campagne.gd:293-298).
	if suivre and id != "":
		if _centre_suivi != Vector2.INF and terrain.centre.distance_to(_centre_suivi) > 0.01:
			suivre = false
		else:
			var p := _position_dessinee(id)
			# Suivre garde le zoom libre (campagne.gd, centrer_suivi) : on recentre sans viser de zoom.
			if p != Vector2.INF and p.distance_to(terrain.centre) > 0.01:
				terrain.centre = p
				terrain.ajuster()
			_centre_suivi = terrain.centre
	var vue := [terrain.centre, terrain.zoom, _souris, _tick]
	if vue != _vu.slice(0, 4):
		_survol = _pion_sous(_souris, _camp()) if _camp() != "" and _souris != Vector2.INF else ""
	panneau.visible = not is_instance_valid(scene.ecran)
	panneau.montrer(liste, id, projet, {"suivre": suivre, "avertissement": avertissement, "forcee": id != "" and Ordres.forcee(monde, id),
		"pause": pilote.horloge.en_pause, "chantier": chantier_ici(id), "capitale": Lecture.lieu(vers_capitale(id)).get("nom", "") if id != "" else "",
		"titre": T.armees if pilote.mode == "compagnie" else T.armees_couronne, "atelier": pilote.mode != "compagnie"})
	var vu := vue + [id, _survol, projet]
	if vu != _vu:
		_vu = vu
		queue_redraw()

func _draw() -> void:
	if terrain == null or pilote == null or scene == null:
		return
	var monde = _monde()
	var id := choisi()
	if _survol != "" and _survol != id and not _figurines():
		draw_arc(terrain.ecran(Ordres.position(monde, _survol)), 16, 0.7, TAU - 0.7, 32, Color(1, 0.94, 0.8, 0.8), 2.0, true)
	# Routes en cours de toutes ses armées, en pointillé doré (etat_major.gd:227-231).
	for a in _liste:
		if a.genre == "armee" and (a.id != id or projet.is_empty()):
			_tracer(Ordres.route(monde, a.id), OR if a.id == id else Color(OR, 0.6))
	if id == "":
		return
	# Un calque d'armées dessinées (figurines) montre lui-même l'armée choisie.
	if not _figurines():
		var ici: Vector2 = terrain.ecran(Ordres.position(monde, id))
		draw_arc(ici, 17, 0.7, TAU - 0.7, 40, NUIT, 5.0, true)
		draw_arc(ici, 17, 0.7, TAU - 0.7, 40, OR, 2.5, true)
	if projet.is_empty():
		return
	if projet.has("comparaison"):
		_tracer(projet.comparaison.points, AMBRE)
	_tracer(projet.points, MENTHE)
	var police := ThemeDB.fallback_font
	var derniere := Vector2.INF
	var but: Vector2 = terrain.ecran(projet.points.back())
	for i in projet.jalons.size():
		var s: Vector2 = terrain.ecran(projet.jalons[i])
		if s.distance_to(derniere) < 13.0 or s.distance_to(but) < 22.0:
			continue
		derniere = s
		draw_circle(s, 4.0, NUIT)
		draw_circle(s, 2.4, MENTHE)
		if (i + 1) % 5 == 0 and terrain.zoom >= 2.0:
			_plaque(police, s + Vector2(0, 19), T.jalon % (i + 1))
	_plaque(police, but + Vector2(0, 30), T.jalon % ceili(projet.jours))

# Trait pointillé du trajet et cible à l'arrivée.
func _tracer(points: Array, fil: Color) -> void:
	if points.size() < 2:
		return
	var p: Vector2 = terrain.ecran(points[0])
	for i in range(1, points.size()):
		var q: Vector2 = terrain.ecran(points[i])
		if Rect2(-50, -50, 1700, 1000).intersects(Rect2(p, q - p).abs().grow(2)):
			draw_line(p, q, Color("091b25c0"), 6.0, true)
			draw_dashed_line(p, q, fil, 3.0, 8.0, true, true)
		p = q
	draw_arc(p, 12, 0, TAU, 32, fil, 2.0, true)
	draw_arc(p, 16, 0, TAU, 32, Color(fil, 0.52), 1.0, true)

func _plaque(police: Font, c: Vector2, texte: String) -> void:
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var r := Rect2(c - Vector2(l / 2.0 + 6, 11), Vector2(l + 12, 22))
	draw_rect(r, NUIT)
	draw_rect(r, MENTHE, false, 1.0)
	draw_string(police, Vector2(r.position.x + 6, c.y + 4), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MENTHE)

# Où le calque des armées dessine la colonne (elle glisse entre deux pas), sinon la simulation.
func _position_dessinee(id: String) -> Vector2:
	var c = _calque_armees()
	if c != null and "vus" in c and c.vus.has(id):
		return c.vus[id].p
	return Ordres.position(_monde(), id)

func _nom(id: String) -> String:
	for a in _liste:
		if a.id == id:
			return a.nom
	return id

func _dire(texte: String) -> void:
	if scene != null and "interface" in scene:
		scene.interface.annoncer(texte)

# Armée ou flotte du joueur sous le point : le calque qui dessine les armées
# (figurines, plus grandes que les carrés) le dit, sinon les pions de la scène.
func _pion_sous(s: Vector2, camp: String) -> String:
	var c = _calque_armees()
	return c.pion_sous(s, camp) if c != null else scene.pions.pion_sous(s, camp)

func _calque_armees():
	for c in scene.get("calques") if scene.get("calques") != null else []:
		if c != self and c.has_method("pion_sous"):
			return c
	return null

func _figurines() -> bool:
	return _calque_armees() != null
