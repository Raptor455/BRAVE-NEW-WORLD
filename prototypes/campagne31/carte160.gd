extends "res://etat_major.gd"

var pilote:=preload("res://pilote180.gd").new()

func expeditions():
	pilote.symboles(self)
	super()

func navigation():
	super()
	pilote.panneau(self)

func _draw():
	if jeu:
		pilote.fond(self)
	# Superposer les flux au terrain, sous les villes, les ordres et le calendrier.
	if jeu and compact() and jeu.couronnes.carte_locale:
		jeu.couronnes.lateral.reseau(self,jeu.couronnes.dossier)
	super()

func compact() -> bool:
	return jeu.couronnes.visible and not jeu.couronnes.lateral.grand

func solo() -> bool:
	return jeu.coop.is_empty() and not jeu.marine.active and not jeu.campagne.get("capitaine",false)

func ecrin(r: Rect2):
	if compact() and r.position.x==22 and r.position.y==99:
		return
	super(r)

func outil(r: Rect2,cle: String,nom: String,actif:=false,taille:=14):
	if compact() and cle in ["depart","buts","bureaux"]:
		return
	super(r,cle,nom,actif,taille)

func bouton(r: Rect2,cle: String,label: String,actif:=false,taille:=15):
	if compact() and cle=="couronnes":
		return
	if solo() and cle=="atelier" and r.position.x==228:
		super(Rect2(207,r.position.y,94,30),"major160","État-major",false,14)
		super(Rect2(305,r.position.y,81,30),"recruter160","Recruter",actif,taille)
		return
	super(r,cle,label,actif,taille)

func entete():
	super()
	if not solo():
		return
	zone(Rect2(202,34,125,31),"tresor160")
	if jeu.temps<jeu.fin_avis and not jeu.avis.is_empty():
		avis=Rect2()
		var r:=Rect2(1131,233,442,66)
		boite(r,Color("102733fa"),CUIVRE,6,true)
		draw_rect(Rect2(r.position,Vector2(4,66)),OR)
		var ligne: String=jeu.armees.court(self,jeu.avis,410,15)
		if ligne!=jeu.avis:
			var i:=maxi(1,ligne.length()-1)
			var espace: int=jeu.avis.rfind(" ",i)
			if espace>0:
				i=espace
			mot(Vector2(1146,259),jeu.avis.left(i),15,IVOIRE)
			mot(Vector2(1146,282),jeu.armees.court(self,jeu.avis.substr(i).strip_edges(),410,15),15,PALE)
		else:
			mot(Vector2(1146,272),ligne,15,IVOIRE)

	var dep=jeu.registre.depeches
	if jeu.registre.ouvert or jeu.marine.active or jeu.aide or jeu.courbes:
		return
	var y:=310 if jeu.temps<jeu.fin_avis else 222
	for note in dep.billets.slice(0,3):
		if jeu.campagne.jour-note.jour>2:
			break
		var r:=Rect2(1235,y,338,52)
		boite(r,MER if jeu.survol=="depeches160" else Color("0b202deb"),TRAIT,4,true)
		zone(r,"depeches160")
		mot(r.position+Vector2(13,19),str(dep.RUBRIQUES[int(note.type)]).to_upper()+"    ·    Y",12,OR,gras)
		mot(r.position+Vector2(13,40),jeu.armees.court(self,note.texte,310,14),14,IVOIRE)
		y+=56

var trajet160:=false

func figurine(u: Dictionary,x: float,y: float,largeur: float):
	if trajet160:
		# Le rendu d'une figurine réinitialise la transformation du canevas.
		draw_texture_rect(jeu.depart.blason(gravure,jeu.campagne.pays),Rect2(x-20,y-48,40,46),false)
	else:
		super(u,x,y,largeur)

func proposition(unite: Dictionary):
	var copie: Dictionary=jeu.projet
	var local: String=copie.get("localite","")
	if not pilote.site(local).is_empty():
		# Cette copie ne sert qu’au dessin. L’ordre reste un point libre.
		jeu.projet=copie.duplicate()
		jeu.projet.vers=local
		jeu.projet.nom=pilote.site(local).nom
	afficher_proposition(unite)
	jeu.projet=copie

func afficher_proposition(unite: Dictionary):
	if not compact():
		super.proposition(unite)
		return
	# Conserver les boutons du trajet à droite du volet, y compris leurs zones de clic.
	var indice:=zones.size()
	var facteur:=.91
	var origine:=Vector2(477,879)-Vector2(413,880)*facteur
	draw_set_transform(origine,0,Vector2.ONE*facteur)
	trajet160=true
	super.proposition(unite)
	trajet160=false
	draw_set_transform(Vector2.ZERO)
	for i in range(indice,zones.size()):
		var r: Rect2=zones[i][0]
		zones[i][0]=Rect2(origine+r.position*facteur,r.size*facteur)
