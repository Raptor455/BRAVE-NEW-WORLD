extends RefCounted

# Les bilans sont établis à partir de deux relevés consécutifs du joueur.
# Ils ne réexécutent ni la production ni la clôture du mois.
const Dates = preload("res://calendrier.gd")
const RUBRIQUES := ["Levées","Chantiers","Trésor","Vivres"]
const SIGNES := ["compagnies","marine","conseil","grain"]
var pauses := [false,false,false,false]
var billets := []
var actif := false
var page := 0

func restaurer(point: Dictionary):
	actif=false
	page=0
	billets.clear()
	var notes=point.get("depeches",[])
	if not notes is Array:
		return
	for item in notes.slice(0,60):
		if not item is Dictionary or not item.get("texte") is String or not item.get("lieu") is String:
			continue
		var nombres := true
		for cle in ["type","jour","id"]:
			if not (item.get(cle) is float or item.get(cle) is int):
				nombres=false
				break
		if nombres and item.type>=0 and item.type<4 and item.type==int(item.type) and item.jour>=0 and item.jour<100000:
			billets.append({"type":int(item.type),"jour":int(item.jour),"id":int(item.id),
				"texte":item.texte,"lieu":item.lieu})

func noter(j,jour: int,rubrique: int,texte: String,lieu:="",id:=0):
	billets.push_front({"jour":jour,"type":rubrique,"texte":texte,"lieu":lieu,"id":id})
	if billets.size()>60:
		billets.pop_back()
	if pauses[rubrique] and j.vitesse>0 and not j.partenaire:
		j.vitesse=0
		j.annoncer(RUBRIQUES[rubrique]+"   ·   "+texte+"   ·   Dépêches Y",8)

func relever(j,r: Dictionary):
	var avant: Dictionary=j.campagne
	var jour := floori(r.jour)
	var hier := floori(avant.jour)
	if jour<=hier:
		return
	for k in 2:
		var champ: String=["levees","chantiers"][k]
		if not r.has(champ):
			continue
		for l in avant.get(champ,[]):
			if l.jours>jour-hier:
				continue
			var encore := false
			for suite in r[champ]:
				if suite.ville==l.ville and suite.nom==l.nom:
					encore=true
					break
			if not encore:
				var ville: String=j.villes.get(l.ville,{}).get("nom",l.ville)
				noter(j,jour,k,ville+"   ·   "+l.nom,l.ville)
	if floori(jour/30.)!=floori(hier/30.):
		var variation: int=roundi(r.or)-roundi(avant.or)
		noter(j,jour,2,"Clôture   ·   %d → %d or   (%+d)"%[roundi(avant.or),roundi(r.or),variation])
	for u in r.unites:
		if not u.get("commandable",false):
			continue
		var ancien: Dictionary=j.troupes.get(int(u.id),{})
		if ancien and ancien.vivres>7. and u.vivres<=7.:
			noter(j,jour,3,u.nom+"   ·   Sept jours de vivres ou moins","",int(u.id))

func commande(j,cle: String) -> bool:
	if cle=="depeches":
		actif=not actif
		page=0
		return true
	if not actif:
		return false
	if cle.begins_with("pause/"):
		var n := cle.get_slice("/",1).to_int()
		if not j.partenaire and n>=0 and n<pauses.size():
			pauses[n]=not pauses[n]
		return true
	if cle.begins_with("lire/"):
		var n := cle.get_slice("/",1).to_int()
		if n<0 or n>=billets.size():
			return true
		var a: Dictionary=billets[n]
		if a.type==2 and not j.partenaire:
			j.registre.ouvert=false
			j.action("conseil")
		elif a.type==3 and j.troupes.has(int(a.id)):
			j.registre.ouvert=false
			j.selection(int(a.id),true)
		elif j.villes.has(a.lieu):
			var ville: Dictionary=j.villes[a.lieu]
			j.registre.ouvert=false
			j.suivi=false
			j.marine.suivi=false
			j.terrain.situer(ville.p,5.)
			j.cartes.examiner(ville.p,ville)
		return true
	match cle:
		"suite":
			page=mini(page+1,maxi(0,ceili(billets.size()/4.)-1))
			return true
		"avant":
			page=maxi(0,page-1)
			return true
		"toutes","choix":
			actif=false
	return false

func dessiner(v):
	var j=v.jeu
	var pages := maxi(1,ceili(billets.size()/4.))
	if pages>1:
		v.bouton(Rect2(795,185,40,40),"registre/avant","‹",false,19)
		v.mot(Vector2(878,211),"%d / %d"%[page+1,pages],16,v.PALE,v.gras,true)
		v.bouton(Rect2(922,185,40,40),"registre/suite","›",false,19)
	v.mot(Vector2(169,266),"SUSPENDRE LE TEMPS À LA RÉCEPTION",14,v.OR,v.gras)
	for i in 4:
		var r := Rect2(169+i*199,282,191,44)
		v.bouton(r,"fond" if j.partenaire else "registre/pause/"+str(i),RUBRIQUES[i]+("   ·   Oui" if pauses[i] else "   ·   Non"),pauses[i],15)
	var conseil := "Choix de l’hôte." if j.partenaire else "Choix pour cette session."
	v.mot(Vector2(170,356),conseil+" Les arrivées d’armée et les batailles arrêtent toujours la marche.",15,v.PALE)
	if billets.is_empty():
		v.mot(Vector2(170,421),"Dans l’attente du prochain courrier",24,v.IVOIRE,v.titre)
		j.revue.horizon(v)
		v.draw_texture_rect(j.revue.paysage,Rect2(169,450,384,118),false)
		v.draw_texture_rect(v.gravure.ville(j.villes.paris),Rect2(272,459,151,103),false)
		v.draw_texture_rect(j.marine.voiles.rade(v.gravure),Rect2(566,450,388,118),false)
		v.draw_texture_rect(j.marine.voiles.batiment(v.gravure,Color("254883"),false),Rect2(678,451,144,108),false)
		v.mot(Vector2(170,614),"Un régiment ou une construction arrive à terme, le mois se clôt,",17,v.IVOIRE)
		v.mot(Vector2(170,644),"ou une armée passe à sept jours de vivres ou moins.",17,v.IVOIRE)
		v.mot(Vector2(170,693),"Activez les pauses utiles avant de choisir votre date à droite.",16,v.OR,v.gras)
	for i in range(page*4,mini(page*4+4,billets.size())):
		var a: Dictionary=billets[i]
		var y := 383+88*(i%4)
		var type := int(a.type)
		v.boite(Rect2(169,y,789,80),Color("132e39"),v.TRAIT,5)
		v.icone(SIGNES[type],Vector2(206,y+40),32)
		v.mot(Vector2(241,y+32),Dates.date(a.jour)+"   ·   "+RUBRIQUES[type],15,v.OR,v.gras)
		v.mot(Vector2(241,y+61),j.armees.court(v,a.texte,493,18,v.titre),18,v.IVOIRE,v.titre)
		if not (type==2 and j.partenaire) and not (type==3 and not j.troupes.has(int(a.id))):
			v.bouton(Rect2(759,y+20,181,41),"registre/lire/"+str(i),["Voir la ville","Voir le port","Ouvrir le Conseil","Voir l’armée"][type],false,15)
	v.filet(Vector2(169,754),787)
	v.mot(Vector2(169,789),"Les 60 dernières dépêches sont conservées avec le point de reprise F5.",15,v.PALE)
