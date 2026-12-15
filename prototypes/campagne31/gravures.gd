extends RefCounted

# Vignettes de lecture de la carte. Le plan de chaque ville à grande échelle
# vient toujours des données de la campagne. Aucun téléchargement de police.
var images := {}
const TOITS := ["#b75636","#a44332","#ca7047","#564d52","#685052"]
const SIGNES := {
	"conseil":"M2 9L12 3 22 9ZM4 11H20M6 12V18M10 12V18M14 12V18M18 12V18M3 19H21M2 22H22",
	"compagnies":"M3 21V4M3 5Q9 1 13 5T22 5V15Q18 18 13 15T3 15M2 3H4",
	"batailles":"M4 3L8 4 19 17 17 19 4 8ZM13 20L20 13M18 18L22 22M10 14L6 19M5 18L2 21M4 13L11 20M14 8L18 4 21 3 20 8 17 11",
	"journal":"M12 6Q8 2 2 4V19Q8 17 12 21 16 17 22 19V4Q16 2 12 6V21M5 8H9M5 12H9M15 8H19M15 12H19",
	"atlas":"M2 5L9 2 16 5 22 2V19L16 22 9 19 2 22ZM9 2V19M16 5V22",
	"courbes":"M1 19L9 5 18 19ZM13 12L17 7 23 19H17M6 11L9 13 12 11",
	"chercher":"M16 16L22 22 M18 10A8 8 0 1 0 2 10 8 8 0 1 0 18 10Z",
	"etapes":"M3 12A9 9 0 1 0 21 12 9 9 0 1 0 3 12ZM8 12A4 4 0 1 0 16 12 4 4 0 1 0 8 12ZM12 0V5M12 19V24M0 12H5M19 12H24",
	"mesurer":"M2 16L16 2 22 8 8 22ZM6 12L9 15M9 9L11 11M12 6L15 9",
	"marine":"M12 7V22M8 10H16M3 14Q4 20 12 22 20 20 21 14M1 17L3 14 6 16M18 16L21 14 23 17M15 4A3 3 0 1 0 9 4 3 3 0 1 0 15 4Z",
	"pluie":"M4 14C-1 12 2 5 6 6 10 -1 18 1 19 7 25 9 23 14 20 14ZM7 17L5 21M13 17L11 21M19 17L17 21",
	"suivre":"M2 12L22 2 13 22 11 13ZM11 13L22 2",
	"fiche":"M3 3H21V21H3ZM7 8H17M7 12H17M7 16H13",
	"routes":"M2 20Q2 10 12 13T22 3M6 22Q6 16 12 17T22 10",
	"vue":"M2 8L12 2 22 8 12 14ZM2 12L12 18 22 12M2 16L12 22 22 16",
	"marche":"M2 12H21M14 5L21 12 14 19",
	"depart":"M5 22V2M5 4C10 0 14 8 21 4V15C14 19 10 11 5 15",
	"buts":"M7 3H17V9Q17 15 12 15Q7 15 7 9ZM7 5H3Q3 12 8 12M17 5H21Q21 12 16 12M12 15V20M7 21H17",
	"bureaux":"M2 5Q7 3 12 6Q17 3 22 5V19Q16 17 12 20Q7 17 2 19ZM12 6V20",
	"gestion":"M3 5H21M3 12H21M3 19H21",
	"grain":"M12 22V9M12 11C6 11 5 8 5 5Q11 6 12 11M12 16C6 16 5 13 5 10Q11 11 12 16M12 21C6 21 5 18 5 15Q11 16 12 21M12 9Q7 4 12 1 17 4 12 9M12 11Q18 11 19 5 14 5 12 11M12 16Q18 16 19 10 14 10 12 16M12 21Q18 21 19 15 14 15 12 21",
	"couronne":"M3 16L1 6 7 11 12 3 17 11 23 6 21 16ZM4 20H20"
}

func planche(cle: String,w: int,h: int,corps: String) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'%[w,h,w,h]+corps+'</svg>'
	var im := Image.new()
	if im.load_svg_from_string(svg,2.0)!=OK:
		push_error("Gravure illisible "+cle)
		return null
	im.generate_mipmaps()
	images[cle]=ImageTexture.create_from_image(im)
	return images[cle]

func signe(cle: String) -> Texture2D:
	if images.has(cle):
		return images[cle]
	return planche(cle,24,24,'<path d="'+SIGNES[cle]+'" fill="none" stroke="#fff" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/>')

func ecu() -> Texture2D:
	if images.has("ecu"):
		return images.ecu
	var s := '<path fill="#162539" stroke="#d9ac61" stroke-width="2" d="M5 12Q23 14 32 5Q41 14 59 12L57 43Q56 60 32 69Q8 60 7 43Z"/>'
	s+='<path fill="#234d8c" stroke="#f9d88c" d="M9 16Q24 17 32 10Q40 17 55 16L53 43Q52 57 32 65Q12 57 11 43Z"/><path fill="#142d69" d="M32 11Q40 17 54 17L52 43Q51 56 32 64Z"/>'
	for pos in ["21 30","43 30","32 49"]:
		s+='<g transform="translate('+pos+')" fill="#ffda84"><path d="M0 -10C-6 -4 0 0 -1 3C-5 -9 -13 -1 -7 2Q-8 -2 -4 0L-2 3H-5V5H-2L-5 8Q-1 8 0 5Q1 8 5 8L2 5H5V3H2L4 0Q8 -2 7 2C13 -1 5 -9 1 3C0 0 6 -4 0 -10ZM0 5L-2 8 0 11 2 8Z"/></g>'
	return planche("ecu",64,72,s)

func boussole() -> Texture2D:
	if images.has("rose"):
		return images.rose
	var s := '<circle cx="50" cy="50" r="41" stroke="#f9d69a" stroke-width="1.5" fill="#12212e"/><circle cx="50" cy="50" r="35" stroke="#b19253" fill="none"/>'
	for i in 40:
		s+='<path transform="rotate(%d 50 50)" stroke="#ddbf87" stroke-width="1.2" d="M50 11V%d"/>'%[9*i,17 if i%5==0 else 14]
	for j in [45,0]:
		for i in 4:
			var y := 21 if j else 2
			s+='<g transform="rotate(%d 50 50)"><path fill="#ffdf9a" stroke="#111d28" stroke-width="1.3" d="M42 50L50 %d 58 50Z"/><path fill="#b87a42" d="M50 %dL57 50H50Z"/></g>'%[i*90+j,y,y+2]
	s+='<circle cx="50" cy="50" r="6" fill="#182b3c" stroke="#fadc94" stroke-width="2"/>'
	return planche("rose",100,100,s)

static func maison(x: int,y: int,h: int,c: String) -> String:
	return '<g transform="translate(%d %d)"><path fill="#ae7850" d="M-10 0V-%dH10V0Z"/><path fill="#ffdfa1" d="M-11 0V-%dL-5 -%d 1 -%dV0Z"/><path fill="%s" d="M-5 -%dH8L15 -%dH1Z"/><path fill="#442e26" d="M-6 -2V-7H-3V-2ZM4 -4V-8H6V-4Z"/></g>'%[x,y,h,h,h+9,h,c,h+9,h]

static func tour(x: int,y: int,h: int,fleche: int) -> String:
	var s := '<g transform="translate(%d %d)"><path d="M-8 32V0H8V32" fill="#f9db9f"/><path d="M1 32V0H8V32" fill="#b0855c"/><path d="M-9 3H9V0H-9Z" fill="#f3c17e"/><path d="M-5 13V7M-1 13V7M4 13V7" stroke-width="2.3"/>'%[x,y-h]
	if fleche:
		s+='<path d="M-11 0L0 -%d 11 0Z" fill="#353c4a"/><path d="M-9 -1L0 -%d -3 -1Z" stroke="none" fill="#86929b"/>'%[fleche,fleche-3]
	else:
		s+='<path d="M-8 0V-5H-4V-2H4V-5H8V0Z" fill="#fae1ae"/>'
	return s+'</g>'

# Enseignes de carte inspirées des couleurs des couronnes en 1607.
# La bannière personnelle du régiment, si présente, reste prioritaire.
const TEINTES := {"fra":"#224989","ang":"#b82a2c","eng":"#b82a2c","esp":"#ffc757","hol":"#ef8736","pbu":"#ef8736","por":"#b62f2a"}

func enseigne(pays: String="fra") -> Texture2D:
	var cle := "enseigne_"+pays
	if images.has(cle):
		return images[cle]
	var fond := "#fff3d4"
	var dessin := ""
	match pays:
		"fra":
			fond="#204587"
			dessin='<path fill="#fff5d4" d="M22 3H31V20H82L80 24 82 28H31V45H22V28H3V20H22Z"/>'
			for y in [11,37]:
				dessin+='<path transform="translate(55 %d)" fill="#ffdc80" d="M0 -7Q4 -2 1 2Q5 -5 8 -1L6 2Q5 -1 2 2L5 4H2L0 7 -2 4H-5L-2 2Q-5 -1 -6 2L-8 -1Q-5 -5 -1 2Q-4 -2 0 -7Z"/>'%y
		"ang","eng":
			dessin='<path fill="#bd2028" d="M28 2H40V18H84L81 24 84 30H40V46H28V30H2V18H28Z"/>'
		"esp":
			fond="#ffda7b"
			dessin='<path stroke="#ad1c20" stroke-width="9" d="M4 4L84 44M4 44L84 4"/><path stroke="#ad1c20" stroke-width="4" d="M24 5V22M24 26V43M63 5V22M63 26V43"/>'
		"hol","pbu","ned":
			dessin='<path fill="#ed752b" d="M2 2H93L85 16H2Z"/><path fill="#234682" d="M2 32H85L93 46H2Z"/>'
		"por":
			dessin='<path fill="#b52029" d="M18 5H57V25Q56 39 37 44Q18 39 18 25Z"/><path fill="#fff9dc" d="M25 11H50V25Q50 34 37 38Q25 34 25 25Z"/><path fill="#255186" d="M35 13H40V21H47V26H40V34H35V26H28V21H35Z"/>'
		_:
			fond="#6a483a"
			dessin='<path fill="#f7d797" d="M37 5L55 24 37 43 19 24Z"/>'
	var contour := 'd="M2 2H93L81 24 93 46H2Z"'
	return planche(cle,96,48,'<path fill="%s" %s/>'%[fond,contour]+dessin+'<path fill="none" stroke="#6a361e" stroke-width="3" %s/><path fill="none" stroke="#f9d37f" stroke-width="1.5" %s/>'%[contour,contour])

func chantier() -> Texture2D:
	if images.has("chantier"):
		return images.chantier
	var s := '<g stroke="#472e21" stroke-width="2.5" stroke-linejoin="round"><path fill="#d59446" d="M8 58L17 19H24L36 58H29L20 31 15 58Z"/><path fill="#ffdc83" d="M3 24L50 4 53 10 6 31Z"/><path d="M46 12V35M28 51L10 43" fill="none"/><path fill="#a44825" d="M35 37H56V50H35Z"/><circle cx="19" cy="19" r="6" fill="#ffdf9e"/></g>'
	return planche("chantier",60,60,s)

func hameau(moulin: bool) -> Texture2D:
	var cle := "moulin" if moulin else "clocher"
	if images.has(cle):
		return images[cle]
	var s := '<ellipse cx="41" cy="49" rx="37" ry="8" fill="#332822" opacity=".38"/><g stroke="#39291d" stroke-linejoin="round" stroke-width="2">'
	s+=maison(55,44,12,TOITS[2])+maison(18,47,11,TOITS[1])
	if moulin:
		s+='<path fill="#ffdf9e" d="M25 50L30 21H42L47 50Z"/><path fill="#a34b30" d="M24 22L36 7 48 22Z"/><path fill="#463625" d="M33 50V41H39V50Z"/>'
		for a in [32,122,212,302]:
			s+='<path transform="rotate(%d 36 22)" d="M36 22V3H42V15H36" fill="#ffedbd"/>'%a
	else:
		s+=tour(36,48,28,18)
	s+=maison(54,51,14,TOITS[0])+"</g>"
	return planche(cle,80,58,s)

func ville(n: Dictionary) -> Texture2D:
	var forme := "paris" if n.id=="paris" else ("rouen" if n.id=="rouen" else ("royale" if n.capitale else ("rade" if n.port else ("cite" if n.taille>=2 else "bourg"))))
	var cle: String=forme+("_port" if n.port else "")+("_mur" if n.taille>=2 or n.capitale else "")
	var teinte: String=TEINTES.get(n.pays,"#af4b32")
	cle+=teinte
	if images.has(cle):
		return images[cle]
	var s := '<ellipse cx="86" cy="99" rx="75" ry="16" fill="#332822" opacity=".34"/><g stroke="#402e28" stroke-width="1.7" stroke-linejoin="round">'
	s+='<path fill="#8e7948" d="M5 93L31 73 101 70 134 76 164 94 131 105 47 110Z"/>'
	if n.port:
		s+='<path fill="#38788c" d="M3 96Q86 104 119 91L166 97 123 110 39 109Z"/><path d="M145 92V36M130 49H159"/><path fill="#fff1c8" d="M131 50H158Q151 59 156 77L132 74Q127 62 131 50Z"/><path d="M122 84Q143 88 166 82L157 94H131Z" fill="#7b3a26"/>'
	for i in 6:
		s+=maison(26+i*21,83,12+(i*11)%13,TOITS[(i+2)%5])
	match forme:
		"paris":
			s+='<path fill="#444654" d="M43 58L66 30H98L121 58Z"/><path fill="#e1b782" d="M64 68V33H110V68Z"/>'
			s+=tour(72,65,42,0)+tour(99,65,42,0)+tour(42,74,24,24)
			s+='<circle cx="86" cy="44" r="5" fill="#4e4342"/>'
		"rouen":
			s+=tour(57,70,26,28)+tour(80,65,33,29)+tour(103,68,23,25)
		"royale":
			s+=tour(52,61,20,20)+tour(93,61,30,27)+tour(119,65,24,21)
		"cite","rade":
			s+=tour(73,66,27,25)+tour(105,71,19,16)
		_:
			s+=tour(84,76,25,22)
	for i in 6:
		s+=maison(25+i*20,90+int(5*sin(i*.6)),11+(i*7)%15,TOITS[i%5])
	if n.taille>=2 or n.capitale:
		s+='<path d="M17 79Q76 95 141 78L137 91 91 102 38 99 17 93Z" fill="#bf8555"/><path d="M17 77Q76 92 141 76V82Q76 97 17 83Z" fill="#ffe3a2"/>'
		for x in [24,52,94,132]:
			s+=tour(x,102 if x==94 else 96,23,13)
		s+='<path d="M75 102V92Q82 82 89 92V102Z" fill="#412c20"/>'
	var x := 99 if n.id=="paris" else (80 if n.id=="rouen" else 120)
	var haut := 4 if n.id in ["paris","rouen"] else 30
	s+='<path d="M%d %dV%d" stroke-width="2"/><g transform="translate(%d %d)"><path d="M0 0Q18 6 36 2L30 11 34 20Q14 21 0 17Z" fill="%s" stroke-width="2"/><path stroke="#fff3c9" stroke-width="3" d="M9 3V16M2 9H28"/></g></g>'%[x,haut,19 if haut==4 else 69,x,haut,teinte]
	return planche(cle,170,116,s)
