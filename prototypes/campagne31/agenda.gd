extends RefCounted

const Dates = preload("res://calendrier.gd")
const LEVEE := Color("f5c67a")
const MARCHE := Color("8edbc5")
var repere := []
var fin_repere := 0.
var choix := 0
var mois := 0
var evenements := {}
var echeances := []
var debut := 0

func ouvrir(j):
	repere.clear()
	debut=floori(j.campagne.jour)
	choix=debut+1
	mois=choix-choix%30
	relever(j)

func noter(jour: int,texte: String,ton: Color):
	if jour<=debut:
		return
	var ligne := [jour,texte,ton]
	if not evenements.has(jour):
		evenements[jour]=[]
	evenements[jour].append(ligne)
	echeances.append(ligne)

func relever(j):
	evenements.clear()
	echeances.clear()
	for l in j.campagne.get("levees",[]):
		var nom: String=j.villes.get(l.ville,{}).get("nom",l.ville)
		noter(debut+ceili(l.jours),nom+"   ·   "+l.nom,LEVEE)
	for l in j.campagne.get("chantiers",[]):
		var port: String=j.villes.get(l.ville,{}).get("nom",l.ville)
		noter(debut+ceili(l.jours),port+"   ·   "+l.nom,LEVEE)
	# Une seule prévision par général, celle du dernier ordre encore actif.
	# Les archives de simulation qui n'ont pas de journal gardent le calendrier.
	var vus := {}
	for i in range(j.journal.size()-1,-1,-1):
		var l=j.journal[i]
		if not l is Dictionary or not l.has("jour"):
			continue
		var ordre: Dictionary=l.get("ordre",{})
		var id := int(l.get("id",ordre.get("id",0)))
		if not id or vus.has(id):
			continue
		vus[id]=true
		if not ordre.has("jours") or not j.troupes.has(id):
			continue
		var u: Dictionary=j.troupes[id]
		if u.route.is_empty() or u.vers!=ordre.get("vers",""):
			continue
		var lieu: String=j.villes.get(u.vers,{}).get("nom",ordre.get("nom","En campagne"))
		noter(floori(l.jour+ordre.jours),u.nom+"   ·   "+lieu,MARCHE)
	echeances.sort_custom(func(a,b):return a[0]<b[0])

func choisir(jour: int):
	choix=maxi(debut+1,jour)
	mois=choix-choix%30

func navigation(cle: String) -> bool:
	if cle.begins_with("date/"):
		choisir(cle.trim_prefix("date/").to_int())
	elif cle in ["suivant","precedent"]:
		choisir(choix+(30 if cle=="suivant" else -30))
	else:
		return false
	return true

func marche(j,filtre: int) -> Dictionary:
	# Les prévisions sont figées à la signature. Une halte ou un nouvel
	# ordre remplace toujours le projet précédent, y compris sur la même ville.
	var id: int=filtre if filtre>0 else j.choix
	if not j.troupes.has(id) or j.troupes[id].route.is_empty():
		return {}
	for i in range(j.journal.size()-1,-1,-1):
		var l=j.journal[i]
		if not l is Dictionary or not l.has("jour"):
			continue
		var ordre: Dictionary=l.get("ordre",{})
		if int(l.get("id",ordre.get("id",0)))!=id:
			continue
		if ordre.get("vers","")!=j.troupes[id].vers or not ordre.has("etapes") or ordre.etapes.is_empty():
			return {}
		var k := choix-floori(l.jour)-1
		if k<0 or (k>=ordre.etapes.size() and choix<floori(l.jour+ordre.jours)):
			return {}
		return {"id":id,"ordre":ordre,"k":k}
	return {}

func parcours(v,filtre: int):
	var j=v.jeu
	var m := marche(j,filtre)
	if m.is_empty():
		return
	var o: Dictionary=m.ordre
	var i: int=mini(m.k,o.etapes.size()-1)
	var p: Array=o.etapes[i]
	var nom: String=j.troupes[m.id].nom
	var arrive: bool=m.k>=o.etapes.size()
	var quand: String=o.arrivee if arrive else Dates.date(choix)
	var vitesse: String="Marche forcée" if o.allure=="force" else "Marche normale"
	var titre := "Arrivée le " if arrive else "Au matin du "
	var distance: float=o.km if arrive else p[2]
	var fatigue: float=o.fatigue if arrive else p[3]
	var vivres: float=o.vivres if arrive else p[4]
	var proportion := clampf(distance/maxf(.01,o.km),0,1)
	v.boite(Rect2(169,573,789,162),Color("122e39"),v.TRAIT,6)
	v.mot(Vector2(190,602),"PRÉVISION AU DÉPART     /     "+nom.to_upper(),13,v.OR,v.gras)
	v.mot(Vector2(190,635),titre+quand+"   ·   "+vitesse,20,v.IVOIRE,v.titre)
	var a := Vector2(198,666)
	var b := Vector2(932,666)
	v.draw_line(a,b,v.NUIT,9,true)
	v.draw_line(a,a.lerp(b,proportion),MARCHE,5,true)
	v.losange(a,v.OR,5)
	v.losange(b,v.OR,5)
	if o.etapes.size()<50:
		for t in o.etapes:
			v.draw_circle(a.lerp(b,clampf(t[2]/maxf(.01,o.km),0,1)),2.4,v.OR,true,-1,true)
	var cible := a.lerp(b,proportion)
	v.draw_circle(cible,11,v.NUIT,true,-1,true)
	v.draw_arc(cible,9,0,TAU,28,v.OR,2,true)
	v.losange(cible,v.OR,4)
	v.mot(Vector2(191,709),("%.1f km sur %.1f"%[distance,o.km]).replace(".",","),16,v.IVOIRE,v.gras)
	v.mot(Vector2(423,709),"Fatigue   %d / 100"%roundi(fatigue),16,Color("f8a989") if fatigue>70 else MARCHE,v.gras)
	v.mot(Vector2(631,709),("%.1f j de vivres sans ravitaillement"%vivres).replace(".",","),15,v.PALE)
	if not arrive:
		v.bouton(Rect2(778,591,157,42),"registre/etape","Situer l’étape",false,15)

func situer(j,filtre: int) -> bool:
	var m := marche(j,filtre)
	if m.is_empty() or m.k>=m.ordre.etapes.size():
		return false
	var p: Array=m.ordre.etapes[m.k]
	j.suivi=false
	repere=[p[0],p[1]]
	fin_repere=j.temps+7
	j.terrain.situer(repere,8.)
	j.annoncer("Étape prévue   ·   "+Dates.date(choix)+"   ·   "+j.troupes[m.id].nom,7.)
	return true

func signaler(v):
	if repere.is_empty():
		return
	if v.jeu.temps>=fin_repere or v.jeu.vitesse>0 or v.jeu.marine.active or not v.jeu.projet.is_empty():
		repere.clear()
		return
	var p: Vector2=v.carte.ecran(repere)
	v.draw_arc(p,16,0,TAU,48,v.NUIT,5,true)
	v.draw_arc(p,16,0,TAU,48,MARCHE,2,true)
	v.losange(p,v.NUIT,9)
	v.losange(p,v.OR,6)
	v.boite(Rect2(p-Vector2(101,64),Vector2(202,35)),v.NUIT,MARCHE,6)
	v.mot(p-Vector2(0,41),"Prévision   ·   "+Dates.date(choix),15,MARCHE,v.gras,true)

func calendrier(v):
	var j=v.jeu
	var arm=j.armees
	var titre: String=Dates.date(mois).trim_prefix("1er ").capitalize()
	v.mot(Vector2(1030,194),"PROCHAINE PAUSE",14,v.OR,v.gras)
	v.bouton(Rect2(1028,212,40,36),"registre/precedent","‹",false,22)
	v.mot(Vector2(1230,239),titre,24,v.IVOIRE,v.titre,true)
	v.bouton(Rect2(1392,212,40,36),"registre/suivant","›",false,22)
	for i in 30:
		var jour := mois+i
		var r := Rect2(1029+i%6*68,262+floori(i/6.)*46,62,41)
		var point := r.get_center()
		var cle := "registre/date/"+str(jour)
		var actif := choix==jour
		var libre := jour>debut
		var fond: Color=v.OR if actif else (v.MER if libre and j.survol==cle else Color("142e38") if libre else v.NUIT)
		v.boite(r,fond,v.OR if actif or jour==debut else v.TRAIT,3)
		if libre:
			v.zone(r,cle)
		var ton: Color=v.NUIT if actif else (v.OR if jour==debut else (v.IVOIRE if libre else Color("789297")))
		v.mot(point+Vector2(0,4),str(i+1),16,ton,v.gras,true)
		var jours: Array=evenements.get(jour,[])
		var n := mini(3,jours.size())
		for k in n:
			var p := point+Vector2(10*(k-.5*(n-1)),13)
			v.draw_circle(p,4,v.NUIT,true,-1,true)
			v.draw_circle(p,2.65,jours[k][2],true,-1,true)
	v.losange(Vector2(1034,512),MARCHE,4)
	v.mot(Vector2(1048,517),"Arrivée prévue au départ",14,v.PALE)
	v.losange(Vector2(1262,512),LEVEE,4)
	v.mot(Vector2(1276,517),"Levée ou chantier",14,v.PALE)
	v.filet(Vector2(1029,536),402)
	var attendues: Array=evenements.get(choix,[])
	var lignes: Array=attendues if not attendues.is_empty() else echeances
	if lignes.is_empty():
		v.mot(Vector2(1030,573),"Aucune échéance annoncée",18,v.IVOIRE,v.titre)
		v.mot(Vector2(1030,602),"Choisissez un jour dans le calendrier.",15,v.PALE)
	else:
		for i in mini(lignes.size(),2):
			var a: Array=lignes[i]
			var r := Rect2(1028,547+i*37,405,33)
			var cle := "registre/date/"+str(a[0])
			if j.survol==cle or choix==a[0]:
				v.boite(r,v.MER,v.TRAIT,4)
			v.zone(r,cle)
			var court := Dates.date(a[0]).rsplit(" ",true,1)[0]
			v.mot(r.position+Vector2(9,22),court,14,a[2],v.gras)
			v.mot(r.position+Vector2(120,22),arm.court(v,a[1],274,15),15,v.IVOIRE)
	if j.partenaire:
		v.mot(Vector2(1032,684),"L’hôte règle la prochaine pause.",17,v.PALE)
		return
	v.bouton(Rect2(1029,639,197,40),"registre/jour","Demain")
	v.bouton(Rect2(1236,639,197,40),"registre/semaine","Dans sept jours")
	v.bouton(Rect2(1029,691,404,53),"registre/date_choisie","Avancer au "+Dates.date(choix),true,17)
	v.mot(Vector2(1030,772),"À ×10, jusqu’au début de la date choisie.",15,v.PALE)
	v.mot(Vector2(1030,796),"Une arrivée ou une alerte peut interrompre le temps.",14,v.PALE)
