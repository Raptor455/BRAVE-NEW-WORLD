extends RefCounted

# Livre de campagne (F1), regroupé pour la traduction. Six leçons, réécrites pour
# les écrans du jeu actuel sur le modèle de l'ancien livre (jeu/livre.gd) :
# [titre, signe, leçon, principe, conséquence, trois gestes, prudence, bouton, écran].
const T := {
	"titre": "Livre de campagne",
	"sous_titre": "Six leçons pour prendre la campagne en main",
	"essayer": "Essayer · %s",
	"pied": "F1 ou Échap pour fermer  ·  ← → changer de chapitre  ·  ? les touches",
	"gestes": "En trois gestes",
	"chapitres": [
		["La compagnie", "compagnies", "Les gages d'Amiens",
			"Une compagnie vit de ses contrats : la paie tombe chaque semaine, les hommes la suivent.",
			"Sans paie, les recrues partent et le renom baisse.",
			["Ouvrez la Compagnie avec G.", "Lisez les offres et signez un contrat.", "Surveillez la caisse et la troupe au fil des jours."],
			"Rompre un contrat coûte du renom.", "la Compagnie", "gouvernement"],
		["Les armées", "marche", "La route de Rouen",
			"Une colonne avance au rythme de ses unités les plus lentes, de préférence sur les routes.",
			"Une marche forcée gagne du temps au prix de la fatigue et des traînards.",
			["Cliquez votre armée pour la choisir.", "Faites un clic droit sur une ville : le tracé s'affiche.", "Entrée donne l'ordre, Q force l'allure, H fait halte."],
			"Échap écarte le tracé sans rien ordonner.", "la revue des armées", "armees"],
		["Les vivres", "fiche", "Le pain de la troupe",
			"Une armée porte une vingtaine de jours de vivres ; elle fourrage en passant et souffre en pays ruiné.",
			"Affamée, elle fond chaque jour ; une ligne d'approvisionnement la soulage.",
			["Ouvrez les armées avec N.", "Lisez les jours de vivres de chaque armée.", "Ramenez-la sur vos terres ou en garnison avant la disette."],
			"L'hiver et les cols usent davantage.", "les armées", "armees"],
		["Le temps", "journal", "Au fil des jours",
			"Le temps passe à trois vitesses ; les dépêches arrivent en billets à droite de la carte.",
			"Choisissez quelles nouvelles arrêtent le temps : la guerre le fait déjà.",
			["Espace met en pause, 1 2 3 règlent la vitesse.", "Ouvrez le Journal avec U, puis Pauses.", "Cochez les rubriques qui doivent suspendre la campagne."],
			"Une bataille du joueur arrête toujours le temps.", "le Journal", "journal"],
		["Les archives", "bureaux", "Les chemins du retour",
			"Le Menu sauvegarde la campagne et la recharge au même point.",
			"Une partie rechargée reprend exactement où elle en était, dépêches comprises.",
			["Échap ouvre le Menu.", "Sauvegarder garde la partie en cours.", "Charger reprend la dernière sauvegarde."],
			"Charger remplace la partie en cours.", "le Menu", "menu"],
		["Les buts", "buts", "La paix d'Utrecht",
			"Chaque couronne poursuit cinq buts historiques, vingt points chacun ; la partie se juge le 11 avril 1713.",
			"Cinq buts tenus avant l'heure permettent de conclure sur un triomphe.",
			["Ouvrez les buts avec F3.", "Cliquez un but pour voir ses villes et ce qu'il rapporte.", "Les échéances donnent le bilan et le prochain relevé."],
			"Une capitale tenue un an par l'ennemi met fin à la campagne.", "les Buts", "buts"],
	],
}
