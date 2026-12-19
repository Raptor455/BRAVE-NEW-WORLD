extends "res://affichage/ecrans/fenetre.gd"

# Registre des combats (ouvert depuis le menu, comme registre_batailles.gd de la V250) :
# les batailles en cours, puis les rapports archivés au journal de la partie, du plus
# récent au plus ancien. Un clic ouvre un rapport ; ‹ Plus ancien et Plus récent ›,
# ou les flèches ← →, feuillettent ; Échap revient à la liste.

const Lecture = preload("res://affichage/lecture.gd")
const LB = preload("res://affichage/lecture_bataille.gd")
const Interface = preload("res://affichage/interface.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const TB_ = preload("res://affichage/ecrans/textes_bataille.gd")
const TR = TB_.T
const TA = preload("res://affichage/textes.gd").T

var rang := -1          # rapport ouvert (0 = le plus récent), -1 = la liste
var ouvert := ""        # clé du rapport ouvert : le rang suit les batailles qui s'ajoutent
var compte: Label

func construire() -> void:
	actes.add_child(bouton("ancien", TR.plus_ancien, TR.plus_ancien_aide, Vector2(150, 36), feuilleter.bind(1)))
	compte = texte(15, ENCRE)
	compte.custom_minimum_size = Vector2(90, 36)
	compte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actes.add_child(compte)
	actes.add_child(bouton("recent", TR.plus_recent, TR.plus_recent_aide, Vector2(150, 36), feuilleter.bind(-1)))
	_actes()

func rapports() -> Array:
	var j: Array = Lecture.Bataille.journal(monde()).duplicate()
	j.reverse()
	return j

func montrer_liste() -> void:
	if monde() == null:
		return
	titre.text = TR.registre
	var encours := Lecture.batailles(monde())
	if not encours.is_empty():
		intertitre(TR.registre_en_cours)
		for e in encours:
			ajouter(TR.registre_ligne_en_cours % [e.lieu, Lecture.nom_du_camp(monde(), e.camps[0]), Lecture.nom_du_camp(monde(), e.camps[1])])
	_actes()
	intertitre(TR.registre_archives)
	var r := rapports()
	if r.is_empty():
		ajouter([TR.registre_vide, "", null, ENCRE.darkened(0.3)])
	for i in r.size():
		ajouter([_resume(r[i]), TR.registre_ouvrir, ouvrir.bind(i)])

func _resume(e: Dictionary) -> String:
	var v := int(e.vainqueur)
	var qui: String = TR.registre_nulle if v < 0 else TR.registre_vainqueur % TB_.de(Lecture.nom_du_camp(monde(), str(e.camps[v])))
	return "%s · %s · %s" % [Temps.texte_date(float(e.jour)), _lieu(e), qui]

func _lieu(e: Dictionary) -> String:
	var l := str(e.get("lieu", ""))
	return str(Carte.lieu(l).get("nom", l)) if l != "" else TR.registre_sans_lieu

func ouvrir(i: int) -> void:
	var r := rapports()
	if i < 0 or i >= r.size():
		return
	rang = i
	ouvert = Lecture.cle_bataille(r[i])
	var e: Dictionary = r[i]
	var l := str(e.get("lieu", ""))
	var t: String = TR.conseil_titre % TB_.de(_lieu(e)) if l != "" else TR.bataille_rase
	var lignes := [[t, "", null, OR, 22], Temps.texte_date(float(e.jour))]
	var v := int(e.vainqueur)
	lignes.append([TR.registre_nulle if v < 0 else TR.registre_vainqueur % TB_.de(Lecture.nom_du_camp(monde(), str(e.camps[v]))), "", null, OR])
	match str(e.get("issue", "")):
		"auto": lignes.append(TR.auto)
		"retraite": lignes.append(TR.suite_retraite)
		_: lignes.append(TR.rapport_duree % (TA.bataille_duree % [int(e.duree) / 60, int(e.duree) % 60]))
	for c in 2:
		var nom := Lecture.nom_du_camp(monde(), str(e.camps[c]))
		var noms: Array = e.get("noms", [[], []])[c]
		lignes.append([nom + ("" if noms.is_empty() else " · " + ", ".join(noms)), "", null, OR, 20])
		var eng := float(e.engages[c])
		lignes.append("%s : %s   ·   %s : %s" % [TR.engages, Interface.nombre(eng), TR.pertes, Interface.nombre(minf(float(e.pertes[c]), eng))])
		if e.has("retour"):
			lignes.append("%s : %s" % [TR.retour, TR.retour_part % [Interface.nombre(float(e.retour[c])),
				roundi(100.0 * float(e.retour[c]) / maxf(eng, 1.0))]])
	var s := LB.consequences(monde(), e)
	if s != "":
		lignes.append([s, "", null, OR])
	ouvrir_detail(lignes)
	_actes()

func fermer_detail() -> void:
	rang = -1
	ouvert = ""
	super.fermer_detail()
	_actes()

func feuilleter(pas: int) -> void:
	var n := rapports().size()
	if n == 0:
		return
	if rang < 0:
		return
	var r := rapports()
	var ici := r.map(func(x): return Lecture.cle_bataille(x)).find(ouvert)
	ouvrir(clampi((rang if ici < 0 else ici) + pas, 0, n - 1))

func _actes() -> void:
	if compte == null:
		return
	var n := rapports().size() if monde() != null else 0
	actes.visible = rang >= 0
	compte.text = "%d / %d" % [rang + 1, n]
	boutons.ancien.disabled = rang >= n - 1
	boutons.recent.disabled = rang <= 0

func _input(e: InputEvent) -> void:
	if rang >= 0 and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		feuilleter(1 if e.keycode == KEY_LEFT else -1)
		get_viewport().set_input_as_handled()
		return
	super._input(e)
