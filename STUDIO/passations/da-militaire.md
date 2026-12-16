# da-militaire

2026-12-16T08:52:25+00:00
Branche art/da-militaire · HEAD 8f77a21
Périmètre réservé prototypes/campagne31/armees.gd, prototypes/campagne31/art_militaire, prototypes/campagne31/bataille.gd
État Git à la clôture (avant ajout de cette fiche)
~~~
Propre
~~~

## Fait
DA-M03 sur 525cca8. Pions, escortes, colonnes, camps, carrés, rangs et frise de siège. Réservations complémentaires closes pour atlas_militaire.gd, etat_major.gd, registre_batailles.gd et outils/essai_atlas_militaire.gd.

## Reste
Mesurer les performances en grande bataille et vérifier la compatibilité en jeu après intégration autorisée.

## Decision
Dessin Godot original et planches existantes. Symboles sans modification des ordres et de la simulation. Aucune fusion.

## Tests
Studio rapide 2/2. Essai atlas avec --atlas, carte56, tactique91 et --campagne, campagne60, masque110, contrôles batailles, côtes, ordres91 et registres réussis. Portable hors ligne ouvert via Jouer.cmd, contrôle complet réussi. Galerie locale DA-M03, 9 paires, France 1er et 6 mars 1607.

## Limite
Lot interrompu sur valider-armees.cjs qui attend deux chefs. Essai V35 encore en échec sur les trois mêmes assertions. Le comparatif valider.cjs requiert --controle dont le clic fixe sur Lesdiguières atteint Champlain. Camp et frise symboliques. Pas de profil multijoueur testé.

## Suite
Revoir les tests historiques avec le fil mécanique. La branche b5c0879 corrige déjà valider-armees.cjs. Garder les petits carrés et les enseignes personnalisées.

## Exécutions locales pendant la réservation

Les contrôles enregistrés peuvent précéder les dernières modifications.
- 2026-12-16T08:41:03+00:00 · 525cca82 · 2 réussis sur 2 enregistrés · 0.5 s
- 2026-12-16T08:43:02+00:00 · 525cca82 · 2 réussis sur 2 enregistrés · 0.4 s
- 2026-12-16T08:43:04+00:00 · 525cca82 · 2 réussis sur 3 enregistrés · 13.9 s
