extends "res://affichage/ecrans/fenetre.gd"

# Écran Colonies (ouvert par le Menu) : vos établissements d'Amérique, vos forts, et
# vos armées arrêtées en Amérique, qui peuvent fonder ou bâtir. Un seul bouton
# permanent (✕) ; chaque ligne s'ouvre sur son détail, et les gestes y sont des lignes
# qu'on clique (grisées par leur raison en infobulle quand elles ne peuvent agir).
# Lit l'état par simulation/colonisation.gd, envoie les ordres par pilote.envoyer.

const Colonisation = preload("res://simulation/colonisation.gd")
const Possessions = preload("res://simulation/possessions.gd")
const R = preload("res://simulation/colonisation_regles.gd")
const Lecture = preload("res://affichage/lecture.gd")
const Interface = preload("res://affichage/interface.gd")
const Registre = preload("res://commandes/registre.gd")
const Commande = preload("res://commandes/commande.gd")
const IA = preload("res://simulation/colonisation_ia.gd")
const Nations = preload("res://simulation/nations.gd")
const Marche = preload("res://simulation/marche.gd")

const TX := {
	"titre": "Colonies",
	"vos_colonies": "Vos établissements",
	"vos_forts": "Vos forts",
	"vos_armees": "Vos armées en Amérique",
	"aucune": "Aucune colonie encore. Une armée arrêtée en Amérique peut fonder sur un site libre à 40 km au plus.",
	"aucune_armee": "Aucune armée arrêtée en Amérique.",
	"ligne": "%s · %s · %s hab.",
	"fort": "%s · %s · garnison %s",
	"armee": "%s · %s",
	"detail": "%s · %s habitants",
	"geste": "▸ %s",
	"paliers": {"ferme": "ferme", "village": "village", "bourg": "bourg", "ville": "ville"},
	"niveaux": {"blockhaus": "blockhaus", "palissade": "fort à palissade", "bastion": "fort bastionné"},
	"grenier": "Grenier %d / %d · ce mois : récolte %d, apports %d, consommation %d",
	"disette": "Disette : plus personne ne vient tant que le grenier est vide.",
	"guerre": "En guerre avec la nation dont il occupe les terres : sans fort, il se vide chaque mois.",
	"terres": "Sur les terres des %s : %s, %s.",
	"cession": "cession obtenue",
	"sans_cession": "sans cession",
	"traite": "traité de commerce",
	"sans_traite": "pas de traité",
	"revenu": "Rapporte %s or par mois.",
	"vivres": "Livrer des vivres · %d or",
	"accueil": "Accueillir %d habitants · %d or",
	"palissade": "Élever une palissade · %d or",
	"fonder": "Fonder %s (%d km) · %d or",
	"bâtir": "Bâtir un %s · %d or, %d jours",
	"chantier": "Chantier : %s, encore %d jours",
	"ordre": "Ordre donné.",
	"refuse": "Ordre refusé : %s",
	"aucun_site": "Aucun site libre à moins de 40 km.",
	"reconnaitre": "Reconnaissance : %s · %s",
	"terres_de": "terres des %s",
	"sans_nation": "aucune nation",
	"zone_de": "zone %s",
	"zone_contestee": "zone disputée",
	"hors_zone": "hors des zones",
	"nation_etat": {"guerre": "en guerre avec vous", "cession": "cession obtenue", "commerce": "traité de commerce"},
	"meilleur_site": "Aller au meilleur site : %s (%d km)",
	"aucun_meilleur": "Aucun site où fonder à moins de %d km.",
	"lever": "Lever des colons ou des explorateurs",
	"lever_titre": "Lever au port",
	"lever_aide": "Colons : %d hommes, %d or. Explorateurs : %d hommes, %d or, en Amérique seulement.",
	"lever_colons": "Colons à %s",
	"lever_explo": "Explorateurs à %s",
	"fonder_ici": "Fonder une ferme ici avec les colons",
	"rejoindre": "Les colons rejoignent %s",
	"explorer": "Explorer seuls : %s",
	"oui_non": ["non", "oui"],
	"mandat": "Mandat : %s · ventes %d or, aides %d or",
	"modes": {"libre": "gestion directe", "secours": "garantir les réserves", "export": "vendre les surplus"},
	"mandat_secours": "Garantir les réserves (achats sous 2 mois, garde 100 or)",
	"mandat_export": "Vendre les surplus (1 mois de vivres dès 3 en réserve)",
	"mandat_libre": "Révoquer le mandat",
	"abandon": "Abandonner le chantier (l'or n'est pas rendu)",
	"vos_villes": "Vos villes d'Amérique",
	"ville": "%s · %s · contestation %d",
	"ville_rupture": "%s · soulèvement, sécession le %s",
	"ville_independante": "%s · indépendante",
	"institution": "Institution : %s · production exportable %d %%",
	"contestation": "Contestation %d / 100. À 85, les envois cessent : trois mois pour redescendre sous 70 ou signer l'amnistie.",
	"actes": {"direct": "Gouverneur · %d or", "assemblee": "Assemblée locale · %d or", "compagnie": "Compagnie à privilège · %d or",
		"foire": "Foire franche · %d or", "amnistie": "Signer l'amnistie · %d or"},
	"effets": "Assemblée : contestation −22 puis −4 par mois, envois −20 %. Compagnie : envois +20 %, contestation +5 par mois. Foire franche : contestation −12 puis −4 par mois, envois +15 % trois mois. Amnistie : arrête la révolte et installe une assemblée.",
	"autres_villes": "… et %d autres villes",
	"decouvertes": "Découvertes : %d sur %d",
	"decouverte": "%s · %s",
}

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func _camp() -> String:
	return Lecture.camp_du_joueur(monde(), joueur(), mode())

func montrer_liste() -> void:
	titre.text = TX.titre
	var m = monde()
	if m == null:
		return
	var camp := _camp()
	var et := Colonisation.etablissements(m)
	var ids := et.keys()
	ids.sort()
	intertitre(TX.vos_colonies)
	var aucune := true
	for id in ids:
		var v: Dictionary = et[id]
		if v.camp != camp:
			continue
		aucune = false
		var couleur := ROUGE if v.famine or v.exode else ENCRE
		ajouter([TX.ligne % [v.nom, TX.paliers[v.palier], Interface.nombre(v.pop)], "", func(): ouvrir_detail(_detail_colonie(id)), couleur])
	if aucune:
		ajouter([TX.aucune, "", null, Color(ENCRE, 0.7), 16])
	var forts := Colonisation.forts(m)
	var fids := forts.keys()
	fids.sort()
	var titre_forts := false
	for id in fids:
		var f: Dictionary = forts[id]
		if f.camp != camp:
			continue
		if not titre_forts:
			intertitre(TX.vos_forts)
			titre_forts = true
		ajouter(TX.fort % [f.nom, TX.niveaux[f.niveau], Interface.nombre(f.garnison)])
	intertitre(TX.vos_armees)
	var armees := 0
	for a in Lecture.armees_du_camp(m, camp):
		var p: Array = m.DOMAINES["marche"].position(m, a.id)
		var en_marche: bool = m.DOMAINES["marche"].en_marche(m, a.id) and not Colonisation.explore(m, a.id)
		if a.place or p.is_empty() or en_marche or not Colonisation.en_amerique(p[0], p[1]):
			continue
		armees += 1
		ajouter([TX.armee % [a.nom, a.ou], "", func(): ouvrir_detail(_detail_armee(a))])
	if armees == 0:
		ajouter([TX.aucune_armee, "", null, Color(ENCRE, 0.7), 16])
	if mode() == "couronne":
		ajouter([TX.geste % TX.lever, "", func(): ouvrir_detail(_detail_lever()), ROUGE])
		var villes := Possessions.villes(m, camp)
		if not villes.is_empty():
			intertitre(TX.vos_villes)
		for v in villes.slice(0, 8):
			var f: Dictionary = v.fiche
			var t: String = TX.ville_independante % v.nom if f.independante else \
				TX.ville_rupture % [v.nom, m.DOMAINES["temps"].texte_date(f.rupture * 30.0)] if f.rupture > 0 else \
				TX.ville % [v.nom, Possessions.STATUTS[f.statut], f.liberte]
			var id: String = v.id
			ajouter([t, "", func(): ouvrir_detail(_detail_ville(id)), ROUGE if f.rupture > 0 or f.liberte >= 65 else ENCRE])
		if villes.size() > 8:
			ajouter([TX.autres_villes % (villes.size() - 8), "", null, Color(ENCRE, 0.7), 16])
	var dec := Colonisation.decouvertes(m)
	var nb: int = Colonisation.donnees().decouvertes.size()
	ajouter([TX.decouvertes % [dec.size(), nb], "", func(): ouvrir_detail(_detail_decouvertes()) if not dec.is_empty() else null])

func _detail_lever() -> Array:
	var T = Colonisation.Troupes.Regles
	var c: Dictionary = T.type_de("colons")
	var e: Dictionary = T.type_de("explorateurs")
	var l := [[TX.lever_titre, "", null, ROUGE, 20], [TX.lever_aide % [c.hommes, c.prix, e.hommes, e.prix], "", null, Color(ENCRE, 0.7), 16]]
	var ports := Colonisation.ports_de_levee(monde(), _camp())
	var amerique := ports.filter(func(p): return p.amerique).slice(0, 4)
	for p in amerique:
		l.append(_geste(TX.lever_colons % p.nom, "lever", {"lieu": p.id, "type": "colons"}))
		l.append(_geste(TX.lever_explo % p.nom, "lever", {"lieu": p.id, "type": "explorateurs"}))
	for p in ports.filter(func(p): return not p.amerique).slice(0, 6 - amerique.size()):
		l.append(_geste(TX.lever_colons % p.nom, "lever", {"lieu": p.id, "type": "colons"}))
	return l

func _detail_ville(id: String) -> Array:
	var m = monde()
	var f := Possessions.fiche(m, id)
	var l := [[str(m.DOMAINES["carte"].lieu(id).nom), "", null, ROUGE, 20],
		TX.institution % [Possessions.STATUTS[f.statut], roundi(Possessions.part(m, id) * 100.0)],
		[TX.contestation % f.liberte, "", null, ENCRE, 16], [TX.effets, "", null, Color(ENCRE, 0.7), 16]]
	for k in ["direct", "assemblee", "compagnie", "foire", "amnistie"]:
		if k == f.statut or (k == "amnistie" and f.rupture == 0):
			continue   # seuls les gestes possibles
		l.append(_geste(TX.actes[k] % Possessions.COUTS[k], "possession", {"lieu": id, "acte": k}))
	return l

func _detail_decouvertes() -> Array:
	var l := [[TX.decouvertes % [Colonisation.decouvertes(monde()).size(), Colonisation.donnees().decouvertes.size()], "", null, ROUGE, 20]]
	for d in Colonisation.decouvertes(monde()):
		l.append([TX.decouverte % [d.nom, Lecture.nom_du_camp(monde(), d.camp)], d.texte])
	return l

func _detail_colonie(id: String) -> Array:
	var m = monde()
	var v := Colonisation.etablissement(m, id)
	var l := [[v.nom, "", null, ROUGE, 20], TX.detail % [TX.paliers[v.palier], Interface.nombre(v.pop)]]
	var b := Colonisation.budget(m, id)
	l.append(TX.grenier % [b.stock, b.plafond, b.recolte, b.apports, b.besoin])
	if v.famine:
		l.append([TX.disette, "", null, ROUGE])
	var n = Colonisation.nation(m, id)
	if n is Dictionary:
		if n.guerre:
			l.append([TX.guerre, "", null, ROUGE])
		else:
			var nat = m.DOMAINES["nations"]
			var f: String = nat.nation_en(v.x, v.y)
			l.append(TX.terres % [str(nat.fiches().get(f, {}).get("nom", f)), TX.cession if n.cession else TX.sans_cession, TX.traite if n.commerce else TX.sans_traite])
	var rev := Colonisation.revenu_de(v)
	l.append(TX.revenu % String.num(rev, 1).replace(".", ","))
	if v.palier == "ville":
		return l
	var d := {"etablissement": id}
	l.append(_geste(TX.vivres % R.cout_vivres(v.pop), "livrer_vivres", d))
	l.append(_geste(TX.accueil % [R.ACCUEIL.pop, R.ACCUEIL.or], "accueillir", d))
	l.append(_geste(TX.palissade % R.PALISSADE.or, "palissade", d))
	var md := Colonisation.mandat(m, id)
	l.append(TX.mandat % [TX.modes[md.mode], md.ventes, md.depenses])
	for k in ["secours", "export"]:
		var mode: String = "libre" if md.mode == k else k
		l.append(_geste(TX["mandat_" + mode], "mandat", {"etablissement": id, "mode": mode}))
	return l

func _detail_armee(a: Dictionary) -> Array:
	var m = monde()
	var l := [[a.nom, "", null, ROUGE, 20], a.ou]
	var d := {"armee": a.id}
	if not Colonisation.regiments(m, a.id, "colons").is_empty():
		l.append(_geste(TX.fonder_ici, "fonder_colons", d))
		var v := Colonisation.village_a_rejoindre(m, a.id)
		if v != "":
			l.append(_geste(TX.rejoindre % Colonisation.etablissement(m, v).nom, "rejoindre", d))
	if not Colonisation.regiments(m, a.id, "explorateurs").is_empty():
		var oui := Colonisation.explore(m, a.id)
		l.append(_geste(TX.explorer % TX.oui_non[int(oui)], "explorer", {"armee": a.id, "oui": not oui}))
	if Colonisation.sans_combat(m, a.id):
		return l
	var vu := _reconnaissance(m, a)
	if vu != "":
		l.append([vu, "", null, Color(ENCRE, 0.7)])
	var sites := Colonisation.sites_a_portee(m, a.id)
	if sites.is_empty():
		l.append([TX.aucun_site, "", null, Color(ENCRE, 0.7)])
		# Comme l'ancien jeu (bloc 126, coBest) : le site libre le plus proche où fonder.
		var b := IA.meilleur_site(m, _camp_de(m, a.id), a.id)
		if b.is_empty():
			l.append([TX.aucun_meilleur % roundi(IA.SITE_MAX), "", null, Color(ENCRE, 0.7)])
		else:
			var p := Marche.position(m, a.id)
			var km := Vector2(b.x - p[0], b.y - p[1]).length() if p.size() == 2 else 0.0
			l.append(_geste(TX.meilleur_site % [str(Lecture.lieu(b.id).get("nom", b.id)), roundi(km)], "marcher",
				{"armee": a.id, "x": b.x, "y": b.y}))
	for s in sites:
		l.append(_geste(TX.fonder % [s.nom, roundi(s.km), R.POSTE.or], "fonder", {"armee": a.id, "site": s.id}))
	var ch := Colonisation.chantier(m, a.id)
	if not ch.is_empty():
		l.append(TX.chantier % [TX.niveaux[ch.niveau], ch.reste])
		l.append(_geste(TX.abandon, "abandonner_chantier", {"armee": a.id}))
	else:
		var p := Colonisation.chantier_possible(m, a.id)
		if not p.is_empty():
			var c := Colonisation.cout_chantier(m, a.id, p.niveau, p.depuis)
			l.append(_geste(TX["bâtir"] % [TX.niveaux[p.niveau], c.or, c.jours], "batir_fort", {"armee": a.id}))
	return l

# Reconnaître le site où se tient l'armée (bloc 160, etScout) : la nation dont ce sont les
# terres et ce qu'elle pense du camp, la zone de colonisation qui le couvre.
func _reconnaissance(m, a: Dictionary) -> String:
	var p := Marche.position(m, a.id)
	if p.size() != 2:
		return ""
	var f := Nations.nation_en(p[0], p[1])
	var nation: String = TX.sans_nation
	if f != "":
		nation = TX.terres_de % Nations.nom_de(f)
		var v = Nations.nation_pour_colonie(m, _camp_de(m, a.id), p[0], p[1])
		for k in ["guerre", "cession", "commerce"]:
			if v is Dictionary and v.get(k, false):
				nation += " (" + TX.nation_etat[k] + ")"
				break
	var z := Colonisation.zone(m, p[0], p[1])
	var zone: String = TX.hors_zone
	if z.contestee:
		zone = TX.zone_contestee
	elif z.puissance != "":
		zone = TX.zone_de % Lecture.nom_du_camp(m, z.puissance)
	return TX.reconnaitre % [nation, zone]

func _camp_de(m, armee: String) -> String:
	return str(m.DOMAINES["troupes"].armee(m, armee).get("camp", ""))

# Un geste : ligne cliquable qui envoie l'ordre, ou ligne grisée avec la raison du refus
# (celle de la commande elle-même, telle que la partie la donnerait).
func _geste(t: String, type: String, d: Dictionary) -> Array:
	var raison = Registre.regle(type).refus(monde(), Commande.creer(type, joueur(), monde().tick, d))
	if not raison is String or raison != "":
		return [TX.geste % t, str(raison), null, Color(ENCRE, 0.45)]
	return [TX.geste % t, "", _envoyer.bind(type, d), ROUGE]

func _envoyer(type: String, d: Dictionary) -> void:
	if pilote == null:
		return
	var refus: String = pilote.envoyer(type, d)
	ouvrir_detail([[TX.ordre if refus == "" else TX.refuse % refus, "", null, ROUGE]])
