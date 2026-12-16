extends RefCounted

# Gravures originales du pilote. Deux niveaux de détail, mis en cache par motif
# et non par village. Le cadre de 48 unités inclut l’ombre et la sélection.
var planches := preload("res://gravures.gd").new()
const CULTURES := ["Blé","Pâturages","Bois","Verger","Vigne","Pierre","Lin"]
const FOND := '<ellipse cx="24" cy="36" rx="20" ry="5" fill="#392722" fill-opacity=".47"/>'
const FLECHE := '<path fill="#f6d48b" d="M17 35V16H28V35Z"/><path fill="#a56c44" stroke="none" d="M24 18H27V34H24Z"/><path fill="#394860" d="M14 18L22 3L31 18Z"/><path stroke="#bcceed" fill="none" stroke-width="1.2" d="M17 16L22 7"/><path fill="#382429" d="M21 25V22Q22 20 23 22V25Z"/>'
const TRAVERSEE := '<path d="M7 34Q13 31 20 34T33 34L42 33M12 39Q18 37 23 39T34 39" stroke="#214357" stroke-width="4" fill="none"/><path d="M7 33Q13 30 20 33T33 33L42 32M12 38Q18 36 23 38T34 38" stroke="#89d5cc" stroke-width="1.6" fill="none"/><path fill="#e7bd7e" d="M3 21L16 13H32L45 21V32H38C36 17 12 17 10 32H3Z"/><path fill="#fff2bb" d="M3 18L16 10H32L45 18V22L32 15H16L3 22Z"/><path fill="#89573d" d="M21 16H27L26 22H22Z"/>'

func maison(x: int,y: int,k: float,toit: String,fin: bool) -> String:
	var s := '<g transform="translate(%d %d) scale(%.2f)">'%[x,y,k]
	s+='<path fill="#ffdfa2" d="M-10 0V-11L-4-18H9V0Z"/><path fill="#c28d5c" d="M0 0V-11H9V0Z"/>'
	s+='<path fill="'+toit+'" d="M-12-10L-5-20H6L13-10H1L-5-17L-10-10Z"/>'
	s+='<path d="M-7 0V-6H-4V0" fill="#49312a"/>'
	if fin:
		s+='<path d="M-3-18H5" stroke="#ffcf84" stroke-width="1.4"/><path d="M3-7V-4M6-7V-4M-5-12V-10" stroke="#4e362b" stroke-width="1.6"/>'
	return s+'</g>'

func arbre(x: int,y: int,k: float,fruits: bool) -> String:
	var s := '<g transform="translate(%d %d) scale(%.2f)">'%[x,y,k]
	s+='<path stroke-width="3" d="M0 0V-10"/><path d="M0-24Q5-24 6-17Q12-12 6-6Q0-3-6-6Q-12-12-6-17Q-5-24 0-24Z" fill="#426448"/>'
	s+='<path d="M-6-10Q-8-14-4-16Q-3-23 1-22Q4-13-6-10" fill="#a6b655" stroke="none"/>'
	if fruits:
		s+='<path d="M-4-13h.1M2-18h.1M3-9h.1" stroke="#ff9553" stroke-width="3.8"/>'
	return s+'</g>'

func domaine(culture: String,fin: bool) -> String:
	var s := '<path fill="#ce963f" d="M3 31L23 19L45 30L25 41Z"/>'
	if culture=="Bois" or culture=="Verger":
		return s+arbre(15,31,.95,culture=="Verger")+arbre(31,32,1.18,culture=="Verger")+arbre(23,37,.84,culture=="Verger")
	if culture=="Pierre":
		return s+'<path fill="#caba9d" d="M6 33L13 21L19 20L24 9L33 12L38 25L42 32Z"/><path fill="#fff1cc" d="M6 33L13 21L19 20L24 9L28 10L24 24H17L13 33Z"/><path fill="#918983" d="M23 34V27L35 24L41 27V34Z"/><path d="M32 34V29L40 27" fill="none"/>'
	if culture=="Blé":
		s+='<path fill="#edc988" d="M17 36L20 15H29L32 36Z"/><path fill="#ac4d2c" d="M16 16L24 6L33 16Z"/><path d="M23 35V30H26V35" fill="#51342a"/>'
		for i in 4:
			s+='<path transform="rotate(%d 24 19)" d="M24 19V3H29V14H24" fill="#fff1c0"/>'%[i*90+41]
		return s+'<circle fill="#442f25" cx="24" cy="19" r="2"/>'
	var couleur: String={"Lin":"#9bafbc","Vigne":"#878c39","Pâturages":"#95b452"}.get(culture,"#d7b258")
	s+='<path fill="'+couleur+'" d="M3 31L23 19L45 30L25 41Z"/>'
	for i in 3:
		s+='<path d="M%d %dl14-8" stroke="#6e552b" stroke-width="2"/>'%[11+i*6,33+i*3]
	s+=maison(27,26,.91,"#9f432a",fin)
	if culture=="Vigne":
		s+='<path stroke="#59324b" stroke-width="5" d="M11 30h.1M18 34h.1M25 37h.1"/>'
	elif culture=="Pâturages":
		s+=arbre(11,32,.72,false)
	elif culture=="Lin":
		s+='<path stroke="#e2edff" stroke-width="3" d="M11 30l5-3M18 33l5-3M25 36l5-3"/>'
	return s

func motif(cle: String,fin: bool) -> String:
	var s := FOND+'<g stroke="#402b25" stroke-width="'+("1.65" if fin else "2.35")+'" stroke-linejoin="round" stroke-linecap="round">'
	match cle:
		"pont":
			s+=TRAVERSEE
		"ville":
			s+=FLECHE+maison(12,34,.8,"#9e4534",fin)+maison(34,33,.9,"#954729",fin)
			s+='<path fill="#e4be86" d="M5 28L42 28V36L24 40L5 36Z"/><path fill="#613827" d="M20 39V33Q24 27 28 33V39Z"/>'
			for x in [9,38]:
				s+='<path fill="#f2d7a3" d="M%d 36V25h8v11Z"/><path fill="#3d4f69" d="M%d 25l5-9 5 9Z"/>'%[x-4,x-5]
		"bourg":
			s+=FLECHE+maison(15,36,.9,"#b64d34",fin)+maison(33,37,.87,"#a54429",fin)
		"village":
			s+=arbre(34,34,1.,false)+maison(19,37,1.15,"#b55231",fin)
		_:
			s+=domaine(cle,fin)
	return s+'</g>'

func dessiner(v,p: Vector2,type: String,ressource: String,largeur: float,actif: bool):
	if largeur<=0:
		return
	var cle:=type
	if type=="domaine":
		cle=ressource if ressource in CULTURES else "culture"
	var fin:=largeur>=27.
	var id:=cle+("_fin" if fin else "_simple")
	if not planches.images.has(id):
		planches.planche(id,48,48,motif(cle,fin))
	if actif:
		v.draw_circle(p,largeur*.49,Color("ffde8990"),true,-1,true)
		v.draw_arc(p,largeur*.44,0.,TAU,32,Color("603b24"),largeur*.09,true)
		v.draw_arc(p,largeur*.44,0.,TAU,32,Color("fff2af"),largeur*.045,true)
	v.draw_texture_rect(planches.images[id],Rect2(p-Vector2.ONE*largeur*.5,Vector2.ONE*largeur),false)
