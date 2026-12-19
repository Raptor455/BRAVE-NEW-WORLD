extends RefCounted

# Aide des touches (touche ?), regroupée pour la traduction. Chaque groupe :
# [titre, colonne (0, 1 ou 2), [[touche, geste]…]]. Touches de la V250 (raccourcis.gd).
const T := {
	"titre": "Touches et gestes",
	"pied": "? pour fermer · un clic ferme aussi · Tab : livre de campagne · une touche grisée dans la barre attend son écran",
	"colonnes": [
		["Le temps", 0, [
			["Espace", "Pause ou reprise"],
			["1  2  3", "Vitesse ×1, ×4, ×10"],
		]],
		["Les armées", 0, [
			["Clic", "Choisir armée ou flotte"],
			["Clic droit", "Tracer la marche"],
			["Entrée", "Confirmer la marche"],
			["Q", "Marche forcée"],
			["H", "Halte"],
			["F", "Suivre l'armée"],
			["E", "Étapes autour de l'armée"],
			["B", "Batailles"],
		]],
		["La partie", 0, [
			["F2", "Partie : sauver, charger"],
			["F4", "Départ : pays, difficulté"],
			["F7", "Registres"],
			["F8", "Couronne"],
		]],
		["La carte", 1, [
			["Glisser", "Déplacer la carte"],
			["Molette  +  −", "Rapprocher, éloigner"],
			["A", "Vue de l'Europe"],
			["M", "Cartes et vues"],
			["V", "Routes"],
			["K", "Courbes de niveau"],
			["J", "Atlas du monde connu"],
			["R", "Mesurer une distance"],
			["P", "Revenir à la capitale"],
			["Ctrl + F", "Chercher un lieu"],
		]],
		["L'aide", 1, [
			["F3", "Buts et échéances"],
			["F1", "Livre de campagne"],
			["?", "Cette planche"],
			["Échap", "Fermer, ou ouvrir le menu"],
		]],
		["Les fenêtres", 2, [
			["G", "Compagnie ou gouvernement"],
			["D", "Diplomatie"],
			["N", "Armées"],
			["I", "État des armées"],
			["F10", "État-major : régiments, transferts"],
			["W", "Missions du général"],
			["X", "Vivres"],
			["C", "Compagnies"],
			["T", "Atelier"],
			["U", "Journal et dépêches"],
		]],
	],
}
