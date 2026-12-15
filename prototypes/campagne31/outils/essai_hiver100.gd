extends SceneTree

# Contrôle à la cadence du pont normal. Pas de saut de date ni de modification
# des réserves. N'utiliser que les actions d'étape renvoyées par le guide.
var jeu
var t
var actions := []
var dernier := -1
var livraison := false

func _initialize():
	if OS.get_environment("BNW_PROFIL_ISOLE")!="oui" or OS.get_environment("BNW_MESURES").is_empty():
		quit(2)
		return
	call_deferred("tester")

func tester():
	jeu=load("res://campagne.tscn").instantiate()
	root.add_child(jeu)
	t=load("res://controle.gd").new()
	jeu.add_child(t)
	t.jeu=jeu
	jeu.essai=t
	await t.repos()
	await t.commander({"type":"depart","mode":"quebec","pays":"fra","difficulte":"facile"})
	var debut=Time.get_ticks_msec()
	for iteration in 400:
		var g: Dictionary=jeu.depart.guide
		if not jeu.pont.pret or jeu.bataille.visible or g.is_empty() or jeu.campagne.arret:
			print("Interruption au jour ",jeu.campagne.jour)
			break
		if g.etape!=dernier or livraison!=g.livre:
			dernier=g.etape
			livraison=g.livre
			jeu.depart.suivre()
			await t.photo("hiver-"+str(dernier)+("-livre" if livraison else ""))
			print("Étape ",dernier,"   ",jeu.campagne.date,"   ",g.habitants," habitants")
		if g.fin or g.jour>723:
			break
		var agir: Dictionary={}
		for a in g.actions:
			if a.id in ["choisir","marcher","fonder","convoi","offrir","accord","don"] or (a.id=="secours" and g.famine):
				agir=a
				break
		if agir.is_empty():
			jeu.depart.fermer()
			await t.commander({"type":"pas","n":64})
		else:
			actions.append([g.etape,g.jour,agir.id,agir.cout])
			await t.commander({"type":"guide","action":agir.id,"phase":g.etape,"jour":g.jour,"cout":agir.cout})
			if jeu.depart.guide.get("avis","")!="":
				print(jeu.depart.guide.avis)
				break
		if Time.get_ticks_msec()-debut>350000:
			break
	var fin: Dictionary=jeu.depart.guide
	t.sauver("hiver100",{"guide":fin,"actions":actions,"date":jeu.campagne.date})
	t.fini=true
	print("Hiver terminé ",fin.get("fin",false)," ",jeu.campagne.date)
	quit(0 if fin.get("fin",false) and fin.livre and fin.habitants>0 else 1)
