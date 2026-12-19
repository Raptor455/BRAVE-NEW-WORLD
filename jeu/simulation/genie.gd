extends RefCounted

# Génie des armées (domaine « troupes », chantier T4, AR-107). Repris de l'ancien
# jeu : bloc 075 (matCap, buyMat, ENG_M) et outils/commandement150.cjs (volet
# Service, « Génie et sièges »).
#
# Matériel (bois, fer, cordes, outils) porté par les chariots : dans l'armée,
# « materiel » (entier). Capacité : 20 + 4 par régiment avec les bagages, 4 + 1
# par régiment sans. On l'achète dans une ville de son camp, au calme : 25 or les
# 10 unités. Dotation de départ (V250 : gen0) : 20 avec les bagages, 2 sans, tant
# que l'armée n'a rien dépensé ni acheté ; le matériel ne dépasse jamais la capacité
# (laisser ses bagages en fait perdre). Devant une place, les machines d'un joueur se paient en matériel,
# pris dans les armées assiégeantes (échelles 6, gabions 12, approches 30,
# batteries 20, sieges_regles.MACHINES) ; l'ordinateur ne paie pas, comme avant.
# Pas encore porté : coupe du bois, arsenal, ponts du génie (la marche ne connaît
# pas encore les fleuves), contre-mur et contre-mine.
#
# Ce script ne précharge aucun domaine : il les lit par monde.DOMAINES.

const PRIX := 25
const LOT := 10

const TEXTES := {
	"mal_formee": "Commande mal formée",
	"base": "Il faut stationner dans une ville amie, hors siège, à l'arrêt",
	"plein": "Les chariots sont pleins (%d)",
	"tresor": "Trésor insuffisant : %d or",
	"manque": "Matériel insuffisant : %d sur %d",
	"pas_la_votre": "Cette armée n'est pas la vôtre",
	"achat": "%s achète du matériel à %s (−%d or).",
}

static func _T(monde):
	return monde.DOMAINES["troupes"]

const DOTATION := 20
const DOTATION_SANS_BAGAGES := 2

static func materiel(monde, id: String) -> int:
	var a: Dictionary = _T(monde).armee(monde, id)
	if a.is_empty():
		return 0
	var bagages: bool = monde.DOMAINES["ravitaillement"].bagages(monde, id)
	var m: int = int(a["materiel"]) if a.has("materiel") else (DOTATION if bagages else DOTATION_SANS_BAGAGES)
	return mini(m, capacite(monde, id))

# Unités qu'apporte le prochain achat (le lot entier se paie, comme avant).
static func achat(monde, id: String) -> int:
	return mini(LOT, capacite(monde, id) - materiel(monde, id))

static func capacite(monde, id: String) -> int:
	var n: int = _T(monde).armee(monde, id).get("regiments", []).size()
	return 20 + 4 * n if monde.DOMAINES["ravitaillement"].bagages(monde, id) else 4 + n

# ---- Achat (commandes/genie.gd) : {armee} ----

static func refus_achat(monde, joueur: String, d: Dictionary) -> String:
	if not d.get("armee") is String:
		return TEXTES.mal_formee
	var a: Dictionary = _T(monde).armee(monde, d.armee)
	if a.is_empty() or a.place or not _T(monde).commande_par(monde, joueur, a.camp):
		return TEXTES.pas_la_votre
	if not _T(monde).Service.base(monde, d.armee):
		return TEXTES.base
	if materiel(monde, d.armee) + 1 > capacite(monde, d.armee):
		return TEXTES.plein % capacite(monde, d.armee)
	if monde.DOMAINES["economie"].caisse(monde, a.camp) < PRIX:
		return TEXTES.tresor % PRIX
	return ""

static func acheter(monde, id: String) -> void:
	var a: Dictionary = _T(monde).armee(monde, id)
	monde.DOMAINES["economie"].payer(monde, a.camp, PRIX)
	a["materiel"] = mini(capacite(monde, id), materiel(monde, id) + LOT)
	var lieu: String = monde.DOMAINES["marche"].lieu(monde, id)
	_T(monde)._avis(monde, a.camp, TEXTES.achat % [a.nom, String(monde.DOMAINES["carte"].lieu(lieu).get("nom", lieu)), PRIX])

# ---- Machines de siège (Sieges.refus_travaux et lancer_travaux) ----

# Matériel que coûte ce chantier au camp (0 pour l'ordinateur et les lignes).
static func cout_machine(monde, camp: String, besoin: int) -> int:
	return 0 if _T(monde).ordinateur(monde, camp) else besoin

static func disponible(monde, ids: Array) -> int:
	var n := 0
	for id in ids:
		n += materiel(monde, id)
	return n

static func refus_machine(monde, camp: String, ids: Array, besoin: int) -> String:
	var c := cout_machine(monde, camp, besoin)
	return TEXTES.manque % [disponible(monde, ids), c] if disponible(monde, ids) < c else ""

# Prend le matériel dans les armées assiégeantes, la première d'abord.
static func payer_machine(monde, camp: String, ids: Array, besoin: int) -> void:
	var reste := cout_machine(monde, camp, besoin)
	for id in ids:
		if reste <= 0:
			break
		var a: Dictionary = _T(monde).armee(monde, id)
		var pris := mini(reste, materiel(monde, id))
		a["materiel"] = materiel(monde, id) - pris
		reste -= pris
