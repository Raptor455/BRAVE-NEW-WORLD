extends "res://tests/cas.gd"

# Restes des colonies (chantier T12 de la parité V250) : bourg devenu ville sur la carte
# (MC-74), forts lus par la marche et la bataille (MC-82), éclaireurs de l'ordinateur
# (MC-84), comptoirs ouverts par l'ordinateur (MC-62).

const Partie = preload("res://simulation/partie.gd")
const Sauvegarde = preload("res://simulation/sauvegarde.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Economie = preload("res://simulation/economie.gd")
const Colonisation = preload("res://simulation/colonisation.gd")
const ColonisationIA = preload("res://simulation/colonisation_ia.gd")
const Commerce = preload("res://simulation/commerce.gd")
const Carte = preload("res://simulation/carte.gd")
const Bataille = preload("res://simulation/bataille.gd")
const Temps = preload("res://simulation/temps.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")
const Buts = preload("res://simulation/buts.gd")
const LectureAff = preload("res://affichage/lecture.gd")

func _village(p, camp := "hol") -> String:
	var a := Troupes.creer_armee(p.monde, camp, "Colons", "fortorange", {"colons": 1})
	p.pas()
	Colonisation.fonder_colons(p.monde, a)
	return Colonisation.etablissements(p.monde).keys()[0]

func test_bourg_devient_ville() -> void:
	var p := Partie.new(3)
	var id := _village(p)
	var v := Colonisation.etablissement(p.monde, id)
	v.pop = 2100.0
	Colonisation._palier(p.monde, v)
	egal(v.palier, "ville", "Palier :")
	egal(str(v.get("lieu", "")), "co_" + id, "Nouveau lieu :")
	var l := Carte.lieu("co_" + id)
	egal([l.get("nom"), l.get("maitre"), l.get("origine"), l.get("taille")], [v.nom, "hol", "lieux", 1], "Fiche du lieu :")
	egal(Carte.proprietaire(p.monde, "co_" + id), "hol", "Maître :")
	egal(Troupes.maitre(p.monde, "co_" + id), "hol", "Maître pour les troupes :")
	var voisins := Carte.voisins("co_" + id)
	verifier(voisins.size() >= 1 and voisins.size() <= 3, "Pistes : %s" % str(voisins))
	verifier(not Carte.chemin("co_" + id, voisins[0]).is_empty(), "Chemin par la piste")
	verifier(Economie._villes(p.monde).has("co_" + id), "La ville rapporte comme un lieu")
	verifier(Colonisation.lieux_amerique().has("co_" + id), "Lieu d'Amérique")
	if l.port:
		verifier(not p.monde.DOMAINES["mer"].Grille.mouillage("co_" + id).is_empty(), "Port avec son mouillage")
	egal(Buts.maitre_1607(l), "", "Pas un lieu de 1607 :")
	egal(LectureAff.lieu("co_" + id).get("nom"), v.nom, "Nom lu par l'affichage :")
	var t := Carte.troncon("co_" + id, voisins[0])
	verifier(t.is_read_only(), "Tronçon figé")
	# on y lève, on y marche
	var a := Troupes.creer_armee(p.monde, "hol", "Milice", "co_" + id, {"mousquet": 1})
	p.pas()
	egal(p.monde.DOMAINES["marche"].armee(p.monde, a).get("lieu"), "co_" + id, "Armée levée en ville :")
	var b := Troupes.creer_armee(p.monde, "hol", "Renfort", voisins[0], {"mousquet": 1})
	var ap: Dictionary = p.monde.DOMAINES["marche"].apercu(p.monde, b, "co_" + id)
	verifier(not ap.has("refus") and ap.get("lieux", []).has("co_" + id), "On marche vers la ville : %s" % str(ap.get("refus", "")))
	# une seule fois
	var n := Carte.nouveaux(p.monde).size()
	Colonisation._promouvoir(p.monde, v)
	egal(Carte.nouveaux(p.monde).size(), n, "Une seule promotion :")
	# sauvegarde exacte, et une autre partie ne voit pas ce lieu
	p.jouer(Temps.PAS_PAR_JOUR * 2)
	var texte := Sauvegarde.en_texte(p)
	var autre := Partie.new(4)
	autre.pas()
	verifier(Carte.lieu("co_" + id).is_empty(), "Une partie neuve n'a pas ce lieu")
	var lu := Sauvegarde.depuis_texte(texte)
	verifier(lu.has("partie") and Carte.lieu("co_" + id).is_empty(), "Lire une sauvegarde (menu) ne change pas la carte jouée")
	lu.partie.pas()
	verifier(not Carte.lieu("co_" + id).is_empty(), "Jouer la partie lue remet son lieu")
	autre.pas()
	verifier(Carte.lieu("co_" + id).is_empty(), "Rejouer l'autre partie le retire")
	var r := Sauvegarde.depuis_texte(texte)
	verifier(r.has("partie"), "Rechargement : %s" % r.get("refus", ""))
	if not r.has("partie"):
		return
	var q = r.partie
	q.pas()
	p.pas()
	verifier(not Carte.lieu("co_" + id).is_empty(), "Le lieu revient avec la sauvegarde")
	p.jouer(Temps.PAS_PAR_JOUR * 35)
	q.jouer(Temps.PAS_PAR_JOUR * 35)
	egal(Sauvegarde.en_texte(q), Sauvegarde.en_texte(p), "Même partie après rechargement :")

func test_pas_de_ville_trop_pres() -> void:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "esp", "Colons", "lahavane", {"colons": 1})
	p.pas()
	var pos: Array = p.monde.DOMAINES["marche"].position(p.monde, a)
	var v := {"nom": "Essai", "x": pos[0] + 3.0, "y": pos[1], "camp": "esp", "palier": "ville", "pop": 2500.0, "port": false}
	Colonisation.etablissements(p.monde)["cv_essai"] = v
	Colonisation._promouvoir(p.monde, v)
	egal(str(v.get("lieu", "?")), "", "Trop près de La Havane : pas de lieu, et on ne réessaie pas :")
	verifier(Carte.nouveaux(p.monde).is_empty(), "Aucun lieu ajouté")

# Deux parties identiques ; dans l'une, un fort hollandais garni tient la route.
func _marche_un_jour(avec_fort: bool) -> Array:
	var p := Partie.new(3)
	var a := Troupes.creer_armee(p.monde, "esp", "Tercio", "monemin", {"piquiers": 1})
	p.pas()
	var Ma = p.monde.DOMAINES["marche"]
	var pos: Array = Ma.position(p.monde, a)
	if avec_fort:
		Diplomatie.declarer(p.monde.etat.diplomatie, "esp", "hol", "essai")
		Colonisation._nouveau_fort(p.monde, "hol", pos[0] + 2.0, pos[1] + 2.0, "palissade", "")
	Ma.marcher(p.monde, a, [pos[0] + 40.0, pos[1]])
	p.jouer(Temps.PAS_PAR_JOUR)
	var apres: Array = Ma.position(p.monde, a)
	return [Vector2(apres[0] - pos[0], apres[1] - pos[1]).length(), p, a]

func test_fort_ralentit_l_ennemi_et_defend_les_siens() -> void:
	var libre: float = _marche_un_jour(false)[0]
	var r := _marche_un_jour(true)
	var tenu: float = r[0]
	verifier(libre > 1.0, "L'armée marche : %f km" % libre)
	verifier(absf(tenu - libre * 0.6) < 0.05 * libre, "À 8 km du fort ennemi, × 0,6 : %f contre %f km" % [tenu, libre])
	# défense : une armée hollandaise à côté de son fort
	var p = r[1]
	var Ma = p.monde.DOMAINES["marche"]
	var f: Dictionary = Colonisation.forts(p.monde).values()[0]
	var h := Troupes.creer_armee(p.monde, "hol", "Garde", "ossernenon", {"mousquet": 1})
	p.pas()
	var d0: float = Bataille.modificateurs(p.monde, h, 1).d
	var c: Dictionary = Ma.armee(p.monde, h)
	c.x = f.x + 1.0
	c.y = f.y
	c.lieu = ""
	egal(Bataille.modificateurs(p.monde, h, 1).d, d0 * 1.5, "Défense × 1,5 près de la palissade :")
	egal(Bataille.modificateurs(p.monde, h, 0).d, 1.0, "Rien pour l'attaquant :")

func test_eclaireur_de_l_ordinateur() -> void:
	var p := Partie.new(3)
	var ports := Colonisation.ports_de_levee(p.monde, "esp", true)
	verifier(not ports.is_empty(), "L'Espagne a des ports en Amérique")
	if ports.is_empty():
		return
	Economie.encaisser(p.monde, "esp", 1000.0)
	var caisse := Economie.caisse(p.monde, "esp")
	ColonisationIA._lever(p.monde, "esp", ports, 2, 0, 99)
	var ia: Dictionary = p.monde.etat.colonisation.ia
	verifier(ia.has("esp:eclaireur"), "Un éclaireur part")
	egal(Economie.caisse(p.monde, "esp"), caisse - 40.0, "40 or :")
	var depart: Dictionary = ia["esp:eclaireur"].duplicate()
	var avant: int = p.monde.DOMAINES["exploration"].cases(p.monde, "esp").size()
	p.jouer(Temps.PAS_PAR_JOUR * 30)
	verifier(p.monde.DOMAINES["exploration"].cases(p.monde, "esp").size() > avant, "L'Espagne découvre")
	if ia.has("esp:eclaireur"):
		verifier(ia["esp:eclaireur"].x != depart.x or ia["esp:eclaireur"].y != depart.y, "L'éclaireur avance")
		verifier(p.monde.DOMAINES["exploration"].connue(p.monde, "esp", ia["esp:eclaireur"].x, ia["esp:eclaireur"].y), "Il voit où il est")
	# pas deux à la fois, ni avant deux ans
	caisse = Economie.caisse(p.monde, "esp")
	ColonisationIA._lever(p.monde, "esp", ports, 2, 0, 99)
	egal(Economie.caisse(p.monde, "esp"), caisse, "Pas d'autre éclaireur :")
	# aucune troupe sur la carte
	for id in Troupes.armees(p.monde):
		verifier(Colonisation.regiments(p.monde, id, "explorateurs").is_empty(), "Pas de troupe d'explorateurs")

func test_comptoir_de_l_ordinateur() -> void:
	var p := Partie.new(3)
	var e: Dictionary = p.monde.etat.commerce
	p.monde.etat.diplomatie.maitres["fra"] = "j1"
	for c in Diplomatie.COURONNES:
		Economie.encaisser(p.monde, c, 1000.0)
	Commerce._ia_comptoirs(p.monde, e, Commerce._colonies(p.monde))
	var camps := {}
	for l in e.comptoirs:
		camps[e.comptoirs[l].camp] = int(camps.get(e.comptoirs[l].camp, 0)) + 1
		egal(Economie.maitre(p.monde, l), e.comptoirs[l].camp, "Comptoir dans sa ville :")
	verifier(camps.has("esp"), "L'Espagne ouvre un comptoir : %s" % str(camps))
	verifier(not camps.has("fra"), "Rien pour la couronne du joueur")
	egal(int(camps.get("esp", 0)), 1, "Un par mois :")
	# sans or, rien
	var q := Partie.new(3)
	var avant: int = q.monde.etat.commerce.comptoirs.size()
	for c in Diplomatie.COURONNES:
		Economie.payer(q.monde, c, Economie.caisse(q.monde, c))
	Commerce._ia_comptoirs(q.monde, q.monde.etat.commerce, Commerce._colonies(q.monde))
	egal(q.monde.etat.commerce.comptoirs.size(), avant, "Trésor vide : pas de comptoir :")
