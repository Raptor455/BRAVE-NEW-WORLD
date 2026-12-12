extends Node3D

var jeu
var camera := Camera3D.new()
var centre := Vector3.ZERO
var groupes := []
var selection := 0
var info := Label.new()
var titre := Label.new()
var hasard := RandomNumberGenerator.new()
var couleurs := [Color("29559a"),Color("a83d32")]
var mat := {}
var terre: Texture2D

func boite(racine, pos: Vector3, taille: Vector3, teinte: Color):
	var forme := BoxMesh.new()
	forme.size = taille
	if not mat.has(teinte):
		var m := StandardMaterial3D.new()
		m.albedo_color = teinte
		if taille.x > 6 and taille.z > 1:
			m.albedo_texture = terre
		mat[teinte] = m
	forme.material = mat[teinte]
	var objet := MeshInstance3D.new()
	objet.mesh = forme
	racine.add_child(objet)
	objet.position = pos
	return objet

func champ():
	hasard.seed = 1607
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.038
	bruit.seed = 1607
	var image := bruit.get_image(384,256)
	# Variation légère des cultures, sans blancs ni ombres noires.
	image.convert(Image.FORMAT_L8)
	var valeurs := image.get_data()
	for i in valeurs.size():
		valeurs[i] = 156 + roundi(0.29 * valeurs[i])
	image = Image.create_from_data(384,256,false,Image.FORMAT_L8,valeurs)
	image.generate_mipmaps()
	terre = ImageTexture.create_from_image(image)
	boite(self,Vector3(0,-0.6,0),Vector3(240,1,200),Color("838258"))
	var tons := ["91864f","918b5b","b5995a","928d54","797d49","707e47","a38855","91995c"]
	for j in range(-6,7):
		var x: float = -104 + hasard.randf_range(0,18)
		while x < 90:
			var w := hasard.randf_range(12,29)
			var couleur := Color(tons[hasard.randi()%tons.size()])
			boite(self,Vector3(x+w/2,-0.09,j*10),Vector3(w-0.19,0.15,9.76),couleur)
			for k in 8:
				boite(self,Vector3(x+w/2,-0.013,j*10+k*1.14-4),Vector3(w-0.4,0.01,0.20),couleur.lightened(0.06))
			x += w
	boite(self,Vector3(0,-0.005,0),Vector3(186,0.02,1.5),Color("c2aa7e")).rotation.y = -0.11
	# Les bosquets partagent une géométrie et un matériau.
	var foret := MultiMesh.new()
	foret.transform_format = MultiMesh.TRANSFORM_3D
	foret.use_colors = true
	var boule := SphereMesh.new()
	boule.radial_segments = 7
	boule.rings = 4
	var feuille := StandardMaterial3D.new()
	feuille.vertex_color_use_as_albedo = true
	boule.material = feuille
	foret.mesh = boule
	foret.instance_count = 118 * 4
	var compte := 0
	for i in 118:
		var p := Vector3(hasard.randf_range(-60,60),0,hasard.randf_range(-44,40))
		if abs(p.x)<32 and abs(p.z)<29:
			continue
		var vert := Color("344733").lightened(hasard.randf()*0.09)
		for j in 4:
			var taille := Vector3(2.2,3,2.2)*hasard.randf_range(0.5,1.3)
			var pos := p+Vector3(hasard.randf_range(-2,2),taille.y*0.42,hasard.randf_range(-2,2))
			foret.set_instance_transform(compte,Transform3D(Basis.from_scale(taille),pos))
			foret.set_instance_color(compte,vert)
			compte += 1
	foret.visible_instance_count = compte
	var bois := MultiMeshInstance3D.new()
	bois.multimesh = foret
	add_child(bois)
	for i in 8:
		var p := Vector3(30+i%3*4,0,-12+floor(i/3.0)*5)
		boite(self,p+Vector3.UP,Vector3(2.5,2,3),Color("d2c6ab"))
		for signe in [-1,1]:
			boite(self,p+Vector3(signe*0.68,2.28,0),Vector3(1.7,0.20,3.4),Color("9b4d32")).rotation.z = -signe*0.51

func regiment(u):
	var g := Node3D.new()
	add_child(g)
	groupes.append(g)
	var c: Color = couleurs[u.camp]
	boite(g,Vector3(0,0.03,0),Vector3(5.0,0.05,4.4),Color("392e25"))
	var fusion := MultiMesh.new()
	fusion.transform_format = MultiMesh.TRANSFORM_3D
	fusion.use_colors = true
	var carre := BoxMesh.new()
	carre.size = Vector3(0.42,0.74,0.43)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	carre.material = m
	fusion.mesh = carre
	fusion.instance_count = 56
	for i in 56:
		fusion.set_instance_color(i, c.lightened(0.16) if i%8 else Color("f4dfb4"))
		fusion.set_instance_transform(i,Transform3D(Basis(),Vector3((i%8-3.5)*0.58,0.44,(floor(i/8.0)-3)*0.57)))
	var rangs := MultiMeshInstance3D.new()
	rangs.multimesh = fusion
	g.add_child(rangs)
	boite(g,Vector3(0,2,0),Vector3(0.10,4,0.10),Color("4d3b28"))
	boite(g,Vector3(1.0,3.3,0),Vector3(2,1.5,0.11),c)
	for sens in [1,-1]:
		boite(g,Vector3(1.0,3.3,0.09),Vector3(1.97,0.22,0.1),Color("ffdf95") if u.camp else Color.WHITE).rotation.z = sens*0.62 if u.camp else (sens+1)*PI/4
	var etiquette := Label3D.new()
	etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiquette.pixel_size = 0.023
	etiquette.position.y = 5.1
	etiquette.font_size = 38
	etiquette.outline_size = 14
	g.add_child(etiquette)
	g.set_meta("nom",etiquette)
	g.set_meta("rangs",fusion)
	g.set_meta("choix",boite(g,Vector3(0,0.016,0),Vector3(5.6,0.02,5),Color("ffcb58")))

func initialiser(modele):
	jeu = modele
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-49,-39,0)
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 215
	soleil.light_energy = 0.92
	add_child(soleil)
	var ambiance := Environment.new()
	ambiance.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiance.ambient_light_color = Color("cedbfd")
	ambiance.ambient_light_energy = 0.43
	camera.environment = ambiance
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 61
	add_child(camera)
	cadrer()
	champ()
	for u in jeu.corps:
		regiment(u)
	for l in [titre, info]:
		var bande := ColorRect.new()
		bande.color = Color("102627ed")
		bande.set_anchors_preset(Control.PRESET_TOP_WIDE if l == titre else Control.PRESET_BOTTOM_WIDE)
		bande.offset_top = 0 if l == titre else -52
		bande.offset_bottom = 52 if l == titre else 0
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bande)
		bande.add_child(l)
		l.position = Vector2(28,12)
		l.add_theme_font_size_override("font_size",19)
		l.modulate = Color("f2d79a")

func cadrer():
	camera.position = centre + Vector3(0,95,65)
	camera.look_at(centre)

func _process(dt):
	if jeu == null:
		return
	var dir := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	centre = (centre+Vector3(dir.x,0,dir.y)*dt*20).clamp(Vector3(-30,0,-25),Vector3(30,0,25))
	cadrer()
	var total := [0,0]
	for i in groupes.size():
		var u = jeu.corps[i]
		var g = groupes[i]
		total[u.camp] += u.effectif
		g.visible = not u.repli
		g.position = Vector3(u.pos.x,0,u.pos.y)
		g.get_meta("choix").visible = i == selection
		g.get_meta("nom").text = u.nom+" · "+str(u.effectif)
		g.get_meta("rangs").visible_instance_count = ceili(56.0*u.effectif/u.debut)
	var etat := "Pause" if get_parent().pause else "En cours"
	if jeu.fini:
		etat = "Victoire" if jeu.victoire else "Défaite"
	titre.text = "B R A V E   N E W   W O R L D     /     1607        •        %s       |       Bleus   %d      —      Rouges   %d       |       %s" % [str(jeu.source.b.get("title","Exercice")).left(36),total[0],total[1],etat]
	info.text = "Clic   Sélectionner      /      Clic droit   Déplacer      /      Espace   Marche ou pause      /      Molette   Zoom      /      Flèches   Caméra"

func _unhandled_input(e):
	if not e is InputEventMouseButton or not e.pressed or jeu.fini:
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		camera.size = clampf(camera.size*(0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1),25,84)
		return
	var hit = Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(e.position),camera.project_ray_normal(e.position))
	if hit == null:
		return
	var point := Vector2(hit.x,hit.z)
	if e.button_index == MOUSE_BUTTON_LEFT:
		for i in jeu.corps.size():
			var u = jeu.corps[i]
			if not u.camp and not u.repli and point.distance_to(u.pos) < 4:
				selection = i
				return
	if e.button_index == MOUSE_BUTTON_RIGHT and not jeu.corps[selection].repli:
		jeu.corps[selection].but = point.clamp(Vector2(-36,-31),Vector2(36,31))
		jeu.corps[selection].ordre = true
