extends "res://outils/essai_conseil.gd"

# Complément au parcours de référence. Godot reçoit des saisies et des clics
# réels de la scène. Les deux dépenses vérifiées restent dans le profil d’essai.
func raccourci():
	var e := InputEventKey.new()
	e.keycode = KEY_F
	e.ctrl_pressed = true
	e.pressed = true
	jeu._input(e)
	e.pressed = false
	jeu._input(e)

func ecrire(s: String):
	for lettre in s:
		var e := InputEventKey.new()
		e.unicode = lettre.unicode_at(0)
		e.keycode = KEY_G if lettre=="g" else KEY_NONE
		e.pressed = true
		jeu._input(e)
		e.pressed = false
		jeu._input(e)

func parcours():
	jeu = load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	conseil = jeu.conseil
	await repos()
	if not jeu.pont.pret:
		push_error("Simulation indisponible")
		quit(2)
		return
	jeu.action("paris")
	await process_frame
	touche(KEY_G)
	await repos()
	if not conseil.visible or conseil.etat.is_empty():
		push_error("Conseil indisponible")
		quit(2)
		return
	var depart_gestion: int = conseil.etat.generation
	var base: Array = conseil.etat.finances.horizon.duplicate()
	await bouton("acte:1")
	var reserves: Dictionary = conseil.estimation()
	verifier(reserves.horizon==[700,792,884,976] and reserves.solde==92 and reserves.ecart==-10,"Coût des réserves sur trois clôtures")
	verifier(conseil.etat.finances.horizon==base and jeu.campagne.or==700,"Simulation sans engagement")
	await photo("45-reserves")
	await bouton("acte:2")
	var foires: Dictionary = conseil.estimation()
	verifier(foires.horizon[3]==1009 and foires.ecart==1,"Foires franches et écart mensuel")
	await photo("45-foires")
	touche(KEY_ESCAPE)
	verifier(conseil.estimation().is_empty() and conseil.etat.generation==depart_gestion,"Annulation et comparaison sans commande supplémentaire")
	await bouton("acte:1")
	touche(KEY_ENTER)
	await repos()
	verifier(conseil.etat.finances.horizon.map(func(v): return int(v))==reserves.horizon and conseil.etat.solde==reserves.solde,"Projection conforme après signature")
	await bouton("page:marches")
	var avant: int = conseil.etat.generation
	raccourci()
	await photo("45-marches")
	var villes: Array = conseil.etat.marches
	var totaux := {"tous":villes.size()}
	verifier(conseil.catalogue and conseil.saisie and villes.size()==20,"Accès au catalogue par Ctrl + F")
	await bouton("critere:reserve")
	var attente_grains := villes.filter(func(v): return v.stock[0]<v.besoin[0])
	totaux.reserve = conseil.resultats().size()
	verifier(totaux.reserve==attente_grains.size(),"Couverture de moins d’un mois")
	await photo("45-priorites")
	await bouton("critere:ports")
	totaux.ports = conseil.resultats().size()
	verifier(totaux.ports==villes.filter(func(v): return v.etat=="Port ouvert").size(),"Ports ouverts")
	await bouton("critere:atelier")
	totaux.atelier = conseil.resultats().size()
	verifier(totaux.atelier==villes.filter(func(v): return v.actes.size()>1 and v.actes[1].numero>=0).size(),"Ateliers accessibles")
	await bouton("critere:tous")
	await bouton("trier")
	verifier(conseil.alphabetique and conseil.resultats().size()==20,"Tri des vingt marchés")
	await bouton("suivant")
	verifier(conseil.debut==18,"Deuxième page triée")
	await bouton("chercher")
	ecrire("gzz")
	touche(KEY_ENTER)
	verifier(conseil.visible and conseil.catalogue and conseil.resultats().is_empty(),"Aucune activation sans résultat")
	touche(KEY_ESCAPE)
	verifier(conseil.recherche=="" and conseil.debut==0,"Réinitialisation de la recherche")
	ecrire("ile de france")
	verifier(not conseil.resultats().is_empty() and conseil.resultats().all(func(i): return villes[i].region=="Île-de-France"),"Région sans accents ni traits d’union")
	await photo("45-region")
	await bouton("effacer")
	verifier(conseil.recherche.is_empty(),"Effacement à la souris")
	ecrire("páriss")
	touche(KEY_BACKSPACE)
	verifier(conseil.resultats().size()==1,"Recherche d’un nom et correction au clavier · "+conseil.recherche)
	touche(KEY_ENTER)
	verifier(not conseil.catalogue and conseil.selection().id=="paris","Entrée ouvre la bonne ville malgré le tri")
	if conseil.catalogue:
		quit(2)
		return
	verifier(conseil.etat.generation==avant and jeu.campagne.or==700,"Recherche locale sans dépense")
	await bouton("acte:1")
	await repos()
	var moulins: Dictionary = conseil.estimation()
	verifier(moulins.apres==640 and jeu.campagne.or==700 and moulins.cout==60,"Une seule dépense de construction")
	await photo("45-moulins")
	await bouton("signer")
	await repos()
	verifier(conseil.etat.or==moulins.apres and conseil.etat.solde==moulins.solde,"Coût et solde identiques après signature")
	verifier(conseil.etat.finances.horizon.map(func(v): return int(v))==moulins.horizon,"Coût immédiat déduit une seule fois sur les trois clôtures")
	raccourci()
	await bouton("critere:atelier")
	verifier(not conseil.resultats().any(func(i): return conseil.etat.marches[i].id=="paris"),"Atelier déjà construit exclu des projets")
	touche(KEY_ESCAPE)
	touche(KEY_G)
	verifier(not conseil.visible and jeu.vitesse==0 and jeu.campagne.jour==0,"Retour en pause sans avancer la campagne")
	var bilan := {"erreurs":erreurs,"ville":"Paris","jour":jeu.campagne.jour,"or":jeu.campagne.or,
		"tresor":base,"reserves":reserves,"foires":foires,"moulins":moulins,"marches":totaux}
	var f := FileAccess.open(dossier.path_join("conseil-45.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(bilan))
	f.close()
	print("Conseil V45 ",bilan)
	quit(0 if erreurs.is_empty() else 1)
