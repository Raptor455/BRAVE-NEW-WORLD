extends RefCounted

const CLES := ["rangs","chefs","liaisons","recrues","reserve","service","doctrine","livret"]
const LIB := ["Régiments","Officiers","Transferts","Recrutement","Réserves","Missions","Doctrines","Livret"]
var en_attente:=""
var actif:=false
var chef:=0
var onglet:=0
var page:=0
var unite:=0
var depart:=""
var origine:=Vector2.ZERO
var curseur:=Vector2.ZERO
var glisse:=false

func question() -> Dictionary:
	return {"commandement":actif,"chef":chef,"onglet":CLES[onglet],"pageUnites":page,"unite":unite}

func ouvrir(v):
	actif=true
	chef=v.jeu.choix
	onglet=0
	page=0
	depart=""
	glisse=false
	v.consulter(116)

func action(v,k: String):
	depart=""
	glisse=false
	if k=="atelier150":
		actif=false
		v.visible=false
		v.jeu.survol=""
		v.jeu.armees.action(v.jeu,"atelier")
		return
	if k=="cabinet":
		actif=false
		v.consulter(116)
		return
	if k.begins_with("section:"):
		var cible:=k.substr(8).to_int()
		if cible==7 and onglet==0:
			unite=int(v.dossier.get("id","0"))
		elif cible==0 and onglet==7:
			onglet=0
			v.feuille=0
			v.consulter(116,str(unite))
			return
		elif cible!=onglet:
			unite=0
		onglet=cible
		page=0
	elif k=="unite":
		unite=int(v.dossier.suivante)
		v.consulter(116,"" if onglet==7 else v.dossier.id)
		return
	elif k=="types":
		page=(page+1)%maxi(1,int(v.dossier.get("pages",1)))
	elif k in ["precedent","suivant"]:
		var chefs: Array=v.dossier.get("chefs",[])
		if chefs.is_empty():
			return
		unite=0
		chef=int(chefs[posmod(chefs.map(func(x):return int(x)).find(chef)+(1 if k=="suivant" else -1),chefs.size())])
		page=0
	v.consulter(116)

func entree(v,e) -> bool:
	if e is InputEventMouseMotion and depart!="":
		curseur=e.position
		glisse=glisse or origine.distance_to(curseur)>7
		v.jeu.survol=v.cible(curseur)
		v.queue_redraw()
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		depart=""
		glisse=false
		if e.keycode in [KEY_LEFT,KEY_RIGHT]:
			action(v,"section:"+str(posmod(onglet+(1 if e.keycode==KEY_RIGHT else -1),CLES.size())))
			return true
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT:
		return false
	var k: String=v.cible(e.position)
	if e.pressed:
		if k in ["cabinet","types","precedent","suivant","unite","atelier150"] or k.begins_with("section:"):
			action(v,k)
			return true
		if onglet==0 and k.begins_with("ligne:"):
			depart=k.substr(6)
			origine=e.position
			glisse=false
			v.signature=""
			return true
	elif depart!="":
		var id:=depart
		depart=""
		glisse=false
		if k.begins_with("cible:") and v.dossier.get("mobile",false):
			var ordre:="corps/"+id+"/"+k.substr(6)
			en_attente=ordre
			v.consulter(116,id)
		elif k=="ligne:"+id:
			v.consulter(116,id)
		v.queue_redraw()
		return true
	return false

func barre(v):
	v.bouton(Rect2(890,79,245,42),"cabinet","Retour à la Couronne",false,16)
	for i in CLES.size():
		v.bouton(Rect2(83+160*i,156,154,43),"section:"+str(i),LIB[i],onglet==i,17)
	v.bouton(Rect2(1366,156,69,43),"precedent","‹",false,24)
	v.bouton(Rect2(1441,156,69,43),"suivant","›",false,24)
	if onglet in [2,7] and v.dossier.has("suivante") and v.dossier.suivante!=v.dossier.unite:
		v.bouton(Rect2(1276,216,232,40),"unite","Régiment suivant",false,16)
	if onglet==3:
		v.bouton(Rect2(447,216,233,40),"atelier150","Atelier des modèles  ·  T",false,16)
	if int(v.dossier.get("pages",0))>1 and onglet==3:
		v.bouton(Rect2(1290,216,218,40),"types","Autres levées  "+str(page+1)+"/"+str(int(v.dossier.pages)),false,16)

func corps(v):
	var liste: Array=v.dossier.get("corps",[])
	if not liste.size():
		return
	for i in liste.size():
		var c: Dictionary=liste[i]
		var r:=Rect2(736+196*i,447,187,71)
		var k:="cible:"+str(i)
		var survol: bool=glisse and v.jeu.survol==k
		v.boite(r,Color("23534f") if survol else Color("142f39"),v.OR if survol else v.TRAIT,5)
		v.mot(r.position+Vector2(12,24),("CHEF" if i==0 else "CORPS "+str(i))+"    ·    "+str(int(c.effectif))+" rég.",14,v.OR,v.gras)
		v.mot(r.position+Vector2(12,51),v.abrege(c.nom,164,18,v.titre),18,v.IVOIRE,v.titre)
		v.zone(r,k)
	if glisse:
		v.draw_line(origine,curseur,v.OR,2,true)
		v.draw_circle(curseur,6,v.OR)
