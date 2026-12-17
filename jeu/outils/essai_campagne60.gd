extends SceneTree

func _initialize():
	call_deferred("essai")

func essai():
	var jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	var t=load("res://controle.gd").new()
	jeu.add_child(t)
	t.jeu=jeu
	jeu.essai=t
	await t.repos()
	if not jeu.pont.pret:
		quit(2)
		return
	var chef: int=jeu.choix
	var c=jeu.terrain
	t.touche(KEY_I)
	await t.photo("revue")
	var r=jeu.revue
	var u: Dictionary=jeu.troupes[jeu.choix]
	var somme=0
	for n in u.effectifs:
		somme+=n
	t.verifier(r.groupes[0].size()==8 and u.hommes==somme,"Régiments et total")
	t.verifier(r.vitesse>0 and r.vitesse<99,"Allure de la colonne")
	print("Revue ",r.groupes," ",r.vitesse," ",somme)
	await t.cliquer("corps:1")
	await t.photo("pied")
	t.verifier(r.filtre==1 and r.index in r.groupes[1],"Filtre à pied")
	t.touche(KEY_TAB)
	await process_frame
	await process_frame
	t.verifier(r.filtre==2,"Filtre monté")
	t.touche(KEY_DOWN)
	await t.photo("cavalerie")
	t.verifier(r.index in r.groupes[2],"Changement du rang")
	await t.cliquer("force")
	await t.repos()
	t.verifier(jeu.troupes[jeu.choix].allure=="force","Allure modifiée")
	await t.cliquer("norm")
	await t.repos()
	t.verifier(jeu.troupes[jeu.choix].allure=="norm","Retour à la normale")
	await t.cliquer("voir_levee")
	await t.repos()
	t.verifier(not jeu.fiche and jeu.armees.mode=="atelier","Atelier")
	t.touche(KEY_ESCAPE)
	await t.repos()
	t.touche(KEY_U)
	await t.photo("journal")
	await t.cliquer("registre/suivant")
	t.verifier(jeu.registre.agenda.choix==31,"Changement de mois")
	await t.cliquer("registre/precedent")
	t.verifier(jeu.registre.agenda.choix==1,"Mois de départ")
	t.touche(KEY_ESCAPE)
	jeu.proposer("rouen")
	await t.repos()
	jeu.confirmer()
	await t.repos()
	t.touche(KEY_U)
	await t.photo("agenda")
	var a=jeu.registre.agenda
	t.verifier(a.evenements.has(10),"Arrivée prévue au journal")
	await t.cliquer("registre/date/3")
	t.verifier(a.choix==3 and jeu.vitesse==0 and jeu.campagne.jour==0,"Choisir sans lancer le temps")
	t.touche(KEY_DOWN)
	await t.photo("date")
	t.verifier(a.choix==4,"Changer le jour")
	var pas: Dictionary=a.marche(jeu,0)
	if pas.is_empty():
		print("Absence des étapes du trajet")
		quit(1)
		return
	var prevu: Array=pas.ordre.etapes[pas.k]
	await t.cliquer("registre/etape")
	await t.photo("repere")
	t.verifier(c.centre.distance_to(Vector2(prevu[0],prevu[1]))<.01 and jeu.campagne.jour==0,"Repère sans avance")
	t.touche(KEY_U)
	await t.cliquer("registre/date/4")
	await t.cliquer("registre/date_choisie")
	var debut=Time.get_ticks_msec()
	while jeu.vitesse>0 and Time.get_ticks_msec()-debut<45000:
		await process_frame
	t.verifier(jeu.campagne.jour==4 and jeu.vitesse==0 and jeu.troupes[chef].vers=="rouen","Pause au 5 mars en route")
	await t.photo("cinquieme")
	var ecart: float=c.vec(jeu.troupes[chef].p).distance_to(Vector2(prevu[0],prevu[1]))
	print("Écart prévu et réel au 5 mars ",ecart,"   fatigue ",prevu[3]," / ",jeu.troupes[chef].fatigue)
	t.verifier(ecart<.01 and jeu.troupes[chef].fatigue==prevu[3],"Position et fatigue au jour choisi")
	t.touche(KEY_U)
	await t.cliquer("registre/date/15")
	await t.cliquer("registre/date_choisie")
	debut=Time.get_ticks_msec()
	while jeu.vitesse>0 and Time.get_ticks_msec()-debut<65000:
		await process_frame
	t.verifier(jeu.campagne.jour<11 and jeu.troupes[chef].lieu=="rouen" and jeu.vitesse==0,"Arrivée avant l’échéance")
	t.touche(KEY_U)
	await t.photo("registre")
	t.verifier(a.evenements.is_empty(),"Arrivée retirée du calendrier")
	t.touche(KEY_ESCAPE)
	await t.commander({"type":"reprise"})
	var k=jeu.conseil
	var depart: Vector2=c.centre
	t.touche(KEY_X)
	await t.repos()
	await create_timer(.65).timeout
	await t.photo("greniers")
	var gr=k.greniers
	if not gr.actif:
		print("Carte des vivres absente")
		quit(1)
		return
	var etat: Dictionary=k.etat
	print("Marchés ",gr.etiquettes.size(),"/",etat.marches.size()," ",gr.etiquettes.keys())
	t.verifier(gr.etiquettes.size()==etat.marches.size() and gr.etiquettes.size()==20,"Étiquettes des 20 marchés")
	for id in gr.etiquettes:
		for autre in gr.etiquettes:
			t.verifier(id==autre or not gr.etiquettes[id].intersects(gr.etiquettes[autre]),"Marchés distincts")
		t.verifier(jeu.vue.cible(gr.etiquettes[id].get_center())=="bourg/"+id,"Marché sélectionnable")
	await t.cliquer("bourg/rouen")
	await t.photo("rouen")
	t.verifier(k.selection().id=="rouen","Choix de Rouen")
	await t.cliquer("bourg/paris")
	await t.cliquer("risque")
	await t.photo("risque")
	t.verifier(gr.etiquettes.keys()==["paris"] and k.jours_de_grains(k.selection())==23,"Paris sous le seuil")
	await t.cliquer("risque")
	await t.cliquer("acte:1")
	await t.repos()
	await t.photo("moulins")
	t.verifier(k.projet.nom=="Moulins" and k.jours_de_grains(k.prevision.ville)==30 and k.prevision.solde==104,"Prévisions des moulins")
	t.touche(KEY_ENTER)
	t.verifier(gr.actif and k.etat.or==700 and jeu.campagne.or==700,"Aucune dépense sur la carte")
	await t.cliquer("dossier")
	await t.photo("decision")
	t.verifier(not gr.actif and k.visible and k.page=="marches" and k.selection().id=="paris" and k.projet.nom=="Moulins","Dossier lié")
	t.touche(KEY_ESCAPE)
	t.touche(KEY_ESCAPE)
	t.verifier(not k.visible and c.centre.distance_to(depart)<.01 and c.zoom==3 and jeu.campagne.or==700,"Retour sans dépense")
	t.touche(KEY_P)
	await process_frame
	await process_frame
	t.clic(c.ecran(jeu.villes.rouen.p),MOUSE_BUTTON_LEFT)
	await t.cliquer("marchand")
	await t.repos()
	await process_frame
	t.verifier(gr.actif and k.selection().id=="rouen","Marché depuis une fiche de ville")
	t.touche(KEY_X)
	await t.repos()
	t.verifier(not gr.actif and not k.visible,"Sortie du registre économique")
	t.sauver("suivi60",{"erreurs":t.erreurs,"jour":jeu.campagne.jour})
	print("Fin du contrôle ",t.erreurs)
	t.fini=true
	quit(0 if t.erreurs.is_empty() else 1)
