extends RefCounted

# Les noms restent lisibles pendant le zoom et utilisent les propriétaires
# transmis par la campagne. Les principales ancres reprennent la vue nord 1607.
const ANCRES := {
	"fra":[.20,46.16],"ang":[-2.23,53.23],"esp":[-3.70,41.66],"por":[-8.08,40.42],
	"dan":[9.36,56.48],"emp":[11.6,50.0],"hol":[5.7,52.95],"sue":[15.2,58.4]
}
const TAILLES := {"fra":25,"ang":24,"esp":25,"por":16,"emp":22,"sue":20,"dan":16,"hol":15}
var examen := {}
var bornes := []
var mesurer := false
var trouve := false
var recherche := ""
var reponses := []
var selection := 0
var terrain
var zones_pays := {}
var cadrage := []
var fenetre := Rect2(26,134,313,185)

func init(carte):
	terrain=carte
	var g=carte.geo
	if not g.disponibles:
		return
	for id in ANCRES:
		var p: Array=ANCRES[id]
		cadrage.append([id,Vector2((p[0]-2.35)*90.,(48.86-p[1])*111.195)])
	for l in g.references.noms:
		if not ANCRES.has(l[0]) and l[2]>=2:
			cadrage.append([l[0],carte.vec(l[1])])

func effacer():
	examen={}
	bornes.clear()
	mesurer=false
	trouve=false

func action(jeu,cle: String) -> bool:
	var g=terrain.geo
	match cle:
		"vue":
			g.politique=[1,-1,0][g.politique+1]
			terrain.actualiser()
			terrain.paysage.camera(true)
			jeu.annoncer(["Échelle automatique","Relief et paysages","Couleurs politiques"][g.politique+1])
		"routes":
			terrain.paysage.routes=not terrain.paysage.routes
			terrain.paysage.camera(true)
		"mesurer":
			examen={}
			bornes.clear()
			mesurer=not mesurer
			jeu.glisse=false
		"chercher":
			effacer()
			jeu.glisse=false
			jeu.vitesse=0
			jeu.projet={}
			trouve=true
			recherche=""
			filtrer(jeu)
		"fermer_fiche":
			effacer()
		"approcher":
			jeu.suivi=false
			terrain.situer(examen.p,32.)
		"destination":
			jeu.proposer(examen.id)
			examen={}
		_:
			if not cle.begins_with("lieu:"):
				return false
			var lieu=jeu.villes.get(cle.trim_prefix("lieu:"))
			if lieu:
				jeu.suivi=false
				terrain.situer(lieu.p,5.)
				trouve=false
				examiner(lieu.p,lieu)
	return true

func simple(s: String) -> String:
	var a := s.to_lower().strip_edges()
	for lettre in "àâéèêîïôöùüûçœ-'’ ":
		a=a.replace(lettre,"aaeeeiioouuuco    "["àâéèêîïôöùüûçœ-'’ ".find(lettre)])
	return a

func filtrer(jeu):
	var cle := simple(recherche)
	reponses.clear()
	selection=0
	for n in jeu.villes.values():
		if simple(n.nom).contains(cle) or cle in n.id:
			reponses.append(n)
	reponses.sort_custom(func(a,b):
		var sa: int = int(simple(a.nom).begins_with(cle))*4+int(a.pays=="fra")*2+int(a.capitale)
		var sb: int = int(simple(b.nom).begins_with(cle))*4+int(b.pays=="fra")*2+int(b.capitale)
		return sa>sb if sa!=sb else a.nom<b.nom)
	reponses.resize(mini(8,reponses.size()))

func clavier(jeu,e) -> bool:
	if trouve:
		if e is InputEventKey and e.pressed:
			match e.keycode:
				KEY_ESCAPE: trouve=false
				KEY_UP: selection=maxi(0,selection-1)
				KEY_DOWN: selection=mini(maxi(0,reponses.size()-1),selection+1)
				KEY_ENTER,KEY_KP_ENTER:
					if reponses.size():
						action(jeu,"lieu:"+reponses[selection].id)
				KEY_BACKSPACE:
					recherche=recherche.left(-1)
					filtrer(jeu)
				_:
					if e.unicode>=32 and e.unicode<0x110000 and recherche.length()<24:
						recherche+=String.chr(e.unicode)
						filtrer(jeu)
		elif e is InputEventMouseMotion:
			jeu.survol=jeu.vue.cible(e.position)
		elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			var cle: String = jeu.vue.cible(e.position)
			if cle=="fermer_fiche" or cle.begins_with("lieu:"):
				action(jeu,cle)
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_M: return action(jeu,"vue")
			KEY_D: return action(jeu,"mesurer")
			KEY_V: return action(jeu,"routes")
			KEY_F:
				if e.ctrl_pressed:
					return action(jeu,"chercher")
			KEY_ESCAPE:
				if mesurer or not examen.is_empty():
					effacer()
					return true
	return false

func examiner(p,lieu:={}):
	var v: Vector2 = terrain.vec(p)
	var info: Dictionary = terrain.geo.point(v)
	if info.is_empty():
		examen={}
		return
	var id := int(info.province)
	if not lieu.is_empty():
		id=int(terrain.geo.lieux.get(lieu.id,{}).get("i",id))
	var g=terrain.geo
	var o = g.proprietaires[id] if id>=0 and id<g.proprietaires.size() else null
	var region: Dictionary = g.regnes.get(id,{})
	examen={"p":[v.x,v.y],"province":id,"nom":lieu.get("nom",region.get("region","") if info.terre else "En mer"),
		"id":lieu.get("id",""),"pays":o if o and info.terre else "","port":lieu.get("port",false)}
	if examen.nom.is_empty():
		examen.nom="En campagne" if info.terre else "Au large"

func point(pos: Vector2):
	if bornes.size()==2:
		bornes.clear()
	bornes.append(terrain.carte(pos))

func noms(v):
	var g=terrain.geo
	zones_pays.clear()
	if not g.disponibles or g.poids<.15 or terrain.zoom>2.5:
		return
	var obstacles := [Rect2(1498,108,75,78),Rect2(0,670,398,220),Rect2(510,780,580,117),Rect2(1170,694,421,200)]
	for n in v.jeu.campagne.lieux:
		if n.capitale:
			obstacles.append(Rect2(terrain.ecran(n.p)-Vector2(45,7),Vector2(90,38)))
	for u in v.jeu.troupes.values():
		obstacles.append(Rect2(v.fanion(u)-Vector2(68,20),Vector2(136,40)))
	for ligne in cadrage:
		var id: String=ligne[0]
		var centre: Vector2=ligne[1]
		var p: Vector2=terrain.ecran(centre)
		if not Rect2(39,90,1522,768).has_point(p):
			continue
		var prov: Dictionary=g.point(centre)
		if prov.is_empty() or prov.province<0 or prov.province>=g.proprietaires.size() or g.proprietaires[prov.province]!=id:
			continue
		var corps: int = TAILLES.get(id,15)
		if corps<16 and terrain.zoom<.52 and id!="hol" and id!="sui":
			continue
		var texte: String = g.references.pays[id][0].to_upper()
		if corps>=20:
			texte=" ".join(texte.split(""))
		var w: float = v.titre.get_string_size(texte,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x
		for dy in [0,-34,35,-56,55]:
			var q := p+Vector2(0,dy)
			var r:=Rect2(q-Vector2(w/2+5,corps*.6+4),Vector2(w+10,corps*1.2+8))
			if r.position.x<10 or r.end.x>1590 or r.position.y<78 or r.end.y>880:
				continue
			var refuser := false
			for o in obstacles:
				if o.intersects(r):
					refuser=true
					break
			if refuser:
				continue
			var alpha: float = smoothstep(.16,.85,g.poids)
			v.mot(q+Vector2(0,corps*.33),texte,corps,Color(v.IVOIRE,alpha),v.titre,true,5)
			obstacles.append(r)
			zones_pays[id]=r
			break

func dessiner(v):
	var jeu=v.jeu
	var geo=terrain.geo
	if not geo.disponibles:
		return
	var vue: String = ["Auto","Relief","Pays"][geo.politique+1]
	v.boite(Rect2(1175,697,401,48),v.ARDOISE,v.CUIVRE,6,true)
	v.zone(Rect2(1175,697,401,48),"fond")
	v.bouton(Rect2(1183,704,88,34),"vue",vue+"  ·  M",false,14)
	v.bouton(Rect2(1276,704,95,34),"routes","Routes  ·  V",terrain.paysage.routes,14)
	v.bouton(Rect2(1376,704,109,34),"mesurer","Distance  ·  D",mesurer,14)
	v.bouton(Rect2(1490,704,78,34),"chercher","Trouver",false,14)
	if mesurer:
		var texte := "Distance   ·   Placer le premier point"
		if bornes.size():
			var b: Vector2 = bornes[1] if bornes.size()>1 else terrain.carte(v.get_local_mouse_position())
			var km: float = geo.km(bornes[0]).distance_to(geo.km(b))
			var p: Vector2 = terrain.ecran(bornes[0])
			var q: Vector2 = terrain.ecran(b)
			v.draw_line(p,q,v.NUIT,4,true)
			v.draw_dashed_line(p,q,v.OR,2,8,true,true)
			for repere in [p,q]:
				v.draw_circle(repere,7,v.NUIT,true,-1,true)
				v.draw_arc(repere,6,0,TAU,26,v.OR,2,true)
			texte=("%.1f km"%km).replace(".",",")+"  à vol d’oiseau   ·   "+("Nouvelle mesure" if bornes.size()==2 else "Placer le second point")
		v.boite(Rect2(539,160,522,45),v.NUIT,v.CUIVRE,6,true)
		v.zone(Rect2(539,160,522,45),"fond")
		v.mot(Vector2(800,189),texte+"   ·   Échap",16,v.OR,v.gras,true)
	if not examen.is_empty():
		fiche(v)
	if trouve:
		liste(v)

func fiche(v):
	var g=terrain.geo
	var p: Vector2 = terrain.ecran(examen.p)
	var q: Dictionary = g.point(terrain.vec(examen.p))
	var o: String = examen.pays
	var info := "Hors des frontières"
	if g.references.pays.has(o):
		info=g.references.pays[o][0]
	if examen.port:
		info+="   ·   Port"
	var alt: String = "Relief régional" if q.get("terre",false) else "Mer ou lac"
	if q.get("alt")!=null and q.get("terre",false):
		alt="Altitude  %d m"%int(q.alt)
	var x: float = 2.35+examen.p[0]/90.
	var y: float = 48.86-examen.p[1]/111.195
	var coords := ("%.2f° N   %.2f° %s"%[y,absf(x),"E" if x>0 else "O"]).replace(".",",")
	v.draw_arc(p,16,0,TAU,48,v.IVOIRE,2,true)
	v.draw_arc(p,13,0,TAU,48,v.NUIT,1,true)
	v.boite(fenetre,v.ARDOISE,v.CUIVRE,8,true)
	v.zone(fenetre,"fond")
	v.mot(Vector2(46,169),examen.nom.left(23),22,v.IVOIRE,v.titre)
	v.bouton(Rect2(293,145,33,32),"fermer_fiche","×",false,20)
	v.mot(Vector2(46,194),info,16,v.OR,v.gras)
	v.mot(Vector2(46,222),coords,15,v.PALE)
	v.mot(Vector2(46,246),alt,15,v.PALE)
	v.bouton(Rect2(41,263,116,40),"approcher","Approcher")
	if not examen.id.is_empty():
		v.bouton(Rect2(163,263,160,40),"destination","Préparer l’ordre",true)
	else:
		v.bouton(Rect2(163,263,160,40),"mesurer","Mesurer")

func liste(v):
	v.draw_rect(Rect2(0,0,1600,900),Color("06121bb9"))
	v.boite(Rect2(475,135,650,619),v.NUIT,v.OR,11,true)
	v.zone(Rect2(0,0,1600,900),"fond")
	v.bouton(Rect2(1065,153,38,34),"fermer_fiche","×",false,22)
	v.mot(Vector2(510,188),"Trouver une ville",28,v.IVOIRE,v.titre)
	v.boite(Rect2(510,211,579,49),v.ARDOISE,v.CUIVRE,5)
	v.mot(Vector2(526,242),"Saisir un nom…" if recherche.is_empty() else recherche+"│",19,v.PALE if recherche.is_empty() else v.OR)
	for i in reponses.size():
		var n: Dictionary=reponses[i]
		var infos: Array=terrain.geo.references.pays.get(n.pays,[""])
		var y:=276+51*i
		var r:=Rect2(510,y,579,46)
		var cle: String="lieu:"+n.id
		v.boite(r,v.MER if i==selection or v.jeu.survol==cle else v.ARDOISE,v.OR if i==selection else v.TRAIT,4)
		v.mot(Vector2(527,y+29),n.nom,18,v.IVOIRE,v.titre)
		v.mot(Vector2(833,y+29),infos[0],15,v.PALE)
		v.zone(r,cle)
	if reponses.is_empty():
		v.mot(Vector2(800,438),"Aucune ville de ce nom dans le secteur.",17,v.PALE,v.texte,true)
	v.mot(Vector2(800,721),"Flèches pour choisir   ·   Entrée pour rejoindre   ·   Échap pour quitter",16,v.PALE,v.texte,true)
