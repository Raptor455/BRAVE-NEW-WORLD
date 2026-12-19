extends RefCounted

# Garnisons et patrouilles (domaine « troupes », chantier T4, AR-106). Repris de
# l'ancien jeu : outils/commandement150.cjs (volet Service, « Garnison et
# patrouilles »), blocs 026 (canGar), 075 (garEnter), 018 (patrouilles des villes),
# 043 et 050 (garnison enfermée, reddition, place prise), 031 (solde).
#
# Une armée de campagne au calme dans une ville de son camp peut entrer en
# garnison : dans l'armée, « garnison » = lieu. À l'abri des murs, elle vise +5 de
# moral, ses rangs se refont deux fois plus vite (1,2 % par jour), sa solde est de
# moitié et elle ne livre pas bataille en rase campagne. Un assiégeant l'enferme :
# plus forte que lui, elle gèle le siège ; plus faible, elle fond de 1 % par jour.
# Elle défend les murs à l'assaut. Place emportée, elle se rend avec ses chefs ;
# reddition négociée, elle sort libre et se replie (−5 de moral). Elle quitte la
# garnison sur ordre, en embarquant, ou dès qu'elle se met en marche.
# Au début de la partie, chaque armée qui se tient dans une ville de son camp y est
# en garnison (garStart) ; une armée du joueur envoyée vers une ville de son camp
# y entre à l'arrivée (garGo, « garnison_vers » dans l'armée).
#
# Patrouilles : etat.troupes.patrouilles  lieu -> {camp, n}. Une ville en lève
# autant que sa taille (une au moins) : 3 or la levée, puis 3 or par mois ; faute
# d'or, une patrouille se disperse. Elle bat la campagne sur 22 km et voit à 25 km
# (vue tenue par l'affichage) ; une armée ennemie qui passe à moins de 2,5 km la
# taille en pièces ; elle disparaît si la ville change de main.
#
# Ce script ne précharge aucun domaine (troupes, marche, sièges et ravitaillement
# le préchargent) : il les lit par monde.DOMAINES.

const Temps = preload("res://simulation/temps.gd")
const Carte = preload("res://simulation/carte.gd")

const PRIX_PATROUILLE := 3
const PATROUILLE_RAYON := 22.0
const PATROUILLE_VUE := 25.0
const PATROUILLE_CONTACT := 2.5
const MORAL_PLACE_PRISE := 5.0
const ACTES := ["entrer", "sortir", "patrouille", "rappeler"]

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"base": "Il faut stationner dans une ville amie, hors siège, à l'arrêt",
	"deja": "Déjà en garnison",
	"dehors": "L'armée n'est pas en garnison",
	"patrouilles_max": "Pas plus de %d patrouille(s) dans cette ville",
	"sans_patrouille": "Aucune patrouille à rappeler ici",
	"tresor": "Trésor insuffisant : %d or",
	"entre": "%s entre en garnison à %s.",
	"sort": "%s quitte la garnison de %s.",
	"enfermee": "%s quitte %s, tombée à l'ennemi.",
	"taillee": "La patrouille de %s a été taillée en pièces par une armée ennemie.",
	"dispersee": "Faute de solde, la patrouille de %s se disperse.",
}

static func _T(monde):
	return monde.DOMAINES["troupes"]

static func _M(monde):
	return monde.DOMAINES["marche"]

# ---- Partie neuve (appelé par Troupes.preparer) ----

static func preparer(monde) -> void:
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		var a: Dictionary = armees[id]
		# les sièges ne sont pas encore prêts : le maître est celui de 1607 (lieux.json)
		if not a.place and a.lieu != "" and String(Carte.lieu(a.lieu).get("maitre", "")) == a.camp:
			a["garnison"] = a.lieu

# Ordre de marche (commandes/marcher.gd) : vers une ville de son camp, l'armée d'un
# joueur y entrera en garnison à l'arrivée.
static func viser(monde, id: String, vers) -> void:
	var a: Dictionary = _T(monde).armee(monde, id)
	if a.is_empty():
		return
	a.erase("garnison")   # un ordre de marche fait quitter la garnison
	if vers is String and not _T(monde).ordinateur(monde, a.camp) and _T(monde).maitre(monde, vers) == a.camp:
		a["garnison_vers"] = vers
	else:
		a.erase("garnison_vers")

# ---- Lecture ----

# Lieu où l'armée tient garnison, "" sinon. La garnison ne vaut que si l'armée
# est toujours à l'arrêt dans ce lieu (embarquer l'efface : mer.gd) et que la
# ville est encore à son camp.
static func lieu_de_garnison(monde, id: String) -> String:
	if not en_garnison(monde, id):
		return ""
	var a: Dictionary = _T(monde).armee(monde, id)
	return String(a.garnison) if _T(monde).maitre(monde, String(a.garnison)) == String(a.camp) else ""

# Lecture rapide, appelée pour chaque armée chaque jour (moral, vivres) et pour les
# rencontres : la garnison posée, l'armée à l'arrêt dans ce lieu. Le relevé
# quotidien (jour) efface d'abord les garnisons perdues ou quittées.
static func en_garnison(monde, id: String) -> bool:
	var l := String(_T(monde).armee(monde, id).get("garnison", ""))
	if l == "":
		return false
	var m: Dictionary = _M(monde).armee(monde, id)
	return String(m.get("lieu", "")) == l and m.get("etapes", []).is_empty()

static func abritee(monde, id: String) -> bool:
	return en_garnison(monde, id)

# Armées en garnison dans ce lieu (enfermées si la place est assiégée).
static func enfermees(monde, lieu: String) -> Array:
	var r := []
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		if String(armees[id].get("garnison", "")) == lieu and en_garnison(monde, id):
			r.append(id)
	r.sort()
	return r

static func patrouilles(monde, lieu: String) -> Dictionary:
	return monde.etat["troupes"].get("patrouilles", {}).get(lieu, {})

static func patrouilles_max(lieu: String) -> int:
	return maxi(1, int(Carte.lieu(lieu).get("taille", 0)))

# Positions des patrouilles d'un lieu ce jour-là, en km : chacune bat la campagne
# sur un cercle qui s'élargit puis revient (au plus 22 km), réparties autour de
# la ville. Même calcul pour la règle (contact) et pour la vue de l'affichage.
static func positions(monde, lieu: String) -> Array:
	var p := patrouilles(monde, lieu)
	var n := int(p.get("n", 0))
	if n <= 0:
		return []
	var l := Carte.lieu(lieu)
	var jour := Temps.jour(monde)
	var r := []
	for k in n:
		var angle := TAU * float(k) / float(n) + jour * 0.7
		var rayon := PATROUILLE_RAYON * (0.55 + 0.45 * sin(jour * 0.9 + float(k)))
		r.append([float(l.get("x", 0.0)) + cos(angle) * rayon, float(l.get("y", 0.0)) + sin(angle) * rayon])
	return r

# ---- Ordres (commandes/garnison.gd) : {armee, acte} ----

static func refus(monde, joueur: String, d: Dictionary) -> String:
	if not (d.get("armee") is String and d.get("acte") is String) or not d.acte in ACTES:
		return TEXTES.mal_formee
	var a: Dictionary = _T(monde).armee(monde, d.armee)
	if a.is_empty() or a.place or not _T(monde).commande_par(monde, joueur, a.camp):
		return "Cette armée n'est pas la vôtre"
	var service = monde.DOMAINES["troupes"].Service
	match d.acte:
		"entrer":
			if en_garnison(monde, d.armee):
				return TEXTES.deja
			if not service.base(monde, d.armee):
				return TEXTES.base
		"sortir":
			if not en_garnison(monde, d.armee):
				return TEXTES.dehors
		"patrouille":
			if not service.base(monde, d.armee):
				return TEXTES.base
			var lieu: String = _M(monde).lieu(monde, d.armee)
			if _du_camp(monde, lieu, a.camp) >= patrouilles_max(lieu):
				return TEXTES.patrouilles_max % patrouilles_max(lieu)
			if monde.DOMAINES["economie"].caisse(monde, a.camp) < PRIX_PATROUILLE:
				return TEXTES.tresor % PRIX_PATROUILLE
		"rappeler":
			if _du_camp(monde, _M(monde).lieu(monde, d.armee), a.camp) <= 0:
				return TEXTES.sans_patrouille
	return ""

static func executer(monde, d: Dictionary) -> void:
	var a: Dictionary = _T(monde).armee(monde, d.armee)
	var lieu: String = _M(monde).lieu(monde, d.armee)
	var nom := String(Carte.lieu(lieu).get("nom", lieu))
	match d.acte:
		"entrer":
			a["garnison"] = lieu
			_T(monde)._avis(monde, a.camp, TEXTES.entre % [a.nom, nom])
		"sortir":
			a.erase("garnison")
			_T(monde)._avis(monde, a.camp, TEXTES.sort % [a.nom, nom])
		"patrouille":
			monde.DOMAINES["economie"].payer(monde, a.camp, PRIX_PATROUILLE)
			var p: Dictionary = monde.etat["troupes"].get_or_add("patrouilles", {})
			p[lieu] = {"camp": a.camp, "n": _du_camp(monde, lieu, a.camp) + 1}
		"rappeler":
			_retirer(monde, lieu)

static func _du_camp(monde, lieu: String, camp: String) -> int:
	var p := patrouilles(monde, lieu)
	return int(p.get("n", 0)) if String(p.get("camp", "")) == camp else 0

static func _retirer(monde, lieu: String) -> void:
	var tout: Dictionary = monde.etat["troupes"].get("patrouilles", {})
	if not tout.has(lieu):
		return
	tout[lieu]["n"] = int(tout[lieu]["n"]) - 1
	if int(tout[lieu]["n"]) <= 0:
		tout.erase(lieu)

# ---- Relevé quotidien (appelé par Troupes.pas) ----

static func jour(monde) -> void:
	# Une garnison quittée (embarquement, ville cédée) ne compte plus : relevé chaque
	# semaine, l'ordre de marche et la place prise l'effacent tout de suite.
	var nettoyer := int(Temps.jour(monde)) % 7 == 0
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		var a: Dictionary = armees[id]
		if nettoyer and a.has("garnison") and lieu_de_garnison(monde, id) == "":
			a.erase("garnison")
		if a.has("garnison_vers") and not _M(monde).en_marche(monde, id):
			var l := String(a.garnison_vers)
			a.erase("garnison_vers")
			if _M(monde).lieu(monde, id) == l and monde.DOMAINES["troupes"].Service.base(monde, id):
				a["garnison"] = l
	var tout: Dictionary = monde.etat["troupes"].get("patrouilles", {})
	if tout.is_empty():
		return
	var mois := Temps.nouveau_mois(monde)
	for lieu in tout.keys():
		var camp := String(tout[lieu].camp)
		var nom := String(Carte.lieu(lieu).get("nom", lieu))
		if _T(monde).maitre(monde, lieu) != camp:
			tout.erase(lieu)
			continue
		for q in positions(monde, lieu):
			if _ennemi_pres(monde, camp, q):
				_retirer(monde, lieu)
				_T(monde)._avis(monde, camp, TEXTES.taillee % nom)
				break
		if mois and tout.has(lieu) and not _T(monde).ordinateur(monde, camp):
			for k in int(tout[lieu].n):
				if not monde.DOMAINES["economie"].payer(monde, camp, PRIX_PATROUILLE):
					_retirer(monde, lieu)
					_T(monde)._avis(monde, camp, TEXTES.dispersee % nom)
					if not tout.has(lieu):
						break

static func _ennemi_pres(monde, camp: String, q: Array) -> bool:
	var armees: Dictionary = _T(monde).armees(monde)
	for id in armees:
		var c := String(armees[id].camp)
		if c == camp or bool(armees[id].place) or en_garnison(monde, id):
			continue
		var p: Array = _M(monde).position(monde, id)
		if p.size() < 2 or absf(p[0] - q[0]) >= PATROUILLE_CONTACT or absf(p[1] - q[1]) >= PATROUILLE_CONTACT:
			continue
		if Vector2(p[0] - q[0], p[1] - q[1]).length() < PATROUILLE_CONTACT \
				and monde.DOMAINES["diplomatie"].en_guerre_de(monde, c, camp):
			return true
	return false

# ---- Place prise (Sieges._prendre) ----
# Reddition négociée : les armées enfermées sortent libres et se replient, −5 de
# moral (bloc 050, negotiate). Place emportée (usure ou assaut) : elles se rendent
# tout entières, leurs chefs avec elles (bloc 043, surrender).

const TEXTE_RENDUE := "%s se rend avec la place : ses hommes sont faits prisonniers."

static func place_prise(monde, lieu: String, ancien: String, negociee: bool) -> void:
	var armees: Dictionary = _T(monde).armees(monde)
	var ids := []
	for id in armees:
		if String(armees[id].get("garnison", "")) == lieu and String(armees[id].camp) == ancien:
			ids.append(id)
	ids.sort()
	for id in ids:
		var a: Dictionary = armees[id]
		a.erase("garnison")
		if not negociee:
			var gids := [String(a.get("chef", ""))] + Array(a.get("seconds", []))
			_T(monde).aneantir(monde, id, TEXTE_RENDUE)
			for gid in gids:
				var g: Dictionary = monde.DOMAINES["troupes"].Generaux.general(monde, gid)
				if not g.is_empty():
					g["mort"] = true
					g["armee"] = ""
					g["second_de"] = ""
			continue
		a["moral"] = maxf(0.0, float(a.moral) - MORAL_PLACE_PRISE)
		_T(monde)._avis(monde, ancien, TEXTES.enfermee % [a.nom, String(Carte.lieu(lieu).get("nom", lieu))])
		monde.DOMAINES["bataille"]._repli(monde, id, false)
