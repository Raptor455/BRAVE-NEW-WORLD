extends RefCounted

# Textes de la fenêtre Couronne (F8), regroupés pour la traduction.
# Les huit dossiers et leurs conseils viennent de la V250 (couronnes.gd).

const T := {
	"titre": "Couronne · %s",
	"lecture_seule": "Vous servez ce royaume avec votre compagnie : vous lisez ses dossiers sans les conduire.",
	"dossiers": ["Trésor", "Provinces", "Convois", "Commerce", "Escadres", "Régiments", "Ambassades", "Colonies"],
	"conseils": [
		"Surveillez le mois où la caisse passe sous zéro. G compare les impôts et les édits.",
		"Comparez les villes avant d'investir. Une place assiégée ou occupée passe en tête.",
		"Contrôlez la durée du trajet avant de compter sur un convoi : seule l'arrivée compte.",
		"Les comptoirs et les convois d'Amérique font les recettes du commerce.",
		"Vérifiez les escales avec N. Un navire au port ne protège pas les transports.",
		"Une recrue gagne ses chevrons à l'exercice puis au feu. Le repos rend le moral.",
		"Une ambassade prend du temps. D permet de proposer d'autres traités.",
		"Une pénurie freine l'arrivée des familles. Livrez des vivres avant l'hiver.",
	],
	"ouvrir": "▸ Ouvrir : %s",
	"ecrans": {"gouvernement": "Gouvernement (G)", "commerce": "Commerce", "armees": "Armées et flottes (N)",
		"diplomatie": "Diplomatie (D)", "colonies": "Colonies", "etat_major": "État-major (F10)"},
	"aucun": "Aucun.",
	# Trésor
	"or": "Or : %s écus",
	"solde": "Solde du mois : %+d écus · recettes %d, charges %d",
	"impot": "Impôt : %s",
	"niveaux_impot": {"bas": "bas", "norm": "ordinaire", "haut": "lourd"},
	"commerce_an": "Commerce, douze derniers mois : %s écus",
	# Provinces
	"provinces": "%d provinces · %d lieux",
	"sieges": "Sièges en cours : %d · lieux coupés de leurs lignes : %d",
	"alertes": "À surveiller",
	"calme": "Toutes vos places sont tenues.",
	"province": "%s · %d lieux",
	"province_disputee": "%s · disputée, tenue à %d %%",
	# Convois
	"convois": "Convois en route : %d",
	"convoi": "%s → %s · %d %% du trajet",
	"convoi_aide": "Cargaison de %d écus, arrivée le %s",
	"genres": {"mer": "par mer", "flota": "flotte de l'argent", "canot": "en canot", "caravane": "en caravane", "terre": "par terre"},
	# Commerce
	"recettes_an": "Recettes du commerce sur un an : %s écus",
	"mois_commerce": "Encaissements des derniers mois : %s",
	"comptoirs": "Comptoirs : %s",
	"entrepot": "Entrepôt : %s écus de marchandises",
	# Escadres
	"escadres": "%d escadres · %d navires · %d hommes à bord",
	"escadre": "%s · %d navires · %s",
	"au_port": "au port de %s",
	"en_route": "en route vers %s",
	"au_large": "au large",
	# Régiments
	"regiments": "%d régiments · %s hommes · %d armées",
	"regiment": "%s · %s · %s h · %s",
	"chevrons": ["recrues", "un chevron", "deux chevrons", "vétérans"],
	"livret": "N° %02d · levé le %s",
	"armee": "Armée : %s · moral %d · fatigue %d",
	"nommer": "Nom de tradition : « %s »",
	"origine": "Reprendre le nom d'origine",
	"exercer": "Exercice · %d or (une fois par mois)",
	"conges": "Repos de l'armée · %d or (fatigue et moral)",
	"refus": "Refusé : %s",
	"fait": "Ordre enregistré.",
	"tradition": "%s de %s",
	"rang": ["er", "e"],
	# Ambassades
	"guerres": "Guerres : %d",
	"traites": "Traités en cours : %d",
	"cour": "%s · %s",
	"etats": {"guerre": "en guerre", "paix": "en paix", "alliance": "alliée", "treve": "trêve", "allie": "alliée"},
	"avec_traite": "%s · traité jusqu'au %s",
	# Colonies
	"colonies": "%d établissements · %s habitants · %d forts",
	"colonie": "%s · %s · %s hab.",
	"paliers": {"ferme": "ferme", "village": "village", "bourg": "bourg", "ville": "ville"},
	"famine": " · disette",
}
