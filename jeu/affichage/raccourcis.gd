extends RefCounted

# Entrées et raccourcis de la V250 (etat_major.gd, campagne.gd), en une table :
# chaque entrée dit où elle mène. Genres :
#   « ecran »  : affichage/ecrans/<cible>.tscn (selon le mode pour gouvernement) ;
#   « outil »  : action(cible) du calque des outils de carte (groupe outils_carte) ;
#   « scene »  : fonction de la scène de partie (pause, bataille, aide…).
# Une entrée dont l'écran n'existe pas encore reste visible et grisée, avec le
# chantier qui l'apporte. Un chantier branche son écran en créant sa scène, sans
# toucher à ce fichier.

const ENTREES := {
	"menu": ["Partie", "F2", "ecran", "menu", ""],
	"buts": ["Buts", "F3", "ecran", "buts", "« Journal et buts »"],
	"depart": ["Départ", "F4", "ecran", "depart", ""],
	"guide": ["Québec", "F6", "ecran", "guide", ""],
	"registres": ["Registres", "F7", "ecran", "registres", "« Journal et buts »"],
	"couronne": ["Couronne", "F8", "ecran", "couronne", "« Registres et Couronne »"],
	"gouvernement": ["Gouvernement", "G", "ecran", "gouvernement", "« Gouvernement et marchés »"],
	"diplomatie": ["Diplomatie", "D", "ecran", "diplomatie", "« Diplomatie européenne »"],
	"armees": ["Armées", "N", "ecran", "armees", "« Ordres d'armée »"],
	"revue": ["État", "I", "ecran", "armees", "« Ordres d'armée »"],
	"journal": ["Journal", "U", "ecran", "journal", "« Journal et buts »"],
	"vivres": ["Vivres", "X", "ecran", "vivres", "« Gouvernement et marchés »"],
	"compagnies": ["Compagnies", "C", "scene", "compagnies", ""],
	"atelier": ["Atelier", "T", "ecran", "atelier", "« Carrière du capitaine »"],
	"missions": ["Missions", "W", "scene", "missions", ""],
	"atlas": ["Atlas", "J", "ecran", "atlas", "« Carte vivante »"],
	"etapes": ["Étapes", "E", "outil", "etapes", ""],
	"batailles": ["Batailles", "B", "scene", "batailles", ""],
	"relief": ["Relief", "K", "outil", "courbes", ""],
	"mesure": ["Mesure", "R", "outil", "mesurer", ""],
	"aide": ["?", "?", "scene", "aide", ""],
}

const TOUCHES := {
	KEY_F2: "menu", KEY_F3: "buts", KEY_F4: "depart", KEY_F6: "guide", KEY_F7: "registres", KEY_F8: "couronne",
	KEY_G: "gouvernement", KEY_D: "diplomatie", KEY_N: "armees", KEY_I: "revue",
	KEY_U: "journal", KEY_X: "vivres", KEY_C: "compagnies", KEY_T: "atelier", KEY_W: "missions",
	KEY_J: "atlas", KEY_E: "etapes", KEY_B: "batailles", KEY_K: "relief", KEY_R: "mesure",
}

# Rangées sous la barre, comme la V250 : à gauche la partie, à droite la carte.
const RANGEE_PARTIE := ["depart", "buts", "registres", "couronne", "compagnies", "batailles"]
const RANGEE_CARTE := ["vivres", "relief", "atlas", "etapes", "aide"]

const T := {
	"libelle": "%s · %s",
	"a_venir": "%s (%s) : arrive avec le chantier %s",
	"ouvrir": "%s (%s)",
	"contrats": "Contrats",
}

static func entree(cle: String) -> Array:
	return ENTREES.get(cle, [cle, "", "ecran", cle, ""])

# « Compagnies · C » en couronne devient « Contrats · C » en capitaine (V250).
static func libelle(cle: String, mode := "") -> String:
	var e := entree(cle)
	var nom: String = T.contrats if cle == "compagnies" and mode == "compagnie" else e[0]
	return nom if e[1] == "" or e[0] == "?" else T.libelle % [nom, e[1]]

# Chemin de la scène d'un écran, selon le mode (G et F8 : Compagnie en capitaine).
static func chemin(cle: String, mode: String) -> String:
	var c: String = entree(cle)[3]
	if c == "gouvernement" and mode == "compagnie":
		c = "compagnie"
	return "res://affichage/ecrans/%s.tscn" % c

# Vrai si l'entrée mène quelque part dans cette copie du jeu.
static func disponible(cle: String, mode: String) -> bool:
	var e := entree(cle)
	if cle == "compagnies":   # Contrats en capitaine, compagnies libres en couronne
		return mode == "compagnie" or ResourceLoader.exists("res://affichage/ecrans/compagnies.tscn")
	if cle == "atelier" and mode == "compagnie":
		return false   # T du capitaine : sa carrière (FE-123), pas l'atelier de la couronne
	return e[2] != "ecran" or ResourceLoader.exists(chemin(cle, mode))

static func aide(cle: String, mode: String) -> String:
	var e := entree(cle)
	if disponible(cle, mode) or e[4] == "":
		return T.ouvrir % [T.contrats if cle == "compagnies" and mode == "compagnie" else e[0], e[1]]
	return T.a_venir % [e[0], e[1], e[4]]
