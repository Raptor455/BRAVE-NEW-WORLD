extends SceneTree

# Facultatif, BNW_FIXTURES désigne les cas dirigés de valider-buts.cjs.
# L'essai se déroule sur un profil vierge et ne remplace aucun point existant.
var j
var t
var b
var rep := OS.get_environment("BNW_FIXTURES")

func _initialize():
	call_deferred("essai")

func touche(k: Key):
	var ev := InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func action(cle: String):
	await process_frame
	await RenderingServer.frame_post_draw
	for zone in b.zones:
		if zone[1]==cle:
			var ev := InputEventMouseButton.new()
			ev.button_index=MOUSE_BUTTON_LEFT
			ev.pressed=true
			ev.position=zone[0].get_center()
			root.push_input(ev,true)
			ev.pressed=false
			root.push_input(ev,true)
			await t.repos()
			return
	t.verifier(false,"Commande absente "+cle)

func ouvrir():
	touche(KEY_F3)
	await t.repos()
	t.verifier(b.visible and not b.attente and b.etat.get("actif",false),"F3 ouvre les buts")

func charger(nom: String):
	var partie := FileAccess.get_file_as_string(rep.path_join(nom+".json"))
	var f := FileAccess.open(j.POINT,FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":1,"partie":partie}))
	f.close()
	await t.commander({"type":"charger","empreinte":partie.sha256_text(),
		"etape":{"centre":[0,0],"zoom":3,"choix":j.choix,"journal":[]}})

func essai():
	var sortie := OS.get_environment("BNW_MESURES")
	if OS.get_environment("BNW_PROFIL_ISOLE")!="oui" or sortie.is_empty() or FileAccess.file_exists("user://essai-1607-v1.json"):
		push_error("Dossier BNW_MESURES et profil de test vierge requis")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	create_timer(240).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	t=load("res://controle.gd").new()
	j.add_child(t)
	t.jeu=j
	j.essai=t
	b=j.buts
	await t.repos()
	if not j.pont.pret:
		quit(2)
		return
	await ouvrir()
	if not b.visible or not b.etat:
		quit(1)
		return
	t.verifier(b.etat.score==3 and b.etat.objectifs.size()==5 and j.vitesse==0,"Cinq buts de France")
	await t.photo("buts-france")
	touche(KEY_DOWN)
	t.verifier(b.selection_but==1,"Sélection au clavier")
	await action("but/2")
	await t.photo("pre-carre")
	await action("page/1")
	t.verifier(b.etat.rangs.size()==5 and b.etat.rangs[b.rival].pays=="esp","Classement des puissances")
	await t.photo("classement")
	touche(KEY_RIGHT)
	t.verifier(b.page==2,"Échéances")
	await t.photo("echeances")
	touche(KEY_TAB)
	await action("ville/lille")
	t.verifier(not b.visible and j.terrain.ecran(j.villes.lille.p).distance_to(j.terrain.MILIEU)<1.,"Situer Lille")
	t.verifier(j.campagne.or==700 and j.campagne.jour==0,"Aucun coût et pas d'ordre automatique")
	await t.commander({"type":"depart","mode":"couronne","pays":"esp","difficulte":"normal"})
	if j.campagne.pays=="esp":
		await ouvrir()
		t.verifier(b.etat.score==47 and b.etat.faits==2,"Situation espagnole")
		await action("but/1")
		await t.photo("buts-espagne")
		touche(KEY_ESCAPE)
		await t.commander({"type":"depart","mode":"couronne","pays":"fra","difficulte":"normal"})
	else:
		t.verifier(false,"Choix de l’Espagne")
	if rep:
		await charger("annales")
		await ouvrir()
		await action("page/1")
		t.verifier(b.etat.courbe.size()==2,"Les annales comparent deux années")
		await t.photo("annales")
		touche(KEY_ESCAPE)
		await charger("capitale")
		await ouvrir()
		t.verifier(b.etat.capitale==30 and b.page==2,"Alerte pour Paris")
		await t.photo("capitale")
		touche(KEY_F3)
		await charger("defaite")
		t.verifier(b.visible and b.etat.fin and not b.etat.poursuite and j.campagne.arret,"Défaite définitive")
		await t.photo("defaite")
		touche(KEY_ESCAPE)
		await charger("utrecht")
		t.verifier(b.visible and b.etat.raison=="1713" and b.etat.poursuite,"Utrecht")
		await t.photo("utrecht")
		await action("libre")
		touche(KEY_ESCAPE)
		t.verifier(b.visible and b.confirmer=="" and j.campagne.arret,"Annulation de la poursuite")
		await action("libre")
		await action("oui")
		t.verifier(not b.visible and j.campagne.suivi.libre and not j.campagne.arret,"Poursuite sans limite de date")
		await ouvrir()
		t.verifier(b.etat.archive.score==3,"Le verdict signé reste disponible")
		await action("page/2")
		await t.photo("poursuite")
		touche(KEY_ESCAPE)
		await charger("offre")
		t.verifier(b.visible and b.etat.offre,"Triomphe possible")
		await t.photo("offre-triomphe")
		await action("conclure")
		await action("oui")
		t.verifier(b.etat.fin and b.etat.verdict=="Triomphe" and j.campagne.arret,"Signature du triomphe")
		await t.photo("triomphe")
		await action("nouvelle")
		t.verifier(j.depart.visible and not b.visible,"Retour au choix de la puissance")
	t.fini=true
	t.sauver("parcours-buts",{"erreurs":t.erreurs,"cas_diriges":not rep.is_empty()})
	print("Buts et verdicts ",t.erreurs)
	quit(0 if t.erreurs.is_empty() else 1)
