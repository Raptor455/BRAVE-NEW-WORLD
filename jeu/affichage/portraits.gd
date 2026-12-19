extends RefCounted

# Portraits gravés des généraux, repris de portraits120.gd (V250) : livrée du
# pays, visage, coiffure, monture, chevrons et étoile de légende. Le dessin est
# tiré du nom (même chef, même visage) ; texture() le rend en image, en cache.
# Miniatures originales de cabinet. Il s’agit d’interprétations graphiques
# des personnages de la campagne. Aucun tirage de la partie n'est consommé.
const LIVREES := {
	"fra":["#2e5584","#192e4e","#8eb9dd"],
	"ang":["#963937","#511d26","#f97a57"],
	"esp":["#9a6330","#492b26","#efbc5e"],
	"hol":["#ce6632","#78311f","#ffb760"],
	"por":["#7e2e3b","#391e30","#c7595c"],
	"sue":["#2f5f9e","#1b3157","#f2cf4a"],
	"dan":["#a0262c","#55161b","#f2ece0"],
	"franc":["#34675e","#193838","#84b7a1"]
}
const CHEVEUX := [
	["#40302b","#95694b"],["#72665a","#d8c5a6"],
	["#292330","#76534d"],["#814a32","#e8a65b"]
]
# Teinte de cheveux, couvre-chef, barbe, fraise, profil inversé.
const MODELES := {
	"sully":[1,0,1,true,false],
	"lesdiguières":[1,2,2,true,true],
	"champlain":[0,1,0,false,false],
	"ambrogio spinola":[2,0,1,true,true],
	"maurice de nassau":[3,0,2,true,false],
	"horace vere":[0,2,1,false,true],
	"pedro de toledo":[2,1,2,true,false],
	"comte de fuentes":[1,1,2,true,false],
	"frédéric-henri":[3,0,0,true,true],
	"christian iv":[0,2,1,false,false]
}
static var _cache := {}
static var _ordre: Array[String] = []

# Texture du portrait (160 × 160 à l'échelle 2), gardée pour les 32 derniers.
static func texture(chef: String, pays: String, chevrons := 0, legende := false) -> Texture2D:
	var cle := "%s/%s/%d/%s" % [pays, chef, chevrons, legende]
	if _cache.has(cle):
		return _cache[cle]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160">' \
		+ miniature(chef, pays, chevrons, legende) + '</svg>'
	var im := Image.new()
	if im.load_svg_from_string(svg, 2.0) != OK:
		push_error("Portrait illisible : " + chef)
		return null
	im.generate_mipmaps()
	if _ordre.size() >= 32:
		_cache.erase(_ordre.pop_front())
	_cache[cle] = ImageTexture.create_from_image(im)
	_ordre.append(cle)
	return _cache[cle]

static func fond() -> String:
	var s := '<circle cx="80" cy="80" r="78" fill="#09151d" stroke="#502e1a" stroke-width="3"/>'
	s+='<circle cx="80" cy="80" r="72" fill="#613728"/><circle cx="72" cy="71" r="60" fill="#975634"/>'
	s+='<circle cx="70" cy="69" r="51" fill="#b97441"/><circle cx="67" cy="66" r="43" fill="#d09653"/>'
	for i in 36:
		s+='<path transform="rotate(%d 80 80)" d="M78 9L80 44 82 9Z" fill="#ffe7a3" opacity=".13"/>'%(i*10)
	return s

static func habit(c: Array, fraise: bool, manteau: bool) -> String:
	# Le buste se termine sur la courbe intérieure de la monture.
	var s := '<g stroke="#2b1c1b" stroke-width="2.4" stroke-linejoin="round">'
	s+='<path fill="%s" d="M19 117Q26 103 61 95L99 90Q131 96 141 117A71.4 71.4 0 0 1 19 117Z"/>'%c[1]
	s+='<path fill="%s" d="M21 117Q29 105 57 99L68 149Q37 144 21 117ZM83 148L102 98Q131 103 138 116Q122 145 83 148Z"/>'%c[0]
	s+='<path fill="none" stroke="%s" d="M28 113L43 107 49 119M114 106Q129 108 135 118M116 114L125 128"/>'%c[2]
	if manteau:
		s+='<path fill="#30404a" d="M43 111L61 103 99 100 106 118 87 149Q69 152 49 142Z"/>'
		s+='<path fill="#77878d" stroke="none" d="M49 114L64 117 74 148 64 144ZM84 119L96 112 88 132 80 141Z"/>'
	else:
		s+='<path stroke="#c88d4c" fill="none" d="M49 113Q54 135 68 147M96 119L85 147M75 114V148"/>'
		for i in 4:
			s+='<circle cx="70" cy="%d" r="2.2" fill="#ffdd82" stroke-width="1"/>'%(121+i*8)
	s+='<path fill="%s" stroke="#dfae62" d="M111 98Q90 127 54 145L72 150Q107 132 124 104Z"/>'%c[1]
	s+='<path fill="none" stroke="%s" d="M115 106Q92 133 67 144"/>'%c[2]
	s+='<path fill="#925033" d="M60 84H99L104 104Q85 120 63 107Z"/>'
	if fraise:
		s+='<path fill="#d6c39f" d="M40 94Q76 77 117 92L123 103Q116 123 76 126 38 119 35 102Z"/>'
		for i in 15:
			var angle := (i-7)*.192
			var x := 79+39*sin(angle)
			var y := 93+19*cos(angle)
			s+='<path transform="translate(%.1f %.1f) rotate(%.1f)" fill="#fff2ce" stroke="#9a7f62" stroke-width="1.6" d="M-3 -8Q-8 12 0 12T3 -8L0 4Z"/>'%[x,y,-31*angle]
	else:
		s+='<path fill="#fff0cc" d="M44 87L68 102 68 132 51 119 34 118ZM72 111L110 86 121 115 102 118 80 136Z"/>'
		s+='<path fill="#bda989" stroke="none" d="M44 94L64 104 65 124ZM78 113L110 96 86 117Z"/>'
		s+='<path stroke="#87674f" fill="none" stroke-width="1.3" d="M42 114L55 115 64 123M83 129L99 114 115 111"/>'
	return s+'</g>'

static func visage(modele: Array, signe: int) -> String:
	var h: Array=CHEVEUX[modele[0]]
	var peau: String=["#e5a376","#e3aa77","#d28a60","#dda072"][signe%4]
	var s := '<g stroke="#37201c" stroke-width="2.3" stroke-linejoin="round" stroke-linecap="round">'
	# Nuque et mèches derrière le visage, de trois quarts.
	s+='<path fill="%s" d="M51 65Q35 43 55 31Q61 15 87 21 104 16 113 39 126 47 116 62 122 80 110 90L116 96 105 94 103 101 89 86 61 86Z"/>'%h[0]
	s+='<path fill="%s" d="M54 44Q64 22 86 30 105 35 103 59L99 80 91 95 76 105 64 103 56 92 52 78 50 66 53 57Z"/>'%peau
	s+='<path stroke="none" fill="#a45137" d="M80 31Q105 33 101 68L94 88 77 102 69 95 80 87 85 72 92 63 88 48Z"/>'
	s+='<path stroke="none" fill="#ffc790" d="M55 51Q57 30 75 31L85 44 76 50ZM74 65L89 63 82 75 75 79ZM54 67L61 66 57 74Z"/>'
	s+='<path fill="#ca805b" d="M99 62Q113 53 110 68 108 80 99 79L97 74"/>'
	s+='<path d="M101 69Q107 60 107 68L103 73" fill="none" stroke="#7e3929" stroke-width="1.6"/>'
	# Chevelure et reflets gravés à la tempe.
	s+='<path d="M48 54Q41 35 59 26 72 14 90 23 112 22 113 47L112 59Q102 52 96 69L91 58 92 47Q82 33 61 35Z" fill="%s"/>'%h[0]
	s+='<path stroke="%s" fill="none" d="M52 41Q59 28 73 26M68 30Q85 22 101 36M95 40Q105 42 103 54M109 41L109 53M113 76Q113 84 108 86"/>'%h[1]
	# Deux yeux asymétriques, arcade, nez et ombre au coin de la bouche.
	s+='<path fill="%s" d="M52 54Q55 48 64 54L64 57 57 54ZM72 54Q83 46 91 53L83 52 73 57Z"/>'%h[0]
	s+='<path fill="#ffebbd" stroke-width="1.5" d="M53 60Q58 56 63 61 58 64 53 60ZM73 61Q81 54 88 60 80 66 73 61Z"/>'
	s+='<circle fill="#362223" cx="57" cy="60" r="1.5"/><circle fill="#362223" cx="79" cy="60" r="1.9"/>'
	s+='<path d="M68 56L61 73Q62 76 69 75L73 73" fill="#f4ad72" stroke="#833d27"/>'
	s+='<path d="M74 73L80 78M73 65Q80 68 85 64M62 46L77 44M62 88Q68 91 77 87" fill="none" stroke="#984c33" stroke-width="1.5"/>'
	if (signe>>4)%2:
		s+='<path d="M77 67L86 70M76 75L83 81M58 48L75 47" fill="none" stroke="#7e422f" stroke-width="1.2"/>'
	match modele[2]:
		0:
			s+='<path fill="%s" d="M64 93L72 95 82 91 77 103 69 112 62 103Z"/>'%h[0]
		1:
			s+='<path fill="%s" d="M54 82L63 92 72 95Q86 90 98 68L96 88Q86 104 65 116L56 103Z"/>'%h[0]
			s+='<path stroke="%s" fill="none" d="M60 95L65 107M67 98L68 106M76 101L86 91M87 84L93 76"/>'%h[1]
		2:
			s+='<path fill="%s" d="M53 76L62 91 70 95 85 87 98 69 97 90 89 103 77 110 65 108 57 102Z"/>'%h[0]
			s+='<path stroke="%s" fill="none" d="M59 93L63 100M68 97L71 105M78 96L77 103M83 99L93 84"/>'%h[1]
	s+='<path fill="%s" d="M68 79Q62 76 56 83L48 86Q58 90 68 83 81 88 90 82L96 76 85 80Q73 76 68 79Z"/>'%h[0]
	s+='<path stroke="%s" fill="none" stroke-width="1.6" d="M56 85L64 81M72 81Q83 85 89 80"/>'%h[1]
	return s+'</g>'

static func coiffure(style: int,c: Array) -> String:
	var s := '<g stroke="#251b1c" stroke-linejoin="round" stroke-width="2">'
	match style:
		1:
			s+='<path fill="#282730" d="M46 42L55 23Q76 10 104 22L114 40Z"/>'
			s+='<path fill="#826043" d="M49 33Q78 22 110 32L113 42H46Z"/>'
			s+='<path fill="#302b30" d="M17 54Q46 32 95 34L131 38 116 51Q77 32 17 54Z"/>'
			s+='<path fill="#fff1cc" d="M108 34Q105 11 129 24L139 39 126 31 129 37 119 34 119 41Z"/>'
			s+='<circle cx="108" cy="34" r="5" fill="#efb34c"/>'
		2:
			s+='<path fill="%s" d="M37 42Q43 23 67 19 92 9 117 31L112 46Q92 32 37 42Z"/>'%c[1]
			s+='<path fill="%s" d="M40 39Q60 26 114 40L111 48Q78 36 40 44Z"/>'%c[0]
			s+='<path stroke="#f3c165" d="M48 40Q75 31 112 45" fill="none"/>'
			s+='<path fill="#f6dea5" d="M104 40Q96 11 120 28L117 35 110 29 112 35Z"/>'
			s+='<circle cx="105" cy="41" r="4" fill="#ffca68"/>'
	return s+'</g>'

static func monture() -> String:
	var s := '<circle cx="80" cy="80" r="74" stroke="#3b251a" stroke-width="7" fill="none"/>'
	s+='<circle cx="80" cy="80" r="75" stroke="#c89149" stroke-width="4" fill="none"/>'
	s+='<path stroke="#ffe394" stroke-width="2.6" d="M9 102A75 75 0 0 1 122 18" fill="none"/>'
	s+='<circle cx="80" cy="80" r="71" stroke="#fbe3a5" stroke-width="1.3" fill="none"/>'
	for i in 32:
		s+='<circle transform="rotate(%.2f 80 80)" cx="80" cy="5" r="1.35" fill="#ffe6a4" stroke="#784021" stroke-width=".65"/>'%(i*11.25)
	return s

static func insignes(chevrons: int,legende: bool) -> String:
	if chevrons==0 and not legende:
		return ""
	var s := '<g stroke="#633f1f" stroke-width="1.7">'
	s+='<path fill="#102638" stroke="#f7ce78" d="M65 124H95V144L80 154 65 144Z"/>'
	if legende:
		s+='<path fill="#ffd170" d="M80 105L84 113 94 114 87 121 89 131 80 126 71 131 73 121 66 114 76 113Z"/>'
		s+='<path fill="#fff4b6" stroke="none" d="M80 110L81 119 71 116 78 115Z"/>'
	for i in chevrons:
		s+='<path transform="translate(0 %d)" stroke="none" fill="#ffda88" d="M70 140L80 145 90 140V144L80 149 70 144Z"/>'%(-6*i)
	return s+'</g>'

static func miniature(chef: String,pays: String,chevrons: int,legende: bool) -> String:
	var nom := chef.strip_edges().to_lower()
	var graine := nom.hash()
	var c: Array=LIVREES.get(pays,LIVREES.franc)
	var modele: Array=MODELES.get(nom,[
		(graine>>3)%4,(graine>>7)%3,(graine>>12)%3,
		bool((graine>>16)%2),bool((graine>>20)%2)])
	var s := fond()
	if modele[4]:
		s+='<g transform="translate(160 0) scale(-1 1)">'
	s+=habit(c,modele[3],bool((graine>>10)%2))
	s+=visage(modele,graine)
	s+=coiffure(modele[1],c)
	if modele[4]:
		s+='</g>'
	return s+monture()+insignes(clampi(chevrons,0,3),legende)
