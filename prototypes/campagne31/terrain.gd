extends Node2D

# Toutes les coordonnées d'affichage sont relatives à Paris pour conserver la
# précision du curseur, même à l'échelle des quartiers. La simulation garde ses km.
const MILIEU := Vector2(800,450)
const TAILLE := MILIEU * 2
var centre := Vector2.ZERO
var zoom := 3.0
var cible := 3.0
var ancre := MILIEU
var geo := preload("res://geographie.gd").new()
var paysage := preload("res://paysage.gd").new()
var sources := {}
var cache := {}
var voile: ColorRect
var masque: SubViewport


static func vec(p) -> Vector2:
	return Vector2(p[0],p[1])

func ecran(p) -> Vector2:
	return MILIEU + (vec(p) - centre)*zoom

func carte(p: Vector2) -> Vector2:
	return centre + (p-MILIEU)/zoom

func ajuster():
	var marge := MILIEU/zoom
	centre = centre.clamp(Vector2(-2600,-2200)+marge,Vector2(3150,2050)-marge)
	actualiser()

func pointer(p: Vector2, facteur: float):
	ancre = p
	cible = clampf(cible*facteur,0.38,64.0)

func avancer(dt: float):
	geo.avancer(dt,zoom)
	if cible == zoom:
		return
	var axe := carte(ancre)
	zoom = exp(lerpf(log(zoom),log(cible),1.0-exp(-22.0*dt)))
	if absf(log(zoom/cible)) < 0.00035:
		zoom = cible
	centre = axe-(ancre-MILIEU)/zoom
	ajuster()

func situer(p, niveau: float):
	centre = vec(p)
	zoom = niveau
	cible = niveau
	ajuster()

func _ready():
	z_index = -4
	add_child(geo)
	add_child(paysage)
	# Réunir les empreintes exactes des sources de vision sur un fond transparent.
	masque = SubViewport.new()
	masque.size = Vector2i(800,450)
	masque.transparent_bg = true
	masque.disable_3d = true
	masque.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(masque)
	voile = ColorRect.new()
	voile.size = TAILLE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.z_index = 2
	add_child(voile)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type canvas_item;
uniform sampler2D champ : filter_linear;
uniform float densite;
void fragment(){
	float b = 1.0-texture(champ,UV).a;
	vec2 d = UV-.5;
	float coin = smoothstep(.15,.52,dot(d,d));
	COLOR = vec4(.045,.095,.115,densite*b+.21*coin);
}"""
	voile.material = mat
	mat.set_shader_parameter("champ",masque.get_texture())
	actualiser()

func vision(liste):
	var conserve := {}
	for m in liste:
		if conserve.has(m.cle):
			continue
		if m.has("png"):
			var im := Image.new()
			if im.load_png_from_buffer(Marshalls.base64_to_raw(m.png)) != OK:
				continue
			cache[m.cle] = ImageTexture.create_from_image(im)
		if not cache.has(m.cle):
			continue
		var spot: Sprite2D
		if sources.has(m.cle):
			spot = sources[m.cle].spot
		else:
			spot = Sprite2D.new()
			masque.add_child(spot)
		spot.texture = cache[m.cle]
		m.spot = spot
		conserve[m.cle] = m
	for cle in sources:
		if not conserve.has(cle):
			sources[cle].spot.queue_free()
			cache.erase(cle)
	sources = conserve
	placer_vision()

func placer_vision():
	masque.render_target_update_mode = SubViewport.UPDATE_ONCE
	for m in sources.values():
		var p := vec(m.p)
		var k := zoom/160.0
		m.spot.transform = Transform2D((vec(m.axeX)-p)*k,(vec(m.axeY)-p)*k,ecran(m.p)*0.5)

func actualiser():
	if not voile:
		return
	geo.camera(centre,zoom)
	paysage.camera()
	voile.material.set_shader_parameter("densite",lerpf(.075,.235,smoothstep(.6,1.65,zoom)))
	placer_vision()
