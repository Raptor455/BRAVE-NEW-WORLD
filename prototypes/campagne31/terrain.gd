extends Node2D

# Toutes les coordonnées d'affichage sont relatives à Paris pour conserver la
# précision du curseur, même à l'échelle des quartiers. La simulation garde ses km.
const MILIEU := Vector2(800,450)
const TAILLE := MILIEU * 2
var centre := Vector2.ZERO
var zoom := 3.0
var cible := 3.0
var ancre := MILIEU
var couches := []
var sources := {}
var cache := {}
var voile: ColorRect
var masque: SubViewport
var fondu: ShaderMaterial
var precision := 0.0

static func vec(p) -> Vector2:
	return Vector2(p[0],p[1])

func ecran(p) -> Vector2:
	return MILIEU + (vec(p) - centre)*zoom

func carte(p: Vector2) -> Vector2:
	return centre + (p-MILIEU)/zoom

func ajuster():
	var marge := MILIEU * maxf(0.0, 1.0/0.38-1.0/zoom)
	centre = centre.clamp(-marge,marge)
	actualiser()

func pointer(p: Vector2, facteur: float):
	ancre = p
	cible = clampf(cible*facteur,0.38,64.0)

func avancer(dt: float):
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
	fondu = ShaderMaterial.new()
	fondu.shader = Shader.new()
	fondu.shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 d = min(UV,vec2(1.)-UV);
	COLOR.a *= smoothstep(0.,0.055,min(d.x,d.y));
}"""
	var atlas = JSON.parse_string(FileAccess.get_file_as_string("res://atlas/sol.json"))
	for d in atlas:
		var im := Image.load_from_file("res://atlas/"+d.nom)
		ajouter(d,im)
	# Réunir les empreintes exactes des sources de vision sur un fond transparent.
	masque = SubViewport.new()
	masque.size = Vector2i(800,450)
	masque.transparent_bg = true
	masque.disable_3d = true
	masque.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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

func ajouter(d: Dictionary, im: Image):
	var couche := Sprite2D.new()
	couche.texture = ImageTexture.create_from_image(im)
	couche.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if d.s > 0.38:
		couche.material = fondu
	add_child(couche)
	d.sprite = couche
	couches.append(d)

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
	for m in sources.values():
		var p := vec(m.p)
		var k := zoom/160.0
		m.spot.transform = Transform2D((vec(m.axeX)-p)*k,(vec(m.axeY)-p)*k,ecran(m.p)*0.5)

func actualiser():
	if not voile:
		return
	precision = 0.38
	var couvert := false
	for i in range(couches.size()-1,-1,-1):
		var d: Dictionary = couches[i]
		var s: Sprite2D = d.sprite
		var facteur: float = zoom/d.s
		s.position = ecran(d.p)
		s.scale = Vector2.ONE*facteur
		var demi := MILIEU*facteur
		var ecart := (s.position-MILIEU).abs()
		var opacity := smoothstep(0.55,0.92,facteur) if d.s > 0.38 else 1.0
		s.visible = not couvert and opacity>0.0 and ecart.x<demi.x+800 and ecart.y<demi.y+450
		if not s.visible:
			continue
		s.modulate.a = opacity
		if ecart.x<demi.x*.87 and ecart.y<demi.y*.87:
			precision = maxf(precision,d.s)
		if opacity>=1.0 and ecart.x+800<demi.x*.88 and ecart.y+450<demi.y*.88:
			couvert = true
	voile.material.set_shader_parameter("densite",lerpf(.105,.31,smoothstep(.6,.95,zoom)))
	placer_vision()


# Les cadres demandés en cours de partie s'ajoutent aux niveaux fixes.
# Huit cadres au plus, y compris les vues quittées avant la fin du calcul.
var recherches := 0
var calcul := false
var delai := 0.0
var sondage := 0.0
var dernier_centre := Vector2.ZERO
var ancien_zoom := 0.0
var recents := []

func requetes(pont, dt: float, suivi: bool):
	if not pont.pret:
		return
	if (centre!=dernier_centre and not suivi) or ancien_zoom!=zoom:
		dernier_centre = centre
		ancien_zoom = zoom
		delai = 0
	delai += dt
	if calcul:
		sondage += dt
		if sondage>.18 and pont.libre():
			sondage = 0
			pont.ajouter({"type":"sonde"})
		return
	if delai<.38 or zoom<.7 or cible!=zoom or not pont.libre():
		return
	var disponible := false
	for d in couches:
		var ecart: Vector2 = (vec(d.p)-centre).abs()*d.s
		if d.s>=zoom*.53 and d.s<=zoom*1.55 and ecart.x<460 and ecart.y<275:
			disponible = true
			break
	if not disponible:
		calcul = true
		recherches+=1
		pont.ajouter({"type":"secteur","x":centre.x,"y":centre.y,"zoom":zoom})

func recevoir(r: Dictionary):
	if r.has("calcul"):
		return
	calcul = false
	delai = 0
	if not r.sol or not r.sol.has("jpg"):
		delai = -8
		return
	var im := Image.new()
	if im.load_jpg_from_buffer(Marshalls.base64_to_raw(r.sol.jpg))!=OK:
		return
	if recents.size()>=8:
		var retire: Dictionary = recents.pop_front()
		couches.erase(retire)
		retire.sprite.queue_free()
	var d := {"s":r.sol.s,"p":r.sol.p}
	ajouter(d,im)
	recents.append(d)
	couches.sort_custom(func(a,b):return a.s<b.s)
	for i in couches.size():
		move_child(couches[i].sprite,i)
	actualiser()
	d.sprite.self_modulate.a=0
	create_tween().tween_property(d.sprite,"self_modulate:a",1.0,.24)
