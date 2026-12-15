extends SceneTree

# Sur copie de test uniquement, à 1 600 × 900. Les entrées utilisent les
# libellés et les zones de la scène réellement rendue.
func _initialize():
	if OS.get_environment("BNW_MESURES").is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	call_deferred("parcours")

func parcours():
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
	var c=jeu.terrain
	var b=jeu.vue.bourgs
	var chef: int=jeu.choix
	var second: int=jeu.campagne.chefs[1]
	# À l’échelle des royaumes, le nom de Paris passe près d’Orléans.
	c.situer([0,0],.38)
	await create_timer(.6).timeout
	for id in b.etiquette:
		var nom: Rect2=b.etiquette[id]
		for f in [-.39,0.,.39]:
			t.clic(nom.get_center()+Vector2(nom.size.x*f,0),MOUSE_BUTTON_LEFT)
			t.verifier(jeu.cartes.examen.get("id","")==id,"Nom cliqué à faible zoom "+id)
			jeu.cartes.effacer()
	jeu.action("paris")
	await create_timer(1.2).timeout
	await t.photo("paris")
	t.verifier(b.silhouettes.has("paris") and b.silhouettes.has("rouen"),"Vignettes de Paris et Rouen")
	t.verifier(b.etiquette.has("paris") and b.etiquette.has("rouen"),"Noms accessibles")
	var noms: Array=b.etiquette.keys()
	for id in noms:
		for autre in noms:
			if id!=autre:
				t.verifier(not b.etiquette[id].intersects(b.etiquette[autre]),"Noms séparés")
		t.verifier(jeu.vue.cible(b.etiquette[id].get_center())=="","Nom hors commandes "+id)
	var garde: Array=jeu.armees.visibles.filter(func(r):return r[2]==chef)
	t.verifier(garde.size()==3,"Escorte aux portes de Paris")
	t.touche(KEY_E)
	await t.photo("etapes")
	t.verifier(b.reperes.size()==3,"Trois distances lisibles autour de Paris")
	if not garde.is_empty():
		t.verifier(jeu.armees.cible(garde[0][0])==chef,"Escorte encore visible et cliquable avec les étapes")
	var km: float=b.distances.get("rouen",-1.)
	t.verifier(b.etapes and absf(km-116.62794787)<.003,"Paris à Rouen à vol d’oiseau")
	t.verifier(b.anneaux.size()==3 and b.portee==50,"Pas de la graduation")
	for i in b.anneaux.size():
		for p in b.anneaux[i]:
			t.verifier(absf(c.geo.km(p).distance_to(b.origine)-(i+1)*b.portee)<.005,"Rayon dans la projection du jeu")
	if not b.etiquette.has("rouen"):
		quit(1)
		return
	t.clic(b.etiquette.rouen.get_center(),MOUSE_BUTTON_LEFT)
	await t.photo("rouen")
	t.verifier(jeu.cartes.examen.get("id")=="rouen" and jeu.projet.is_empty(),"Fiche sans ordre")
	await t.cliquer("approcher")
	await create_timer(.7).timeout
	await t.photo("rouen-detail")
	t.verifier(c.zoom==32 and c.centre.distance_to(c.vec(jeu.villes.rouen.p))<.01,"Plan rapproché")
	await t.cliquer("approcher")
	t.verifier(c.zoom==3.,"Retour à la région")
	await t.cliquer("destination")
	await t.repos()
	t.verifier(jeu.projet.get("vers")=="rouen" and jeu.troupes[chef].route.is_empty(),"Ordre en attente")
	t.touche(KEY_ESCAPE)
	t.verifier(jeu.projet.is_empty(),"Abandon du projet")
	await t.cliquer("a:"+str(second))
	await process_frame
	await process_frame
	t.verifier(jeu.choix==second and b.origine.distance_to(c.vec(jeu.troupes[second].km))<.01,"Origine déplacée avec le choix du général")
	await t.cliquer("a:"+str(chef))
	await t.cliquer("etapes")
	t.verifier(not b.etapes,"Fermer les étapes")
	jeu.action("paris")
	await process_frame
	await process_frame
	t.clic(b.etiquette.rouen.get_center(),MOUSE_BUTTON_RIGHT)
	await t.repos()
	t.verifier(jeu.projet.get("vers")=="rouen","Clic droit sur le nom")
	jeu.fin_avis=0
	await t.photo("direct")
	t.touche(KEY_ENTER)
	await t.repos()
	await t.commander({"type":"pas","n":12})
	c.situer(jeu.troupes[chef].p,38.)
	await create_timer(.9).timeout
	await t.photo("colonne")
	t.verifier(jeu.troupes[chef].vers=="rouen" and jeu.campagne.jour>0,"Colonne en marche")
	t.sauver("carte56",{"km":km,"villes":noms,"erreurs":t.erreurs})
	print("Carte V56 ",km," km ",noms," ",t.erreurs)
	t.fini=true
	quit(0 if t.erreurs.is_empty() else 1)
