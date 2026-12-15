# v118-villages

2026-12-15T22:56:38+00:00
Branche cycle/intendance · HEAD aae7403
Périmètre réservé prototypes/campagne31/villes.gd
État Git à la clôture (avant ajout de cette fiche)
~~~
 M prototypes/campagne31/villes.gd
~~~

## Fait
Carte géographique au zoom de campagne. Faubourgs selon la population et la stabilité des villes, devanture rayée des comptoirs, moulins des ateliers de grain achevés. Les postes passent de la ferme au village à 400 habitants et au bourg à 1 000.

## Reste
Contrôle graphique dans la campagne V120 assemblée avec les données du joueur.

## Decision
Réutilisation des gravures en cache et de quelques toits vectoriels. Les inscriptions, trajets et zones de commande gardent la priorité sur les ajouts. Deux sondes au sol vérifient la terre et les découvertes.

## Tests
Godot 4.7.2 en mode headless avec check-only sur villes.gd et etat_major.gd. git diff --check sans erreur.

## Limite
Sans emplacement libre le décor est retiré. La prévisualisation des routes, la mesure, les vues politique et de terrain laissent la carte lisible sans ces ajouts. Aucune capture de cette branche isolée.

## Suite
Fournir campagne.essor120 par identifiant de ville pour la couronne active. Comparer en jeu à zoom 3 à 5 avec les mêmes coordonnées et une colonie connue.
