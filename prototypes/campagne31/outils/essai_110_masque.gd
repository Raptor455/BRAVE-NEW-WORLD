# Requiert BNW_PROFIL_ISOLE=oui, APPDATA et LOCALAPPDATA dédiés au test,
# BNW_MESURES pointant vers un dossier de sortie existant et le moteur local.
# Godot --path prototypes/campagne31 --resolution 1600x900 --position -29000,-28000 --max-fps 200 --script res://outils/essai_110_masque.gd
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


func ancien(c):
	c.masque.render_target_update_mode = SubViewport.UPDATE_ONCE
	for m in c.sources.values():
		var p := Vector2(m.p[0],m.p[1])
		var k: float = c.zoom/160.
		m.spot.transform = Transform2D((Vector2(m.axeX[0],m.axeX[1])-p)*k,(Vector2(m.axeY[0],m.axeY[1])-p)*k,c.ecran(m.p)*.5)

func essai():
	if sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		quit(2)
		return
	create_timer(180).timeout.connect(func():quit(2))
	j=load("res://campagne.tscn").instantiate()
	root.add_child(j)
	await attente()
	if not j.pont.pret:
		quit(1)
		return
	var c=j.terrain
	var mesures := [[],[]]
	var z: float=c.zoom
	for tour in 42:
		for id in [tour%2,1-tour%2]:
			var t := Time.get_ticks_usec()
			for k in 128:
				c.zoom=1.+k*.03
				if id==0:
					ancien(c)
				else:
					c.placer_vision()
			if tour>1:
				mesures[id].append((Time.get_ticks_usec()-t)/128.)
	c.zoom=z
	c.vision(c.sources.values())
	var erreur_max := 0.
	for m in c.sources.values():
		var p := Vector2(m.p[0],m.p[1])
		var k: float = c.zoom/160.
		var initial := Transform2D((Vector2(m.axeX[0],m.axeX[1])-p)*k,(Vector2(m.axeY[0],m.axeY[1])-p)*k,c.ecran(m.p)*.5)
		var final: Transform2D=c.masque.canvas_transform*m.spot.transform
		for coin in [Vector2.ZERO,Vector2(80,80),Vector2(-80,-80)]:
			erreur_max=maxf(erreur_max,(initial*coin).distance_to(final*coin))
	verifier(erreur_max<.01,"Décalage maximal du masque")
	for lot in mesures:
		lot.sort()
	var recap := {"sources":c.sources.size(),"avant_us":mesures[0][20],"apres_us":mesures[1][20],"ecart_pixel":erreur_max}
	print(recap)
	await photo("dieppe",3.6,"dieppe")
	await demande({"type":"marine","ordre":"construire","port":"dieppe","navire":"sloop"})
	verifier(not j.campagne.chantiers.is_empty(),"Le chantier naval est ouvert")
	await photo("dieppe",3.6,"chantier")

	await demande({"type":"conseil"})
	for m in j.campagne.get("conseil",{}).get("marches",[]):
		if m.id!="paris":
			continue
		var a=m.actes[1]
		print(a)
		await demande({"type":"conseil","acte":int(a.numero),"generation":int(j.campagne.conseil.generation)})
		break
	print("Ateliers ",j.campagne.get("travauxVilles",[]))
	verifier(not j.campagne.get("travauxVilles",[]).is_empty(),"Conseil et moulin")
	await photo("paris",3.,"moulins")
	await demande({"type":"depart","mode":"couronne","pays":"esp","difficulte":"normal"})
	verifier(j.campagne.travauxVilles.is_empty() and j.campagne.chantiers.is_empty(),"Changement de pays")
	var f := FileAccess.open(sortie.path_join("mesures.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"masque":recap,"erreurs":erreurs,"vues":bilan}, "  "))
	f.close()
	print("Fin ",erreurs)
	quit(0 if erreurs.is_empty() else 1)
