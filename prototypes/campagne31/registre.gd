extends RefCounted

const Dates = preload("res://calendrier.gd")
const PAR_PAGE := 5
var ouvert := false
var page := 0
var selection := 0
var cible := -1.0
var lignes := []

func reinitialiser():
	cible=-1.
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
	ouvert=true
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
	match cle:
		"sortir": ouvert=false
		"toutes","choix":
			selection=j.choix if cle=="choix" else 0
			actualiser(j)
		"suite": page=mini(page+1,maxi(0,ceili(lignes.size()/float(PAR_PAGE))-1))
		"avant": page=maxi(0,page-1)
		"jour","semaine":
			if not j.pont.libre() or j.partenaire or j.campagne.arret:
				return
			cible=floorf(j.campagne.jour)+(1 if cle=="jour" else 7)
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
			KEY_RIGHT: action(j,"suite")
			KEY_LEFT: action(j,"avant")

func dessiner(v):
	var j=v.jeu
	v.draw_rect(Rect2(0,0,1600,900),Color("06151dc4"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.boite(Rect2(282,104,1036,693),v.NUIT,v.OR,9,true)
	v.mot(Vector2(324,148),"FRANCE    /    "+j.campagne.date.to_upper(),14,v.OR,v.gras)
	v.mot(Vector2(324,191),"Journal des marches",34,v.IVOIRE,v.titre)
	v.bouton(Rect2(1229,137,48,39),"registre/sortir","×",false,24)
	v.bouton(Rect2(325,216,173,37),"registre/toutes","Toutes les armées",selection==0)
	if j.troupes.has(j.choix):
		v.bouton(Rect2(508,216,213,37),"registre/choix",j.troupes[j.choix].nom,selection!=0)
	var pages := maxi(1,ceili(lignes.size()/float(PAR_PAGE)))
	if pages>1:
		v.bouton(Rect2(1116,216,40,37),"registre/avant","‹",false,19)
		v.mot(Vector2(1196,240),"%d / %d"%[page+1,pages],16,v.PALE,v.gras,true)
		v.bouton(Rect2(1236,216,40,37),"registre/suite","›",false,19)
	for col in [[340,"DATE"],[515,"GÉNÉRAL"],[702,"MOUVEMENT"],[989,"PRÉVISION / ÉTAT"]]:
		v.mot(Vector2(col[0],293),col[1],13,v.OR,v.gras)
	if lignes.is_empty():
		v.mot(Vector2(800,432),"Aucune marche enregistrée",25,v.IVOIRE,v.titre,true)
		v.mot(Vector2(800,469),"Confirmez un ordre sur la carte pour suivre son départ et son arrivée.",17,v.PALE,v.texte,true)
	for k in PAR_PAGE:
		var i := page*PAR_PAGE+k
		if i>=lignes.size():
			break
		var l: Dictionary=j.journal[lignes[i][0]]
		var id: int=lignes[i][1]
		var ordre: Dictionary=l.get("ordre",{})
		var ville: String=l.get("arrivee",ordre.get("vers",""))
		var cible_ville: String=j.villes.get(ville,{}).get("nom",ordre.get("nom","En campagne"))
		var nom: String=l.get("nom",j.troupes.get(id,{}).get("nom","Armée %d"%id))
		var y := 306+62*k
		var r := Rect2(325,y,950,56)
		var ton: Color=Color("a5e6cb") if ordre.is_empty() else v.IVOIRE
		v.boite(r,v.ARDOISE,v.TRAIT,4)
		v.draw_rect(Rect2(325,y+4,3,48),ton)
		v.mot(Vector2(340,y+34),Dates.date(l.jour),16,v.PALE)
		v.draw_string(v.gras,Vector2(515,y+34),nom,HORIZONTAL_ALIGNMENT_LEFT,178,16,v.IVOIRE)
		var etat: String=l.get("nature","Arrivée" if ordre.is_empty() else ("Forcée" if ordre.get("allure")=="force" else "Ordre"))
		v.draw_string(v.gras,Vector2(702,y+34),etat+"   ·   "+cible_ville,HORIZONTAL_ALIGNMENT_LEFT,282,16,ton)
		var bilan: String=ordre.get("arrivee",v.entier(l.get("hommes",0))+" hommes")
		v.mot(Vector2(989,y+34),bilan,15,v.PALE)
		if j.villes.has(ville) or l.get("position",ordre.get("point")) is Array:
			v.bouton(Rect2(1173,y+10,86,36),"registre/situer"+str(i),"Carte",false,14)
	v.draw_line(Vector2(324,641),Vector2(1276,641),v.TRAIT)
	v.mot(Vector2(325,687),"Prochaine pause",22,v.IVOIRE,v.titre)
	if j.partenaire:
		v.mot(Vector2(325,724),"L’hôte choisit quand reprendre la campagne.",16,v.PALE)
	else:
		v.mot(Vector2(325,720),"Le temps passe à ×10. Une arrivée peut interrompre la marche.",15,v.PALE)
		for i in 2:
			var x := 844+220*i
			var jour := 1 if i==0 else 7
			v.bouton(Rect2(x,672,210,44),"registre/"+("jour" if i==0 else "semaine"),"Demain" if i==0 else "Dans sept jours",i==0)
			v.mot(Vector2(x+105,745),Dates.date(j.campagne.jour+jour),16,v.OR,v.titre,true)
