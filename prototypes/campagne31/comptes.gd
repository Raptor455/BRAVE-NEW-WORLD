extends "res://etat_major.gd"

# F7 · Les comparaisons restent locales. Seul « Signer » change l’impôt.
const TAUX := ["bas","norm","haut"]
const LIBELLES := ["Allégés","Ordinaires","Lourds"]
const VERT := Color("86d9be")
const ROUGE := Color("ffad91")
var taux := ""
var tri := "revenu"
var rang := 0
var cite := ""
var sur_compte := ""

func or_signe(n: float) -> String:
	return ("+" if n>0 else "")+entier(roundi(n))

func ordonner(bilan: Dictionary) -> Array:
	var table: Array=bilan.regimes[taux].villes.duplicate()
	table.sort_custom(func(a,b):
		if a[tri]==b[tri] or tri=="nom":
			return a.nom.naturalnocasecmp_to(b.nom)<0
		return a[tri]>b[tri] if tri=="revenu" else a[tri]<b[tri])
	return table

func bouton_livre(r: Rect2,cle: String,label: String,actif:=false,taille:=16):
	boite(r,OR if actif else MER if sur_compte==cle else Color("143540"),CUIVRE if actif or sur_compte==cle else TRAIT,4)
	mot(r.get_center()+Vector2(0,taille*.36),label,taille,NUIT if actif else IVOIRE,gras,true)
	zone(r,cle)

func ecrire_tableau(bilan: Dictionary):
	var encours: Dictionary=bilan.regimes[taux]
	var reel: Dictionary=bilan.regimes[bilan.actif]
	var diff: int=roundi(encours.solde-reel.solde)
	boite(Rect2(258,76,1320,758),Color("0c222c"),CUIVRE,6)
	draw_texture_rect(blason(),Rect2(287,98,58,66),false)
	mot(Vector2(367,123),"Chambre des comptes",31,IVOIRE,titre)
	mot(Vector2(368,152),"PROCHAINE CLÔTURE     /     "+str(encours.villes.size())+" VILLES CONNUES",14,OR,gras)
	var i:=0
	for e in [["RECETTES",encours.recettes],["DÉPENSES",encours.depenses],["SOLDE",encours.solde],["ÉCART",diff]]:
		var x:=826+i*187
		draw_line(Vector2(x-19,99),Vector2(x-19,158),TRAIT)
		mot(Vector2(x,116),e[0],14,PALE,gras)
		var couleur:=IVOIRE if i<2 else VERT if e[1]>=0 else ROUGE
		mot(Vector2(x,151),(or_signe(e[1]) if i>1 else entier(roundi(e[1])))+" or",25,couleur,titre)
		i+=1
	draw_line(Vector2(283,178),Vector2(1550,178),TRAIT)
	mot(Vector2(288,211),"Impôts",22,IVOIRE,titre)
	mot(Vector2(288,238),"En vigueur · "+LIBELLES[TAUX.find(bilan.actif)],15,PALE,texte)
	for n in 3:
		var x:=492+213*n
		bouton_livre(Rect2(x,193,202,36),"t_"+TAUX[n],LIBELLES[n],TAUX[n]==taux)
		mot(Vector2(x+101,250),["Revenu −20 %   ·   Ordre +8","Taux de référence","Revenu +30 %   ·   Ordre −12"][n],14,PALE,texte,true)
	if bilan.actif!=taux:
		bouton_livre(Rect2(1195,194,335,41),"signer","Signer l’édit   ·   "+LIBELLES[TAUX.find(taux)],true)
		mot(Vector2(1362,256),"Aperçu sans effet avant signature",14,OR,texte,true)
	else:
		mot(Vector2(1341,215),"Édit en vigueur",21,VERT,titre,true)
		mot(Vector2(1341,241),"Essayez un autre taux pour comparer.",15,PALE,texte,true)
	var table:=ordonner(bilan)
	var debut:=rang*7
	boite(Rect2(282,276,787,441),Color("0b1c26"),TRAIT,4)
	for v in [["nom","Ville",299,270],["ordre","Ordre actuel",583,148],["cible","Cible",747,130],["revenu","Or / mois",897,151]]:
		bouton_livre(Rect2(v[2],290,v[3],32),"tri_"+v[0],v[1]+(("  ↓" if tri=="revenu" else "  ↑") if tri==v[0] else ""),false,15)
	var selection_ville: Dictionary={}
	for j in range(debut,mini(table.size(),debut+7)):
		var n: Dictionary=table[j]
		var y:=332+(j-debut)*46
		var rect:=Rect2(295,y,761,43)
		if n.id==cite or sur_compte=="c_"+n.id:
			draw_rect(rect,Color("21434b") if n.id==cite else MER)
			draw_rect(Rect2(295,y,3,43),OR)
		zone(rect,"c_"+n.id)
		draw_string(titre,Vector2(310,y+28),n.nom,HORIZONTAL_ALIGNMENT_LEFT,260,18,IVOIRE)
		draw_rect(Rect2(590,y+20,86,5),MER)
		draw_rect(Rect2(590,y+20,.86*n.ordre,5),VERT if n.ordre>=50 else OR if n.ordre>=30 else ROUGE)
		mot(Vector2(709,y+28),entier(n.ordre),17,IVOIRE,gras,true)
		mot(Vector2(814,y+28),entier(n.cible),17,VERT if n.cible>=n.ordre else ROUGE,gras,true)
		mot(Vector2(971,y+28),entier(n.revenu),17,OR,gras,true)
		draw_line(Vector2(307,y+44),Vector2(1046,y+44),TRAIT)
	if rang>0:
		bouton_livre(Rect2(302,666,137,36),"preceder","‹  Précédent",false,14)
	if debut+7<table.size():
		bouton_livre(Rect2(911,666,137,36),"suivre_page","Suivant  ›",false,14)
	mot(Vector2(672,689),"Feuillet %d sur %d"%[rang+1,maxi(1,ceili(table.size()/7.))],16,PALE,cartouche,true)
	for n in table:
		if n.id==cite:
			selection_ville=n
			break
	if not selection_ville.is_empty():
		notice(selection_ville)
	var enc: Dictionary=bilan.get("commerce",{})
	draw_line(Vector2(282,738),Vector2(1541,738),TRAIT)
	mot(Vector2(292,772),"Encaissements commerciaux",21,IVOIRE,titre)
	var mois:=int(enc.get("mois",0))
	mot(Vector2(292,801),("Sur %d mois · montants bruts"%mois) if mois else "En attente du premier règlement",15,PALE,texte)
	for v in [["Outre-mer","ventes"],["Droits de marché","droits"],["Ateliers","redevances"],["Total brut","total"]]:
		var x:=669+(i-4)*226
		mot(Vector2(x,769),v[0],16,PALE,gras)
		mot(Vector2(x,803),("%.1f"%float(enc.get(v[1],0))).replace(".",",").trim_suffix(",0")+" or" if mois else "—",22,OR,titre)
		i+=1

func notice(n: Dictionary):
	boite(Rect2(1090,276,461,441),Color("122f38"),TRAIT,4)
	if jeu.villes.has(n.id):
		draw_texture_rect(gravure.ville(jeu.villes[n.id]),Rect2(1407,290,125,88),false)
	mot(Vector2(1115,310),"FICHE DE LA VILLE",14,OR,gras)
	draw_string(titre,Vector2(1114,351),n.nom,HORIZONTAL_ALIGNMENT_LEFT,285,27,IVOIRE)
	draw_string(texte,Vector2(1114,380),n.region+("   ·   Port" if n.port else ""),HORIZONTAL_ALIGNMENT_LEFT,283,16,PALE)
	draw_line(Vector2(1115,400),Vector2(1523,400),TRAIT)
	mot(Vector2(1115,433),"Ordre public     %d   →   %d"%[n.ordre,n.cible],20,IVOIRE,titre)
	mot(Vector2(1115,460),"Risque de révolte sous 12." if minf(n.ordre,n.cible)<30 else "La cible se rejoint progressivement.",16,PALE,texte)
	mot(Vector2(1115,502),"ÉQUIPEMENTS",14,OR,gras)
	var y:=531
	for k in mini(3,n.equipement.size()):
		draw_string(texte,Vector2(1115,y),n.equipement[k],HORIZONTAL_ALIGNMENT_LEFT,390,16,IVOIRE)
		y+=23
	if n.equipement.is_empty():
		mot(Vector2(1115,531),"Aucun bâtiment recensé",16,PALE,texte)
	if n.equipement.size()>3:
		mot(Vector2(1461,577),"+ %d"%(n.equipement.size()-3),16,OR,gras)
	draw_string(texte,Vector2(1115,628),n.travaux if n.travaux else "Aucun chantier en cours",HORIZONTAL_ALIGNMENT_LEFT,408,16,VERT)
	bouton_livre(Rect2(1115,652,178,43),"localiser","Voir sur la carte")
	bouton_livre(Rect2(1305,652,220,43),"administrer","Ville et dépôt  ›")
