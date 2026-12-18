extends RefCounted

# Textes de l'écran de départ (F4), repris de l'écran « Nouvelle campagne »
# de la V250 (depart.gd), regroupés pour la traduction.

const T := {
	"bandeau": "B R A V E    N E W    W O R L D",
	"titre": "Nouvelle campagne",
	"modes": {"couronne": "Puissances", "quebec": "Québec guidé", "capitaine": "Capitaine"},
	"quebec_absent": "Québec guidé revient avec le chantier « Québec guidé 1608 ».",
	"choisir": "CHOISISSEZ UNE PUISSANCE",
	"tresor": "TRÉSOR",
	"or": "%d or",
	"date": "1er MARS 1607    ·    %s",
	"compagnie_libre": "COMPAGNIE LIBRE",
	"difficulte": "Difficulté",
	"niveaux": {"facile": "Facile", "normal": "Normal", "difficile": "Difficile"},
	"aide_niveaux": {
		"facile": "Les autres puissances perçoivent 20 % de moins. Vos chances en bataille augmentent.",
		"normal": "Revenus et chances de victoire suivent les règles ordinaires de la campagne.",
		"difficile": "Les autres puissances perçoivent 25 % de plus. Les batailles serrées vous sont moins favorables.",
	},
	"carriere": "UNE CARRIÈRE INDÉPENDANTE",
	"capitaine": [
		["couronne", "Capitaine", "Choisissez votre nom, vos couleurs et votre ville de départ."],
		["marche", "Quartiers", "Partez d’une ville d’Europe ou d’un port ouvert sur l’Atlantique."],
		["journal", "Contrats", "Les puissances restent autonomes. Vous choisissez qui servir."],
	],
	"capitaine_titre": "36 hommes, 85 or et 12 jours de vivres",
	"capitaine_texte": "Gardez de quoi payer vos hommes et nourrir la compagnie. Un contrat lointain peut rapporter davantage, mais la marche coûte des vivres.",
	"retour": "Retour à la carte   ·   Échap",
	"aide_couronne": "Tab   ·   Parcours         ↑ ↓   Puissance         ← →   Difficulté",
	"aide_capitaine": "Tab   ·   Changer de parcours         ← →   Difficulté",
	"commencer": "Commencer",
	"creer": "Créer la compagnie",
	"question": "Commencer une nouvelle campagne ?",
	"detail": "La progression non enregistrée sera perdue. Vos sauvegardes sont conservées.",
	"annuler": "Annuler   ·   Échap",
	"jouer": "Jouer   ·   %s",
	"creer_capitaine": "Créer le capitaine",
	"debut_couronne": "Vous gouvernez %s. Espace lance le temps, G ouvre le Gouvernement, F1 l'aide.",
}

# Registre initial du scénario 1607 (blocs 100 et 101) : souverain, trésor,
# chef de guerre, titre et accroche, comme dans la V250.
const RANGS := {
	"fra": ["Henri IV", 700, "Sully", "De l’Acadie au Saint-Laurent", "Consolidez les finances de la France. À Port-Royal, Champlain cherche un appui pour s’établir sur le Saint-Laurent."],
	"ang": ["Jacques Ier", 600, "Horace Vere", "Les colons de Jamestown", "La paix de Londres laisse le champ libre en Virginie. Soutenez les colons de Jamestown et négociez avec les Powhatans."],
	"esp": ["Philippe III", 900, "Ambrogio Spinola", "La trêve de Flandre", "Les convois d’argent des Indes financent votre empire. Profitez du cessez-le-feu avec les Provinces-Unies pour ménager le trésor."],
	"hol": ["Maurice de Nassau", 800, "Maurice de Nassau", "Les marchands d’Amsterdam", "Négociez la paix avec l’Espagne ou gardez vos troupes en Flandre. En mer, ouvrez de nouveaux débouchés aux marchands."],
	"por": ["Philippe II de Portugal", 450, "Cristóvão de Moura", "Les routes du sucre", "Sous le même roi que l’Espagne, Lisbonne conserve ses flottes et ses comptoirs. Protégez les cargaisons de sucre venues du Brésil."],
}
const NOMS := {"fra": "France", "ang": "Angleterre", "esp": "Espagne", "hol": "Provinces-Unies", "por": "Portugal"}
const CAPITALES := {"fra": "paris", "ang": "londres", "esp": "madrid", "hol": "amsterdam", "por": "lisbonne"}
