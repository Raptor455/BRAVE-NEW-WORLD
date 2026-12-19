extends "res://affichage/ecrans/fenetre.gd"

# Registres (F7) : le sommaire des registres de la V250 (registres.gd), qui
# mène aux écrans du jeu. Rubriques du royaume en mode pays, de la compagnie
# en capitaine. Une rubrique dont l'écran manque reste écrite, pâle, avec le
# chantier qui l'apporte.

signal ouvrir(nom: String)

const R = preload("res://affichage/raccourcis.gd")

const TR := {"titre": "Registres", "titre_maison": "Registres de la compagnie", "a_venir": "Arrive avec le chantier %s"}

# [intertitre] ou [libellé, entrée de raccourcis.gd ou écran, aide]
const ROYAUME := [
	["COMMANDEMENT"], ["Armées et flottes", "armees", "Régiments, généraux, escadres (N)"],
	["État-major et missions", "etat_major", "Régiments, généraux, missions (F10, W)"],
	["ATLANTIQUE"], ["Établissements", "colonies", "Colonies, forts et villages d'Amérique"],
	["Commerce maritime", "commerce", "Zones, routes et convois"],
	["Vivres et greniers", "vivres", "Greniers et marchés (X)"],
	["GOUVERNEMENT"], ["Comptes et impôts", "gouvernement", "Trésor, États, édits (G)"],
	["Traités des cours", "diplomatie", "Relations, guerres et paix (D)"],
	["Peuples et nations", "nations", "Nations amérindiennes"],
	["ARCHIVES"], ["Journal de campagne", "journal", "Dépêches et chronique (U)"],
	["Buts et score", "buts", "Objectifs de la puissance (F3)"],
	["Batailles", "batailles", "Batailles en cours et passées"],
]
const MAISON := [
	["COMPAGNIE LIBRE"], ["Ma compagnie", "gouvernement", "Troupe, contrats, caisse, renom (G)"],
	["Intendance", "vivres", "Vivres et marché (X)"],
	["Carrière", "atelier", "Carrière du capitaine (T)"],
	["Journal de la maison", "journal", "Dépêches et chronique (U)"],
	["Buts et score", "buts", "Objectifs (F3)"],
]

func construire() -> void:
	onglets.visible = false
	actes.visible = false

func montrer_liste() -> void:
	var maison := mode() == "compagnie"
	titre.text = TR.titre_maison if maison else TR.titre
	for l in (MAISON if maison else ROYAUME):
		if l.size() == 1:
			intertitre(l[0])
		elif R.ENTREES.has(l[1]) and R.entree(l[1])[2] == "ecran" and R.disponible(l[1], mode()):
			ajouter([l[0], l[2], ouvrir.emit.bind(l[1])])
		elif ResourceLoader.exists("res://affichage/ecrans/%s.tscn" % l[1]):
			ajouter([l[0], l[2], ouvrir.emit.bind(l[1])])
		else:
			var qui: String = R.entree(l[1])[4] if R.ENTREES.has(l[1]) else "« Journal et buts »"
			ajouter([l[0] + "  ·  à venir", TR.a_venir % qui, null, Color(ENCRE, 0.45)])
