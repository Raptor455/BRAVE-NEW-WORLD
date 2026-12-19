extends "res://affichage/ecrans/depart.gd"

# Journal de Champlain (F6) : la partie guidée Québec 1608, comme le mode « suivi »
# de l'écran de départ de la V250 (depart.gd) : les cinq étapes, le schéma du
# fleuve, le conseil de l'étape, compagnons, habitants, grains et convoi, puis les
# décisions. Chaque décision passe par sa commande (lecture_quebec.gd) ; celles
# qui coûtent ou engagent se confirment d'abord.

const LQ = preload("res://affichage/lecture_quebec.gd")
const Temps = preload("res://simulation/temps.gd")
const Economie = preload("res://simulation/economie.gd")
const Carte = preload("res://simulation/carte.gd")
const SANS_CONFIRMATION := ["choisir", "marcher", "rentrer"]
const ZOOM_QUEBEC := 6.0

var guide := {}
var choix := ""          # id de la décision à confirmer
var _attente := 0.0
var depart := false      # ouvert juste après « Commencer à Québec » : centrer sur Québec

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if pilote != null and pilote.has_meta("quebec_depart"):
		depart = true
		pilote.remove_meta("quebec_depart")
	relire()
	if not depart:
		return
	# Au départ seulement : après la scène, qui centre d'abord sur Paris la couronne prise.
	for i in 2:
		await get_tree().process_frame
	var s = _scene()
	if s != null and not guide.is_empty():
		var q := Carte.lieu("quebec")
		s.terrain.situer(Lecture.vers_carte(float(q.lon), float(q.lat)), ZOOM_QUEBEC)

# La scène de partie : le premier parent qui porte le terrain (l'écran est posé sur son calque).
func _scene():
	var s = get_parent()
	while s != null and not ("terrain" in s and "pions" in s):
		s = s.get_parent()
	return s

func relire() -> void:
	guide = LQ.situation(pilote.partie.monde, pilote.joueur) if pilote != null else {}
	if choix != "" and action(choix).is_empty():
		choix = ""
	if message != "" and guide.get("etape", -1) != _etape_message:
		message = ""
	_etape_message = guide.get("etape", -1)
	queue_redraw()

var _etape_message := -1

# La décision d'id donné parmi celles proposées maintenant, {} si elle a disparu.
func action(id: String) -> Dictionary:
	for a in guide.get("actions", []):
		if a.id == id:
			return a
	return {}

func _process(dt: float) -> void:
	_attente -= dt
	if _attente <= 0.0:
		_attente = 0.5
		relire()

func agir(cle: String) -> void:
	if cle == "":
		return
	if cle == "retour":
		if choix != "":
			choix = ""
			queue_redraw()
		else:
			fermer()
		return
	if cle == "temps":
		pilote.horloge.en_pause = false
		fermer()
		return
	if cle.begins_with("guide:"):
		var a: Dictionary = guide.actions[cle.get_slice(":", 1).to_int()]
		if a.id in SANS_CONFIRMATION:
			executer(a)
		else:
			choix = a.id
			queue_redraw()
	elif cle == "valider" and choix != "":
		var a := action(choix)
		choix = ""
		if not a.is_empty():
			executer(a)

func executer(a: Dictionary) -> void:
	message = pilote.essayer(a.type, a.donnees)
	if message == "":
		var s = _scene()
		if a.id == "choisir" and s != null and "pions" in s:
			s.pions.choisir(str(guide.chef))
		if a.id in ["marcher", "rentrer"]:
			pilote.horloge.en_pause = false
			fermer()
			return
	relire()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	if e.keycode in [KEY_ESCAPE, KEY_F6]:
		agir("retour")
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		agir("valider" if choix != "" else "guide:0" if not guide.get("actions", []).is_empty() else "")

func _draw() -> void:
	zones.clear()
	draw_rect(Rect2(0, 0, 1600, 900), Color("04121dd3"))
	boite(Rect2(109, 70, 1382, 760), NUIT, BORD, 12)
	boite(Rect2(115, 76, 1370, 748), BLEU, FILET, 8)
	draw_texture_rect(H.boussole(), Rect2(150, 110, 75, 75), false)
	mot(245, 135, T.bandeau, 379, 15, OR, "gras")
	mot(244, 174, TQ.journal, 392, 32, TEXTE, "titre")
	filet(151, 199, 1296)
	if guide.is_empty():
		centre(800, 450, TQ.absent, 1000, 21, PALE, "texte")
		bouton(Rect2(151, 742, 233, 50), "retour", TQ.carte, false, 17)
		return
	var m = pilote.partie.monde
	mot(885, 145, TQ.bandeau, 553, 15, OR, "gras", HORIZONTAL_ALIGNMENT_RIGHT)
	mot(836, 175, TQ.date_or % [Temps.texte_date(guide.jour), int(Economie.caisse(m, "fra"))], 602, 22, TEXTE, "titre", HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(626, 221), Vector2(626, 686), FILET)
	var etape: int = guide.etape
	etapes_quebec(etape)
	fleuve(etape)
	var titre_etape: String = TQ.printemps if guide.fin else TQ.innus if guide.partage == 1 else TQ.etapes[mini(etape, 4)]
	mot(658, 468, titre_etape, 760, 27, TEXTE, "titre")
	if guide.fin and not guide.bilan.is_empty():
		var y := 505
		for l in guide.bilan:
			paragraphe(660, y, "·  " + str(l), 775, 16)
			y += 24
	else:
		paragraphe(660, 505, guide.conseil, 775, 18)
	filet(659, 575 if not guide.fin else 600, 785)
	if not guide.fin:
		var convoi: String = TQ.livre if guide.livre else TQ.en_route if guide.convoi else TQ.a_quai
		var valeurs := [str(guide.compagnons), str(guide.habitants), str(guide.grains), convoi]
		for i in 4:
			mot(662 + i * 196, 612, TQ.rubriques[i], 183, 16, PALE, "gras")
			mot(662 + i * 196, 651, valeurs[i], 183, 26, SAUMON if i == 2 and guide.famine else OR, "titre")
		mot(662, 687, guide.nom + (TQ.glaces if guide.glaces else ""), 770, 16, PALE)
	filet(151, 710, 1296)
	if choix != "":
		confirmation_guide()
	else:
		decisions()

func decisions() -> void:
	bouton(Rect2(151, 742, 233, 50), "retour", TQ.carte, false, 17)
	var actions: Array = guide.actions
	var statut: String = message if message != "" else guide.attente
	if statut != "":
		mot(404, 773, statut, 400, 16, SAUMON if message != "" else PALE, "gras")
	elif actions.is_empty():
		mot(404, 773, TQ.rouvrir, 390, 16, PALE)
	if guide.attente != "" and not guide.fin:
		bouton(Rect2(823 if not actions.is_empty() else 1130, 742, 277 if not actions.is_empty() else 315, 50),
			"temps", TQ.reprendre, actions.is_empty())
	for i in actions.size():
		var a: Dictionary = actions[i]
		var libelle: String = TQ.cout % [a.nom, a.cout] if a.cout else a.nom
		bouton(Rect2(1114 - 345 * (actions.size() - i - 1), 742, 331, 50), "guide:" + str(i), libelle, i == 0, 16)

func confirmation_guide() -> void:
	var a := action(choix)
	var or_ := int(Economie.caisse(pilote.partie.monde, "fra"))
	var detail: String = TQ.tresor % [or_, or_ - int(a.cout)] if a.cout and a.id != "offrir" \
		else TQ.detail_offrir % guide.conseil_or if a.id == "offrir" else TQ.detail_don % guide.part if a.id == "don" else TQ.confirmer
	mot(154, 756, TQ.question % a.nom, 745, 21, OR, "titre")
	mot(154, 785, detail, 763, 16, PALE)
	bouton(Rect2(950, 742, 179, 50), "retour", TQ.annuler, false, 16)
	bouton(Rect2(1144, 742, 301, 50), "valider", TQ.valider, true, 18)
