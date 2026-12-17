extends RefCounted

var REGIONS:={"normandie":"Normandie","picardie":"Picardie","ile":"Île-de-France","seine":"Vallée de la Seine"}
const ORDRES:={"defendre":"Défendre","reprendre":"Reconquérir","rouvrir":"Rétablir les lignes","seine":"Sécuriser la Seine"}
const AIDE:={"defendre":"Secourir les garnisons, puis garder un fort.","reprendre":"Reprendre les lieux occupés par l’ennemi.","rouvrir":"Relier les lieux isolés, sinon rester en veille.","seine":"Surveiller les passages de la Seine."}
const COURTS:={"defendre":"Défendre","reprendre":"Reprendre","rouvrir":"Lignes","seine":"Seine"}
const VERT:=Color("92d7c5")
const FOND:=Color("152f39")
var ouvert:=false
var modifier:=false
var region:="normandie"
var but:="defendre"
var chef:=-1

func _init():
	REGIONS.merge(preload("res://royaume210.gd").REGIONS)

func active(j) -> Dictionary:
	return j.campagne.get("missions200",{}).get(str(j.choix),{})

func provinces(j,a) -> Array:
	return a.europe.groupes.get(j.campagne.pays,[]) if j.campagne.pays in ["ang","esp","por","hol"] else []

func synchroniser(j,a):
	chef=j.choix
	modifier=false
	var m:=active(j)
	but=m.get("action","defendre")
	region=m.get("region","normandie")
	var noms:=provinces(j,a)
	if not noms.is_empty():
		if not region in noms:
			region=noms[0]
		if but=="seine":
			but="defendre"
	elif region=="seine" or not REGIONS.has(region):
		region="normandie"

func reception(j,r):
	if r.has("lieux"):
		ouvert=false
		chef=-1
	if r.has("message200"):
		j.annoncer(r.message200)
		if not active(j).is_empty():
			modifier=false

func agir(j,a,k: String):
	if not a.dispo(j) or not j.pont.pret or j.campagne.arret:
		return
	if k=="ouvrir":
		ouvert=not ouvert
		if ouvert:
			j.cartes.effacer()
			j.annuler()
			synchroniser(j,a)
			var noms:=provinces(j,a)
			if not noms.is_empty():
				var lieu: Dictionary=a.site(a.choix)
				if active(j).is_empty() and lieu.get("province","") in noms:
					region=lieu.province
			elif active(j).is_empty() and a.secteur!="" and a.administratif:
				region=a.secteur
			if noms.is_empty() and active(j).is_empty() and a.lieux.has(a.choix):
				region=a.lieux[a.choix].region
			a.choix=""
			a.administratif=false
		return
	if not ouvert or chef!=j.choix:
		return
	if k in ORDRES:
		but=k
	elif k in provinces(j,a) or (k in REGIONS and j.campagne.pays=="fra"):
		region=k
	elif k=="modifier":
		modifier=true
	elif k=="retour":
		synchroniser(j,a)
	elif k=="cible":
		var id: String=active(j).get("cible","")
		if not a.site(id).is_empty():
			j.suivi=false
			j.terrain.situer(a.site(id).p,7.)
	elif k in ["confirmer","annuler"] and j.troupes.has(chef):
		j.annuler()
		j.pont.ajouter({"type":"mission200","id":chef,"action":"annuler" if k=="annuler" else but,"region":"seine" if but=="seine" else region})

func reperer(v,p: Vector2,taille: float):
	var rayon: float=maxf(21.,taille*.75)
	for i in 4:
		var angle: float=PI*(i*.5+.25)
		v.draw_arc(p,rayon,angle-.34,angle+.34,9,Color("102834"),5,true)
		v.draw_arc(p,rayon,angle-.34,angle+.34,9,VERT,2.5,true)

func panneau(v,a):
	var j=v.jeu
	if chef!=j.choix:
		synchroniser(j,a)
	var u: Dictionary=j.troupes.get(chef,{})
	var m:=active(j)
	var suivi:=not m.is_empty() and not modifier
	v.ecrin(a.CADRE)
	v.bouton(Rect2(351,185,32,30),"m200:ouvrir","×",false,19)
	v.mot(Vector2(40,202),"MISSION EN COURS" if suivi else "ORDRES DÉLÉGUÉS",13,VERT if suivi else v.OR,v.gras)
	if u.is_empty():
		v.mot(Vector2(40,247),"Sélectionnez une armée de terre.",18,v.IVOIRE,v.titre)
		return
	v.mot(Vector2(40,238),j.armees.court(v,u.nom,332,25,v.titre),25,v.IVOIRE,v.titre)
	v.mot(Vector2(41,263),"%d hommes    ·    %d jours de vivres"%[u.hommes,floori(u.vivres)],15,v.PALE,v.texte)
	v.filet(Vector2(40,276),341)
	if suivi:
		var id: String=m.get("cible","")
		var nom: String=a.site(id).get("nom","En attente")
		var titre: String=ORDRES.get(m.action,m.action)
		if m.action!="seine":
			titre+="   ·   "+REGIONS.get(m.region,m.region)
		v.mot(Vector2(40,305),j.armees.court(v,titre,341,17,v.gras),17,v.OR,v.gras)
		v.boite(Rect2(40,319,341,87),FOND,v.TRAIT,5)
		v.draw_rect(Rect2(40,319,4,87),VERT)
		v.mot(Vector2(53,342),j.armees.court(v,m.etat.to_upper(),304,13,v.gras),13,VERT,v.gras)
		v.mot(Vector2(53,373),j.armees.court(v,nom,309,23,v.titre),23,v.IVOIRE,v.titre)
		if not a.site(id).is_empty():
			var distance: float=j.terrain.vec(u.km).distance_to(a.site(id).km)
			v.mot(Vector2(54,395),("%.1f km à vol d’oiseau"%distance).replace(".",","),14,v.PALE,v.texte)
		v.mot(Vector2(41,430),j.armees.court(v,m.raison,337,14),14,v.IVOIRE,v.texte)
		v.mot(Vector2(41,453),"Une marche manuelle confirmée prend le relais.",13,v.PALE,v.texte)
		if not a.site(id).is_empty():
			v.bouton(Rect2(40,474,165,36),"m200:cible","Voir la cible",true,15)
		v.bouton(Rect2(214,474,167,36),"m200:modifier","Changer d’ordre",false,14)
		v.bouton(Rect2(40,519,341,39),"m200:annuler","Arrêter et reprendre la main",false,15)
		return
	var noms:=provinces(j,a)
	var x:=40
	for k in ORDRES:
		if k=="seine" and not noms.is_empty():
			continue
		var largeur:=111 if not noms.is_empty() else int({"defendre":90,"reprendre":101,"rouvrir":73,"seine":65}[k])
		v.bouton(Rect2(x,285,largeur,33),"m200:"+k,COURTS[k],k==but,14)
		x+=largeur+4
	v.mot(Vector2(41,339),AIDE[but],14,v.IVOIRE,v.texte)
	if not noms.is_empty():
		var provinces_etat: Dictionary=j.campagne.get("europe240",{}).get("provinces",{})
		for i in noms.size():
			var nom: String=noms[i]
			var r:=Rect2(40+(i%2)*173,347+floori(i/2.)*40,168,36)
			v.bouton(r,"m200:"+nom,j.armees.court(v,nom,153,14,v.gras),nom==region,14)
			if provinces_etat.get(nom,{}).get("conteste",false):
				v.draw_rect(Rect2(r.position,Vector2(4,36)),Color("ff9974"))
	elif but!="seine":
		a.places.grille(v,a,j.campagne.get("controle190",{}),347,true,region)
	else:
		v.mot(Vector2(41,390),"Vallée de la Seine",21,v.OR,v.titre)
		v.mot(Vector2(41,420),"Poissy    ·    Meulan    ·    Pont-de-l’Arche",15,v.PALE,v.texte)
		v.mot(Vector2(41,448),"Le général choisit le passage à protéger.",14,v.PALE,v.texte)
	if not modifier and not u.route.is_empty():
		v.bouton(Rect2(40,515,341,42),"halte","Ordonner la halte",false,16)
		return
	if modifier:
		v.bouton(Rect2(40,515,99,42),"m200:retour","Retour",false,15)
	var libelle: String="Rétablir les lignes" if but=="rouvrir" else "Confirmer la mission"
	v.bouton(Rect2(148 if modifier else 40,515,233 if modifier else 341,42),"m200:confirmer",libelle,true,16)
