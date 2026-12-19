extends RefCounted

# Combat naval de campagne : rencontres, poursuites, batailles, prises, amiraux.
# Porté des blocs 064 et 066 de l'ancien jeu ; règles pures dans mer_combat_regles.gd
# (docs/regles/mer_combat.md). Appelé par simulation/mer.gd à chaque pas.
#
# Dans monde.etat["mer"] :
#   rencontres : [{id, a, b, init, autre_veut, limite, x, y, zone}] rencontres qui attendent la
#     décision d'un joueur (a, b : ids de flottes ; init : celle qui a engagé ; limite : jour où
#     l'ordinateur décide à sa place).
#   batailles : journal des batailles navales, les plus récentes à la fin (30 au plus) :
#     {id, jour, zone, x, y, camps [a, b], noms [a, b], vainqueur 0/1/-1 (dérobade), texte,
#      pertes [{coules, pris}, {coules, pris}], tactiques [a, b]}.
#   contacts : {clé de paire: tick} pour ne pas rejuger une rencontre avant ce tick.
# Chaque flotte reçoit : xp (expérience des équipages), amiral {nom, qualite},
# poursuite (id de la flotte poursuivie, "" sinon), perdue_de_vue (jour, 0 sinon).
# Le hasard du combat vient d'un tirage propre à chaque rencontre (graine : pas de temps et
# flottes), pour ne pas déplacer les tirages des autres domaines.

const R = preload("res://simulation/mer_combat_regles.gd")
const Grille = preload("res://simulation/mer_grille.gd")
const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")
const Hasard = preload("res://simulation/hasard.gd")
const Pirates = preload("res://simulation/pirates.gd")

const XP_DEPART := 15.0
const DELAI_DECISION := 1.0       # jours laissés au joueur pour répondre au conseil
const RECALCUL := 8               # pas entre deux recalculs de la route d'une poursuite
const PORTEE_IA := 120.0          # km : l'ordinateur chasse les escadres plus faibles en vue
const PORTEE_VUE := 160.0         # km : au-delà, la proie est perdue de vue
const BATAILLES_MAX := 30
const JOURS_ENTRE_CONTACTS := 0.4
const JOURS_APRES_ISSUE := 1.0      # deux flottes ne se rencontrent plus pendant ce temps après une issue

# Amiraux par couronne (1600-1715) ; les compagnies et les autres ont des capitaines.
const AMIRAUX := {
	"fra": ["Isaac de Razilly", "Henri de Sourdis", "Abraham Duquesne", "Tourville", "Jean Bart",
		"Claude de Forbin", "Victor-Marie d'Estrées", "Duguay-Trouin", "le duc de Beaufort"],
	"esp": ["Luis Fajardo", "Fadrique de Toledo", "Antonio de Oquendo", "Lope de Hoces", "Diego Brochero",
		"Martín de Bertendona", "Juan Fajardo de Guevara"],
	"por": ["Nuno Álvares Botelho", "Salvador Correia de Sá", "Tristão de Mendonça", "Rui Freire de Andrade",
		"Francisco de Melo"],
	"ang": ["Sir Richard Leveson", "Sir William Monson", "Robert Blake", "George Monck", "Edward Russell",
		"George Rooke", "Cloudesley Shovell", "John Benbow"],
	"hol": ["Jacob van Heemskerck", "Piet Hein", "Maarten Tromp", "Michiel de Ruyter", "Witte de With",
		"Joris van Spilbergen", "Cornelis Tromp"],
	"sue": ["Clas Fleming", "Henrik Fleming", "Carl Gyllenhielm", "Hans Wachtmeister", "Claes Uggla"],
	"dan": ["Jørgen Daa", "Jens Munk", "Cort Adeler", "Niels Juel", "Ove Gjedde"],
	"": ["le capitaine Lebrun", "le capitaine Morel", "le capitaine Guérin", "le capitaine Hamel",
		"le capitaine Ducasse", "le capitaine Le Moyne"],
}
const QUALITES := ["man", "aud", "pru", "nav", "cor"]

const TEXTES_PIRATES := Pirates.TEXTES

const TEXTES := {
	"bataille": "Bataille navale %s : %s l'emporte sur %s (%d navires coulés, %d pris ; le vainqueur en perd %d).",
	"derobade": "%s se dérobe devant %s %s.",
	"echec_derobade": "%s n'a pas pu se dérober.",
	"laisse_filer": "%s laisse filer %s.",
	"perdue_de_vue": "%s perd de vue %s.",
	"abandon": "%s abandonne la poursuite.",
	"chasse": "%s donne la chasse à %s.",
	"rencontre": "%s rencontre %s %s : le conseil attend vos ordres.",
	"pas_en_guerre": "Vous n'êtes pas en guerre avec %s.",
	"au_port": "%s est à l'abri dans un port.",
	"rencontre_inconnue": "Cette rencontre est déjà jugée.",
	"pas_votre_rencontre": "Cette rencontre ne vous concerne pas.",
	"choix_inconnu": "Ordre inconnu.",
	"engagee": "%s est engagée dans une rencontre.",
}

# ---- État ----

static func verifier(monde) -> void:
	var e: Dictionary = monde.etat["mer"]
	for k in ["rencontres", "batailles"]:
		if not e.get(k) is Array:
			e[k] = []
	for k in ["contacts", "chantiers"]:
		if not e.get(k) is Dictionary:
			e[k] = {}

static func _hachage(s: String) -> int:
	var h := 0
	for c in s.to_utf8_buffer():
		h = (h * 31 + c) % 2147483647
	return h

# Amiral et expérience d'une flotte, donnés une fois, sans tirer dans le hasard du monde.
static func equiper(f: Dictionary, id: String) -> void:
	if not f.has("xp"):
		f["xp"] = XP_DEPART
	if not f.get("amiral") is Dictionary:
		var noms: Array = AMIRAUX.get(String(f.get("camp", "")), AMIRAUX[""])
		var h := _hachage(id + String(f.get("nom", "")))
		f["amiral"] = {"nom": noms[h % noms.size()], "qualite": QUALITES[(h / 7) % QUALITES.size()]}
	if not f.has("poursuite"):
		f["poursuite"] = ""
		f["perdue_de_vue"] = 0.0

static func rencontres(monde) -> Array:
	return monde.etat["mer"].get("rencontres", [])

static func batailles(monde) -> Array:
	return monde.etat["mer"].get("batailles", [])

static func engagee(monde, id: String) -> bool:
	for r in rencontres(monde):
		if r.a == id or r.b == id:
			return true
	return false

# Flotte ou bande de pirates ("pb…").
static func _p(monde, id: String) -> Dictionary:
	return Pirates.bande(monde, id) if Pirates.est_bande(id) else monde.DOMAINES["mer"].flotte(monde, id)

static func _avis(monde, camp: String, texte: String) -> void:
	if camp != "" and camp != Pirates.CAMP:
		monde.DOMAINES["mer"]._avis(monde, camp, texte)

static func humain(monde, camp: String) -> bool:
	if camp == "" or camp == Pirates.CAMP:
		return false
	if not monde.DOMAINES["troupes"].ordinateur(monde, camp):
		return true
	return monde.DOMAINES["diplomatie"].joue_par_un_joueur(monde.etat["diplomatie"], camp)

static func hostiles(monde, a: String, b: String) -> bool:
	if a == Pirates.CAMP or b == Pirates.CAMP:
		return a != b
	return a != b and monde.DOMAINES["diplomatie"].en_guerre_de(monde, a, b)

# ---- Un pas (après la navigation) ----

static func pas(monde) -> void:
	var e: Dictionary = monde.etat["mer"]
	if not e.has("chantiers"):
		verifier(monde)
	var fl: Dictionary = e.flottes
	# Ordre d'insertion des flottes : le même sur toutes les machines et après rechargement.
	var en_mer := []
	var chasse := false
	for id in fl:
		var f: Dictionary = fl[id]
		if not f.has("poursuite"):
			equiper(f, id)
		if f.port == "":
			en_mer.append(id)
		if f.poursuite != "":
			chasse = true
	if en_mer.is_empty() and e.rencontres.is_empty() and not chasse:
		return
	if en_mer.size() > 1:
		en_mer.sort()
	if not e.contacts.is_empty():
		for k in e.contacts.keys():
			if int(e.contacts[k]) <= monde.tick:
				e.contacts.erase(k)
	# Décisions que le joueur n'a pas prises à temps : l'ordinateur tranche.
	if not e.rencontres.is_empty():
		var jour := Temps.jour(monde)
		for r in e.rencontres.duplicate():
			if jour >= float(r.limite):
				decider(monde, r.id, "")
	for id in fl.keys():
		if fl.has(id) and String(fl[id].poursuite) != "" and not engagee(monde, id):
			_poursuivre(monde, id)
	if Temps.nouveau_jour(monde):
		_ia(monde)
	# Contacts entre flottes ennemies en mer : la distance d'abord, la guerre ensuite.
	var c2 := R.CONTACT_KM * R.CONTACT_KM
	for i in en_mer.size():
		for j in range(i + 1, en_mer.size()):
			var a: String = en_mer[i]
			var b: String = en_mer[j]
			if not (fl.has(a) and fl.has(b)) or fl[a].port != "" or fl[b].port != "":
				continue
			if pow(fl[a].x - fl[b].x, 2) + pow(fl[a].y - fl[b].y, 2) >= c2:
				continue
			if engagee(monde, a) or engagee(monde, b) or not hostiles(monde, fl[a].camp, fl[b].camp):
				continue
			_contact(monde, a, b)

# ---- Poursuite ----

static func poursuivre(monde, id: String, cible: String) -> void:
	var f: Dictionary = monde.DOMAINES["mer"].flotte(monde, id)
	equiper(f, id)
	f.poursuite = cible
	f.perdue_de_vue = 0.0
	f["prochain_cap"] = 0
	if Pirates.est_bande(cible):
		Pirates.signaler(monde, id, cible)
	if cible != "":
		_poursuivre(monde, id)

static func _poursuivre(monde, id: String) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f: Dictionary = Mer.flotte(monde, id)
	var c: Dictionary = _p(monde, String(f.poursuite))
	var jour := Temps.jour(monde)
	if c.is_empty() or c.port != "" or not hostiles(monde, f.camp, c.camp):
		f.poursuite = ""
		return
	var d := sqrt(pow(c.x - f.x, 2) + pow(c.y - f.y, 2))
	if d > PORTEE_VUE:
		if float(f.perdue_de_vue) == 0.0:
			f.perdue_de_vue = jour
			_avis(monde, f.camp, TEXTES.perdue_de_vue % [f.nom, c.nom])
		if jour - float(f.perdue_de_vue) > 2.0:
			f.poursuite = ""
			f.chemin = []
			_avis(monde, f.camp, TEXTES.abandon % f.nom)
		return
	f.perdue_de_vue = 0.0
	if monde.tick < int(f.get("prochain_cap", 0)):
		return
	f["prochain_cap"] = monde.tick + RECALCUL
	var ch := Grille.trajet(f.x, f.y, c.x, c.y)
	if not ch.is_empty():
		f.chemin = ch
		f.vers = ""

# L'ordinateur : une escadre en mer, sans troupes, d'au moins 8 navires de guerre,
# chasse une escadre ennemie plus faible qu'elle voit.
static func _ia(monde) -> void:
	var Mer = monde.DOMAINES["mer"]
	var fl: Dictionary = Mer.flottes(monde)
	for id in Mer._ids(fl):
		var f: Dictionary = fl[id]
		if humain(monde, f.camp) or f.port != "" or not f.bord.is_empty() or f.poursuite != "" or engagee(monde, id) \
				or R.guerre(f.navires) < 8.0:
			continue
		var fp := _force(monde, id)
		for o in Mer._ids(fl):
			var g: Dictionary = fl[o]
			if g.port == "" and hostiles(monde, f.camp, g.camp) and _force(monde, o) < fp * 0.9 \
					and pow(g.x - f.x, 2) + pow(g.y - f.y, 2) < PORTEE_IA * PORTEE_IA:
				poursuivre(monde, id, o)
				break

# ---- Rencontre ----

static func _regiments(monde, id: String) -> int:
	var n := 0
	var Troupes = monde.DOMAINES["troupes"]
	for a in monde.DOMAINES["mer"].flotte(monde, id).bord:
		n += Troupes.armee(monde, a).get("regiments", []).size()
	return n

static func _force(monde, id: String) -> float:
	if Pirates.est_bande(id):
		return Pirates.force(Pirates.bande(monde, id))
	var f: Dictionary = monde.DOMAINES["mer"].flotte(monde, id)
	return R.force(f.navires, _regiments(monde, id), float(f.get("xp", XP_DEPART)))

static func _qualite(f: Dictionary) -> String:
	return String(f.get("amiral", {}).get("qualite", ""))

static func _dans_tempete(monde, f: Dictionary, marge: float) -> bool:
	for s in monde.DOMAINES["mer"].tempetes(monde):
		if pow(f.x - s.x, 2) + pow(f.y - s.y, 2) < pow(s.rayon + marge, 2):
			return true
	return false

static func allure(monde, id: String) -> float:
	if Pirates.est_bande(id):
		return R.allure_pirates(Temps.saison(monde))
	var Mer = monde.DOMAINES["mer"]
	var f: Dictionary = Mer.flotte(monde, id)
	return R.allure(f.navires, Mer.NAVIRES, f.mode == "cote", Temps.saison(monde), _qualite(f),
		_dans_tempete(monde, f, 0.0))

static func chance_derobade(monde, fuyard: String, poursuivant: String) -> float:
	var f: Dictionary = _p(monde, fuyard)
	return R.chance_derobade(allure(monde, fuyard), allure(monde, poursuivant), _dans_tempete(monde, f, 20.0),
		_qualite(f), _qualite(_p(monde, poursuivant)))

static func _veut(monde, id: String, autre: String) -> bool:
	if Pirates.est_bande(id):
		var b := Pirates.bande(monde, id)
		return R.pirates_veulent(String(b.cible.get("flotte", "")) == autre, b.mode == "flee", _force(monde, id),
			_force(monde, autre))
	var f: Dictionary = monde.DOMAINES["mer"].flotte(monde, id)
	return R.veut({"chasse": f.poursuite == autre, "bord": not f.bord.is_empty(), "guerre": R.guerre(f.navires),
		"humain": humain(monde, f.camp), "mission": String(f.get("mission", "")), "force": _force(monde, id)},
		{"pirates": Pirates.est_bande(autre), "force": _force(monde, autre)})

static func _cle(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

static func _contact(monde, a: String, b: String) -> void:
	var e: Dictionary = monde.etat["mer"]
	var cle := _cle(a, b)
	if e.contacts.has(cle):
		return
	var wa := _veut(monde, a, b)
	var wb := _veut(monde, b, a)
	if not wa and not wb:
		return
	e.contacts[cle] = monde.tick + roundi(JOURS_ENTRE_CONTACTS * Temps.PAS_PAR_JOUR)
	var init := a if wa else b
	var autre := b if wa else a
	var Mer = monde.DOMAINES["mer"]
	var fi: Dictionary = _p(monde, init)
	var fa: Dictionary = _p(monde, autre)
	var x: float = (fi.x + fa.x) / 2.0
	var y: float = (fi.y + fa.y) / 2.0
	if humain(monde, fi.camp) or humain(monde, fa.camp):
		fi.chemin = []
		fa.chemin = []
		var r := {"id": monde.nouvel_id("rn"), "a": init, "b": autre, "init": init, "autre_veut": wb if wa else wa,
			"limite": Temps.jour(monde) + DELAI_DECISION, "x": x, "y": y, "zone": Mer._zone(x, y)}
		e.rencontres.append(r)
		for f in [fi, fa]:
			if humain(monde, f.camp):
				var o: Dictionary = fa if f == fi else fi
				_avis(monde, f.camp, TEXTES.rencontre % [f.nom, o.nom, r.zone])
		return
	_juger(monde, init, autre, wb if wa else wa, "", "", "")

# Le joueur répond au conseil : choix "canon", "abord", "prudent", "fuir" ("" : l'ordinateur décide).
# camp : celui du joueur qui répond ("" : aucun).
static func decider(monde, rid: String, choix: String, camp := "") -> Dictionary:
	var r := {}
	for x in rencontres(monde):
		if x.id == rid:
			r = x
	if r.is_empty():
		return {}
	rencontres(monde).erase(r)
	var autre: String = r.b if r.init == r.a else r.a
	var fi := _p(monde, r.init)
	var fa := _p(monde, autre)
	if fi.is_empty() or fa.is_empty():
		return {}
	# Paix signée ou flotte rentrée au port pendant l'attente : plus de bataille.
	if not hostiles(monde, fi.camp, fa.camp) or fi.port != "" or fa.port != "":
		return {}
	var moi := ""
	if camp != "":
		moi = r.init if fi.camp == camp else autre
	var t_init := choix if moi == r.init else ""
	var t_autre := choix if moi == autre else ""
	return _juger(monde, r.init, autre, bool(r.autre_veut), t_init, t_autre, rid)

# Juge une rencontre : l'autre peut se dérober s'il ne cherche pas le combat, puis bataille.
# t_init, t_autre : manœuvre choisie par un joueur ("" : celle de l'ordinateur ; "fuir").
static func _juger(monde, init: String, autre: String, autre_veut: bool, t_init: String, t_autre: String,
		rid: String) -> Dictionary:
	var Mer = monde.DOMAINES["mer"]
	var h = Hasard.new(_hachage("%d|%s|%s" % [monde.tick, init, autre]))
	var fi: Dictionary = _p(monde, init)
	var fa: Dictionary = _p(monde, autre)
	# Celui qui a engagé choisit de laisser filer.
	if t_init == "fuir":
		_avis(monde, fi.camp, TEXTES.laisse_filer % [fi.nom, fa.nom])
		fi.poursuite = ""
		return _noter(monde, rid, init, autre, -1, [{}, {}], ["", ""], TEXTES.laisse_filer % [fi.nom, fa.nom])
	if t_autre == "fuir":
		if h.reel() < chance_derobade(monde, autre, init):
			return _derobade(monde, rid, autre, init)
		_avis(monde, fa.camp, TEXTES.echec_derobade % fa.nom)
		t_autre = "prudent"
	elif not autre_veut and t_autre == "" and h.reel() < chance_derobade(monde, autre, init):
		return _derobade(monde, rid, autre, init)
	var ti := t_init if t_init in R.TACTIQUES else _tactique(init, fi)
	var ta := t_autre if t_autre in R.TACTIQUES else _tactique(autre, fa)
	return _bataille(monde, rid, init, autre, ti, ta, h)

static func _tactique(id: String, f: Dictionary) -> String:
	return "abord" if Pirates.est_bande(id) else R.tactique_ia(f.navires)

static func _derobade(monde, rid: String, fuyard: String, poursuivant: String) -> Dictionary:
	var Mer = monde.DOMAINES["mer"]
	var f: Dictionary = _p(monde, fuyard)
	var p: Dictionary = _p(monde, poursuivant)
	var texte: String = TEXTES.derobade % [f.nom, p.nom, Mer._zone(f.x, f.y)]
	for c in [f.camp, p.camp]:
		_avis(monde, c, texte)
	if not Pirates.est_bande(poursuivant):
		p.poursuite = ""
	if Pirates.est_bande(fuyard):
		Pirates.rentrer(monde, f, "flee")
	elif humain(monde, f.camp):
		f.chemin = []
	else:
		_rentrer(monde, fuyard)
	var ids := [poursuivant, fuyard]
	return _noter(monde, rid, ids[0], ids[1], -1, [{}, {}], ["", "fuir"], texte)

static func _bataille(monde, rid: String, a: String, b: String, ta: String, tb: String, h) -> Dictionary:
	var Mer = monde.DOMAINES["mer"]
	var fa: Dictionary = _p(monde, a)
	var fb: Dictionary = _p(monde, b)
	var qa := _qualite(fa)
	var qb := _qualite(fb)
	var r := R.combat(_force(monde, a), _force(monde, b), _mul(monde, a, ta), _mul(monde, b, tb), ta, tb,
		h.reel(), h.reel(), qa, qb)
	var v: String = a if r.a_gagne else b
	var l: String = b if r.a_gagne else a
	var fv: Dictionary = fa if r.a_gagne else fb
	var fl: Dictionary = fb if r.a_gagne else fa
	var pl := _pertes(monde, l, r.perte_vaincu, r.prises, h)
	var pv := _pertes(monde, v, r.perte_vainqueur, r.prises_vainqueur, h)
	_retirer(monde, l, pl)
	_retirer(monde, v, pv)
	# Les prises rejoignent l'autre camp.
	_prendre(monde, v, pl)
	_prendre(monde, l, pv)
	var x: float = (fa.x + fb.x) / 2.0
	var y: float = (fa.y + fb.y) / 2.0
	var texte: String = TEXTES.bataille % [Mer._zone(x, y), fv.nom, fl.nom, pl.total_coules, pl.total_pris,
		pv.total_coules + pv.total_pris]
	var aneantie := false
	if Pirates.est_bande(l):
		# Butin des cales des pirates battus ; une bande de moins de 3 navires est anéantie.
		var s := R.butin_sur_pirates(int(fl.butin), int(pl.total_pris), int(fl.n))
		fl.butin = s.reste
		var o := R.or_corsaire(int(s["or"]), _qualite(fv))
		if o > 0 and not Pirates.est_bande(v):
			monde.DOMAINES["economie"].encaisser(monde, fv.camp, o)
			texte += TEXTES_PIRATES.butin % o
		if s.aneantie:
			aneantie = true
			texte += TEXTES_PIRATES.aneantie % fl.nom
			var rep: Dictionary = Pirates.repaires(monde).get(fl.groupe, {})
			if not rep.is_empty() and not rep.mort and not rep.connu.has(fv.camp) and h.reel() < 0.6:
				rep.connu[fv.camp] = true
				texte += TEXTES_PIRATES.aveux % rep.site
		else:
			Pirates.rentrer(monde, fl, "flee")
	if Pirates.est_bande(v):
		fv.butin = int(fv.butin) + R.butin_victoire_pirates(int(pl.total_pris))
		fv.cible = {}
	for id in [a, b]:
		if not Pirates.est_bande(id):
			var f: Dictionary = _p(monde, id)
			f.xp = R.experience_apres(float(f.get("xp", XP_DEPART)), id == v)
			f.poursuite = ""
	for c in [fa.camp, fb.camp]:
		_avis(monde, c, texte)
	if Pirates.est_bande(l):
		pass
	elif humain(monde, fl.camp):
		fl.chemin = []
	elif not fl.navires.is_empty():
		_rentrer(monde, l)
	var pertes := [pv, pl] if v == a else [pl, pv]
	var res := _noter(monde, rid, a, b, 0 if v == a else 1, pertes, [ta, tb], texte)
	for id in [a, b]:
		if Pirates.est_bande(id):
			if (id == l and aneantie) or int(_p(monde, id).get("n", 0)) <= 0:
				Pirates.retirer_bande(monde, id)
		elif Mer.flotte(monde, id).navires.is_empty():
			Mer._sombrer(monde, id)
	return res

static func _mul(monde, id: String, t: String) -> float:
	if Pirates.est_bande(id):
		return R.multiplicateur_pirates(t)
	var f: Dictionary = _p(monde, id)
	return R.multiplicateur(f.navires, t, not f.bord.is_empty(), _qualite(f))

static func _pertes(monde, id: String, fraction: float, part_prise: float, h) -> Dictionary:
	var f: Dictionary = _p(monde, id)
	if Pirates.est_bande(id):
		return R.pertes_pirates(int(f.n), fraction, part_prise, h.reel())
	return R.pertes(f.navires, monde.DOMAINES["mer"].NAVIRES, fraction, part_prise, func(): return h.reel())

static func _retirer(monde, id: String, p: Dictionary) -> void:
	if Pirates.est_bande(id):
		var b: Dictionary = _p(monde, id)
		b.n = maxi(0, int(b.n) - int(p.total_coules) - int(p.total_pris))
	else:
		monde.DOMAINES["mer"].retirer(monde, id, _somme(p))

# id prend les navires pris p.pris : des sloops de plus pour une bande, et du butin.
static func _prendre(monde, id: String, p: Dictionary) -> void:
	var f: Dictionary = _p(monde, id)
	if Pirates.est_bande(id):
		f.n = int(f.n) + int(p.total_pris)
		f.butin = int(f.butin) + R.butin_pirates(p.pris)
	else:
		_ajouter(f, p.pris)

static func _somme(p: Dictionary) -> Dictionary:
	var s := {}
	for c in ["coules", "pris"]:
		for k in p[c]:
			s[k] = int(s.get(k, 0)) + int(p[c][k])
	return s

static func _ajouter(f: Dictionary, navires: Dictionary) -> void:
	for k in navires:
		f.navires[k] = int(f.navires.get(k, 0)) + int(navires[k])

# Une flotte de l'ordinateur battue ou qui s'est dérobée rentre au port ami le plus proche.
static func _rentrer(monde, id: String) -> void:
	var Mer = monde.DOMAINES["mer"]
	var f: Dictionary = Mer.flotte(monde, id)
	var meilleur := ""
	var court := INF
	for l in Carte.ids():
		if not bool(Carte.lieu(l).get("port", false)) or Mer._maitre(monde, l) != f.camp:
			continue
		var m := Grille.mouillage(l)
		if m.is_empty():
			continue
		var d := pow(m[0] - f.x, 2) + pow(m[1] - f.y, 2)
		if d < court:
			court = d
			meilleur = l
	if meilleur != "":
		var b: Dictionary = Mer._but(monde, id, {"port": meilleur})
		if b.has("chemin"):
			f.chemin = b.chemin
			f.vers = b.vers

static func _noter(monde, rid: String, a: String, b: String, vainqueur: int, pertes: Array, tactiques: Array,
		texte: String) -> Dictionary:
	var Mer = monde.DOMAINES["mer"]
	var fa: Dictionary = _p(monde, a)
	var fb: Dictionary = _p(monde, b)
	var x: float = (fa.x + fb.x) / 2.0
	var y: float = (fa.y + fb.y) / 2.0
	var p := []
	for q in pertes:
		p.append({"coules": int(q.get("total_coules", 0)), "pris": int(q.get("total_pris", 0))})
	var res := {"id": rid if rid != "" else monde.nouvel_id("bn"), "jour": Temps.jour(monde), "zone": Mer._zone(x, y),
		"x": x, "y": y, "camps": [fa.camp, fb.camp], "noms": [fa.nom, fb.nom], "flottes": [a, b],
		"vainqueur": vainqueur, "pertes": p, "tactiques": tactiques, "texte": texte}
	monde.etat["mer"].contacts[_cle(a, b)] = monde.tick + roundi(JOURS_APRES_ISSUE * Temps.PAS_PAR_JOUR)
	var j: Array = monde.etat["mer"].batailles
	j.append(res)
	while j.size() > BATAILLES_MAX:
		j.pop_front()
	return res
