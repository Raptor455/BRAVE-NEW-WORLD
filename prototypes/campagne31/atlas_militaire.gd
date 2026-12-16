extends RefCounted

# Dessin en pixels écran, sans état de simulation. Palette de l’atlas.
const BRUN := Color("392619")
const LIN := Color("fff0c9")
const OCRE := Color("c59554")
const NUIT := Color("102332")
const OR := Color("efc781")

static func tente(v: CanvasItem, p: Vector2, u: float, couleur: Color):
	var a := p+Vector2(-1,0)*u
	var b := p+Vector2(-.26,-1.22)*u
	var c := p+Vector2(.47,.09)*u
	var d := p+Vector2(1.22,-.15)*u
	var e := p+Vector2(.48,-1.31)*u
	v.draw_colored_polygon([a,c,d+Vector2(.28,.13)*u,p+Vector2(-.64,.22)*u],Color("37220d79"))
	v.draw_colored_polygon([a,b,c],LIN)
	v.draw_colored_polygon([b,e,d,c],OCRE)
	v.draw_polyline([a,b,e,d,c,a],BRUN,1.,true)
	v.draw_line(b,c,BRUN,1.,true)
	v.draw_colored_polygon([p+Vector2(-.53,0)*u,b.lerp(p,.32),p+Vector2(-.03,0)*u],BRUN)
	v.draw_line(b.lerp(c,.66),e.lerp(d,.66),couleur,maxf(1.,u*.13),true)
	v.draw_line(b,e,LIN,1.,true)

static func camp(v: CanvasItem, p: Vector2, e: float, couleur: Color):
	for i in 3:
		tente(v,p+Vector2(26*i-28,-15)*e,11*e,couleur)
	tente(v,p+Vector2(-21,1)*e,13*e,couleur)
	tente(v,p+Vector2(11,3)*e,17*e,couleur)

static func pion(v, f: Vector2, drapeau: Texture2D, nom: String, nombre: String, actif: bool) -> Rect2:
	var bord := LIN if actif else OCRE
	var texte: float = v.titre.get_string_size(nom,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var chiffres: float = v.gras.get_string_size(nombre,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
	var largeur := 45.+chiffres+texte+(14 if texte else 0)
	var centre := f-Vector2((largeur-23)*.5,0)
	var r := Rect2(centre+Vector2(3,-13),Vector2(largeur-3,26))
	v.boite(r,NUIT,bord,3,true)
	var coins := PackedVector2Array([centre+Vector2(-23,0),centre+Vector2(0,-20),centre+Vector2(23,0),centre+Vector2(0,20)])
	v.draw_colored_polygon(coins,Color("204673") if actif else NUIT)
	coins.append(coins[0])
	v.draw_polyline(coins,bord,2.,true)
	if drapeau:
		v.jeu.armees.pavillon(v,drapeau,centre-Vector2(13,7),26.,0.)
	else:
		v.draw_texture_rect(v.blason(),Rect2(centre-Vector2(8,9),Vector2(16,18)),false)
	if actif:
		v.draw_circle(centre-Vector2(0,17),2.5,OR,true,-1,true)
	if not nom.is_empty():
		v.mot(centre+Vector2(29,5),nom,16,LIN,v.titre)
	v.mot(centre+Vector2(largeur-chiffres-9,5),nombre,15,OR if actif else LIN,v.gras)
	return Rect2(centre-Vector2(23,20),Vector2(largeur+23,40))

# Frise symbolique. Aucune géométrie jouable ne provient de cette vue.
static func frise(v: CanvasItem, p: Vector2, couleur: Color, assiege: Color):
	v.draw_set_transform(p)
	v.draw_rect(Rect2(0,0,374,94),Color("ddc79b"))
	for j in 2:
		var chaine := PackedVector2Array([Vector2(0,94)])
		for i in 35:
			chaine.append(Vector2(i*11,27+18*j+sin(i*.69+j)*9+cos(i*2.3)*4))
		chaine.append(Vector2(374,94))
		v.draw_colored_polygon(chaine,Color("a19c82") if j==0 else Color("737d67"))
	v.draw_rect(Rect2(0,66,374,28),Color("948950"))
	for i in 36:
		var a := Vector2(5+(i*73)%354,69+(i*19)%24)
		v.draw_line(a,a+Vector2(7,-2),Color("675537"),1,true)
	for i in 15:
		var x := 154.+i*13
		var y := 34.+sin(i*13.4)*7
		v.draw_rect(Rect2(x,y,15,32),LIN)
		v.draw_colored_polygon([Vector2(x-2,y),Vector2(x+7,y-11),Vector2(x+17,y)],BRUN if i%3 else Color("883e25"))
		v.draw_rect(Rect2(x+5,y+3,3,6),BRUN)
	v.draw_rect(Rect2(144,49,220,23),Color("ceb081"))
	for i in 27:
		v.draw_rect(Rect2(145+8*i,45,5,5),LIN)
	for i in 21:
		var a := Vector2(148+10*i,52)
		v.draw_rect(Rect2(a,Vector2(2,5)),BRUN)
		v.draw_line(a+Vector2(0,18),a+Vector2(7,11),OCRE,1,true)
	for x in [148,212,252,352]:
		v.draw_rect(Rect2(x-10,32,20,42),LIN)
		v.draw_rect(Rect2(x+3,32,7,42),OCRE)
		v.draw_colored_polygon([Vector2(x-14,33),Vector2(x,11),Vector2(x+14,33)],NUIT)
		v.draw_rect(Rect2(x-3,40,4,8),BRUN)
		v.draw_line(Vector2(x-10,34),Vector2(x+10,34),BRUN,1)
		for i in 4:
			v.draw_line(Vector2(x+3,50+i*5),Vector2(x+9,46+i*5),BRUN,1,true)
	v.draw_circle(Vector2(232,62),9,BRUN)
	v.draw_rect(Rect2(223,62,18,11),BRUN)
	for x in [64,252]:
		v.draw_line(Vector2(x,9),Vector2(x,61),BRUN,2)
		v.draw_colored_polygon([Vector2(x,9),Vector2(x+22,12),Vector2(x+17,16),Vector2(x+22,21),Vector2(x,19)],couleur if x==64 else assiege)
	camp(v,Vector2(56,76),1.25,couleur)
	tente(v,Vector2(124,85),19,couleur)
	v.draw_rect(Rect2(0,0,374,94),OR,false,1.5)
	v.draw_set_transform(Vector2.ZERO)
