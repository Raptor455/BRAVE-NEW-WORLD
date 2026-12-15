extends RefCounted

# Les raccourcis de ce livre utilisent les mêmes entrées que la carte.
# Aucun exemple ne valide d'ordre ou de paiement.
var chapitre := 0
var touches := false
const TITRES := ["Les armées","Les marchés","La marine","Le calendrier","Les archives","Les impôts"]
const LECONS := [
	["La route de Rouen","Une colonne avance au rythme de ses unités les plus lentes.",
	"Une marche forcée gagne du temps au prix de la fatigue.",
	["Dans la revue, comparez les corps et leur allure.","À Paris, faites un clic droit sur Rouen.","Tab change le trajet et Q compare les allures."],
	"Entrée donne l’ordre. Échap écarte le tracé.","Passer les troupes en revue   ·   I"],
	["Le blé de Paris","Les moulins coûtent de l’or et augmentent les réserves.",
	"Comparez le stock prévu avec les dépenses du mois.",
	["Ouvrez les greniers et choisissez Paris.","Essayez Moulins pour voir le prochain bilan.","Examinez la proposition au Conseil."],
	"Signer engage le trésor. Échap annule l’essai.","Ouvrir les greniers   ·   X"],
	["L’escadre du Ponant","Le large peut raccourcir la traversée vers La Rochelle.",
	"Longer le rivage facilite le renouvellement de l’eau.",
	["Dans la marine, ouvrez les escales avec E.","Comparez les deux durées et la marge d’eau.","Cliquez sur un port pour voir la route."],
	"Le cap reste à confirmer avant le départ.","Consulter les escales   ·   N puis E"],
	["Au fil des jours","Une levée, un chantier et la solde peuvent se croiser.",
	"Décidez quels événements suspendront la campagne.",
	["Dans les dépêches, activez une pause.","Choisissez un jour à venir dans le calendrier.","Avancez jusqu’à la date ou à la première alerte."],
	"Une arrivée peut interrompre le temps plus tôt.","Régler les dépêches   ·   Y"],
	["Les chemins du retour","F5 conserve le point précédent comme copie de secours.",
	"F9 tente le secours si le dernier point est illisible.",
	["Créez une archive dans le menu Partie.","Feuilletez les copies et vérifiez la date.","Chargez la partie de votre choix."],
	"Un import préserve la campagne précédente.","Ouvrir le menu Partie   ·   F2"],
	["Le prix de l’impôt","Des impôts lourds augmentent les recettes immédiates.",
	"Une baisse de l’ordre peut ensuite réduire le rendement.",
	["Choisissez un taux pour simuler la clôture.","Triez par cible pour repérer les villes fragiles.","Comparez le solde à celui de l’édit en vigueur."],
	"Seule la signature applique le nouveau taux.","Ouvrir la Chambre des comptes   ·   F7"]
]

func disponible(j) -> bool:
	if not j.pont.pret or j.campagne.arret:
		return false
	match chapitre:
		0: return j.troupes.has(j.choix)
		1: return not j.partenaire
		2: return j.coop.is_empty() and not j.marine.escadres.is_empty()
		4: return j.coop.is_empty()
		5: return j.coop.is_empty() and not j.campagne.get("capitaine",false)
	return true

func agir(j,cle: String):
	if cle=="touches":
		touches=not touches
		return
	if cle.begins_with("chapitre/"):
		chapitre=clampi(cle.get_slice("/",1).to_int(),0,TITRES.size()-1)
		touches=false
		return
	if cle!="ouvrir" or not disponible(j):
		return
	j.aide=false
	j.glisse=false
	if chapitre in [0,1,5] and j.marine.active:
		j.action("marine")
	match chapitre:
		0: j.action("fiche")
		1: j.action("grain")
		2:
			if not j.marine.active:
				j.action("marine")
			if not j.marine.escales:
				j.action("etapes")
		3:
			j.action("journal")
			if j.registre.ouvert:
				j.registre.depeches.actif=true
				j.registre.depeches.page=0
		4: j.action("gestion")
		5: j.bureaux.ouvrir("comptes")

func frise(v):
	var j=v.jeu
	var g=v.gravure
	var r := Rect2(195,287,641,239)
	var ville: Dictionary=j.villes.get("paris",{})
	for n in j.villes.values():
		if n.get("capitale",false) and n.pays==j.campagne.pays:
			ville=n
			break
	if ville.is_empty() and not j.villes.is_empty():
		ville=j.villes.values()[0]
	if chapitre==5:
		v.boite(r,Color("0b2028"),v.TRAIT)
		for i in 2:
			var x:=210+i*304
			v.boite(Rect2(x,299,301,213),Color("ecd7a8"),Color("ad8156"),4,true)
			v.boite(Rect2(x+8,307,284,196),Color.TRANSPARENT,Color("b69566"),3)
			for k in 5:
				v.draw_line(Vector2(x+23,382+23*k),Vector2(x+276,382+23*k),Color("896e4644"))
		v.draw_texture_rect(v.blason(),Rect2(318,327,81,95),false)
		v.mot(Vector2(358,467),"Édit du royaume",23,Color("452e23"),v.titre,true)
		v.mot(Vector2(664,351),"Ordre visé",23,Color("452e23"),v.titre,true)
		for k in 3:
			v.mot(Vector2(544,393+k*34),["Allégés","Ordinaires","Lourds"][k],18,Color("432f21"),v.gras)
			v.mot(Vector2(738,393+k*34),["+8","0","−12"][k],19,Color("793728"),v.titre,true)
	elif chapitre==2:
		var rade=j.marine.voiles
		v.draw_texture_rect(rade.rade(g),r,false)
		for pose in [[663,442,126],[272,448,112],[380,465,172],[529,499,256]]:
			var p := Vector2(pose[0],pose[1])
			var t: int=pose[2]
			v.draw_texture_rect(rade.batiment(g,Color("254883"),t<170),Rect2(p-Vector2(.5,.75)*t,Vector2(t,t*.75)),false)
	else:
		j.revue.horizon(v)
		v.draw_texture_rect(j.revue.paysage,r,false)
		if chapitre==1 and not ville.is_empty():
			v.draw_texture_rect(g.ville(ville),Rect2(320,310,259,176),false)
			for maison in [[217,400,126],[652,380,148],[579,430,87]]:
				v.draw_texture_rect(g.hameau(maison[2]>130),Rect2(maison[0],maison[1],maison[2],maison[2]*.73),false)
		else:
			if not ville.is_empty():
				v.draw_texture_rect(g.ville(ville),Rect2(603,337,191,130),false)
			var u: Dictionary=j.troupes.get(j.choix,{})
			var rangs: Array=u.get("rangs",[])
			var drapeau=g.enseigne()
			var monture := {}
			for cle in rangs:
				var plan: Dictionary=j.armees.planches.get(cle,{})
				if not plan:
					continue
				if j.revue.famille(plan)==2:
					monture=plan
				elif plan.drapeau:
					drapeau=plan.drapeau
			var x := 255
			v.draw_line(Vector2(x,308),Vector2(x,489),Color("4f3223"),4.,true)
			v.draw_circle(Vector2(x,307),6,Color("866337"),true,-1,true)
			j.armees.pavillon(v,drapeau,Vector2(x,314),132.,0.)
			var n := 0
			for cle in rangs:
				var plan: Dictionary=j.armees.planches.get(cle,{})
				if not plan or j.revue.famille(plan)!=1:
					continue
				j.armees.silhouette(v,plan,0,n,Vector2(292+64*n,488+n%2*7),150.)
				n+=1
				if n==4:
					break
			if monture:
				j.armees.silhouette(v,monture,0,0,Vector2(594,506),187.)
			if chapitre==4:
				v.draw_texture_rect(g.ecu(),Rect2(698,372,103,118),false)
			elif chapitre==3:
				v.draw_texture_rect(g.boussole(),Rect2(688,358,124,124),false)
	v.boite(r.grow(1),Color.TRANSPARENT,v.CUIVRE,2)

func dessiner(v):
	var j=v.jeu
	var cours: Array=LECONS[chapitre]
	v.draw_rect(Rect2(0,0,1600,900),Color("041017b8"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.ecrin(Rect2(148,87,1304,726))
	v.draw_texture_rect(v.blason(),Rect2(185,107,70,80),false)
	v.mot(Vector2(275,136),str(j.campagne.get("nation","France")).to_upper()+"    /    "+j.campagne.date.to_upper(),14,v.OR,v.gras)
	v.mot(Vector2(274,176),"Livre de campagne",33,v.IVOIRE,v.titre)
	v.bouton(Rect2(1132,124,273,47),"livre:touches","Toutes les commandes   ·   Tab",false,16)
	v.filet(Vector2(195,202),1211)
	for i in TITRES.size():
		v.bouton(Rect2(195+i*203,219,195,44),"livre:chapitre/"+str(i),TITRES[i],i==chapitre,16)
	frise(v)
	v.mot(Vector2(195,577),cours[0],30,v.IVOIRE,v.titre)
	v.mot(Vector2(196,617),cours[1],18,v.PALE)
	v.mot(Vector2(196,648),cours[2],18,v.PALE)
	v.draw_line(Vector2(870,288),Vector2(870,666),v.TRAIT)
	v.mot(Vector2(906,319),"À ESSAYER EN CAMPAGNE",15,v.OR,v.gras)
	for i in 3:
		var p := Vector2(922,371+i*60)
		v.draw_circle(p,16,v.MER,true,-1,true)
		v.draw_arc(p,16,0,TAU,40,v.CUIVRE,1.4,true)
		v.mot(p+Vector2(0,6),str(i+1),17,v.OR,v.gras,true)
		v.mot(p+Vector2(35,6),cours[3][i],17,v.IVOIRE)
	v.mot(Vector2(906,556),cours[4],16,v.OR,v.gras)
	var possible := disponible(j)
	v.bouton(Rect2(905,596,495,58),"livre:ouvrir" if possible else "fond",cours[5] if possible else "Indisponible pour ce poste",possible,17)
	v.filet(Vector2(195,694),1211)
	v.mot(Vector2(196,756),"←   →     Feuilleter les chapitres",16,v.PALE)
	v.bouton(Rect2(1054,721,348,53),"aide","Retour à la carte   ·   Échap",false,17)
