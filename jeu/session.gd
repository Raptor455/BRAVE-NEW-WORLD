extends RefCounted

# Menu de campagne. Les copies appartiennent à cette édition uniquement.
var ouverte := false
var attente := ""
var message := ""
var copie := {}
var confirmer := ""
var rayon := {}
const Depart := preload("res://depart.gd")

# Schéma 1 conservé pour V100. Le sceau couvre également la caméra, le
# journal et les dépêches. La lecture ne réécrit jamais la sauvegarde.
var principal := ""
var secours := ""
var secours_utilise := false

func empreinte(point: Dictionary) -> String:
	var metadonnees := point.duplicate()
	metadonnees.erase("partie")
	metadonnees.erase("sceau")
	return (point.partie.sha256_text()+"|"+JSON.stringify(metadonnees,"",true,true)).sha256_text()

func lire_point(chemin: String) -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {}
	var f := FileAccess.open(chemin,FileAccess.READ)
	if not f or f.get_length()>32*1024*1024:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text())!=OK or not json.data is Dictionary:
		return {}
	var p: Dictionary=json.data
	if p.get("schema")!=1 or not p.get("partie") is String or not p.get("centre") is Array or p.centre.size()!=2:
		return {}
	if not p.get("journal") is Array or not p.get("depeches",[]) is Array:
		return {}
	for n in [p.centre[0],p.centre[1],p.get("choix"),p.get("zoom")]:
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n):
			return {}
	if p.zoom<.38 or p.zoom>64 or (p.has("sceau") or p.has("revision")) and (p.get("revision")!=104 or p.get("sceau")!=empreinte(p)):
		return {}
	if json.parse(p.partie)!=OK or not json.data is Dictionary:
		return {}
	var s: Dictionary=json.data
	if s.get("bnw")!=1607 or not s.get("monde") or not s.get("hum") is Array or s.hum.size()!=1 or not Depart.NOMS.has(s.hum[0]):
		return {}
	if not s.get("gold") is Dictionary or not s.gold.has(s.hum[0]) or not s.get("armies") is Array or not s.get("fleets") is Array:
		return {}
	if typeof(s.get("day")) not in [TYPE_INT,TYPE_FLOAT] or s.day<0 or s.day>=100000:
		return {}
	return {"point":p,"resume":identite({"pays":s.hum[0],"quebec":s.get("temoin") is Dictionary})+"   ·   "+preload("res://calendrier.gd").date(s.day)}

func publier(chemin: String, contenu: String) -> bool:
	var provisoire := chemin+".tmp"
	var f := FileAccess.open(provisoire,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(contenu)
	f.flush()
	var complet := f.get_error()==OK
	f.close()
	if not complet or FileAccess.get_sha256(provisoire)!=contenu.sha256_text():
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(provisoire),ProjectSettings.globalize_path(chemin))==OK

func enregistrer(j,partie: String) -> bool:
	var p := {"schema":1,"revision":104,"partie":partie,"centre":[j.terrain.centre.x,j.terrain.centre.y],
		"zoom":j.terrain.zoom,"choix":j.choix,"journal":j.journal,"depeches":j.registre.depeches.billets}
	# Normaliser les nombres comme à la relecture JSON de Godot.
	var normalise: Dictionary=JSON.parse_string(JSON.stringify(p,"",true,true))
	p.sceau=empreinte(normalise)
	var contenu := JSON.stringify(p,"",true,true)
	var avant := lire_point(j.POINT)
	var copie_secours: String=j.POINT+".bak"
	# Ne jamais remplacer la seule copie valide par un principal corrompu.
	if not avant.is_empty() and not secours_utilise:
		if not publier(copie_secours,JSON.stringify(avant.point,"",true,true)):
			return false
	elif lire_point(copie_secours).is_empty() and not publier(copie_secours,contenu):
		return false
	if not publier(j.POINT,contenu):
		return false
	secours_utilise=false
	return true

func charger(j,recuperer:=false):
	j.vitesse=0
	var entree_point := {} if recuperer else lire_point(j.POINT)
	var utiliser := entree_point.is_empty()
	if utiliser:
		entree_point=lire_point(j.POINT+".bak")
	if entree_point.is_empty():
		j.annoncer("Aucun point de reprise valide   ·   Consultez les archives avec F2",6)
		return
	var p: Dictionary=entree_point.point
	var somme: String=p.partie.sha256_text()
	p.erase("partie")
	j.pont.ajouter({"type":"charger_secours" if utiliser else "charger","empreinte":somme,"etape":p})


func identite(a: Dictionary) -> String:
	if a.get("quebec",false):
		return "Québec"
	return Depart.NOMS.get(a.get("pays","fra"),"Campagne")

func ouvrir(j):
	principal=lire_point(j.POINT).get("resume","")
	secours=lire_point(j.POINT+".bak").get("resume","")
	j.vitesse=0
	j.glisse=false
	j.cartes.effacer()
	j.annuler()
	j.survol=""
	ouverte=true
	rayon={}
	confirmer=""
	message=""
	copie={}

func fermer():
	ouverte=false
	rayon={}
	confirmer=""
	copie={}

func recevoir(j,cmd: Dictionary,r: Dictionary) -> bool:
	if cmd.type=="sauver" and r.has("partie"):
		if enregistrer(j,r.partie):
			j.annoncer("Point de reprise enregistré   ·   "+j.campagne.date)
		else:
			j.annoncer("Enregistrement impossible. Vérifiez l’espace disponible et la copie de secours avec F2.",7)
		return true
	if cmd.type=="charger_secours":
		cmd.type="charger"
		if not r.has("refus"):
			secours_utilise=true
			j.annoncer("Copie de secours récupérée   ·   "+r.date+"   ·   F5 pour la conserver",7)
	elif cmd.type=="charger" and not r.has("refus"):
		secours_utilise=false
	if not cmd.type in ["inspecter","importer","exporter","bibliotheque"]:
		return false
	attente=""
	if r.has("refus"):
		copie={}
		message=r.refus
		return true
	if cmd.type=="bibliotheque":
		rayon=r.rayon
		return true
	if cmd.type=="exporter":
		rayon={}
		message="Copie créée dans Archives/"+r.archive.fichier
		return true
	if cmd.type=="inspecter":
		copie=r.archive
		message=""
		return true
	fermer()
	j.annoncer(identite(r)+"   ·   "+r.date+"   ·   Partie précédente conservée dans Archives",8)
	return false

func action(j,cle: String):
	if not attente.is_empty():
		return
	if cle=="retour":
		fermer()
		return
	if cle=="non":
		message=""
		confirmer=""
		copie={}
		return
	if not confirmer.is_empty():
		if cle=="oui":
			var commande := confirmer
			fermer()
			if commande=="secours":
				charger(j,true)
			else:
				j.action(commande)
		return
	if not j.pont.pret or not j.pont.libre():
		message="La campagne finit de se préparer."
		return
	message=""
	if cle.begins_with("choix/") and rayon and j.coop.is_empty():
		var i := cle.get_slice("/",1).to_int()
		if i>=0 and i<rayon.volumes.size() and rayon.volumes[i].has("empreinte"):
			copie={}
			attente="inspecter"
			j.pont.ajouter({"type":"inspecter","rang":i,"empreinte":rayon.volumes[i].empreinte})
		return
	match cle:
		"menu":
			rayon={}
			copie={}
		"bibliotheque","precedente","suivante":
			if j.coop.is_empty():
				copie={}
				var num := 0 if cle=="bibliotheque" else int(rayon.get("page",0))+(1 if cle=="suivante" else -1)
				attente="bibliotheque"
				j.pont.ajouter({"type":attente,"page":num})
		"inspecter","exporter":
			copie={}
			attente=cle
			j.pont.ajouter({"type":cle})
		"importer":
			if copie.has("empreinte"):
				attente=cle
				j.pont.ajouter({"type":cle,"empreinte":copie.empreinte})
		"reprise","charger","secours":
			if cle=="charger" and principal.is_empty() and not secours.is_empty():
				confirmer="secours"
				return
			confirmer=cle
		"sauver":
			fermer()
			j.action(cle)
		"aide":
			fermer()
			j.action(cle)

func entree(j,e):
	if e is InputEventMouseMotion:
		j.survol=j.vue.cible(e.position)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and not e.double_click:
		var cle: String=j.vue.cible(e.position)
		if cle.begins_with("session:"):
			action(j,cle.trim_prefix("session:"))
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F2,KEY_ESCAPE]:
		action(j,"retour")

func frontispice(v):
	var j=v.jeu
	j.revue.horizon(v)
	v.draw_texture_rect(j.revue.paysage,Rect2(284,214,380,146),false)
	var capitale: String = "quebec" if j.campagne.get("quebec",false) else Depart.CAPITALES.get(j.campagne.get("pays","fra"),"")
	var lieu: Dictionary = j.villes.get(capitale,{})
	if not lieu.is_empty():
		v.draw_texture_rect(v.gravure.ville(lieu),Rect2(491,222,163,111),false)
	var u: Dictionary=j.troupes.get(j.choix,{})
	var clefs: Array=u.get("rangs",[])
	var drapeau=v.gravure.enseigne() if j.campagne.get("pays","fra")=="fra" else null
	if not clefs.is_empty():
		var plan: Dictionary=j.armees.planches.get(clefs[0],{})
		if plan:
			if plan.drapeau:
				drapeau=plan.drapeau
			for k in 2:
				j.armees.silhouette(v,plan,0,2*k,Vector2(409+k*87,341+k*6),118.)
	v.draw_line(Vector2(313,225),Vector2(313,345),Color("533325"),3.,true)
	v.draw_circle(Vector2(313,225),4,Color("855e38"),true,-1,true)
	if drapeau:
		j.armees.pavillon(v,drapeau,Vector2(313,229),84.,0)
	else:
		v.draw_texture_rect(Depart.blason(v.gravure,j.campagne.get("pays","fra")),Rect2(312,225,55,62),false)
	v.boite(Rect2(283,213,382,148),Color.TRANSPARENT,v.CUIVRE,2)

func menu(v):
	var j=v.jeu
	var simple: bool=j.coop.is_empty()
	v.mot(Vector2(731,174),"Archives de campagne" if simple else "Coopération locale",27,v.IVOIRE,v.titre)
	if not simple:
		for k in 5:
			var ligne: String=["Chaque poste choisit ses propres marches.","L’hôte fait avancer le temps pour les deux.","Préparez vos ordres pendant la pause.","Quitter un poste suspend la session.","Le point de l’hôte reste jouable en solo."][k]
			v.mot(Vector2(732,258+k*46),ligne,17,v.PALE)
		return
	if not copie.is_empty():
		confirmation(v)
		return
	v.mot(Vector2(732,207),"Chaque export conserve une nouvelle version de la campagne.",16,v.PALE)
	v.bouton(Rect2(732,242,562,54),"session:exporter","Créer une archive datée",true,17)
	v.bouton(Rect2(732,308,562,54),"session:bibliotheque","Feuilleter mes archives",false,17)
	v.draw_line(Vector2(732,398),Vector2(1294,398),v.TRAIT)
	v.mot(Vector2(732,444),"Importer depuis une autre édition",22,v.IVOIRE,v.titre)
	v.mot(Vector2(732,484),"Placez la copie d’une campagne en solo, hors bataille,",16,v.PALE)
	v.mot(Vector2(732,513),"dans Archives/Importer.json, puis lancez la vérification.",16,v.PALE)
	v.bouton(Rect2(732,550,562,48),"session:inspecter","Vérifier la copie à importer",false,16)

func confirmation(v):
	v.mot(Vector2(732,214),copie.fichier,15,v.PALE,v.gras)
	v.boite(Rect2(732,242,562,128),v.NUIT,v.CUIVRE,4)
	v.mot(Vector2(753,289),identite(copie)+"    ·    "+copie.date,23,v.IVOIRE,v.titre)
	v.mot(Vector2(753,338),"%s hommes    ·    %d navires    ·    %d or"%[v.entier(copie.hommes),copie.navires,copie.or],17,v.PALE)
	v.mot(Vector2(732,412),"Copie vérifiée en session isolée.",17,Color("9ce3bf"),v.gras)
	v.mot(Vector2(732,455),"Votre partie actuelle sera conservée automatiquement.",16,v.IVOIRE)
	v.mot(Vector2(732,481),"Vous la retrouverez sous « Avant import » dans vos archives.",16,v.PALE)
	v.bouton(Rect2(732,530,362,56),"session:importer","Charger cette copie",true,17)
	v.bouton(Rect2(1106,530,188,56),"session:non","Annuler",false,16)

func bibliotheque(v):
	var nb := int(rayon.total)
	v.mot(Vector2(731,171),"Mes archives",27,v.IVOIRE,v.titre)
	v.bouton(Rect2(1095,139,199,43),"session:menu","Retour au menu",false,15)
	v.mot(Vector2(732,207),"Les plus récentes d’abord    ·    %d "%nb+("copie" if nb==1 else "copies"),15,v.PALE)
	for i in rayon.volumes.size():
		var a: Dictionary=rayon.volumes[i]
		var ligne := Rect2(731,226+88*i,564,79)
		v.boite(ligne,Color("142f39"),v.TRAIT,5)
		var p := ligne.position+Vector2(16,29)
		if a.get("invalide",false):
			v.mot(p,"Copie illisible",16,Color("ff9e78"),v.gras)
			v.mot(p+Vector2(0,29),a.fichier,14,v.PALE)
			continue
		var nature: String = "Avant import" if a.secours else a.heure
		v.mot(p,preload("res://calendrier.gd").date(a.jour),19,v.IVOIRE,v.titre)
		v.mot(p+Vector2(185,0),identite(a)+"   ·   "+nature,14,v.OR,v.gras)
		v.mot(p+Vector2(0,30),"%s hommes   ·   %d navires   ·   %s or"%[v.entier(a.hommes),a.navires,v.entier(a.or)],15,v.PALE)
		v.bouton(Rect2(ligne.position+Vector2(425,16),Vector2(124,47)),"session:choix/"+str(i),"Vérifier",false,16)
	if nb==0:
		v.mot(Vector2(1012,371),"Aucune archive dans cette édition",21,v.IVOIRE,v.titre,true)
		v.bouton(Rect2(813,417,394,48),"session:exporter","Créer la première archive",true,16)
	if nb>4:
		v.mot(Vector2(1012,614),"Page %d / %d"%[rayon.page+1,ceili(nb/4.)],15,v.PALE,v.gras,true)
		if rayon.page>0:
			v.bouton(Rect2(731,585,172,43),"session:precedente","‹   Précédente",false,15)
		if (rayon.page+1)*4<nb:
			v.bouton(Rect2(1123,585,172,43),"session:suivante","Suivante   ›",false,15)

func dessiner(v):
	if not ouverte:
		return
	var j=v.jeu
	var simple: bool=j.coop.is_empty()
	v.draw_rect(Rect2(0,0,1600,900),Color("041017b6"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.ecrin(Rect2(244,97,1112,706))
	v.draw_texture_rect(Depart.blason(v.gravure,j.campagne.get("pays","fra")),Rect2(277,122,67,76),false)
	v.mot(Vector2(361,151),"B R A V E   N E W   W O R L D",14,v.OR,v.gras)
	v.mot(Vector2(361,185),identite(j.campagne)+"   ·   "+j.campagne.get("difficulte","normal").capitalize(),23,v.IVOIRE,v.titre)
	frontispice(v)
	v.mot(Vector2(474,396),j.campagne.date+"    ·    "+v.entier(j.campagne.or)+" or",20,v.IVOIRE,v.titre,true)
	v.draw_line(Vector2(284,419),Vector2(664,419),v.TRAIT)
	v.draw_line(Vector2(699,138),Vector2(699,631),v.TRAIT)
	v.mot(Vector2(285,455),"POINT DE REPRISE RAPIDE",14,v.OR,v.gras)
	if j.partenaire:
		v.mot(Vector2(285,510),"L’hôte peut conserver la partie.",16,v.PALE)
	else:
		v.bouton(Rect2(284,475,380,37),"session:sauver","Enregistrer   ·   F5",false,16)
	if simple:
		v.bouton(Rect2(284,517,380,37),"session:charger" if principal else "fond","F9   ·   "+principal if principal else "Point illisible" if FileAccess.file_exists(j.POINT) else "Aucun point enregistré",false,15)
		if secours:
			v.bouton(Rect2(284,559,380,37),"session:secours","Secours   ·   "+secours,principal.is_empty(),15)
		v.bouton(Rect2(284,601,380,37),"session:reprise","Revenir au départ de la session",false,15)
	if rayon and not copie:
		bibliotheque(v)
	else:
		menu(v)
	v.draw_line(Vector2(284,646),Vector2(1316,646),v.TRAIT)
	if not confirmer.is_empty():
		v.mot(Vector2(800,684),"Remplacer la partie en cours ? Toute progression non enregistrée sera perdue.",17,v.OR,v.gras,true)
		v.bouton(Rect2(463,711,313,54),"session:non","Annuler",true,17)
		v.bouton(Rect2(794,711,340,54),"session:oui","Recommencer" if confirmer=="reprise" else "Récupérer le secours" if confirmer=="secours" else "Charger la sauvegarde",false,17)
	elif not attente.is_empty():
		v.mot(Vector2(800,704),"Vérification dans une session distincte…" if attente=="inspecter" else "Traitement des archives…",21,v.OR,v.titre,true)
		v.mot(Vector2(800,743),"La campagne reste en pause.",16,v.PALE,v.texte,true)
	else:
		var infos := "F5 conserve aussi le point précédent. Les archives datées restent dans le dossier de cette édition." if simple else "L’hôte peut reprendre la campagne en solo."
		if simple and principal.is_empty() and not secours.is_empty():
			infos="Point principal indisponible. F9 récupère la copie de secours après confirmation."
		v.mot(Vector2(800,684),j.armees.court(v,message if message else infos,1010,16,v.texte),16,v.OR,v.texte,true)
		v.bouton(Rect2(463,711,313,54),"session:aide","Livre de campagne   ·   F1",false,17)
		v.bouton(Rect2(794,711,340,54),"session:retour","Retour à la carte   ·   Échap",true,17)
