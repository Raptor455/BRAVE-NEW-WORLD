extends RefCounted

# Aide des touches (touche ?), regroupée pour la traduction.
const T := {
	"titre": "Touches et gestes",
	"pied": "? pour fermer · un clic ferme aussi · Tab : livre de campagne",
	"colonnes": [
		["Le temps", [
			["Espace", "Pause ou reprise"],
			["1  2  3", "Vitesse ×1, ×4, ×10"],
		]],
		["La carte", [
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
		["Les armées", [
			["Clic", "Choisir armée ou flotte"],
			["Clic droit", "Tracer la marche"],
			["Entrée", "Confirmer la marche"],
			["Q", "Marche forcée"],
			["H", "Halte"],
			["F", "Suivre l'armée"],
			["I", "Revue des troupes"],
			["E", "Étapes autour de l'armée"],
			["B", "Bataille en cours"],
		]],
		["Les fenêtres", [
			["G", "Compagnie ou gouvernement"],
			["D", "Diplomatie"],
			["N", "Armées et revue des régiments"],
			["F10", "État-major : régiments, officiers, transferts, recrues"],
			["W", "Missions du général"],
			["U", "Journal et dépêches"],
			["F3", "Buts et échéances"],
			["F1", "Livre de campagne"],
			["?", "Cette planche"],
			["Échap", "Fermer, ou ouvrir le menu"],
		]],
	],
}
