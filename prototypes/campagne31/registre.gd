extends RefCounted

const Dates = preload("res://calendrier.gd")
const PAR_PAGE := 3
var ouvert := false
var page := 0
var selection := 0
var cible := -1.0
var lignes := []
var depeches := preload("res://depeches.gd").new()
var agenda := preload("res://agenda.gd").new()

func reinitialiser():
	cible=-1.
	agenda.repere.clear()
	ouvert=false
	lignes.clear()

func ouvrir(j):
	if not j.pont.pret or j.campagne.arret:
		j.annoncer("Attendez la fin du calcul en cours")
		return
	j.rythme(0)
	j.glisse=false
	j.annuler()
	j.cartes.effacer()
	j.survol=""
	selection=0
	depeches.actif=false
	ouvert=true
	agenda.ouvrir(j)
	actualiser(j)

func actualiser(j):
	page=0
	lignes.clear()
	for i in range(j.journal.size()-1,-1,-1):
		var ligne=j.journal[i]
		if not ligne is Dictionary or not ligne.has("jour") or not (ligne.has("ordre") or ligne.has("arrivee") or ligne.has("nature")):
			continue
		var id := int(ligne.get("id",ligne.get("ordre",{}).get("id",0)))
		if id and (not selection or id==selection):
			lignes.append([i,id])

func action(j,cle: String):
	if agenda.navigation(cle) or depeches.commande(j,cle):
		return
	if cle.begins_with("general/"):
		var id := cle.trim_prefix("general/").to_int()
		if j.troupes.has(id):
			ouvert=false
			j.selection(id,true)
		return
	match cle:
		"sortir": ouvert=false
		"etape":
			if agenda.situer(j,selection):
				ouvert=false
		"toutes","choix":
			selection=j.choix if cle=="choix" else 0
			actualiser(j)
		"suite": page=mini(page+1,maxi(0,ceili(lignes.size()/float(PAR_PAGE))-1))
		"avant": page=maxi(0,page-1)
		"jour","semaine","date_choisie":
			if not j.pont.libre() or j.partenaire or j.campagne.arret:
				return
			cible=agenda.choix if cle=="date_choisie" else floorf(j.campagne.jour)+(1 if cle=="jour" else 7)
			if cible<=j.campagne.jour:
				cible=-1
				return
			ouvert=false
			j.compteur=0
			j.rythme(10)
		_:
			if cle.begins_with("situer"):
				var i := cle.trim_prefix("situer").to_int()
				if i<0 or i>=lignes.size():
					return
				var l: Dictionary=j.journal[lignes[i][0]]
				var ordre: Dictionary=l.get("ordre",{})
				var ville: String=l.get("arrivee",ordre.get("vers",""))
				var p=l.get("position",ordre.get("point"))
				if j.villes.has(ville):
					p=j.villes[ville].p
				if p is Array and p.size()==2:
					j.suivi=false
					j.terrain.situer(p,3.)
					ouvert=false

func entree(j,event):
	if event is InputEventMouseMotion:
		j.survol=j.vue.cible(event.position)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			var cle: String=j.vue.cible(event.position)
			if cle.begins_with("registre/"):
				action(j,cle.trim_prefix("registre/"))
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			action(j,"suite" if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else "avant")
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_U: ouvert=false
			KEY_Y: action(j,"depeches")
			KEY_RIGHT: action(j,"suite")
			KEY_LEFT: action(j,"avant")
			KEY_UP: agenda.choisir(agenda.choix-1)
			KEY_DOWN: agenda.choisir(agenda.choix+1)
			KEY_PAGEUP: agenda.navigation("precedent")
			KEY_PAGEDOWN: agenda.navigation("suivant")

func dessiner(v):
	var j=v.jeu
	v.draw_rect(Rect2(0,0,1600,900),Color("031016b8"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.ecrin(Rect2(133,59,1334,782))
	v.draw_texture_rect(v.gravure.ecu(),Rect2(168,78,60,68),false)
	v.mot(Vector2(245,103),"FRANCE    /    "+j.campagne.date.to_upper(),14,v.OR,v.gras)
	v.mot(Vector2(244,142),"Dépêches du royaume" if depeches.actif else "Journal des marches",32,v.IVOIRE,v.titre)
	v.mot(Vector2(1029,124),"Calendrier du royaume",25,v.IVOIRE,v.titre)
	v.bouton(Rect2(1387,91,44,42),"registre/sortir","×",false,22)
	v.filet(Vector2(165,161),1269)
	v.draw_line(Vector2(991,184),Vector2(991,802),v.TRAIT)
	agenda.calendrier(v)
	v.bouton(Rect2(170,185,175,40),"registre/toutes","Toutes les armées",selection==0 and not depeches.actif)
	if j.troupes.has(j.choix):
		v.bouton(Rect2(353,185,210,40),"registre/choix",j.armees.court(v,j.troupes[j.choix].nom,183,15,v.gras),selection!=0 and not depeches.actif)
	v.bouton(Rect2(571,185,197,40),"registre/depeches","Dépêches · Y",depeches.actif)
	if depeches.actif:
		depeches.dessiner(v)
		return
	var pages := maxi(1,ceili(lignes.size()/float(PAR_PAGE)))
	if pages>1:
		v.bouton(Rect2(795,185,40,40),"registre/avant","‹",false,19)
		v.mot(Vector2(878,211),"%d / %d"%[page+1,pages],16,v.PALE,v.gras,true)
		v.bouton(Rect2(922,185,40,40),"registre/suite","›",false,19)
	if lignes.is_empty():
		# Au premier jour, donner les forces qui peuvent recevoir un ordre.
		v.mot(Vector2(169,278),"En attente de vos ordres",26,v.IVOIRE,v.titre)
		v.mot(Vector2(170,312),"Les départs, les haltes et les arrivées seront consignés ici.",16,v.PALE)
		var k := 0
		for id in j.troupes:
			if (selection and id!=selection) or k>=4:
				continue
			var u: Dictionary=j.troupes[id]
			var y := 349+k*99
			var p: String=j.villes.get(u.lieu,{}).get("nom","En campagne")
			if not u.route.is_empty():
				p="En marche"
			v.boite(Rect2(169,y,789,89),Color("122d38"),v.TRAIT,5)
			v.figurine(u,219,y+75,76)
			v.mot(Vector2(274,y+37),j.armees.court(v,u.nom+"   ·   "+p,452,22,v.titre),22,v.IVOIRE,v.titre)
			v.mot(Vector2(275,y+66),"%s hommes    ·    %d jours de vivres"%[v.entier(u.hommes),floori(u.vivres)],16,v.PALE)
			v.bouton(Rect2(760,y+23,179,44),"registre/general/"+str(id),"Voir sur la carte")
			k+=1
	else:
		for titre in [[175,"DATE"],[353,"GÉNÉRAL ET MOUVEMENT"],[698,"PRÉVISION / ÉTAT"]]:
			v.mot(Vector2(titre[0],267),titre[1],13,v.OR,v.gras)
		for k in PAR_PAGE:
			var i := page*PAR_PAGE+k
			if i>=lignes.size():
				break
			var l: Dictionary=j.journal[lignes[i][0]]
			var id: int=lignes[i][1]
			var ordre: Dictionary=l.get("ordre",{})
			var ville: String=l.get("arrivee",ordre.get("vers",""))
			var lieu: String=j.villes.get(ville,{}).get("nom",ordre.get("nom","En campagne"))
			var nom: String=l.get("nom",j.troupes.get(id,{}).get("nom","Armée %d"%id))
			var y := 282+92*k
			var r := Rect2(168,y,790,84)
			var ton: Color=Color("a5e6cb") if ordre.is_empty() else v.OR
			v.boite(r,Color("132e39"),v.TRAIT,4)
			v.draw_rect(Rect2(168,y+7,3,70),ton)
			v.mot(Vector2(185,y+35),Dates.date(l.jour),16,v.IVOIRE)
			var etat: String=l.get("nature","Arrivée" if ordre.is_empty() else ("Forcée" if ordre.get("allure")=="force" else "Ordre"))
			v.mot(Vector2(185,y+62),etat,15,ton,v.gras)
			if j.troupes.has(id):
				v.figurine(j.troupes[id],372,y+67,66)
			v.mot(Vector2(420,y+34),j.armees.court(v,nom,251,21,v.titre),21,v.IVOIRE,v.titre)
			v.mot(Vector2(421,y+61),j.armees.court(v,lieu,242,16),16,v.PALE)
			var bilan: String=ordre.get("arrivee",v.entier(l.get("hommes",0))+" hommes")
			v.mot(Vector2(699,y+35),bilan,15,ton,v.gras)
			if ordre.has("km"):
				v.mot(Vector2(699,y+61),("%.1f km"%ordre.km).replace(".",","),15,v.PALE)
			if j.villes.has(ville) or l.get("position",ordre.get("point")) is Array:
				v.bouton(Rect2(863,y+20,80,43),"registre/situer"+str(i),"Carte",false,14)
		agenda.parcours(v,selection)
	v.filet(Vector2(169,754),787)
	v.mot(Vector2(169,789),"Molette   ·   Feuilleter         ↑  ↓   ·   Changer le jour         Échap   ·   Retour à la carte",15,v.PALE)
