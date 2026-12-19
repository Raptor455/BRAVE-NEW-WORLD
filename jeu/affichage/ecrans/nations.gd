extends "res://affichage/ecrans/fenetre.gd"

# Écran Nations (menu) : où en est chaque nation amérindienne avec le joueur, et
# les ordres de la compagnie ou de la couronne (émissaire, rencontre, traités,
# cadeaux, cession, monopole). Une ligne par
# nation, les plus tendues d'abord ; un clic ouvre son détail et ses ordres.
# L'écran lit le domaine nations et envoie des commandes ; il n'écrit rien.

const Lecture = preload("res://affichage/lecture.gd")
const Nations = preload("res://simulation/nations.gd")
const Compagnie = preload("res://simulation/compagnie.gd")
const Interface = preload("res://affichage/interface.gd")
const Commun = preload("res://commandes/nations_commun.gd")

# Nation à ouvrir tout de suite (depuis l'onglet Nations de la Diplomatie).
static var demandee := ""

const TX := {
	"titre": "Nations",
	"reputation": "Votre parole auprès des nations : %s",
	"reputation_aide": "Réputation commune auprès de toutes les nations : un traité rompu les fâche toutes.",
	"ligne": "%s · %+d · %s",
	"aide": "%s habitants, %s guerriers. Clic : détail et ordres.",
	"pop": "%s habitants, %s guerriers",
	"attitude": "Attitude envers vous : %+d (%s)",
	"pression": "%d établissement(s) sur leurs terres sans accord",
	"traites": "Traités : %s",
	"aucun": "Aucun traité",
	"ordres": "Ordres",
	"emissaire": "Envoyer un émissaire (%d or)",
	"emissaire_aide": "De loin. L'attitude monte un peu ; en guerre, elle peut ramener la paix.",
	"rencontre": "Les rencontrer en personne",
	"rencontre_aide": "Votre compagnie ou une de vos armées doit être à moins de 60 km d'un de leurs villages. L'attitude monte deux fois plus.",
	"proposer": "Proposer %s",
	"proposer_aide": "Ils acceptent si leur attitude atteint %d.",
	"envoye": "Ordre donné.",
	"tension": "En guerre ou en guérilla",
	"autres": "Les autres nations",
	"clauses": {"commerce": "un traité de commerce", "frontiere": "une ligne de frontière", "alliance": "une alliance militaire",
		"cadeaux": "des cadeaux chaque printemps", "cession": "une cession de terres", "monopole": "le monopole de la traite"},
	"aides": {"alliance": "Deux ou trois partis de guerriers vous rejoignent tout de suite, puis chaque printemps.",
		"cession": "Vos colons fondent chez eux sans les offenser.",
		"monopole": "Leurs fourrures ne vont qu'à vos comptoirs ; les autres n'y achètent plus.",
		"cadeaux": "Remis chaque avril ; s'ils manquent, la parole est rompue."},
	"cadeaux": "Offrir des cadeaux chaque printemps : %d or",
	"monopole": "Monopole de leur traite : %s",
	"vous": "vous",
}

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func _camp() -> String:
	return Lecture.camp_du_joueur(monde(), joueur(), mode())

func montrer_liste() -> void:
	titre.text = TX.titre
	var camp := _camp()
	var vue := Nations.vue(monde(), camp)
	if vue.is_empty():
		return
	ajouter([TX.reputation % vue[0].reputation, TX.reputation_aide])
	if demandee != "":
		var id := demandee
		demandee = ""
		_ouvrir.call_deferred(id)
	vue.sort_custom(func(a, b): return a.attitude < b.attitude if a.attitude != b.attitude else a.nom < b.nom)
	var tendues := vue.filter(func(n): return n.palier in [Nations.R.PALIERS[2], Nations.R.PALIERS[3]])
	if not tendues.is_empty():
		intertitre(TX.tension)
		for n in tendues:
			_ligne(n, ROUGE)
		intertitre(TX.autres)
	for n in vue:
		if not n in tendues:
			_ligne(n, ENCRE)

func _ligne(n: Dictionary, couleur: Color) -> void:
	ajouter([TX.ligne % [n.nom, n.attitude, n.palier], TX.aide % [Interface.nombre(n.pop), Interface.nombre(n.guerriers)],
		_ouvrir.bind(n.id), couleur])

func _ouvrir(id: String) -> void:
	ouvrir_detail(_detail_de(id))

func _detail_de(id: String) -> Array:
	var camp := _camp()
	var n: Dictionary = Nations.vue(monde(), camp).filter(func(x): return x.id == id)[0]
	var lignes := [[n.nom, "", null, ROUGE, 20],
		TX.pop % [Interface.nombre(n.pop), Interface.nombre(n.guerriers)],
		TX.attitude % [n.attitude, n.palier]]
	if n.pression > 0:
		lignes.append(TX.pression % n.pression)
	lignes.append(TX.aucun if n.traites.is_empty() else TX.traites % ", ".join(n.traites.map(func(k): return TX.clauses.get(k, k))))
	if n.monopole != "":
		lignes.append(TX.monopole % (TX.vous if n.monopole == camp else Lecture.nom_du_camp(monde(), n.monopole)))
	lignes.append([TX.ordres, "", null, ROUGE, 20])
	var ici = Commun.ici(monde(), camp)
	for mode_ in ["emissaire", "rencontre"]:
		var d := {"nation": id, "mode": mode_}
		var t: String = TX[mode_] % int(Nations.VISITES[mode_].or) if TX[mode_].contains("%") else TX[mode_]
		lignes.append(_ordre(t, TX[mode_ + "_aide"],
			Nations.refus_visite(monde(), camp, d, ici), "nations_visite", d))
	for k in ["commerce", "frontiere", "alliance", "cession", "monopole"]:
		var d := {"nation": id, "clause": k}
		var aide: String = TX.proposer_aide % int(Nations.ATTITUDE_REQUISE[k])
		lignes.append(_ordre(TX.proposer % TX.clauses[k], aide + (" " + TX.aides[k] if TX.aides.has(k) else ""),
			Nations.refus_traite(monde(), camp, d), "nations_traite", d))
	for o in Nations.CADEAUX:
		var d := {"nation": id, "clause": "cadeaux", "or": o}
		lignes.append(_ordre(TX.cadeaux % o, TX.aides.cadeaux, Nations.refus_traite(monde(), camp, d), "nations_traite", d))
	return lignes

# Un ordre possible se clique ; sinon il reste lisible, grisé, avec sa raison.
func _ordre(t: String, aide: String, refus: String, type: String, d: Dictionary) -> Array:
	if refus != "":
		return [t, refus, null, Color(ENCRE, 0.45)]
	return [t, aide, _envoyer.bind(type, d)]

func _envoyer(type: String, d: Dictionary) -> void:
	if pilote != null:
		pilote.envoyer(type, d)
	fermer_detail()
