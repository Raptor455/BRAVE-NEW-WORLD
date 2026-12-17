extends SceneTree

const Geo=preload("res://geographie.gd")

func _initialize():
	controle.call_deferred()

func controle():
	var geo:=Geo.new()
	root.add_child(geo)
	var dossier:=OS.get_environment("BNW_MESURES")
	var cas=JSON.parse_string(FileAccess.get_file_as_string(dossier.path_join("cotes-temoin.json")))
	var erreurs:=0
	var maximum:=0.
	var groupes:=[]
	var total:=0
	for secteur in cas:
		var centre:=geo.km(Vector2(geo.lieux[secteur.nom].p[0],geo.lieux[secteur.nom].p[1]))
		var t0:=Time.get_ticks_usec()
		var data:=geo.charger(Vector2i((centre/192).floor())-Vector2i(3,3))
		var ms:=(Time.get_ticks_usec()-t0)*.001
		geo.coin=data[0]
		geo.relief=data[1]
		geo.eau=data[2]
		var mer:=0
		var ecarts:=0
		for e in secteur.points:
			var info:=geo.point(Vector2(e[0],e[1]))
			maximum=maxf(maximum,info.km.distance_to(Vector2(e[3],e[4])))
			if not e[2]:
				mer+=1
			if info.terre!=e[2] or not info.fin:
				ecarts+=1
		erreurs+=ecarts
		total+=secteur.points.size()
		groupes.append({"port":secteur.nom,"ms":ms,"secteurs":data[3],"eau":mer,"terre":secteur.points.size()-mer,"erreurs":ecarts})
	var bilan:={"erreurs":erreurs,"total":total,"maximum_km":maximum,"ports":groupes}
	print(bilan)
	var f:=FileAccess.open(dossier.path_join("cotes-godot.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(bilan))
	f.close()
	geo.queue_free()
	quit(int(erreurs>0))
