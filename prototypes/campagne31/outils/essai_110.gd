# Requiert BNW_PROFIL_ISOLE=oui, APPDATA et LOCALAPPDATA dédiés au test,
# BNW_MESURES pointant vers un dossier de sortie existant et le moteur local.
# Godot --path prototypes/campagne31 --resolution 1600x900 --position -29000,-28000 --max-fps 200 --script res://outils/essai_110.gd
extends "res://outils/essai_armees.gd"

func photo(ville: String,z: float,nom: String):
	var c=j.terrain
	c.situer(j.villes[ville].p,z)
	for i in 160:
		await process_frame
		if not c.geo.ouvrier.is_started() and (z<1.2 or (c.geo.coin-c.geo.demande).length_squared()<=2):
			break
	await create_timer(.27).timeout
	await capture(nom)
	verifier(c.ecran(j.villes[ville].p).distance_to(c.MILIEU)<.02,nom+" au centre")

func cadence(nom: String,mesures: Dictionary):
	var c=j.terrain
	var dt := []
	var depart := Time.get_ticks_usec()
	for i in 106:
		var p := sin(i*.045)
		if nom=="deplacement":
			c.situer(Vector2(50*p,83*p),2.4)
		if nom=="zoom":
			c.situer(Vector2.ZERO,exp(1.9+1.55*p))
		await process_frame
		var maintenant := Time.get_ticks_usec()
		if i>=10:
			dt.append((maintenant-depart)*.001)
		depart=maintenant
	dt.sort()
	mesures[nom]={"mediane":dt[48],"p95":dt[91]}
	print(nom," ",mesures[nom])

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(150).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	await photo("paris",3.,"paris")
	await photo("brest",2.2,"brest")
	await photo("paris",.62,"europe")
	await photo("paris",30.,"detail")
	await photo("paris",2.4,"region")
	var mesures := {}
	for nom in ["repos","deplacement","zoom"]:
		await cadence(nom,mesures)
	await demande({"type":"depart","mode":"couronne","pays":"esp","difficulte":"normal"})
	await photo("madrid",3.,"madrid")
	await photo("bruxelles",4.5,"flandres")
	var f := FileAccess.open(sortie.path_join("mesures.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"cadences":mesures,"erreurs":erreurs,"vues":bilan},"  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
