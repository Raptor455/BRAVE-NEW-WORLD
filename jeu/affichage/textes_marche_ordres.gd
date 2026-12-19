extends RefCounted

# Textes du camp, des ordres de marche, de l'embuscade et du refus de bataille
# (fiche d'armée de l'écran Armées), repris de revue.gd et des blocs 033, 046, 050.
const T := {
	"repos_possible": "En rase campagne, établir un camp porte le repos quotidien de 8 à 15 points dès la fin des travaux.",
	"repos_travaux": "Camp en construction. Un départ mettra fin aux travaux.",
	"repos_pret": "Camp établi. Repos de 15 points par jour jusqu'au départ, +15 % en défense.",
	"camp": "Établir un camp   ·   1 jour",
	"camp_aide": "Un jour de travaux ; l'armée se repose bien plus vite et se défend mieux. Le camp est abandonné au départ.",
	"ordre_titre": "Ordre de marche · %s",
	"ordres": {"": "En colonne", "ag": "Avant-garde", "nuit": "De nuit"},
	"ordres_aide": {
		"": "Retour à la vitesse normale.",
		"ag": "Avant-garde et arrière-garde : −8 % de vitesse, mais la colonne ne se laisse pas surprendre (embuscade ×1,1 au lieu de ×1,35) et se défend mieux en marche.",
		"nuit": "Marche de nuit : +20 % de vitesse, fatigue +5 par jour ; attaque surprise (+12 %), mais une embuscade la frappe deux fois plus fort.",
	},
	"ordres_court": {"": "allure ordinaire", "ag": "−8 %, pas de surprise", "nuit": "+20 %, fatigue +5"},
	"passer": "%s   ·   %s",
	"guet_titre": "Embuscade et bataille",
	"embuscade": "Tendre une embuscade",
	"embuscade_on": "En embuscade   ·   la lever",
	"embuscade_aide": "L'armée se cache (forêt, montagne, marais, col) : une colonne ennemie qui tombe dessus combat à ×1/1,35 (×1/1,5 de nuit, ×1/1,1 si elle a une avant-garde). Annulée dès qu'elle bouge.",
	"embuscade_non": "Embuscade : possible seulement à l'arrêt en forêt, en montagne, dans un marais ou près d'un col.",
	"refus": "Refuser la bataille",
	"eclaireurs": "Envoyer les éclaireurs   ·   départ immédiat",
	"eclaireurs_aide": "Quatre patrouilles poussent jusqu'à 125 km et signalent l'ennemi ; une sur deux est interceptée si elle tombe dessus. Douze jours entre deux sorties.",
	"eclaireurs_non": "Éclaireurs : %s.",
	"veille": "Surveiller les environs",
	"veille_on": "Surveille les environs   ·   révoquer",
	"veille_aide": "Mission : les éclaireurs repartent d'eux-mêmes dès qu'ils sont prêts.",
	"refus_on": "Refuse la bataille   ·   y renoncer",
	"refus_aide": "Si l'ennemi l'attaque, l'armée tente de se dérober (≈65 %, mieux avec de la cavalerie, moins si elle est épuisée) : fatigue +20, et elle recule de 25 km.",
}
