extends RefCounted

# Les planches sont gravées à la première ouverture. Les deux silhouettes
# se distinguent par le château arrière et le dessin des voiles.
func batiment(g,couleur: Color,charge: bool) -> Texture2D:
	var teinte := "#"+couleur.to_html(false)
	var cle := "nef/"+teinte+str(charge)
	if g.images.has(cle):
		return g.images[cle]
	var coque := "#8a5038" if charge else "#293f59"
	var svg := """
<g stroke="#291c1d" stroke-linejoin="round" stroke-linecap="round">
<path d="M18 75L27 29 81 68 121 54M4 74L57 8 92 74M24 70L86 21 113 65M45 70L58 10 69 70" stroke-width="1.3" fill="none"/>
<path d="M27 77L26 27M57 75V9M89 76L86 21M94 75L124 54" stroke-width="3"/>
<path d="M26 27Q15 33 9 27L11 32 5 36Q20 38 26 34ZM57 10C46 4 42 14 31 7L34 14 27 17Q33 20 41 18T57 20ZM86 21L74 20 77 24 73 28 86 27Z" fill="%s" stroke-width="1.4"/>
<path d="M45 16L45 10M42 13L48 13" stroke="#ffe3a0" stroke-width="1.8"/>
<path d="M8 39L37 65 10 60Q4 51 8 39Z" fill="#d4aa74" stroke-width="1.8"/>
<path d="M6 34L42 63" stroke="#5a3322" stroke-width="2.2"/>
<path d="M13 40L32 42Q38 50 33 62L15 60Q20 49 13 40Z" fill="#fff2c7" stroke-width="1.9"/>
<path d="M54 24Q76 32 71 43L45 42Q48 32 42 25Z" fill="#ffedba" stroke-width="2"/>
<path d="M42 25L72 24M78 32L96 31M37 45L76 43M72 48L104 46M11 40L35 41" stroke-width="2.7"/>
<path d="M78 32L96 31Q104 37 100 46L78 46Q84 39 78 32Z" fill="#f0d39a" stroke-width="1.8"/>
<path d="M74 48L102 47Q112 55 104 65L77 66Q81 56 74 48Z" fill="#ffedbb" stroke-width="2"/>
<path d="M39 46L72 44Q81 54 75 68Q59 65 39 69Q45 58 39 46Z" stroke-width="2" fill="#fff4d2"/>
<path d="M48 26Q51 31 49 39L70 41Q57 42 45 42Q49 35 44 26ZM78 49Q87 58 81 63L103 64 77 66Q81 57 78 49ZM42 47Q52 54 47 64Q58 62 73 67Q52 64 40 68Q44 56 42 47ZM17 43Q24 51 19 58L32 61 15 60Q20 50 17 43Z" fill="#c99760" stroke="none"/>
<path d="M56 47Q60 53 58 63M66 47Q70 55 68 63M94 50Q97 54 95 61" stroke="#d7b888" fill="none"/>
<path d="M87 36L115 62 99 64Q98 44 87 36Z" fill="#e2c18d" stroke-width="1.5"/>
<path d="M5 65L32 67 35 72 89 72 97 67 115 65Q106 84 89 89L32 89Q17 87 12 76Z" fill="%s" stroke-width="2.5"/>
<path d="M13 75Q58 83 108 73L99 83 89 89 29 89Z" fill="#65382b" stroke-width="2"/>
<path d="M9 69L31 70 34 75H91L99 70 112 68M18 79Q59 86 102 78" stroke="#ffcc72" stroke-width="2" fill="none"/>
<path d="M16 83L35 88H90L100 82 86 86 35 86Z" stroke="none" fill="#c27c46"/>
"""%[teinte,coque]
	if charge:
		svg+='<path d="M8 66L9 60 32 63 33 70 9 69Z" fill="#92532d" stroke-width="2"/><path d="M13 63L13 67M18 64L18 68M24 65L24 68" stroke="#ffdf9a" stroke-width="2"/>'
	else:
		svg+='<path d="M58 47Q63 52 59 55C65 49 69 57 62 58Q65 55 61 56L59 59 62 61 58 60 57 63 55 60 52 61 55 58C53 54 51 55 52 58 45 55 53 49 56 55Q54 52 58 47" stroke="none" fill="#bb7b3b"/>'
	svg+='</g><path d="M11 90L44 91 65 90M57 93L72 93 91 91 108 91M1 88L15 87 23 89M100 87L118 86" fill="none" stroke="#ffefbb" stroke-width="1.8"/>'
	return g.planche(cle,128,96,svg)

func rade(g) -> Texture2D:
	if g.images.has("rade"):
		return g.images.rade
	var svg := """
<rect width="400" height="132" fill="#edcf93"/>
<path d="M0 0H400V47Q75 26 0 67Z" fill="#d7b37b"/>
<path d="M0 26L99 33 86 26 196 30 45 9 160 17 111 0H0ZM400 1L286 22 400 15ZM400 27L300 34 400 39Z" fill="#c4a271"/>
<circle cx="302" cy="40" r="24" fill="#fff0b7"/>
<path d="M0 61L61 65 103 60 183 73 243 65 306 71 349 58 400 63V82H0Z" fill="#a48f66"/>
<path d="M268 77L334 69 363 56 393 58 400 46V91ZM0 51L14 55 33 68 93 74 0 93Z" fill="#606d65"/>
<path d="M0 76H400V132H0Z" fill="#46777a"/>
<path d="M0 84L66 80 106 84 0 91ZM400 111L98 107 36 113 0 111V132H400ZM400 91L309 97 346 99 269 108 400 108Z" fill="#275767"/>
<path d="M0 117L400 124V132H0Z" fill="#133842"/>
<path d="M353 63L356 38H361L364 61Z" fill="#dbc18e" stroke="#46322d" stroke-width="1.5"/>
<path d="M354 45H363V39H354ZM353 39L358 31 364 39Z" fill="#993d2e" stroke="#473329" stroke-width="1.5"/>
<path d="M55 38Q63 36 65 42Q68 37 76 37M86 20Q92 19 95 23Q98 19 103 20M322 24Q328 23 331 27Q333 22 338 22" fill="none" stroke="#634936" stroke-width="1.4"/>
<path d="M272 78H329M290 81H323M278 84H310M289 88H333M265 92H315M300 96H345" stroke="#ebd299" stroke-width="2"/>
"""
	for i in 70:
		var x := i*71%399
		var y := 79+(i*19+i*i*7)%51
		svg+='<path d="M%d %dq3 2 6 0t8 0h%d" fill="none" stroke="#ffedcb" opacity=".46"/>'%[x,y,2+i%13]
	return g.planche("rade",400,132,svg)

func panorama(v,f: Dictionary):
	var g=v.gravure
	v.draw_texture_rect(rade(g),Rect2(40,303,400,132),false)
	var poses := [[194,116,144],[80,99,96],[323,103,84],[377,84,44],[124,82,39]]
	var t: float=v.jeu.temps if v.jeu.vitesse else 0.
	for i in range(mini(5,int(f.nombre))-1,-1,-1):
		var pose: Array=poses[i]
		var taille: float=pose[2]
		var pos := Vector2(40+pose[0],303+pose[1]+.85*sin(t*1.4+i*1.2))
		var charge: bool=i>=f.nombre-f.get("flutes",0)
		v.draw_texture_rect(batiment(g,Color("254883"),charge),Rect2(pos-Vector2(.5,.75)*taille,Vector2(taille,.75*taille)),false)
	v.draw_line(Vector2(40,303),Vector2(440,303),v.CUIVRE,1.)
	v.draw_line(Vector2(40,435),Vector2(440,435),v.CUIVRE,1.)
