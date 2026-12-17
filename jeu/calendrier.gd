extends RefCounted

# Campagne 1607. Le calendrier d'origine compte douze mois de trente jours.
const MOIS := ["janvier","février","mars","avril","mai","juin","juillet","août","septembre","octobre","novembre","décembre"]
const PAS := 64

static func date(jour: float) -> String:
	var entier := floori(jour)
	var mois := 2+floori(jour/30.0)
	return "%s %s %d"%["1er" if entier%30==0 else str(entier%30+1),MOIS[mois%12],1607+floori(mois/12.0)]

# Les vitesses de terrain proviennent du plan validé, en km par jour,
# à fatigue nulle. Intégrer jusqu'à la prochaine étape ou au changement
# de jour. La campagne ne porte la fatigue que sur les marches en cours.
static func simuler(plan: Dictionary, forcee: bool, etapes:=false) -> Dictionary:
	var base: Dictionary=plan.base
	var fatigue: float=base.fatigue
	var t: float=plan.jour
	var km := 0.0
	var jalons := []
	var ralentissement := false
	for i in base.troncons.size():
		var leg: Array=base.troncons[i]
		var longueur: float=leg[0]
		km+=longueur
		var reste := longueur
		while reste>0.00000001:
			var lent: bool=fatigue>70 and leg[3]
			ralentissement=ralentissement or lent
			var vitesse: float=leg[2 if forcee else 1]*(.85 if lent else 1.)
			var fin := floorf(t)+1.
			var disponible := (fin-t)*vitesse
			if reste<disponible-0.00000001:
				t+=reste/vitesse
				break
			reste=maxf(0.,reste-disponible)
			t=fin
			# Le pas d'arrivée est déjà à l'arrêt au relevé quotidien.
			if reste==0 and i==base.troncons.size()-1:
				break
			var suivant: Array=base.troncons[i+1] if reste==0 else leg
			fatigue=minf(100.,fatigue+(9 if forcee else 4)+float(suivant[4]))
			if jalons.size()<90:
				var a: Array=base.origine if i==0 else plan.route[i-1]
				var b: Array=plan.route[i]
				var k := 1.-reste/longueur
				var point := [lerpf(a[0],b[0],k),lerpf(a[1],b[1],k)]
				if etapes:
					point.append_array([km-reste,fatigue,base.vivres-(t-plan.jour)])
				jalons.append(point)
			if t-plan.jour>3600:
				return {}
	# L'arrivée ne peut être constatée qu'à la fin d'un pas du moteur.
	var duree := ceilf((t-float(plan.jour))*PAS-0.00000001)/PAS
	return {"km":km,"jours":duree,"arrivee":date(plan.jour+duree),"vivres":base.vivres-duree,
		"fatigue":fatigue,"ralentie":ralentissement,"jalons":jalons,"allure":"force" if forcee else "norm"}

static func prevoir(plan: Dictionary, garder: bool):
	if not plan.has("base"):
		return
	var forcee: bool=plan.base.allure=="force"
	var estimation := simuler(plan,forcee,not garder)
	if estimation.is_empty():
		plan.erase("base")
		if plan.has("comparaison"):
			prevoir(plan.comparaison,garder)
		return
	plan.merge(estimation,true)
	if garder:
		plan.inverse=simuler(plan,not forcee)
	else:
		plan.etapes=plan.jalons
		plan.erase("jalons")
	plan.erase("base")
	if plan.has("comparaison"):
		prevoir(plan.comparaison,garder)

static func appliquer(r: Dictionary):
	if r.has("jour") and r.has("unites"):
		r.date=date(r.jour)
	if r.has("prevu"):
		prevoir(r.prevu,true)
	if r.has("ordre"):
		prevoir(r.ordre,false)
