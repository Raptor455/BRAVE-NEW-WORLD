extends SceneTree

# Capture réelle d'un écran ouvert sur la scène de partie (sans écran : xvfb-run).
# xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 \
#   --path jeu --resolution 1600x900 -s res://tests/capture_ecran.gd -- \
#   --ecran=diplomatie --sortie=/tmp/d.png [--geste=cour:esp] [--attente=10]
# Gestes, séparés par des virgules : onglet:<nom> (gouvernement), cour:<id>,
# nations, nation:<id>, acte:<guerre|alliance|commerce|ambassade>, signer,
# guerre:<a>-<b>, appel:<a>-<b> (diplomatie) ;
# rencontres:<n>, rapport:<rang> (batailles : registre des combats) ;
# garnison:<acte> (État-major : entrer, sortir, patrouille, rappeler), defiler:<px>.
# edit:<cle>, ville:<id>, lieu:<id>, faim:<id>:<n>, fin (gouvernement).
# --couronne=<id> : le joueur tient la diplomatie de cette couronne (mode couronne).

var _sortie := ""
var _ecran := ""
var _geste := ""
var _couronne := ""
var _attente := 10.0
var _debut := 0
var _scene: Node
var _ouvert := false
var _fin: Node = null

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--sortie": _sortie = v
			"--ecran": _ecran = v
			"--geste": _geste = v
			"--attente": _attente = float(v)
			"--couronne": _couronne = v
	_scene = load("res://affichage/partie.tscn").instantiate()
	root.add_child(_scene)
	_debut = Time.get_ticks_msec()

func _process(_dt: float) -> bool:
	var t := (Time.get_ticks_msec() - _debut) / 1000.0
	if not _ouvert and t > _attente - 3.0:
		_ouvert = true
		_scene.fermer_ecran()
		if _couronne != "":
			_scene.pilote.partie.monde.etat.diplomatie.maitres[_couronne] = _scene.pilote.joueur
		var e: Control = load("res://affichage/ecrans/%s.tscn" % _ecran).instantiate()
		e.pilote = _scene.pilote
		_scene.ecran = e
		_scene.calque.add_child(e)
		for geste in _geste.split(","):
			var g := geste.split(":")
			match g[0]:
				"onglet": e.choisir(g[1])
				"cour": e._ouvrir_cour(g[1])
				"guerre":   # guerre:<a>-<b> posée sans commande, pour montrer la paix
					var ab := g[1].split("-")
					_scene.pilote.partie.monde.DOMAINES.diplomatie.declarer(_scene.pilote.partie.monde.etat.diplomatie, ab[0], ab[1], "essai", false)
				"appel":   # appel:<attaquant>-<allié attaqué> : l'allié appelle la couronne jouée
					var ab := g[1].split("-")
					_scene.pilote.partie.monde.DOMAINES.diplomatie.declarer(_scene.pilote.partie.monde.etat.diplomatie, ab[0], ab[1], "essai")
				"nations": e.basculer()
				"nation":
					e.basculer()
					e._ouvrir_nation(g[1])
				"acte": e._acte(g[1])
				"rencontres":   # joue n batailles à Reims, France contre Espagne (registre des combats)
					var m = _scene.pilote.partie.monde
					var Tr = load("res://simulation/troupes.gd")
					for k in int(g[1]):
						var a: String = Tr.creer_armee(m, "fra", "Armée de Champagne", "reims", {"mousquet": 2, "piquiers": 1, "cuirass": 1})
						var x: String = Tr.creer_armee(m, "esp", "Tercio de Lombardie", "reims", {"tercio": 2})
						_scene.pilote.partie.pas()
						load("res://simulation/bataille.gd").resoudre_rencontre(m, [[a], [x]], ["attaquer", "tenir"])
					e.rafraichir()
				"rapport": e.ouvrir(int(g[1]))
				"garnison":   # garnison:<acte> pour l'armée montrée par l'État-major (entrer, patrouille…)
					print(_scene.pilote.essayer("garnison", {"armee": e.armee, "acte": g[1]}))
					_scene.pilote.partie.pas()
					e.choisir(e.onglet)
				"defiler":   # defiler:<px> fait défiler la liste de la fenêtre
					e.set_meta("defiler", int(g[1]))
				"marche": e.choisir_marche(g[1])   # greniers (X) : fiche d'un marché
				"place":   # place:<site>-<niveau>-<réserve 0/1> posée sans commande (écusson)
					var q := g[1].split("-")
					var m = _scene.pilote.partie.monde
					var site: Dictionary = load("res://simulation/controle.gd").site(m, q[0]).duplicate()
					site.niveau = int(q[1])
					site.reserve = q[2] == "1"
					m.etat.controle.sites[q[0]] = site
				"edit": e._projet_edit(g[1])        # gouvernement : comparer un édit
				"ville": e._ouvrir_ville(g[1])      # gouvernement : fiche d'une ville des marchés
				"lieu":   # gouvernement : fiche d'une ville du royaume
					for v in e.G.villes_du_royaume(_scene.pilote.partie.monde, e._p):
						if v.id == g[1]:
							e._ouvrir_lieu(v)
				"faim":   # faim:<ville>:<n> : disette posée sans commande, pour montrer la fiche
					var C = load("res://simulation/couronne.gd")
					var mo = _scene.pilote.partie.monde
					mo.etat.couronne.get_or_add("villes", {})[g[1]] = C.Provinces.fiche(null, int(C.Carte.lieu(g[1]).get("taille", 0)), C.Economie.maitre(mo, g[1]))
					mo.etat.couronne.villes[g[1]].faim = int(g[2])
					mo.etat.couronne.villes[g[1]].fievre = 1
					e.rafraichir()
				"fin": _fin = e.liste.get_parent()   # fait défiler la liste jusqu'en bas
				"signer":   # signe l'acte ouvert, joue un pas, revient à la liste
					for n in e.liste.get_children():
						if n is Button and n.text == e.T.signer:
							n.pressed.emit()
					_scene.pilote.partie.pas()
					e.fermer_detail()
	if _fin is ScrollContainer:
		_fin.scroll_vertical = 100000
	if _ouvert and _scene.ecran != null and _scene.ecran.has_meta("defiler"):
		_scene.ecran.liste.get_parent().scroll_vertical = int(_scene.ecran.get_meta("defiler"))
	if t < _attente:
		return false
	var image := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_sortie.get_base_dir())
	var erreur := image.save_png(_sortie)
	print("CAPTURE %s" % _sortie if erreur == OK else "ÉCHEC capture %d" % erreur)
	quit(0 if erreur == OK else 1)
	return false
