extends RefCounted

# Comptes du Conseil, en lecture seule. Les flux sont ceux du moteur pour la
# clôture visée. Les stocks et prix ne sont pas réinjectés dans la sauvegarde.
const Calendrier := preload("res://calendrier.gd")
const MODES := ["normal","rapide","reserve"]
const CONSOMMATION := [1.0,1.25,0.72]
const SERVICE := [1,0,2]
const EFFETS := ["Consommation ordinaire.","Consommation isolée +25 %.","Consommation isolée −28 %."]

static func echeance(b: Dictionary, n: int) -> int:
	var net := 0
	for t in b.traites:
		var duree := clampi(floori(t.fin/30.0)-floori(b.jour/30.0),0,n)
		var dette := ceili(t.pret*11.0/10)
		var du := mini(t.reste,duree*ceili(float(dette)/t.mois))
		net += (1 if t.propose else -1)*((-du if t.emprunt else du)-int(t.aide)*duree)
	return net

static func comptes(e: Dictionary):
	var f: Dictionary = e.finances
	var b: Dictionary = e.intendance
	f.traites = echeance(b,1)
	e.solde = f.recettes-f.charges+f.traites
	f.horizon = []
	f.probable = []
	for i in 4:
		var total := int(e.or+i*(f.recettes-f.charges)+echeance(b,i))
		f.horizon.append(total)
		for c in b.convois:
			if not c.risque and c.jours<=30*i:
				total += int(c.valeur)
		f.probable.append(total)
	for a in f.edits:
		a.solde = a.recettes-a.charges+f.traites
		a.reserve = float(a.grains)/a.besoin if a.besoin else null

# Marchés 1607. Les registres comptent les lots en dixièmes et les prix en
# centièmes d'or. Le grain tient six mois dans une ville équipée d'un grenier.
static func clore(v: Dictionary, b: Dictionary):
	v.stock = []
	v.manque = []
	v.perdu = []
	v.prix = []
	var taux := []
	for i in 3:
		var besoin := int(v.besoin[i])
		var reste := int(v.depart[i]+v.prod[i]+v.recu[i]-v.vendu[i])-besoin
		var plafond := besoin*(6 if i==0 and v.grenier else 4)
		var stock := clampi(reste,0,plafond)
		var manque := maxi(0,-reste)
		v.stock.append(stock)
		v.manque.append(manque)
		v.perdu.append(maxi(0,reste-plafond))
		var couverture := float(stock)/maxi(1,besoin)
		var deficit := float(manque)/maxi(1,besoin)
		taux.append(deficit)
		v.prix.append(roundi(b.prix[i]*clampf(1.68/(0.57+couverture)+deficit,0.52,2.65)))
	v.ordre = roundi(12*taux[0]+4*taux[1]+2*taux[2])
	v.perte = roundi(22*taux[0]+9*taux[1]+7*taux[2])

static func apercu(p: Dictionary, e: Dictionary):
	if p.has("recettes") and e.has("intendance"):
		clore(p.ville,e.intendance)
		p.solde = p.recettes-p.charges+e.finances.traites

static func priorite(a: Dictionary,b: Dictionary) -> bool:
	if a.manque[0]!=b.manque[0]:
		return a.manque[0]>b.manque[0]
	var ecart: float = a.stock[0]*b.besoin[0]-b.stock[0]*a.besoin[0]
	if ecart!=0:
		return ecart<0
	if a.perte!=b.perte:
		return a.perte>b.perte
	# Le tri de Godot n'est pas stable. Préserver l'ordre des lieux à égalité.
	return a.rang<b.rang

static func marches(e: Dictionary):
	var f: Dictionary = e.finances
	var b: Dictionary = e.intendance
	f.ateliers = 0
	f.denrees = []
	for nom in b.biens:
		f.denrees.append({"nom":nom,"besoin":0,"prod":0,"stock":0,"manque":0,"prix":0})
	b.fragiles = 0
	b.disettes = 0
	for j in e.marches.size():
		var v: Dictionary = e.marches[j]
		clore(v,b)
		v.rang = j
		if v.manque[0]:
			b.disettes += 1
		if v.stock[0]<v.besoin[0]:
			b.fragiles += 1
		v.chantier = ""
		if v.travaux:
			var fin: float = v.travaux.fin
			v.chantier = v.travaux.nom+(" dès le "+Calendrier.date(fin) if fin>b.jour else " en service")
			if fin<=(floori(b.jour/30.0)+1)*30:
				f.ateliers += 1 if not v.manque[0] and not v.siege else -1
		else:
			for i in b.tarifs.size():
				var a: Dictionary = v.actes[i+1]
				a.cout = b.tarifs[i]
				a.raison = "Ville assiégée." if v.siege else "Trésor insuffisant." if e.or<a.cout else ""
				if a.raison:
					a.numero = -1
		for i in 3:
			var denree: Dictionary = f.denrees[i]
			denree.prix += v.prix[i]*v.besoin[i]
			for k in ["besoin","prod","stock","manque"]:
				denree[k] += v[k][i]
	for i in 3:
		var denree: Dictionary = f.denrees[i]
		denree.prix = roundi(float(denree.prix)/denree.besoin) if denree.besoin else b.prix[i]
	e.marches.sort_custom(priorite)
	e.alertes.marches = b.disettes>0

static func ligne(nom: String,valeur: String,alerte:=false,jauge:=-1) -> Dictionary:
	return {"nom":nom,"valeur":valeur,"alerte":alerte,"jauge":jauge}

static func institutions(e: Dictionary):
	var b: Dictionary = e.intendance
	var n: int = b.lois.count(true)
	var fisc := 2 if n==b.lois.size() and b.ordres.min()>=50 else 0
	fisc += (3 if b.lois[2] else 0)-n
	fisc += 2 if e.pouvoir>=74 else -2 if e.pouvoir<40 else 0
	fisc += 2 if e.paix>=72 else -3 if e.paix<40 else 0
	var val := ("+" if fisc>0 else "")+str(fisc)+" or / mois"
	e.etats[0].lignes.insert(5,ligne("Recettes des institutions",val,fisc<0))

static func acte(e: Dictionary, numero: int, nom: String, effet: String, cout: int, raison: String) -> Dictionary:
	if raison=="":
		if e.intendance.acte==floori(e.intendance.jour/30.0):
			raison = "Un acte déjà signé ce mois dans cette rubrique."
		elif e.or<cout:
			raison = "Trésor insuffisant."
	return {"nom":nom,"effet":effet,"cout":cout,"raison":raison,"numero":numero if raison=="" else -1}

# Estimation à stocks constants. Le coût est celui de toutes les armées en
# campagne. La consommation isolée, elle, dépend de chaque lieu et saison.
static func armees(e: Dictionary):
	var b: Dictionary = e.intendance
	b.mode = MODES.find(b.marche)
	b.frais = []
	b.dehors = 0
	b.froid = 0
	var livraison := "Aucune"
	var note := "Estimation sans fourrage ni convoi. La consommation isolée augmente de 45 % en hiver."
	if b.livraison:
		livraison = Calendrier.date(30*b.livraison.mois)
		var index: int = e.armee.find_custom(func(a): return a.id==b.livraison.id)
		note = "Livraison prévue pour "+(e.armee[index].nom if index>=0 else "une armée indisponible")+"."
	for a in e.armee:
		if a.dehors:
			b.dehors += a.effectif
			if a.prochain:
				b.froid += a.effectif
	var brut := ceili((b.dehors+2*b.froid)/5.0)
	for mode in SERVICE:
		b.frais.append(ceili(brut*mode*(0.5 if b.lois[0] else 1.0)))
	for a in e.armee:
		var capacite: float = a.effectif*b.vivres*(1.75 if a.bagages else 1.0)
		var vivres: float = a.vivres if a.vivres!=null else capacite
		var par_unite: float = vivres/a.effectif
		var reserve := roundi(100.0*vivres/capacite)
		a.autonomie = []
		a.cloture = []
		a.actes = []
		for i in MODES.size():
			var regime: String = MODES[i]
			a.autonomie.append(floori(par_unite/((1.45 if a.hiver else 1.0)*CONSOMMATION[i])))
			a.cloture.append(floori(par_unite/((1.45 if a.prochain else 1.0)*CONSOMMATION[i])))
			var effet := "%s Prochaine clôture estimée à %d or."%[EFFETS[i],b.frais[i]]
			a.actes.append(acte(e,a.numeros[i],b.modes[regime],effet,0,"Train actuel." if regime==b.marche else ""))
		a.actes.append(acte(e,a.numeros[3],"Préparer un ravitaillement",
			"Jusqu’à dix jours de vivres à la prochaine clôture. Perte si siège, embarquement ou dissolution.",
			8+2*a.effectif,"Livraison en cours." if b.livraison else ""))
		a.titre = b.modes[b.marche]
		a.sous = "%d régiments · %s"%[a.effectif,"Hiver" if a.hiver else "Hors hiver"]
		a.alerte = a.autonomie[b.mode]<10
		a.lignes = [
			ligne("Coût prévu à la clôture","%d or"%b.frais[b.mode]),
			ligne("Vivres","%d rations"%floori(vivres),reserve<25,clampi(reserve,0,100)),
			ligne("Autonomie en isolement","%d jours"%a.autonomie[b.mode],a.alerte),
			ligne("Au "+e.cloture,"%d jours"%a.cloture[b.mode]),ligne("Livraison",livraison)]
		a.note = note
	e.alertes.armee = e.armee.any(func(a): return a.alerte)

static func appliquer(e: Dictionary):
	if not e.has("intendance") or e.has("solde"):
		return
	comptes(e)
	marches(e)
	institutions(e)
	armees(e)
