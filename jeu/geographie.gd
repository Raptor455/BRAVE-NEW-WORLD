extends Node2D

# Données de la campagne 1607. Le secteur de détail reste aligné sur la grille
# LAEA de la simulation. Le curseur est exprimé en unités de la vue nord en haut.
const RACINE = "res://donnees/"
const P0 = 20.0 * PI / 180.0
const BLOC = 6
const COTE = 192
# Une paire 768² RGBA8 + 2304² R8 occupe 7,3125 Mio. Les quatre
# secteurs complets retiennent au plus 29,25 Mio de pixels en mémoire CPU.
const MAX_SECTEURS := 4
var secteurs := {}
var retours_cache := 0
var tuiles_reprises := 0
var revision_frontieres := 0
var centre_precedent := Vector2.INF
var zoom_precedent := -1.0
var index: Dictionary
var references: Dictionary
var mat := ShaderMaterial.new()
var grille: String
var disponibles := false
var charge := 0
var ouvrier := Thread.new()
var coin := Vector2i(-50,-50)
var demande := Vector2i.ZERO
var relief: Image
var eau: Image
var finesse := 0.0
var vegetation: Image
var provinces: Image
var connu: Image
var proprietaires := []
var lieux := {}
var regnes := {}
var couleurs := {}
var politique := -1
var poids := 0.0
var orientation: Image
var packed := false
var chemin := ""

static func km(p: Vector2) -> Vector2:
	var l := deg_to_rad(42.35+p.x/90.0)
	var b := deg_to_rad(48.86-p.y/111.195)
	var k := 6371.0*sqrt(2.0/(1.0+sin(P0)*sin(b)+cos(P0)*cos(b)*cos(l)))
	return Vector2(6700.0+k*cos(b)*sin(l),6600.0-k*(cos(P0)*sin(b)-sin(P0)*cos(b)*cos(l)))

static func nord(p: Vector2) -> Vector2:
	var x := float(p.x)-6700
	var y := 6600-float(p.y)
	var rho := sqrt(x*x+y*y)
	if rho<1e-7:
		return Vector2(-42.35*90,28.86*111.195)
	var c := 2*asin(minf(1,rho/12742.0))
	var l := rad_to_deg(atan2(x*sin(c),rho*cos(P0)*cos(c)-y*sin(P0)*sin(c)))-40
	var b := rad_to_deg(asin(clampf(cos(c)*sin(P0)+y*sin(c)*cos(P0)/rho,-1,1)))
	return Vector2((l-2.35)*90,(48.86-b)*111.195)

func source(nom: String) -> Image:
	if not packed:
		return Image.load_from_file(chemin.path_join(nom))
	# Le lecteur hors ligne contient déjà tous les PNG encodés en base64.
	# Décoder exclusivement les octets de l'image, sans exécuter le fichier.
	var doc := FileAccess.get_file_as_string(chemin.path_join(nom+".js"))
	var im := Image.new()
	var debut := doc.find("base64,")+7
	var fin := doc.find('"',debut)
	if debut<7 or fin<=debut or im.load_png_from_buffer(Marshalls.base64_to_raw(doc.substr(debut,fin-debut)))!=OK:
		return null
	return im

func texture(cle: String,im: Image):
	# Les dimensions et les formats ne changent jamais pour une même clé.
	# L'atlas peut ainsi garder la référence de la palette des propriétaires.
	var existante = mat.get_shader_parameter(cle)
	if existante is ImageTexture:
		existante.update(im)
	else:
		mat.set_shader_parameter(cle,ImageTexture.create_from_image(im))

func decoder_fond() -> Array:
	var base := Image.create_empty(1900,2450,false,Image.FORMAT_RGBA8)
	var ancien := source("relief6.png")
	var est := source("est6.png")
	var axe := source("est1.png")
	if not ancien or not est or not axe:
		return []
	ancien.convert(Image.FORMAT_RGBA8)
	est.convert(Image.FORMAT_RGBA8)
	base.blit_rect(ancien,Rect2i(0,0,1884,2450),Vector2i.ZERO)
	base.blit_rect(est,Rect2i(0,0,16,2450),Vector2i(1884,0))
	axe.convert(Image.FORMAT_R8)
	return [base,axe]

func _ready():
	chemin = ProjectSettings.globalize_path("res://moteur/monde/carte/monde")
	packed = FileAccess.file_exists(chemin.path_join("relief6.png.js"))
	if not packed:
		chemin = ProjectSettings.globalize_path("res://").path_join("../carte/monde").simplify_path()
	if not FileAccess.file_exists(RACINE+"reperes.json"):
		push_error("Carte non préparée. Exécuter node outils/geographie.cjs.")
		return
	# Les PNG du relief ne dépendent ni des repères ni des autres couches.
	# Tous les transferts de textures restent sur le fil de la scène.
	var lecture := Thread.new()
	var parallele := lecture.start(decoder_fond)==OK
	index = JSON.parse_string(FileAccess.get_file_as_string(RACINE+"monde.json"))
	references = JSON.parse_string(FileAccess.get_file_as_string(RACINE+"reperes.json"))
	for n in references.cites:
		lieux[n.id] = n
		regnes[int(n.i)] = n
	for id in references.pays:
		var f: Array = references.pays[id]
		if f[1]==140 and f[2]==140 and f[3]==140:
			var numero: int = 0
			for lettre in id:
				numero = numero*31+lettre.unicode_at(0)
			couleurs[id] = Color(["c89b79","82b2a7","b69eaf","9eae76","d4b689","8f9fbc","b7ae90"][numero%7])
			continue
		couleurs[id] = Color8(int(f[1]),int(f[2]),int(f[3])).lerp(Color("f1dcb1"),.35)
	grille = index.tuiles
	var grille_visuelle := PlaneMesh.new()
	grille_visuelle.orientation = PlaneMesh.FACE_Z
	grille_visuelle.size = Vector2(1600,900)
	grille_visuelle.subdivide_width = 79
	grille_visuelle.subdivide_depth = 44
	var fond := MeshInstance2D.new()
	fond.mesh = grille_visuelle
	fond.position = Vector2(800,450)
	mat.shader = Shader.new()
	mat.shader.code = FileAccess.get_file_as_string("res://relief.gdshader")
	fond.material = mat
	add_child(fond)
	var grain := FastNoiseLite.new()
	grain.seed = 1607
	grain.frequency = .052
	grain.fractal_octaves = 4
	var t := grain.get_seamless_image(512,512)
	t.generate_mipmaps()
	texture("grain",t)
	provinces = Image.load_from_file(RACINE+"provinces.png")
	vegetation = Image.load_from_file(RACINE+"foret.png")
	texture("couvert",vegetation)
	var arbres := Image.load_from_file(RACINE+"arbres.png")
	arbres.generate_mipmaps()
	texture("arbres",arbres)
	texture("provinces",provinces)
	mat.set_shader_parameter("littoral",mat.get_shader_parameter("provinces"))
	connu=Image.load_from_file(RACINE+"exploration.png")
	texture("exploration",connu)
	frontieres(references.proprietaires)
	var fond_decode: Array = lecture.wait_to_finish() if parallele else decoder_fond()
	if fond_decode.is_empty():
		push_error("Le relief de 1607 est incomplet.")
		return
	texture("globale",fond_decode[0])
	orientation = fond_decode[1]
	texture("orient",orientation)
	disponibles = true

func revele(p: Vector2) -> bool:
	return Rect2(0,0,11400,14700).has_point(p) and connu.get_pixel(floori(p.x/20.),floori(p.y/20.)).a>.5

# Lève le voile d'exploration : tout le monde connu, sans masque.
func tout_reveler():
	var image := Image.create_empty(570,735,false,connu.get_format())
	image.fill(Color(1,1,1,1))
	connu=image
	revision_frontieres += 1
	texture("exploration",connu)

# Le masque dépend du joueur et évolue avec les reconnaissances.
func decouvrir(png: String):
	var image := Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(png))!=OK or image.get_size()!=Vector2i(570,735):
		return
	image.convert(connu.get_format())
	connu=image
	revision_frontieres += 1
	texture("exploration",connu)

func frontieres(liste: Array):
	if liste==proprietaires:
		return
	revision_frontieres += 1
	proprietaires = liste.duplicate()
	var teintes := Image.create_empty(512,1,false,Image.FORMAT_RGBA8)
	for j in mini(511,liste.size()):
		if couleurs.has(liste[j]):
			teintes.set_pixel(j+1,0,couleurs[liste[j]])
	texture("proprietaires",teintes)

func charger(pos: Vector2i) -> Array:
	# Accès exclusif pendant le travail de l'ouvrier. Le fil principal attend
	# sa jonction avant toute lecture du cache. Les images publiées sont immuables.
	if secteurs.has(pos):
		var reprise: Array = secteurs[pos]
		secteurs.erase(pos)
		secteurs[pos] = reprise
		retours_cache += 1
		return reprise
	var alt := Image.create_empty(128*BLOC,128*BLOC,false,Image.FORMAT_RGBA8)
	var matiere := Image.create_empty(384*BLOC,384*BLOC,false,Image.FORMAT_R8)
	var n := 0
	for dy in BLOC:
		for dx in BLOC:
			var loc := Vector2i(dx,dy)
			var v := pos+loc
			if v.x<0 or v.x>=int(index.tw) or v.y<0 or v.y>=int(index.th):
				continue
			var classe := grille[v.x+v.y*int(index.tw)]
			if classe=="0":
				continue
			n+=1
			# Les zones voisines partagent tout ou partie de leurs tuiles.
			# Copier les pixels déjà convertis, sans réinterpréter le masque.
			var copie := false
			for origine in secteurs:
				var delta: Vector2i = v-origine
				if delta.x<0 or delta.y<0 or delta.x>=BLOC or delta.y>=BLOC:
					continue
				var precedent: Array = secteurs[origine]
				alt.blit_rect(precedent[1],Rect2i(delta*128,Vector2i(128,128)),loc*128)
				matiere.blit_rect(precedent[2],Rect2i(delta*384,Vector2i(384,384)),loc*384)
				tuiles_reprises += 1
				copie = true
				break
			if copie:
				continue
			var motif := "%d_%d.png"%[v.x,v.y]
			var a := source("t/r_"+motif)
			if not a:
				return []
			a.convert(Image.FORMAT_RGBA8)
			alt.blit_rect(a,Rect2i(0,0,128,128),loc*128)
			if classe=="1":
				matiere.fill_rect(Rect2i(loc*384,Vector2i(384,384)),Color.WHITE)
			else:
				var m := source("t/m_"+motif)
				if not m:
					return []
				m.convert(Image.FORMAT_R8)
				matiere.blit_rect(m,Rect2i(0,0,384,384),loc*384)
	var lot := [pos,alt,matiere,n]
	if secteurs.size()>=MAX_SECTEURS:
		secteurs.erase(secteurs.keys().front())
	secteurs[pos]=lot
	return lot

func point(p: Vector2) -> Dictionary:
	var q := km(p)
	var v := q-Vector2(coin*COTE)
	var fin := eau!=null and Rect2(0,0,1152,1152).has_point(v)
	if q.x<0 or q.x>=11400 or q.y<0 or q.y>=14700:
		return {}
	var c := provinces.get_pixel(int(q.x/3),int(q.y/3))
	var id := c.r8+c.g8*256-1
	var terre := c.b>.5
	var h = null
	if q.x>=11300:
		terre = orientation.get_pixel(int(q.x-11300),int(q.y)).r>.5
	elif fin:
		terre = eau.get_pixel(int(v.x*2),int(v.y*2)).r>.5
		var t := relief.get_pixel(int(v.x/1.5),int(v.y/1.5))
		if t.a>.5:
			h=t.r8*256+t.g8-11000
	return {"km":q,"terre":terre,"alt":h,"fin":fin,"province":id if terre else -1}

func camera(centre: Vector2,zoom: float):
	if not disponibles:
		return
	if centre!=centre_precedent:
		centre_precedent = centre
		mat.set_shader_parameter("centre",centre)
		demande = Vector2i((km(centre)/COTE).floor())-Vector2i(3,3)
	if zoom!=zoom_precedent:
		mat.set_shader_parameter("zoom",zoom)
	var courant := 1.-smoothstep(.56,1.34,zoom) if politique<0 else float(politique)
	if courant!=poids or zoom_precedent<0:
		poids=courant
		mat.set_shader_parameter("politique",poids)
	zoom_precedent = zoom

func publier(lot: Array):
	coin = lot[0]
	relief = lot[1]
	eau = lot[2]
	charge+=int(lot[3])
	texture("altitude",relief)
	texture("masque",eau)
	mat.set_shader_parameter("coin",Vector2(coin*COTE))

func avancer(dt: float,zoom: float):
	if not disponibles:
		return
	if ouvrier.is_started() and not ouvrier.is_alive():
		var lot: Array = ouvrier.wait_to_finish()
		if lot.is_empty():
			disponibles=false
			push_error("Tuile de relief illisible")
			return
		# Un retournement de caméra pendant le décodage peut avoir rendu ce
		# secteur obsolète. Dans ce cas, garder les textures encore à l'écran.
		var ecart: Vector2i = (lot[0]-demande).abs()
		if maxi(ecart.x,ecart.y)>1:
			return
		publier(lot)
	if not ouvrier.is_started() and zoom>=1.2:
		var d := (demande-coin).abs()
		if maxi(d.x,d.y)>1:
			if secteurs.has(demande):
				publier(charger(demande))
			else:
				ouvrier.start(charger.bind(demande))
	var valeur := smoothstep(1.25,2.65,zoom) if eau else 0.
	if valeur!=finesse:
		finesse=move_toward(finesse,valeur,dt*5)
		mat.set_shader_parameter("finesse",finesse)

func _exit_tree():
	if ouvrier.is_started():
		ouvrier.wait_to_finish()
