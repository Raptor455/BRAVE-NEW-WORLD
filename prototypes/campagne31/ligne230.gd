extends RefCounted

const OR:=Color("edc27c")
const VERT:=Color("88decc")
const ALERTE:=Color("ff9b78")
const NUIT:=Color("102633")
var ouvert:=false
var confirmer:=false

func fermer():
	ouvert=false
	confirmer=false

func jauge(v,y: int,nom: String,valeur: float):
	var couleur:=VERT if valeur>=90 else (OR if valeur>=75 else ALERTE)
	v.mot(Vector2(41,y),nom,15,v.IVOIRE,v.texte)
	v.draw_rect(Rect2(143,y-10,179,8),Color("3f5154"))
	v.draw_rect(Rect2(143,y-10,179*clampf(valeur*.01,0,1),8),couleur)
	v.mot(Vector2(351,y),"%d"%valeur,16,couleur,v.gras,true)

func tracer(v,a,n,d):
	if not ouvert:
		return
	var t=v.jeu.terrain
	var ids: Array=d.get("rempart",[])
	if n.pays!="fra" and not ids.is_empty():
		ids=[n.id]+ids
	for i in range(1,ids.size()):
		var p: Vector2=t.ecran(a.site(ids[i-1]).p)
		var q: Vector2=t.ecran(a.site(ids[i]).p)
		v.draw_line(p,q,NUIT,8,true)
		v.draw_line(p,q,OR,4,true)
		v.draw_dashed_line(p,q,NUIT,1.8,5)
	var niveau:=int(d.get("influence",0)) if n.pays=="fra" else int(d.get("influenceLocale",0))
	if niveau!=0:
		var couleur:=VERT if niveau>0 else ALERTE
		var origine: Vector2=t.ecran(n.p)
		v.draw_arc(origine,32,0,TAU,44,NUIT,5,true)
		v.draw_arc(origine,32,0,TAU,44,couleur,2,true)

func panneau(v,a,n,d,p):
	var j=v.jeu
	var ages:=int(p.get("joursFront",0))
	var accalmie:=int(p.get("accalmie",0))
	var titre: String="Front actif    ·    %d j"%ages if ages else "Vie provinciale"
	if accalmie>0:
		titre="Accalmie    ·    %d j"%accalmie
	v.mot(Vector2(41,202),titre.to_upper(),13,ALERTE if ages>0 and not accalmie else OR,v.gras)
	v.mot(Vector2(40,235),j.armees.court(v,n.province,339,24,v.titre),24,v.IVOIRE,v.titre)
	var etat: String="%s    ·    %d %%    ·    %d or perdus / mois"%[p.phase,p.part,p.perte]
	v.mot(Vector2(41,258),etat,14,v.PALE,v.texte)
	v.filet(Vector2(40,271),341)
	jauge(v,297,"Stabilité",p.stabilite)
	jauge(v,323,"Population",p.population)
	v.mot(Vector2(41,347),"Indices sur 100    ·    %d lieux isolés"%p.isoles,13,v.PALE,v.texte)
	v.filet(Vector2(40,359),341)
	v.mot(Vector2(41,383),j.armees.court(v,n.nom,334,18,v.gras),18,OR,v.gras)
	var lien: Array=d.get("rempart",[])
	var voisin: String=a.site(lien.back()).nom if lien.size()>1 else ""
	var bonus:=int(d.get("appuiBonus",0))
	var presence: String=""
	if n.pays=="fra":
		bonus=int(d.appui)
		presence="Influence locale   %+d"%int(d.influence)
	else:
		voisin=d.get("appui","")
		presence="Influence   "+str(d.get("influence","")).to_upper() if d.get("influence","")!="" else "Sans influence locale"
	var texte: String="Fort lié    ·    "+voisin if voisin!="" else ("Aucun fort en appui" if d.fort else "Relais de la province")
	v.mot(Vector2(41,406),j.armees.court(v,texte,336,15,v.gras),15,VERT if voisin!="" else v.PALE,v.gras)
	v.mot(Vector2(41,429),presence+"    ·    Appui +%d hommes"%bonus,14,v.IVOIRE,v.texte)
	if p.get("aidePossible",false):
		if confirmer:
			v.mot(Vector2(41,455),"+12 stabilité   ·   +4 population   ·   30 jours",14,OR,v.gras)
			v.bouton(Rect2(40,466,102,38),"p180:annuleraide","Annuler",false,14)
			v.bouton(Rect2(150,466,232,38),"p180:verser","Verser 15 or",true,15)
		else:
			v.bouton(Rect2(40,457,342,45),"p180:secours","Aide à la province    ·    15 or",true,15)
	else:
		confirmer=false
		var aide: String="Secours actifs    ·    %d j restants"%p.secours if p.secours>0 else "Aucune aide à verser"
		v.mot(Vector2(41,482),aide,15,VERT if p.secours>0 else v.PALE,v.gras)
	v.bouton(Rect2(40,519,342,39),"p180:vie","‹    Retour au lieu",false,15)
