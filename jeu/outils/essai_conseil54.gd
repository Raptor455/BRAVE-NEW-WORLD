extends "res://outils/essai_conseil.gd"

# Démarrage hors ligne, profil jetable uniquement. En mode graphique les
# commandes utilisent les vraies zones de clic de la scène comme au parcours V37.
const Intendance := preload("res://intendance.gd")
var bilan := {"temoins":[]}

func choisir(cle: String):
	if DisplayServer.get_name()=="headless":
		conseil.agir(cle)
		await process_frame
	else:
		await bouton(cle)

func comparer(ancien, natif, cle: String):
	if ancien is Dictionary:
		for k in ancien:
			if not natif.has(k):
				verifier(false,cle+" · champ absent "+k)
			elif k=="numero":
				# Les numéros sont attribués à chaque consultation, ils ne
				# persistent pas. Comparer les autorisations correspondantes.
				verifier((ancien[k]>=0)==(natif[k]>=0),cle+" · disponibilité")
			else:
				comparer(ancien[k],natif[k],cle+"/"+k)
	elif ancien is Array:
		verifier(ancien.size()==natif.size(),cle+" · effectif")
		for i in mini(ancien.size(),natif.size()):
			comparer(ancien[i],natif[i],cle+"/"+str(i))
	elif cle.ends_with("/reserve") and ancien!=null:
		# Le témoin est passé par un aller-retour JSON. Seul le quotient
		# non arrondi admet une tolérance, inférieure à un milliardième de jour.
		verifier(natif!=null and absf(ancien-natif)<1e-12,cle+" · quotient de réserve")
	else:
		verifier(ancien==natif,cle+" · "+str(ancien)+" ≠ "+str(natif))

# Optionnel, lots web et Godot capturés sur le même état de campagne.
func temoins(chemin: String):
	var lots = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	verifier(lots is Array and not lots.is_empty(),"Témoins absents")
	for lot in lots:
		var brut: Dictionary = lot.natif
		verifier(not brut.has("solde") and not brut.finances.has("horizon") and
			not brut.marches[0].has("prix") and not brut.armee[0].has("lignes"),"Flux bruts "+lot.nom)
		Intendance.appliquer(brut)
		Intendance.apercu(brut.apercu,brut)
		for k in ["solde","finances","marches","armee","etats"]:
			comparer(lot.web[k],brut[k],lot.nom+"/"+k)
		comparer(lot.web.apercu.solde,brut.apercu.solde,"Aperçu "+lot.nom)
		for k in ["stock","manque","prix","perdu","ordre","perte"]:
			comparer(lot.web.apercu.ville[k],brut.apercu.ville[k],"Aperçu "+lot.nom+"/"+k)
		bilan.temoins.append({"nom":lot.nom,"solde":brut.solde,"horizon":brut.finances.horizon,
			"marches":brut.marches.size(),"armees":brut.armee.size(),"frais":brut.intendance.frais})

func parcours():
	if OS.has_environment("BNW_ETALON"):
		temoins(OS.get_environment("BNW_ETALON"))
		if not erreurs.is_empty():
			quit(1)
			return
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil = jeu.conseil
	await repos()
	if not jeu.pont.pret:
		push_error("Liaison indisponible")
		quit(2)
		return
	jeu.action("paris")
	jeu.pont.ajouter({"type":"ordre","id":jeu.campagne.chefs[0],"vers":"rouen"})
	await repos()
	touche(KEY_G)
	await repos()
	if not conseil.visible or not conseil.etat.has("intendance"):
		push_error("Le Conseil ne reçoit pas les registres bruts.")
		quit(2)
		return
	var e: Dictionary = conseil.etat
	var b: Dictionary = e.intendance
	var id: String = e.armee[0].id
	var depart_gestion: int = e.generation
	verifier(e.marches[0].id=="paris" and b.fragiles==1 and b.disettes==0,"Paris sous un mois de réserve")
	verifier(b.dehors>0 and b.frais[0]>0 and b.frais[1]==0 and b.frais[2]==2*b.frais[0],"Train d’une armée en marche")
	verifier(e.armee[0].autonomie==[35,28,48],"Rations à stock constant")
	bilan.avant = {"or":e.or,"solde":e.solde,"frais":b.frais,"jours":e.armee[0].autonomie,"regiments":b.dehors,
		"paris":conseil.jours_de_grains(e.marches[0]),"fragiles":b.fragiles,"date":e.date,"cloture":e.cloture}
	await choisir("page:vivres")
	await photo("54-vivres")
	await choisir("suivant")
	verifier(conseil.debut==5,"Deuxième page des réserves")
	await choisir("precedent")
	await choisir("train:1")
	touche(KEY_ENTER)
	verifier(conseil.mode_train==1 and conseil.projet.is_empty() and conseil.etat.generation==depart_gestion,"Comparer sans signer")
	await choisir("train:2")
	await photo("54-trains")
	await choisir("vivres:"+id)
	verifier(conseil.page=="armee" and conseil.selection().id==id and conseil.projet.nom=="Magasins mobiles","Préparation sur la bonne armée")
	touche(KEY_ESCAPE)
	touche(KEY_V)
	verifier(conseil.page=="vivres" and conseil.mode_train==0 and conseil.etat.generation==depart_gestion,"Retour au train actuel sans signature")
	await choisir("marche:paris:barre")
	verifier(conseil.page=="marches" and conseil.selection().id=="paris","Le graphique ouvre le marché choisi")
	await choisir("acte:1")
	await repos()
	var cout: Dictionary = conseil.estimation()
	var jours: int = conseil.jours_de_grains(conseil.prevision.ville)
	verifier(cout.cout==60 and cout.apres==640 and jours>bilan.avant.paris,"Gain de réserve des moulins")
	await photo("54-moulins")
	await choisir("signer")
	await repos()
	verifier(conseil.jours_de_grains(conseil.selection())==jours and conseil.etat.or==640 and
		conseil.etat.finances.ateliers==1 and conseil.etat.solde==cout.solde,"Concordance avec le chantier signé")
	touche(KEY_V)
	await photo("54-apres")
	bilan.apres = {"or":conseil.etat.or,"solde":conseil.etat.solde,"paris":jours,"fragiles":conseil.etat.intendance.fragiles}
	await choisir("train:2")
	await choisir("vivres:"+id)
	await choisir("signer")
	await repos()
	verifier(conseil.etat.intendance.mode==2 and conseil.selection().lignes[2].valeur=="48 jours" and
		conseil.selection().actes.all(func(a): return a.numero<0),"Magasins mobiles signés et autres actes bloqués")
	bilan.train = {"nom":conseil.selection().titre,"or":conseil.etat.or,"solde":conseil.etat.solde}
	touche(KEY_G)
	verifier(not conseil.visible and jeu.vitesse==0 and jeu.campagne.jour==0,"Retour en pause le même jour")
	bilan.erreurs = erreurs
	var rapport := FileAccess.open(dossier.path_join("conseil-54.json"),FileAccess.WRITE)
	rapport.store_string(JSON.stringify(bilan))
	rapport.close()
	print("Conseil V54 ",bilan)
	quit(0 if erreurs.is_empty() else 1)
