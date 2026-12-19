extends "res://tests/cas.gd"

# Mode Provinces et Fronts (calque 18_provinces.gd) : lecture du contrôle des provinces.

const LP = preload("res://affichage/lecture_provinces.gd")
const Partie = preload("res://simulation/partie.gd")
const Temps = preload("res://simulation/temps.gd")
const Troupes = preload("res://simulation/troupes.gd")
const Diplomatie = preload("res://simulation/diplomatie.gd")

func _jours(p: Partie, n: int) -> void:
	for k in n:
		p.pas()
		while not Temps.nouveau_jour(p.monde):
			p.pas()

func test_provinces_et_regions() -> void:
	var infos := LP.provinces()
	egal(infos.size(), 133, "Provinces du réseau :")
	egal(infos["Cotentin"].region, "normandie", "Région du Cotentin :")
	egal(infos["Tamise"].chef, "londres", "Chef-lieu de la Tamise :")
	egal(LP.regions()["normandie"].nom, "Normandie", "Nom de région :")
	egal(LP.regions()["ang"].nom, "Angleterre", "Pays comme région :")

func test_disputes_et_fronts() -> void:
	var p := Partie.new(5)
	egal(LP.disputees(p.monde), [], "Rien de disputé en 1607 :")
	egal(LP.alertes(p.monde, "fra"), [], "Aucune alerte :")
	p.monde.etat.diplomatie.relations[Diplomatie.cle("fra", "ang")] = "guerre"
	Troupes.creer_armee(p.monde, "ang", "Essai", "valognes", {"piquiers": 1})
	var r0 := LP.revision(p.monde)
	_jours(p, 1)
	egal(LP.disputees(p.monde), ["Cotentin"], "Cotentin disputé :")
	var a := LP.alertes(p.monde, "fra")
	egal([a.size(), a[0].lieu, a[0].gravite], [1, "valognes", 3], "Valognes assiégée :")
	egal(a[0].texte, "assiégé par Angleterre", "Texte :")
	verifier(LP.revision(p.monde) != r0, "La révision change")
	_jours(p, 2)
	egal(LP.alertes(p.monde, "fra")[0].texte, "tenu par Angleterre", "Valognes tenue :")
