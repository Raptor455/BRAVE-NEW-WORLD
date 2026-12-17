extends SceneTree

# Banc CPU autonome de la carte. Ne lance ni le jeu de campagne ni le navigateur.
# --headless --script res://outils/essai_carte52.gd avec BNW_MESURES.
# BNW_TEMOIN peut désigner le rapport de la version de référence.
const Terrain = preload("res://terrain.gd")
var erreurs := []
var empreinte := HashingContext.new()
var bilan := {}

func _initialize():
	call_deferred("essai")

func verifier(condition: bool,message: String):
	if not condition:
		erreurs.append(message)
		push_error(message)

func points(c) -> Array:
	var g = c.geo
	var serie := []
	for nom in ["paris","brest","lyon","marseille"]:
		var p := Terrain.vec(g.lieux[nom].p)
		serie.append(Vector2i((g.km(p)/g.COTE).floor())-Vector2i(3,3))
	return serie

func charger(c):
	var g = c.geo
	var serie := points(c)
	var froid := 0
	var retour := 0
	var n := 0
	var chemin := [serie[0],serie[0]+Vector2i(2,0),serie[1],serie[2]]
	for tour in 3:
		for position in chemin:
			var t := Time.get_ticks_usec()
			var lot: Array = g.charger(position)
			var duree := Time.get_ticks_usec()-t
			if tour:
				retour += duree
			else:
				froid += duree
			verifier(lot.size()==4 and lot[0]==position,"Secteur "+str(position))
			if lot.is_empty():
				return
			empreinte.update(lot[1].get_data())
			empreinte.update(lot[2].get_data())
			n += int(lot[3])
	bilan.premiers_4_ms = froid*.001
	bilan.retours_8_ms = retour*.001
	bilan.tuiles = n
	# Dépasser la borne de rétention puis revenir à Paris, sans toucher à la caméra.
	for position in [serie[3],serie[3]+Vector2i(0,2),serie[0],Vector2i(-2,-2)]:
		var lot: Array = g.charger(position)
		verifier(lot.size()==4,"Limites de carte")
		empreinte.update(lot[1].get_data())
		empreinte.update(lot[2].get_data())
	if "secteurs" in g:
		verifier(g.secteurs.size()<=g.MAX_SECTEURS,"Borne des secteurs décodés")
		bilan.secteurs_en_cache = g.secteurs.size()
		bilan.cache_octets = 0
		for lot in g.secteurs.values():
			bilan.cache_octets += lot[1].get_data_size()+lot[2].get_data_size()
		verifier(bilan.cache_octets<=30670848,"Borne des pixels en cache")
		bilan.retours_cache = g.retours_cache
		bilan.tuiles_reprises = g.tuiles_reprises
		verifier(g.retours_cache>=8 and g.tuiles_reprises>0,"Retour et recouvrement")

func camera(c):
	var g = c.geo
	var p = c.paysage
	# Vérifier aussi la projection et la taille réelle des plans précalculés.
	if "cites" in p:
		verifier(p.cites.size()==g.references.cites.size(),"Nombre de cités")
		for i in p.cites.size():
			var n = g.references.cites[i]
			verifier(p.cites[i]==[Terrain.vec(n.p),n.rayon*166./50.,int(n.i)],"Plan de cité "+str(i))
	var vues := 0
	empreinte.update(var_to_bytes(p.lignes))
	for nom in ["paris","brest","lyon"]:
		var lieu := Terrain.vec(g.lieux[nom].p)
		for z in [.38,.72,1.15,1.94,3.4,6.,7.1,14.,19.,32.,48.,64.]:
			c.situer(lieu,z)
			p.camera(true)
			empreinte.update(var_to_bytes([p.zone,p.groupes,p.visibles,p.franchissements,p.parcelles]))
			vues+=1
	bilan.vues = vues
	# Travelling aller-retour avec plusieurs pas de zoom à l'intérieur d'une même cellule.
	var trajet := []
	for i in 96:
		var phase := float(mini(i,95-i))/47.
		var lieu := Terrain.vec(g.lieux.paris.p).lerp(Terrain.vec(g.lieux.brest.p),phase)
		trajet.append([lieu,.38*pow(64./.38,phase)])
	var depart_trajet := Time.get_ticks_usec()
	for etape in trajet:
		c.situer(etape[0],etape[1])
	bilan.trajet_96_ms = (Time.get_ticks_usec()-depart_trajet)*.001
	for etape in trajet:
		c.situer(etape[0],etape[1])
		empreinte.update(var_to_bytes([p.zone,p.groupes,p.visibles,p.franchissements,p.parcelles]))
	# Tester le recentrage précis après un petit déplacement absorbé par la marge.
	c.situer(Vector2.ZERO,9.)
	c.situer(Vector2(1.,.5),9.)
	p.camera(true)
	empreinte.update(var_to_bytes([p.zone,p.groupes,p.visibles,p.franchissements,p.parcelles]))
	p.routes=false
	p.camera(true)
	verifier(p.groupes[9].is_empty(),"Masquer les chemins")
	p.routes=true
	p.camera(true)
	verifier(not p.groupes[9].is_empty(),"Rétablir les chemins")
	# Le même trajet de caméra, sans calcul d'empreinte dans le chronométrage.
	var debut := Time.get_ticks_usec()
	for tour in 4:
		for z in [1.2,2.8,6.,7.1,12.,19.,32.,48.,64.,48.,32.,19.,12.,7.1,6.,2.8]:
			c.situer(Vector2(0,0),z)
	bilan.zooms_64_ms = (Time.get_ticks_usec()-debut)*.001
	c.situer(Vector2.ZERO,3.)
	p.camera(true)
	var depart := Time.get_ticks_usec()
	for i in 64:
		p.camera(true)
	bilan.reprises_64_ms = (Time.get_ticks_usec()-depart)*.001
	p.routes=false
	p.camera(true)
	verifier(p.groupes[6].is_empty() and p.groupes[7].is_empty(),"Masquer les routes")
	p.routes=true
	p.camera(true)
	verifier(not p.groupes[6].is_empty(),"Rétablir les routes")
	var palette: ImageTexture = g.mat.get_shader_parameter("proprietaires")
	var ancien: Array = g.proprietaires.duplicate()
	ancien.fill("fra")
	g.frontieres(ancien)
	p.camera(true)
	verifier(p.groupes[8].is_empty(),"Actualisation des frontières")
	g.frontieres(g.references.proprietaires)
	p.camera(true)
	verifier(not p.groupes[8].is_empty(),"Restaurer les frontières")
	if "secteurs" in g:
		verifier(g.mat.get_shader_parameter("proprietaires")==palette,"Conserver la texture des propriétaires")
	g.politique=1
	c.actualiser()
	p.camera(true)
	verifier(p.groupes[1].is_empty() and g.poids==1.0,"Couche politique")
	g.politique=-1
	c.actualiser()
	verifier(g.poids==0.0,"Couche naturelle")

func secteurs(c):
	var g = c.geo
	var repere := PackedInt64Array()
	# Invalider le premier travail en déplaçant la caméra avant sa publication.
	c.situer(Vector2(-1200,-1300),3.)
	g.avancer(.02,3.)
	verifier(g.ouvrier.is_started(),"Démarrage de la lecture en arrière-plan")
	var obsolete: Vector2i = g.demande
	for nom in ["marseille","lyon","brest","paris","brest","lyon"]:
		var lieu := Terrain.vec(g.lieux[nom].p)
		c.situer(lieu,18.)
		var limite := Time.get_ticks_msec()+10000
		while Time.get_ticks_msec()<limite:
			g.avancer(.05,18.)
			verifier(g.coin!=obsolete,"Ignorer le secteur obsolète")
			if not g.ouvrier.is_started() and (g.coin-g.demande).length_squared()<=2:
				break
			OS.delay_msec(1)
		verifier((g.coin-g.demande).length_squared()<=2 and g.disponibles,"Publication du secteur "+nom)
		var q: Dictionary = g.point(lieu)
		verifier(q.get("fin",false) and g.nord(g.km(lieu)).distance_to(lieu)<.01,"Position "+nom)
		empreinte.update(var_to_bytes([g.coin,q,c.ecran(lieu),c.carte(c.MILIEU)]))
		empreinte.update(g.relief.get_data())
		empreinte.update(g.eau.get_data())
		var ids := PackedInt64Array()
		for cle in ["altitude","masque"]:
			ids.append(g.mat.get_shader_parameter(cle).get_instance_id())
		if repere.is_empty():
			repere=ids
		elif "secteurs" in g:
			verifier(repere==ids,"Réutilisation des textures de détail")

func essai():
	var sortie := OS.get_environment("BNW_MESURES")
	if DisplayServer.get_name()!="headless" or sortie.is_empty() or OS.get_environment("BNW_PROFIL_ISOLE")!="oui":
		push_error("Mode headless, profil isolé et dossier BNW_MESURES requis.")
		quit(2)
		return
	empreinte.start(HashingContext.HASH_SHA256)
	var debut := Time.get_ticks_usec()
	var c = Terrain.new()
	root.add_child(c)
	bilan.ouverture_ms=(Time.get_ticks_usec()-debut)*.001
	bilan.hors_ligne=c.geo.packed
	if not c.geo.disponibles:
		quit(2)
		return
	for image in [c.geo.orientation,c.geo.provinces,c.geo.vegetation,c.geo.connu]:
		empreinte.update(image.get_data())
	charger(c)
	camera(c)
	secteurs(c)
	bilan.sha256=empreinte.finish().hex_encode()
	var temoin := OS.get_environment("BNW_TEMOIN")
	if not temoin.is_empty():
		var reference: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(temoin))
		verifier(reference.sha256==bilan.sha256,"Identité avec la référence")
	bilan.erreurs=erreurs
	DirAccess.make_dir_recursive_absolute(sortie)
	var fichier := FileAccess.open(sortie.path_join("carte52.json"),FileAccess.WRITE)
	fichier.store_string(JSON.stringify(bilan,"  "))
	fichier.close()
	print(bilan)
	c.free()
	quit(0 if erreurs.is_empty() else 1)
