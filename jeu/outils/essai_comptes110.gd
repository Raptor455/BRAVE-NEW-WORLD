extends SceneTree
var jeu
var t

func _initialize():
	if OS.get_environment("BNW_PROFIL_ISOLE")!="oui" or OS.get_environment("BNW_MESURES").is_empty():
		quit(2)
		return
	call_deferred("essai")

func clic(cle: String):
	await t.repos()
	await process_frame
	await RenderingServer.frame_post_draw
	for z in jeu.bureaux.zones:
		if z[1]==cle:
			t.clic(z[0].get_center(),MOUSE_BUTTON_LEFT)
			await t.repos()
			return
	t.verifier(false,"Bouton absent "+cle)

func essai():
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	t=load("res://controle.gd").new()
	jeu.add_child(t)
	t.jeu=jeu
	jeu.essai=t
	create_timer(155).timeout.connect(func():print("Délai V110");quit(3))
	await t.repos()
	await t.photo("paris")
	t.touche(KEY_F1)
	t.touche(KEY_LEFT)
	await t.photo("livre")
	t.touche(KEY_F7)
	await t.repos()
	var b=jeu.bureaux
	t.verifier(b.page.has("regimes") and b.vignette==null,"Livre natif")
	await t.photo("comptes")
	await clic("t_haut")
	t.verifier(b.taux=="haut" and b.page.actif=="norm","Simulation sans effet")
	await clic("tri_cible")
	await t.photo("apercu")
	await clic("suivre_page")
	t.verifier(b.rang==1,"Feuillet suivant")
	await clic("t_bas")
	await clic("signer")
	t.verifier(b.page.actif=="bas","Édit signé")
	await t.photo("signature")
	await clic("administrer")
	t.verifier(b.rubrique=="ville" and b.vignette!=null,"Gestion de ville")
	await clic("comptes")
	await clic("localiser")
	t.verifier(not b.visible,"Retour à la carte")
	await t.commander({"type":"depart","pays":"hol","mode":"couronne","difficulte":"normal"})
	for jour in 31:
		await t.commander({"type":"pas","n":64})
	t.touche(KEY_F7)
	await clic("comptes")
	await t.photo("provinces")
	t.verifier(b.page.commerce.get("mois",0)>0,"Premier règlement néerlandais")
	t.verifier(b.page.regimes.norm.villes.size()>0,"Comptes néerlandais")
	print("V110 comptes ",t.erreurs)
	quit(0 if t.erreurs.is_empty() else 1)
