extends "res://etat_major.gd"

# Registre local de la campagne. Le point F5/F9 conserve déjà jeu.journal.
# Aucune donnée de cette vue ne repart dans les ordres ou le moteur de combat.
const ENCRE := Color("0a1c2a")
const PAPIER := Color("112b3b")
const LIGNE := Color("345163")
const PAYS_AMI := Color("a8d8fd")
const PAYS_ADVERSE := Color("ffb8a5")
const POSITIF := Color("98dec0")
const DOSSIER := Rect2(240,115,1120,670)
var registre := []
var feuillet := -1

func releve(b: Dictionary) -> Dictionary:
	var r: Dictionary = b.rapport
	var campagne: bool = not b.exercice and r.has("campagne")
	return {"titre":b.titre,"date":b.date,"duree":roundi(b.temps),"issue":int(r.win),
		"mer":b.mode=="mer","campagne":campagne,"pays":b.pays.duplicate(),
		"depart":b.depart.duplicate(),"fin":r.reste.duplicate(),
		"retour":r.campagne.apres.duplicate() if campagne else r.reste.duplicate(),
		"prises":r.get("prises",[0,0]).duplicate(),"place":b.has("place"),
		"defense":b.get("place",{}).get("defense",false)}

func enregistrer_rapport(b: Dictionary):
	if b.exercice or not b.rapport.has("campagne"):
		return
	jeu.journal.append({"jour":jeu.campagne.jour,"bataille46":releve(b)})

# Ignorer les entrées de marche et les feuillets incomplets d'un ancien point.
func lisible(f) -> bool:
	if not f is Dictionary or not f.get("campagne") is bool or not f.campagne:
		return false
	if not f.get("titre") is String or not f.get("date") is String:
		return false
	for cle in ["mer","place","defense"]:
		if not f.get(cle) is bool:
			return false
	for cle in ["duree","issue"]:
		if typeof(f.get(cle)) not in [TYPE_INT,TYPE_FLOAT]:
			return false
	for cle in ["pays","depart","fin","retour","prises"]:
		if not f.get(cle) is Array or f[cle].size()!=2:
			return false
		for v in f[cle]:
			if cle=="pays":
				if not v is String:
					return false
			elif typeof(v) not in [TYPE_INT,TYPE_FLOAT] or v<0 or v>1000000000:
				return false
	return true

func ouvrir_registre():
	feuillet = -1
	registre.clear()
	for entree in jeu.journal:
		if entree is Dictionary and entree.has("bataille46") and lisible(entree.bataille46):
			registre.append(entree.bataille46)

func feuilleter(cle: String):
	match cle:
		"registre": feuillet = registre.size()-1
		"precedent": feuillet = maxi(0,feuillet-1)
		"suivant": feuillet = mini(registre.size()-1,feuillet+1)
		"refermer": feuillet = -1
	jeu.survol = ""
	zones.clear()
	queue_redraw()

func ajuster_texte(s: String, largeur: float, corps: int, police: Font) -> String:
	s = s.left(100).replace("\n"," ").replace("\r"," ")
	if police.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x<=largeur:
		return s
	while s.length()>1 and police.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x>largeur:
		s = s.left(-1)
	return s+"…"

func droite_texte(x: float, y: float, s: String, corps: int, couleur: Color, police: Font):
	mot(Vector2(x-police.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,corps).x,y),s,corps,couleur,police)

func jours(q: float) -> String:
	var nombre := entier(q) if is_equal_approx(q,roundf(q)) else str(snappedf(q,.1)).replace(".",",")
	return nombre+(" jours" if q>=2 else " jour")

func variation(n: int) -> String:
	if n==0:
		return "0"
	return ("+" if n>0 else "−")+entier(absi(n))

func bandeau(rubrique: String, nom: String, date: String, siege: bool=false):
	boite(DOSSIER,ENCRE,CUIVRE,7,true)
	draw_rect(DOSSIER.grow(-7),Color("bb955b54"),false,1)
	draw_circle(Vector2(306,189),31,AZUR)
	draw_arc(Vector2(306,189),31,0,TAU,64,OR,1.5,true)
	fleur(Vector2(306,189),1.65)
	mot(Vector2(358,174),rubrique.to_upper(),15,OR,gras)
	mot(Vector2(356,218),ajuster_texte(nom,410 if siege else 930,35,titre),35,IVOIRE,titre)
	droite_texte(1310,174,date.to_upper(),15,PALE,gras)
	for y in [244,677]:
		draw_line(Vector2(285,y),Vector2(1315,y),TRAIT,1)
		for x in [285,1315]:
			draw_colored_polygon([Vector2(x-4,y),Vector2(x,y-4),Vector2(x+4,y),Vector2(x,y+4)],CUIVRE)

func bouton_registre(x: float):
	if registre.is_empty():
		mot(Vector2(x+125,732),"Aucun rapport de campagne",15,PALE,texte,true)
	else:
		bouton(Rect2(x,703,250,46),"registre","Registre des combats   ·   "+str(registre.size()),false,16)

func jauge(x: float, y: float, largeur: float, valeur: float, c: Color):
	draw_rect(Rect2(x,y,largeur,9),LIGNE)
	draw_rect(Rect2(x,y,largeur*clampf(valeur,0,1),9),c)

func comparaison(noms: Array, nombres: Array, mer: bool):
	boite(Rect2(285,266,501,237),PAPIER,LIGNE,5)
	mot(Vector2(309,299),"NAVIRES EN PRÉSENCE" if mer else "HOMMES EN PRÉSENCE",15,OR,gras)
	var maximum := maxf(1,maxf(nombres[0],nombres[1]))
	for i in 2:
		var y := 347+80*i
		var c := PAYS_ADVERSE if i else PAYS_AMI
		mot(Vector2(309,y),ajuster_texte(noms[i],310,19,gras),19,IVOIRE,gras)
		droite_texte(762,y,entier(nombres[i]),24,c,gras)
		jauge(309,y+15,453,nombres[i]/maximum,c)

func conseil_siege(s: Dictionary, confirmer: bool, id: int):
	comparaison([s.chef,"Assiégeants" if s.sortie else "Garnison"],s.forces,false)
	boite(Rect2(814,266,501,237),PAPIER,LIGNE,5)
	mot(Vector2(838,299),"DURÉE DU SIÈGE",15,OR,gras)
	var delai: float = s.duree
	var a: Dictionary = jeu.troupes.get(id,{})
	var vivres: float = a.get("vivres",-1)
	var lecture: bool = not s.sortie and vivres>=0 and not s.gele
	var maximum := maxf(1,maxf(delai,vivres))
	mot(Vector2(838,347),"Reddition estimée",19,IVOIRE,gras)
	droite_texte(1291,347,"Siège bloqué" if s.gele else jours(delai),21,OR,gras)
	if not s.gele:
		jauge(838,362,453,delai/maximum if lecture else 1.0,OR)
	if lecture:
		var marge := vivres-delai
		var c := POSITIF if marge>=0 else PAYS_ADVERSE
		mot(Vector2(838,427),"Vivres de l’armée",19,IVOIRE,gras)
		droite_texte(1291,427,jours(vivres),21,c,gras)
		jauge(838,442,453,vivres/maximum,c)
		var note := "Marge" if marge>=0 else "Déficit"
		mot(Vector2(838,483),note+" sans ravitaillement",15,PALE)
		droite_texte(1291,483,jours(absf(marge)),16,c,gras)
	else:
		mot(Vector2(838,420),"Le délai dépend des forces en présence",17,PALE)
		mot(Vector2(838,447),"et du ravitaillement de la ville.",17,PALE)
	var risque := "Une victoire lève le siège. En cas d’échec, les survivants rentrent en ville." if s.sortie else "Une victoire livre la ville et sa garnison. En cas d’échec, votre armée recule."
	var note_siege := "La garnison rationne ses vivres. Le délai a été révisé." if s.get("ration",false) else "Le délai peut évoluer si la garnison rationne ses vivres."
	if s.gele:
		note_siege = "Les forces en présence empêchent le siège de progresser."
	var ordre := "Tenter une sortie" if s.sortie else "Donner l’assaut"
	if confirmer:
		ordre = "Confirmer la sortie" if s.sortie else "Confirmer l’assaut"
		note_siege = "Les pertes seront définitives. Voulez-vous engager vos troupes ?"
	mot(Vector2(800,542),note_siege,19,OR if confirmer else IVOIRE,gras,true)
	mot(Vector2(800,572),risque,17,PALE,texte,true)
	bouton(Rect2(436,597,351,52),"siege",ordre,true,18)
	bouton(Rect2(813,597,351,52),"rester" if confirmer else "fermer","Annuler" if confirmer else "Attendre sur la carte",false,18)
	if not confirmer:
		bouton_registre(285)
		bouton(Rect2(1065,703,250,46),"exercices","Accéder aux exercices")
	else:
		mot(Vector2(800,732),"Échap pour annuler",16,PALE,texte,true)

func rencontre(b: Dictionary):
	comparaison([b.ami,b.ennemi],b.depart,b.mode=="mer")
	boite(Rect2(814,266,501,237),PAPIER,LIGNE,5)
	mot(Vector2(838,299),"CONDUITE DE LA BATAILLE",15,OR,gras)
	mot(Vector2(838,347),"Sur le terrain",19,IVOIRE,gras)
	mot(Vector2(838,375),"Donnez vos ordres ou confiez la conduite à l’IA.",17,PALE)
	mot(Vector2(838,427),"Résolution automatique",19,IVOIRE,gras)
	mot(Vector2(838,455),"Le résultat est immédiat et définitif.",17,PALE)
	mot(Vector2(800,555),"Les conséquences de la bataille s’appliqueront à la campagne.",19,IVOIRE,texte,true)
	bouton(Rect2(436,597,351,52),b.mode,"Prendre le commandement",true,18)
	bouton(Rect2(813,597,351,52),"deleguer","Résolution automatique",false,18)
	bouton_registre(285)
	droite_texte(1315,732,"Les effectifs seuls ne prédisent pas l’issue.",16,PALE,texte)

func exercices(b: Dictionary, siege: bool):
	mot(Vector2(800,292),"Les exercices utilisent une copie de vos forces. La campagne reste en pause et les effectifs sont préservés.",18,PALE,texte,true)
	for i in 2:
		var mode := "terre" if i==0 else "mer"
		var x := 285+529*i
		var r := Rect2(x,324,501,280)
		var dispo: bool = b[mode]!=null
		var actif: bool = dispo and jeu.survol==mode
		boite(r,MER if actif else PAPIER,OR if actif else LIGNE,6)
		mot(Vector2(x+29,379),"Sur terre" if i==0 else "En mer",30,OR,titre)
		var symbole := Vector2(x+428,366)
		if i==0:
			for colonne in 4:
				for rang in 2:
					draw_rect(Rect2(symbole+Vector2(13*colonne,13*rang-11),Vector2(10,10)),CUIVRE)
		else:
			for k in 3:
				for j in 4:
					draw_arc(symbole+Vector2(6+12*j,8*k-9),6,0,PI,10,OR,1.5,true)
		draw_line(Vector2(x+29,400),Vector2(x+472,400),LIGNE)
		if dispo:
			var f: Array = b[mode]
			mot(Vector2(x+29,444),ajuster_texte(f[0],428,22,gras),22,IVOIRE,gras)
			var unite := " navire" if i else " homme"
			mot(Vector2(x+29,478),entier(f[1])+unite+("s" if f[1]>1 else ""),19,PAYS_AMI,gras)
			mot(Vector2(x+29,511),ajuster_texte("Adversaire   ·   "+f[2],430,17,texte),17,PALE)
			mot(Vector2(x+29,572),"Commencer l’exercice    ›",18,OR,gras)
			zone(r,mode)
		else:
			mot(Vector2(x+29,469),"Forces indisponibles",18,PALE)
	bouton(Rect2(285,618,500,44),"revue04","Revue des troupes    ·    1 000 hommes",false,17)
	bouton(Rect2(815,618,500,44),"champ07","Le val des Deux-Ponts    ·    6 000 hommes",false,17)
	bouton_registre(285)
	if siege:
		bouton(Rect2(684,703,250,46),"exercices","Revenir au siège")
	bouton(Rect2(1065,703,250,46),"fermer","Retour à la campagne")

func conseil_combat(b: Dictionary, confirmer: bool):
	var exercice: bool = b.mode=="exercice"
	var siege: bool = exercice and b.get("siege")!=null
	var intervention: bool = siege and not b.get("voir_exercices",false)
	if intervention:
		bandeau("État-major     /     Campagne","Siège de "+b.siege.ville,b.date,true)
		AtlasMilitaire.frise(self,Vector2(782,142),PAYS_ADVERSE if b.siege.sortie else PAYS_AMI,PAYS_AMI if b.siege.sortie else PAYS_ADVERSE)
		conseil_siege(b.siege,confirmer,int(b.id))
	elif exercice:
		bandeau("État-major     /     Exercices","Manœuvres militaires",b.date)
		exercices(b,siege)
	else:
		bandeau("Campagne     /     "+("Bataille navale" if b.mode=="mer" else "Bataille terrestre"),b.titre,b.date)
		rencontre(b)
	if b.has("erreur"):
		mot(Vector2(800,669),b.erreur,15,PAYS_ADVERSE,gras,true)

func colonne_bilan(f: Dictionary, i: int):
	var x := 285+529*i
	var c := PAYS_AMI if i==0 else PAYS_ADVERSE
	var depart := int(f.depart[i])
	var fin := int(f.fin[i])
	var retour := int(f.retour[i])
	var ecart := retour-depart
	var solde := fin-depart
	var unite := "navires" if f.mer else "hommes"
	var part := float(retour)/maxi(1,depart)
	boite(Rect2(x,264,501,326),PAPIER,LIGNE,5)
	mot(Vector2(x+26,302),ajuster_texte(f.pays[i],300,22,titre),22,c,titre)
	droite_texte(x+475,302,"VOS FORCES" if i==0 else "ADVERSAIRE",14,PALE,gras)
	mot(Vector2(x+26,348),entier(retour),35,IVOIRE,titre)
	var mesure := "Retour en campagne" if f.campagne else "Fin de l’exercice"
	var ecart_texte := variation(ecart)+" "+unite
	if ecart==0:
		ecart_texte = "Effectif stable"
	elif absi(ecart)==1:
		ecart_texte = variation(ecart)+(" navire" if f.mer else " homme")
	droite_texte(x+475,346,ecart_texte,19,PAYS_ADVERSE if ecart<0 else (POSITIF if ecart>0 else PALE),gras)
	jauge(x+26,365,449,part,c)
	var part_texte := str(roundi(100*part))+" % de l’effectif initial" if depart>0 else "Effectif au retour"
	mot(Vector2(x+26,398),mesure+"   ·   "+part_texte,15,PALE)
	var lignes := [["Navires engagés" if f.mer else "Hommes engagés",entier(depart)],
		["Pertes au combat" if solde<=0 else "Renforts nets",variation(solde)],
		["À la fin du combat",entier(fin)]]
	if f.mer:
		lignes.append(["Navires pris à l’adversaire",variation(int(f.prises[i]))])
	elif f.campagne:
		lignes.append(["Écart au retour",variation(retour-fin)])
	for k in lignes.size():
		var y := 439+k*40
		draw_line(Vector2(x+26,y-24),Vector2(x+475,y-24),LIGNE)
		mot(Vector2(x+26,y+1),lignes[k][0],17,PALE)
		droite_texte(x+475,y+1,lignes[k][1],18,IVOIRE,gras)

func afficher_rapport(f: Dictionary, archive: bool):
	zones.clear()
	var issue := "Victoire" if f.issue==0 else ("Défaite" if f.issue==1 else "Séparation")
	var rubrique := "Registre des combats" if archive else ("Campagne" if f.campagne else "Exercice")
	var temps := "%02d:%02d"%[floori(f.duree/60.0),int(f.duree)%60]
	var nature := "En mer" if f.mer else ("Siège" if f.place else "Sur terre")
	bandeau(rubrique+"     /     "+nature+"     /     "+temps,issue+"   ·   "+f.titre,f.date)
	colonne_bilan(f,0)
	colonne_bilan(f,1)
	var note := "Exercice terminé. Les effectifs de campagne restent intacts."
	if f.campagne:
		if f.place:
			var prise: bool = (f.issue==0)!=f.defense
			note = "La ville est prise. La garnison survivante est capturée." if prise else "L’assaut est repoussé. La garnison garde la place."
		elif f.mer:
			if f.prises[0]+f.prises[1]>0:
				note = "Les prises s’ajoutent aux navires qui reviennent en campagne."
			else:
				note = "Aucun navire n’a changé de camp."
		else:
			note = "Le retour en campagne tient compte du repli et des régiments dissous."
	mot(Vector2(800,633),note,18,IVOIRE,texte,true)
	if not archive:
		bouton(Rect2(642,704,316,46),"fermer","Retour à la campagne",true,18)
		return
	if feuillet>0:
		bouton(Rect2(285,703,204,46),"precedent","‹    Plus ancien")
	if feuillet+1<registre.size():
		bouton(Rect2(702,703,204,46),"suivant","Plus récent    ›")
	mot(Vector2(596,733),str(feuillet+1)+"  /  "+str(registre.size()),18,OR,gras,true)
	bouton(Rect2(1055,703,260,46),"refermer","Fermer le registre",true,17)
