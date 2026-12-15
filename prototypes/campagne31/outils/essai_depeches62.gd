extends "res://outils/essai_armees.gd"

# Parcours hors ligne. Aucune armée ni flotte n'est injectée par le contrôle.
func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("BNW_MESURES et BNW_PROFIL_ISOLE=oui requis.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(200).timeout.connect(func():push_error("Délai dépassé");quit(2))
	j = load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var d=j.registre.depeches
	verifier(not d.pauses.has(true),"Pauses facultatives au départ")
	await demande({"type":"marine","ordre":"construire","port":"dieppe","navire":"sloop"})
	appuyer(KEY_T)
	await attente()
	await bouton("opt:train:levee")
	await bouton("mot:name")
	for lettre in "Volontaires du Ponant":
		appuyer(0,lettre.unicode_at(0))
	appuyer(KEY_ENTER)
	await attente()
	await bouton("enregistrer")
	await bouton("lever:larochelle")
	verifier(j.campagne.levees.size()==1 and j.campagne.or==646,"Levée à La Rochelle")
	await bouton("fermer")
	var prochain: int=int(j.campagne.chantiers[0].jours)
	var levee: int=int(j.campagne.levees[0].jours)
	print("Échéances ",j.campagne.chantiers," ",j.campagne.levees)
	appuyer(KEY_U)
	await bouton("registre/depeches")
	verifier(d.actif and j.registre.agenda.evenements.has(prochain),"Chantier au calendrier")
	for i in 4:
		await bouton("registre/pause/"+str(i))
	await capture("courrier")
	print("Réglages ",d.pauses)
	await bouton("registre/date/"+str(maxi(prochain,levee)+1))
	await bouton("registre/date_choisie")
	var limite=Time.get_ticks_msec()+50000
	while j.vitesse>0 and Time.get_ticks_msec()<limite:
		await process_frame
	await attente()
	print("Après la première pause ",j.campagne.jour," ",d.billets)
	verifier(j.campagne.jour==mini(prochain,levee) and d.billets.size()>0 and not j.vitesse,"Arrêt automatique")
	if d.billets.is_empty():
		quit(1)
		return
	await capture("pause")
	appuyer(KEY_Y)
	await capture("lettre")
	await bouton("registre/lire/0")
	verifier(not j.registre.ouvert and j.cartes.examen.get("id")==d.billets[0].lieu,"Lieu concerné")
	await capture("lieu")
	j.cartes.effacer()
	for i in range(int(j.campagne.jour),30):
		await demande({"type":"pas","n":64})
	print("Registre ",j.campagne.jour," ",d.billets)
	verifier(d.billets.size()==3 and d.billets[0].type==2 and j.campagne.jour==30,"Deux constructions et une clôture")
	appuyer(KEY_F5)
	await attente()
	appuyer(KEY_Y)
	await capture("avril")
	await bouton("registre/lire/0")
	verifier(j.conseil.visible,"Conseil après la clôture")
	appuyer(KEY_ESCAPE)
	await attente()
	await demande({"type":"reprise"})
	verifier(d.billets.is_empty(),"Nouvelle campagne sans courrier")
	appuyer(KEY_F9)
	await bouton("session:oui")
	verifier(d.billets.size()==3 and j.campagne.jour==30,"Dépêches conservées au retour")
	print("Courrier restauré ",j.campagne.jour,j.avis,d.billets," ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
