extends RefCounted

# Menu de campagne. Les copies appartiennent à cette édition uniquement.
var ouverte := false
var attente := ""
var message := ""
var copie := {}
var confirmer := ""

func ouvrir(j):
	j.vitesse=0
	j.glisse=false
	j.cartes.effacer()
	j.annuler()
	j.survol=""
	ouverte=true
	confirmer=""
	message=""
	copie={}

func fermer():
	ouverte=false
	confirmer=""
	copie={}

func recevoir(j,cmd: Dictionary,r: Dictionary) -> bool:
	if not cmd.type in ["inspecter","importer","exporter"]:
		return false
	attente=""
	if r.has("refus"):
		copie={}
		message=r.refus
		return true
	if cmd.type=="exporter":
		message="Copie créée dans Archives/"+r.archive.fichier
		return true
	if cmd.type=="inspecter":
		copie=r.archive
		message=""
		return true
	fermer()
	j.annoncer("Campagne du "+r.date+" chargée   ·   Partie précédente conservée dans Archives",8)
	return false

func action(j,cle: String):
	if not attente.is_empty():
		return
	if cle=="retour":
		fermer()
		return
	if cle=="non":
		confirmer=""
		copie={}
		return
	if not confirmer.is_empty():
		if cle=="oui":
			var commande := confirmer
			fermer()
			j.action(commande)
		return
	if not j.pont.pret or not j.pont.libre():
		message="La campagne finit de se préparer."
		return
	match cle:
		"inspecter","exporter":
			copie={}
			attente=cle
			j.pont.ajouter({"type":cle})
		"importer":
			if copie.has("empreinte"):
				attente=cle
				j.pont.ajouter({"type":cle,"empreinte":copie.empreinte})
		"reprise","charger":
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
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var cle: String=j.vue.cible(e.position)
		if cle.begins_with("session:"):
			action(j,cle.trim_prefix("session:"))
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F2,KEY_ESCAPE]:
		action(j,"retour")

func dessiner(v):
	if not ouverte:
		return
	var j=v.jeu
	var simple: bool=j.coop.is_empty()
	v.draw_rect(Rect2(0,0,1600,900),Color("041017ac"))
	v.zone(Rect2(0,0,1600,900),"fond")
	v.boite(Rect2(363,122,874,652),v.NUIT,v.OR,11,true)
	v.mot(Vector2(800,170),"B R A V E   N E W   W O R L D",15,v.OR,v.titre,true)
	v.mot(Vector2(800,211),"Campagne de France",31,v.IVOIRE,v.titre,true)
	v.mot(Vector2(800,241),j.campagne.date+"    ·    "+v.entier(j.campagne.or)+" or    ·    "+("Solo" if simple else "Coopération locale"),17,v.PALE,v.texte,true)
	v.draw_line(Vector2(402,267),Vector2(1198,267),v.TRAIT)
	v.mot(Vector2(405,304),"POINT DE REPRISE",15,v.OR,v.gras)
	if j.partenaire:
		v.mot(Vector2(405,357),"L’hôte peut conserver la partie.",16,v.PALE)
	else:
		v.bouton(Rect2(404,322,328,47),"session:sauver","Enregistrer   ·   F5",true,17)
	if simple:
		var present := FileAccess.file_exists(j.POINT)
		v.bouton(Rect2(404,380,328,47),"session:charger" if present else "fond","Charger   ·   F9" if present else "Aucun point enregistré",false,16)
		v.bouton(Rect2(404,438,328,47),"session:reprise","Recommencer le 1er mars",false,16)
		v.mot(Vector2(404,526),"F5 remplace le point de cette édition.",15,v.PALE)
		v.mot(Vector2(404,551),"Un export crée une copie supplémentaire.",15,v.PALE)
		v.mot(Vector2(785,304),"COPIES DE CAMPAGNE",15,v.OR,v.gras)
		if copie.is_empty():
			v.bouton(Rect2(785,322,409,47),"session:exporter","Exporter la campagne en JSON",false,16)
			v.bouton(Rect2(785,380,409,47),"session:inspecter","Vérifier une copie à importer",false,16)
			v.mot(Vector2(785,467),"Placez une copie de votre partie solo dans",16,v.PALE)
			v.mot(Vector2(785,494),"Archives/Importer.json",17,v.IVOIRE,v.gras)
			v.mot(Vector2(785,526),"France en 1607, hors bataille. La vérification",15,v.PALE)
			v.mot(Vector2(785,551),"se déroule dans une deuxième session isolée.",15,v.PALE)
		else:
			v.mot(Vector2(785,346),copie.format+"   ·   "+copie.date,20,v.IVOIRE,v.titre)
			v.mot(Vector2(785,381),"%s hommes    ·    %d navires    ·    %d or"%[v.entier(copie.hommes),copie.navires,copie.or],16,v.PALE)
			v.mot(Vector2(785,423),"La partie en cours sera conservée dans Archives.",15,v.OR)
			v.bouton(Rect2(785,452,409,48),"session:importer","Charger cette copie",true,16)
			v.bouton(Rect2(785,510,409,43),"session:non","Annuler")
	else:
		v.mot(Vector2(780,305),"DEUX GÉNÉRAUX, UNE CAMPAGNE",15,v.OR,v.gras)
		for k in 5:
			var ligne: String=["Chaque poste choisit ses propres marches.","L’hôte fait avancer le temps pour les deux.","Préparez vos ordres pendant la pause.","Quitter un poste suspend la session.","Le point de l’hôte reste jouable en solo."][k]
			v.mot(Vector2(780,346+k*32),ligne,16,v.PALE)
	v.draw_line(Vector2(402,583),Vector2(1198,583),v.TRAIT)
	if not confirmer.is_empty():
		v.mot(Vector2(800,622),"Remplacer la partie en cours ? Toute progression non enregistrée sera perdue.",17,v.OR,v.gras,true)
		v.bouton(Rect2(463,659,313,55),"session:non","Annuler",true,17)
		v.bouton(Rect2(794,659,340,55),"session:oui","Recommencer" if confirmer=="reprise" else "Charger la sauvegarde",false,17)
	elif not attente.is_empty():
		v.mot(Vector2(800,651),"Vérification dans une session distincte…" if attente=="inspecter" else "Traitement de la copie…",21,v.OR,v.titre,true)
		v.mot(Vector2(800,690),"La campagne reste en pause.",16,v.PALE,v.texte,true)
	else:
		v.mot(Vector2(800,622),message if message else "V40    ·    Godot 4    ·    Édition d’essai hors ligne    ·    Profil séparé",16,v.OR,v.texte,true)
		v.bouton(Rect2(463,659,313,55),"session:aide","Commandes   ·   F1",false,17)
		v.bouton(Rect2(794,659,340,55),"session:retour","Retour à la carte   ·   Échap",true,17)
