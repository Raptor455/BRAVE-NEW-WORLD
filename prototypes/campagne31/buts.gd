extends "res://etat_major.gd"

# Même typographie et mêmes zones que la carte. Les décisions passent
# par le moteur 1607, y compris quand son horloge est définitivement arrêtée.
const Calendrier = preload("res://calendrier.gd")
const Depart = preload("res://depart.gd")
const ENCRE = Color("0a1e2a")
const ARDOISE_BLEUE = Color("102f3e")
const CLAIR = Color("1d4753")
const VERT = Color("92dfbd")
const ROSE = Color("ffb59d")
const DISCRET = Color("96b6bb")
const ROMAINS = ["I","II","III","IV","V"]
const MOTIFS = {
	"etab":"Le décompte inclut les lieux, villages et communautés habitées dans la zone.",
	"garder":"Le calcul porte sur les possessions de votre pays au printemps 1607.",
	"lieux":"Choisissez une ville connue pour la situer sur la carte.",
	"flotte":"Les vaisseaux, galions et frégates encore à flot entrent dans le décompte.",
	"traites":"Chaque nation liée par traité compte une fois, quel que soit le nombre d’accords.",
	"commerce":"Le revenu commercial additionne les douze derniers relevés mensuels.",
	"premier":"Hors argent des Indes. À égalité de revenus, le but reste à atteindre."
}
var etat := {}
var serie := 0
var attente := false
var page := 0
var selection_but := 0
var rival := 0
var confirmer := ""
var dernier := ""
var alerte := ""
var message := ""

func _ready():
	super()
	z_index=45
	hide()
	set_process(false)
	jeu.pont.incident.connect(incident)

func incident(_raison: String):
	fermer()

func fermer():
	hide()
	attente=false
	confirmer=""
	jeu.survol=""
	zones.clear()

func demander(action:=""):
	serie+=1
	attente=true
	var requete := {"type":"buts","serie":serie}
	if not action.is_empty():
		requete.action=action
		requete.generation=etat.generation
	jeu.pont.ajouter(requete)
	zones.clear()
	queue_redraw()

func ouvrir():
	if not jeu.pont.pret or visible or jeu.campagne.get("combat",false):
		return
	if not jeu.coop.is_empty():
		jeu.annoncer("Le registre des buts est disponible en solo.")
		return
	get_viewport().set_input_as_handled()
	jeu.vitesse=0
	jeu.compteur=0
	jeu.glisse=false
	jeu.survol=""
	jeu.cartes.effacer()
	jeu.annuler()
	etat={}
	message=""
	confirmer=""
	page=0
	show()
	demander()

func recevoir(cmd: Dictionary,r: Dictionary):
	if not jeu.coop.is_empty():
		return
	if r.has("lieux"):
		dernier=""
		alerte=""
		fermer()
	var suivi: Dictionary=r.get("suivi",{})
	if not suivi.get("actif",false):
		if cmd.type=="buts" and visible:
			fermer()
			jeu.annoncer(r.get("buts",{}).get("avis","Aucun but disponible pour ce pays."))
		return
	var cas := "fin" if suivi.fin else ("offre" if suivi.offre else "")
	var nouveau := cas!=dernier
	dernier=cas
	var danger := ""
	if not suivi.fin and suivi.capitale>=0:
		danger="capitale" if suivi.capitale>30 else "urgence"
	elif not suivi.fin and not suivi.libre and suivi.jours<=30:
		danger="utrecht"
	if danger!=alerte and danger!="" and cas=="":
		jeu.vitesse=0
		jeu.annoncer("Dernier mois avant la paix d’Utrecht   ·   F3" if danger=="utrecht" else "Votre capitale est occupée   ·   F3 pour consulter le délai",8.)
	alerte=danger
	if cmd.type!="buts":
		if cas!="" and nouveau and not visible:
			ouvrir()
		return
	if cmd.get("serie")!=serie or not visible:
		return
	attente=false
	var premier := etat.is_empty()
	etat=r.get("buts",{})
	if not etat.get("actif",false):
		fermer()
		jeu.annoncer("Le registre des buts est indisponible.")
		return
	message=etat.avis
	confirmer=""
	if premier:
		rival=1 if int(etat.rang)==1 else 0
		selection_but=maxi(0,etat.objectifs.find_custom(func(o):return o.part<1.))
	if cas!="" or alerte!="":
		page=2
	if etat.ok and cmd.get("action","") in ["libre","poursuivre"]:
		fermer()
		jeu.annoncer(message+"   ·   Espace pour reprendre",7.)
	zones.clear()
	queue_redraw()

func fermer_ou_confirmer():
	if not confirmer.is_empty():
		confirmer=""
	elif not etat.is_empty() and etat.offre:
		page=2
		message="Choisissez de conclure ou de poursuivre la campagne."
	else:
		fermer()
	queue_redraw()

func agir(cle: String):
	if attente or cle.is_empty():
		return
	if cle=="retour":
		fermer_ou_confirmer()
		return
	if not confirmer.is_empty():
		if cle=="oui":
			demander(confirmer)
		elif cle=="non":
			confirmer=""
		zones.clear()
		queue_redraw()
		return
	message=""
	match cle.get_slice("/",0):
		"page": page=clampi(cle.get_slice("/",1).to_int(),0,2)
		"but": selection_but=clampi(cle.get_slice("/",1).to_int(),0,etat.objectifs.size()-1)
		"pays": rival=clampi(cle.get_slice("/",1).to_int(),0,etat.rangs.size()-1)
		"ville":
			var id := cle.get_slice("/",1)
			if jeu.villes.has(id) and not etat.offre:
				jeu.suivi=false
				jeu.terrain.situer(jeu.villes[id].p,4.5)
				fermer()
				return
		"nouvelle":
			fermer()
			jeu.depart.ouvrir()
			return
		"libre","poursuivre","conclure":
			confirmer=cle
	zones.clear()
	jeu.survol=""
	queue_redraw()

func _unhandled_input(event):
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if attente:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F3,KEY_ESCAPE: fermer_ou_confirmer()
			KEY_TAB,KEY_RIGHT,KEY_LEFT:
				agir("page/"+str(posmod(page+(-1 if event.keycode==KEY_LEFT or event.shift_pressed else 1),3)))
			KEY_UP,KEY_DOWN:
				var pas := 1 if event.keycode==KEY_DOWN else -1
				if page==0:
					agir("but/"+str(posmod(selection_but+pas,etat.objectifs.size())))
				elif page==1:
					agir("pays/"+str(posmod(rival+pas,etat.rangs.size())))
	elif event is InputEventMouseMotion:
		var cle := cible(event.position)
		if jeu.survol!=cle:
			jeu.survol=cle
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not event.double_click:
		agir(cible(event.position))

func paragraphe(x: float,y: float,largeur: float,s: String,taille:=17,teinte:=PALE) -> float:
	var ligne := ""
	for terme in s.split(" ",false):
		var suite := terme if ligne.is_empty() else ligne+" "+terme
		if not ligne.is_empty() and texte.get_string_size(suite,HORIZONTAL_ALIGNMENT_LEFT,-1,taille).x>largeur:
			mot(Vector2(x,y),ligne,taille,teinte)
			ligne=terme
			y+=taille+6
		else:
			ligne=suite
	if not ligne.is_empty():
		mot(Vector2(x,y),ligne,taille,teinte)
	return y+taille+6

func trophee(p: Vector2):
	draw_circle(p,39,NUIT,true,-1,true)
	draw_arc(p,39,0.,TAU,72,CUIVRE,1.5,true)
	draw_arc(p,34,0.,TAU,72,TRAIT,1.,true)
	for cote in [-1,1]:
		var poignee := PackedVector2Array()
		for a in [Vector2(12,-12),Vector2(21,-12),Vector2(20,-5),Vector2(14,1),Vector2(8,1)]:
			poignee.append(p+Vector2(cote*a.x,a.y))
		draw_polyline(poignee,OR,2.,true)
	draw_arc(p+Vector2(0,-5),12,0,PI,28,OR,2.,true)
	for paire in [[-15,-16,15,-16],[-12,-16,-12,-5],[12,-16,12,-5],[0,7,0,16],[-7,16,7,16],[-10,20,10,20]]:
		draw_line(p+Vector2(paire[0],paire[1]),p+Vector2(paire[2],paire[3]),OR,2.2,true)
	draw_circle(p+Vector2(0,-6),3.5,OR,true,-1,true)

func jauge(r: Rect2,part: float,teinte: Color):
	draw_rect(r,Color("061620"))
	if part>0:
		draw_rect(Rect2(r.position,Vector2(r.size.x*clampf(part,0.,1.),r.size.y)),teinte)

func rangee(r: Rect2,cle: String,actif: bool):
	var survole: bool=jeu.survol==cle
	boite(r,CLAIR if actif else (Color("183c4a") if survole else ARDOISE_BLEUE),CUIVRE if actif or survole else TRAIT,4)
	if actif:
		draw_rect(Rect2(r.position+Vector2(1,5),Vector2(4,r.size.y-10)),OR)
	zone(r,cle)

func objectifs():
	for i in etat.objectifs.size():
		var o: Dictionary=etat.objectifs[i]
		var y: int = 233+i*101
		rangee(Rect2(132,y,863,94),"but/"+str(i),i==selection_but)
		var teinte := VERT if o.part>=1 else OR
		var p := Vector2(173,y+46)
		draw_circle(p,21,NUIT,true,-1,true)
		draw_arc(p,21,0,TAU,44,teinte if o.part>=1 else CUIVRE,1.5,true)
		mot(p+Vector2(0,6),ROMAINS[i],17,teinte,titre,true)
		mot(Vector2(212,y+30),o.nom,21,IVOIRE,titre)
		paragraphe(212,y+55,490,o.texte,15,PALE)
		mot(Vector2(727,y+26),"%d / 20"%o.points,16,teinte,gras)
		if o.part>=1:
			mot(Vector2(914,y+26),"Atteint",15,VERT,gras)
		jauge(Rect2(727,y+37,242,5),o.part,teinte)
		paragraphe(727,y+64,245,o.progression,15,PALE)
func couleur_pays(r: Dictionary) -> Color:
	var c: Array=r.couleur
	return Color8(int(c[0]),int(c[1]),int(c[2])).lerp(IVOIRE,.35)

func classement():
	mot(Vector2(156,251),"RANG",13,DISCRET,gras)
	mot(Vector2(243,251),"PUISSANCE",13,DISCRET,gras)
	mot(Vector2(479,251),"BUTS",13,DISCRET,gras)
	mot(Vector2(569,251),"POINTS",13,DISCRET,gras)
	mot(Vector2(798,251),"VERDICT" if etat.fin else "PAIX AUJOURD’HUI",13,DISCRET,gras)
	for i in etat.rangs.size():
		var r: Dictionary=etat.rangs[i]
		var y: int = 264+i*59
		var soi: bool=r.pays==etat.pays
		var tint := OR if soi else couleur_pays(r)
		rangee(Rect2(132,y,863,53),"pays/"+str(i),i==rival)
		mot(Vector2(177,y+34),str(i+1),21,tint,titre,true)
		draw_texture_rect(Depart.blason(gravure,r.pays),Rect2(204,y+8,32,36),false)
		mot(Vector2(243,y+33),r.nom,18,OR if soi else IVOIRE,gras)
		mot(Vector2(479,y+33),"%d / 5"%r.faits,17,PALE)
		jauge(Rect2(569,y+23,140,7),r.score/100.,tint)
		mot(Vector2(743,y+34),str(int(r.score)),20,tint,gras,true)
		mot(Vector2(798,y+33),r.verdict,17,PALE)
	boite(Rect2(132,570,863,161),NUIT,TRAIT,4)
	var h: Array=etat.courbe
	var autre: Dictionary=etat.rangs[rival]
	mot(Vector2(155,601),"Évolution annuelle",21,IVOIRE,titre)
	if h.size()<2:
		mot(Vector2(156,639),"La courbe nécessite deux années de relevés." if h.size()==1 else "Le relevé annuel a lieu le 1er mars.",17,PALE)
		mot(Vector2(156,672),"Sélectionnez une puissance pour comparer son score au vôtre.",17,PALE)
		mot(Vector2(156,706),"Les scores du tableau suivent la situation du jour.",15,DISCRET)
		return
	var noms := [etat.pays]
	mot(Vector2(555,599),etat.nom,16,OR,gras)
	if autre.pays!=etat.pays:
		noms.append(autre.pays)
		mot(Vector2(767,599),autre.nom,16,VERT,gras)
	var premiere := int(h[0].annee)
	var derniere := int(h[-1].annee)
	for points in [0,50,100]:
		var y: float = 692-.72*points
		draw_line(Vector2(207,y),Vector2(954,y),TRAIT)
		mot(Vector2(156,y+5),str(points),13,DISCRET)
	for k in noms:
		var ligne := PackedVector2Array()
		var teinte := OR if k==etat.pays else VERT
		for an in h:
			if an.scores.has(k):
				ligne.append(Vector2(207+747.*(an.annee-premiere)/maxi(1,derniere-premiere),692-.72*an.scores[k]))
		if ligne.size()>1:
			draw_polyline(ligne,teinte,2.5,true)
		if ligne.size()>0:
			draw_circle(ligne[-1],4.,teinte,true,-1,true)
	mot(Vector2(207,718),str(premiere),14,PALE)
	mot(Vector2(922,718),str(derniere),14,PALE)

func titre_echeance() -> String:
	if etat.fin:
		return etat.titre if etat.titre else "Fin de campagne"
	if etat.offre:
		return "Vos cinq buts sont atteints"
	if etat.capitale>=0:
		return etat.siege+" est occupée"
	if etat.libre:
		return "Après la paix"
	return "La paix d’Utrecht"

func explication() -> String:
	match etat.raison:
		"capitale":
			var vainqueur: String=etat.vainqueur
			return "%s est restée occupée pendant un an. La perte de votre capitale impose la défaite, quel que soit le score."%etat.siege+(" Puissance occupante · "+vainqueur+"." if vainqueur else "")
		"plus": return "Vous ne tenez plus aucune place forte. La campagne s’achève sur une défaite, quel que soit votre score."
		"triomphe": return "Vos cinq buts sont réunis. Votre décision fixe le verdict avant la paix d’Utrecht. Vous pouvez encore jouer sans échéance."
		"1713": return "La paix est signée à Utrecht. Le verdict est arrêté au 11 avril 1713. Une poursuite sans échéance conserve ce résultat."
	if etat.offre:
		return "Concluez maintenant sur un triomphe ou continuez jusqu’en 1713. En poursuivant, vous risquez de perdre les points des buts que vous ne tiendrez plus."
	if etat.capitale>=0:
		return "Reprenez votre capitale avant la fin du délai d’un an. Le moteur vérifie l’occupation à la clôture du mois et à la paix d’Utrecht."
	if etat.libre:
		return "Le score continue de suivre vos possessions et vos échanges. Le résultat signé reste conservé dans le bilan de cette partie."
	return "Votre score le 11 avril 1713 détermine le verdict. Si vous tenez vos cinq buts lors d’un relevé mensuel, vous pourrez conclure plus tôt sur un triomphe."

func echeances():
	boite(Rect2(132,233,863,246),ARDOISE_BLEUE,TRAIT,4)
	var couleur := ROSE if etat.capitale>=0 or (etat.fin and etat.verdict=="Défaite") else OR
	mot(Vector2(159,272),"VERDICT DU "+Calendrier.date(etat.cloture).to_upper() if etat.fin else ("DÉCISION" if etat.offre else "CALENDRIER"),14,couleur,gras)
	mot(Vector2(157,317),titre_echeance(),32,IVOIRE,titre)
	paragraphe(159,353,797,explication(),18)
	if etat.capitale>=0:
		mot(Vector2(159,448),"Délai   ·   "+Calendrier.date(etat.echeance),18,ROSE,gras)
		if jeu.villes.has(etat.ville) and not etat.offre:
			bouton(Rect2(704,412,260,48),"ville/"+etat.ville,"Voir "+etat.siege, false,16)
	elif etat.fin and etat.raison=="1713":
		paragraphe(159,435,790,"Repère historique   ·   "+etat.bilan,15,OR)
	elif etat.libre and etat.archive:
		mot(Vector2(159,447),"%s   ·   %s   ·   %d points"%[Calendrier.date(etat.archive.date),etat.archive.verdict,etat.archive.score],18,OR,gras)
	elif not etat.fin:
		mot(Vector2(159,447),"Prochain relevé   ·   "+Calendrier.date(mini(etat.terme,etat.prochain)),18,OR,gras)
	else:
		mot(Vector2(159,447),"%s   ·   %d points sur 100"%[etat.verdict,etat.score],18,couleur,gras)
	var f: Dictionary=etat.forces
	mot(Vector2(134,524),"Bilan de la puissance",24,IVOIRE,titre)
	var comptes := [["Lieux tenus",f.lieux,"contre %d en 1607"%f.origine],["En Amérique",f.amerique,"établissements"],["Trésor",f.or,"pièces d’or"],["Commerce",f.commerce,"or sur douze mois"],["Marine",f.navires,"navires de guerre"],["Traités",f.traites,"nations liées"]]
	for i in comptes.size():
		var a: Array=comptes[i]
		var x := 132+291*(i%3)
		var y := 546+98*floori(i/3.)
		boite(Rect2(x,y,281,87),ARDOISE_BLEUE,TRAIT,4)
		mot(Vector2(x+18,y+35),a[0],17,IVOIRE,gras)
		mot(Vector2(x+206,y+37),entier(a[1]),22,OR,titre,true)
		mot(Vector2(x+18,y+65),a[2],16,PALE)

func projection():
	boite(Rect2(1023,166,442,565),Color("0b2533"),TRAIT,5)
	var p := Vector2(1116,264)
	var teinte := ROSE if etat.fin and etat.verdict=="Défaite" else OR
	draw_circle(p,68,NUIT,true,-1,true)
	draw_arc(p,67,0.,TAU,96,Color("2b4451"),6.,true)
	if etat.score>0:
		draw_arc(p,67,-PI*.5,TAU*etat.score/100.-PI*.5,96,teinte,6.,true)
	mot(p+Vector2(0,6),str(int(etat.score)),41,IVOIRE,titre,true)
	mot(p+Vector2(0,33),"SUR 100",13,DISCRET,gras,true)
	mot(Vector2(1214,218),"VERDICT" if etat.fin else ("SCORE ACTUEL" if etat.libre else "SI LA PAIX ÉTAIT SIGNÉE"),14,DISCRET,gras)
	mot(Vector2(1213,260),etat.verdict,25,teinte,titre)
	mot(Vector2(1214,295),"%d / 5 buts   ·   Rang %d / %d"%[etat.faits,etat.rang,etat.rangs.size()],16,PALE)
	draw_line(Vector2(1049,355),Vector2(1439,355),TRAIT,1.)
	var seuil: Dictionary={}
	for i in 3:
		var s: Dictionary=etat.seuils[2-i]
		var x := 1110+133*i
		var couleur := VERT if etat.score>=s.points else PALE
		mot(Vector2(x,393),"%d pts"%s.points,20,couleur,gras,true)
		mot(Vector2(x,418),s.nom,15,couleur,texte,true)
		if not seuil and etat.score<s.points:
			seuil=s
	draw_line(Vector2(1049,449),Vector2(1439,449),TRAIT,1.)
	if page==0:
		var o: Dictionary=etat.objectifs[selection_but]
		mot(Vector2(1051,484),"BUT "+ROMAINS[selection_but]+"    /    "+o.nom.to_upper(),15,OR,gras)
		var eco: String="Ce but rapporte ses 20 points." if o.part>=1 else "Total si ce but est atteint   ·   %d / 100"%o.potentiel
		if etat.fin:
			eco="Contribution au verdict   ·   %d / 20"%o.points
		mot(Vector2(1051,519),eco,17,IVOIRE,gras)
		if o.lieux.is_empty():
			paragraphe(1051,558,376,MOTIFS.get(o.type,""),17)
			if o.atteint>=0:
				mot(Vector2(1051,685),"Première réussite   ·   "+Calendrier.date(o.atteint),16,VERT)
			elif not etat.fin:
				paragraphe(1051,662,376,"Chaque but vaut 20 points. L’arrondi s’applique au total des cinq buts.",16,DISCRET)
		else:
			for i in o.lieux.size():
				var n: Dictionary=o.lieux[i]
				var r := Rect2(1051+195*(i%2),540+43*floori(i/2.),185,36)
				var connu: bool=jeu.villes.has(n.id) and not etat.offre
				var cle: String="ville/"+n.id
				boite(r,CLAIR if jeu.survol==cle else NUIT,CUIVRE if connu else TRAIT,4)
				draw_circle(r.position+Vector2(15,18),4.,VERT if n.tenu else DISCRET,true,-1,true)
				mot(r.position+Vector2(28,24),n.nom,15,VERT if n.tenu else (IVOIRE if connu else DISCRET))
				if connu:
					zone(r,cle)
			mot(Vector2(1051,703),"En vert, vos villes  ·  Cliquez pour les situer",15,DISCRET)
	elif page==1:
		var q: Dictionary=etat.rangs[rival]
		mot(Vector2(1051,487),"COMPARAISON",14,OR,gras)
		mot(Vector2(1050,528),q.nom,26,IVOIRE,titre)
		var ecart := int(q.score)-int(etat.score)
		var distance := "C’est votre puissance."
		if q.pays!=etat.pays:
			distance="Égalité de points." if ecart==0 else "%d point%s %s"%[absi(ecart),"s" if absi(ecart)>1 else "","d’avance sur vous." if ecart>0 else "de retard sur vous."]
		mot(Vector2(1051,567),distance,17,PALE)
		mot(Vector2(1051,607),"%d points   ·   %d but%s sur 5"%[q.score,q.faits,"s" if q.faits>1 else ""],17,IVOIRE,gras)
		paragraphe(1051,662,376,"Chaque puissance poursuit ses propres buts. Le rang compare les scores. Le verdict dépend des seuils.",16,DISCRET)
	else:
		mot(Vector2(1051,487),"CONDITIONS DE PAIX",14,OR,gras)
		var prochain := "Le seuil du triomphe est franchi."
		if seuil:
			prochain="%s   ·   encore %d pt%s"%[seuil.nom,int(seuil.points-etat.score),"s" if seuil.points-etat.score>1 else ""]
		if etat.fin:
			prochain="Le verdict est arrêté."
		mot(Vector2(1051,527),prochain,18,IVOIRE,gras)
		paragraphe(1051,570,373,"Sous 45 points, la paix se solde par une défaite.",17)
		paragraphe(1051,645,373,"Une capitale occupée pendant un an ou la perte de toutes les places fortes peut mettre fin à la campagne.",16,DISCRET)
func commandes():
	if etat.offre:
		bouton(Rect2(844,777,303,50),"poursuivre","Poursuivre jusqu’en 1713",false,17)
		bouton(Rect2(1160,777,305,50),"conclure","Conclure sur un triomphe",true,17)
	elif etat.fin:
		bouton(Rect2(132,777,246,50),"nouvelle","Nouvelle campagne",false,17)
		if etat.poursuite:
			bouton(Rect2(827,777,332,50),"libre","Continuer sans échéance",true,17)
		bouton(Rect2(1172,777,293,50),"retour","Regarder la carte   ·   Échap",false,17)
	else:
		bouton(Rect2(1172,777,293,50),"retour","Retour à la carte   ·   Échap",false,17)
	if message:
		paragraphe(401 if etat.fin else 133,796,388 if etat.fin else 652,message,16,ROSE)
	elif not etat.fin:
		mot(Vector2(134,808),"←   →   Feuilleter      ·      ↑   ↓   Choisir une ligne" if page!=2 else "←   →   Revoir les buts et le classement",16,DISCRET)

func confirmation():
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("020c13cd"))
	boite(Rect2(478,299,644,303),ENCRE,CUIVRE,7,true)
	var phrase: Array={
		"conclure":["Conclure sur un triomphe ?","Votre score devient définitif. Vous pourrez ensuite continuer sans échéance en conservant ce verdict.","Conclure"],
		"poursuivre":["Attendre la paix d’Utrecht ?","Vous renoncez à ce triomphe immédiat. Les buts pourront encore être perdus avant le 11 avril 1713.","Poursuivre"],
		"libre":["Continuer sans échéance ?","Votre verdict reste inscrit. La campagne reprend en pause et aucun nouveau terme ne sera fixé.","Continuer"]
	}[confirmer]
	mot(Vector2(516,358),phrase[0],30,IVOIRE,titre)
	paragraphe(517,411,561,phrase[1],18)
	bouton(Rect2(516,513,271,50),"non","Annuler   ·   Échap",false,17)
	bouton(Rect2(808,513,273,50),"oui",phrase[2],true,17)

func _draw():
	zones.clear()
	draw_rect(Rect2(0,0,1600,900),Color("03131bc2"))
	boite(Rect2(87,38,1424,825),ENCRE,CUIVRE,8,true)
	boite(Rect2(95,46,1408,809),Color.TRANSPARENT,TRAIT,5)
	if attente or etat.is_empty():
		mot(Vector2(800,455),"Lecture du registre des puissances…",28,IVOIRE,titre,true)
		return
	trophee(Vector2(168,103))
	mot(Vector2(236,91),etat.nom.to_upper()+"     /     "+Calendrier.date(etat.jour).to_upper(),15,OR,gras)
	mot(Vector2(234,133),"Buts de campagne",35,IVOIRE,titre)
	var indication := "PAIX D’UTRECHT    /    11 AVRIL 1713"
	var reste := "%d jours"%etat.jours
	if etat.jours==1:
		reste="1 jour"
	elif etat.jours>=etat.annee:
		var ans := floori(etat.jours/etat.annee)
		var jours := int(etat.jours)%int(etat.annee)
		reste="%d an%s"%[ans,"s" if ans>1 else ""]
		if jours:
			reste+=" et %d jour%s"%[jours,"s" if jours>1 else ""]
	if etat.fin:
		indication="FIN DE CAMPAGNE"
		reste=Calendrier.date(etat.cloture)
	elif etat.capitale>=0:
		indication="CAPITALE OCCUPÉE    /    "+etat.siege.to_upper()
		reste="%d jour%s pour la reprendre"%[etat.capitale,"s" if etat.capitale>1 else ""]
	elif etat.libre:
		indication="POURSUITE DE LA CAMPAGNE"
		reste="Sans échéance"
	mot(Vector2(1244,90),indication,15,ROSE if etat.capitale>=0 else OR,gras,true)
	mot(Vector2(1244,127),reste,23,IVOIRE,titre,true)
	var pages := ["Vos cinq buts","Classement","Verdict" if etat.fin else ("Décision" if etat.offre else "Échéances")]
	for i in 3:
		bouton(Rect2(132+291*i,166,281,48),"page/"+str(i),pages[i],page==i,17)
	match page:
		0: objectifs()
		1: classement()
		2: echeances()
	projection()
	draw_line(Vector2(133,755),Vector2(1465,755),TRAIT)
	commandes()
	if confirmer:
		confirmation()
