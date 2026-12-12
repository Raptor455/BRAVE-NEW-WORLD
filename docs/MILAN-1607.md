# La solde ou les vivres • Terrain de référence

Premier essai indépendant du lot 1, à partir de eb91e8a. Aucun nouveau scénario dans le menu. Le test s’exécute dans un contexte Chromium vierge et ne lit pas le profil du joueur.

## Rejouer

Après les préparatifs du contrôle navigateur du dépôt, lancer `node outils/controle/controle.js seul=milan`. Le test fixe la graine 16070301 uniquement pendant la création de la campagne espagnole. La simulation qui suit reste inchangée. Le dossier local outils/controle/rapport reçoit la sauvegarde générée, les mesures et trois captures centrées sur Milan.

La [sauvegarde témoin](../outils/controle/fixtures/milan-1607.json) a été produite par le jeu sur Linux, Playwright 1.63.0, Chromium 131, 1 600 × 900. Deux créations indépendantes ont donné le même SHA-256 `f72977480318ca59da99ed6fc1d229e7a29364ecbae21225ffe715b89afb0979`. Le contrôle compare les données utiles après migration par le jeu, sans imposer l’ordre des propriétés JSON. Au jour 0, le trésor espagnol vaut 900, la garnison de Milan compte 9 000 hommes et sa réserve vaut 70 dans le modèle. Ces valeurs appartiennent au jeu.

## Ce que la simulation confirme

- Milan appartient à l’Espagne, avec garnison. La [notice de la Région Lombardie](https://lombardiabeniculturali.it/architetture/schede/1A050-00073/) documente l’enceinte espagnole de Milan. Elle ne valide pas les trajets de ce test.
- Une seule piste du graphe relie directement Milan à une autre ville, Nice. Le planificateur rejoint aussi la ville depuis deux points libres sur 45,46° N. À l’ouest (9,02° E), le trajet prend 1,449 jour. À l’est (9,36° E), il prend 1,449 jour après arrondi. Chaque chemin atteint le centre sans blocage. Ils ne constituent pas deux routes historiques reconnues et leurs coûts ne suffisent pas à différencier les choix.
- Le sommet de polyligne de fleuve le plus proche dans les données est sur le Pô, à 20,22 unités kilométriques de la projection. Cette distance ne mesure pas la berge réelle. Ne pas dessiner un fleuve au pied de la ville. Prévoir une étape distincte au sud pour le franchissement, ou revoir le choix du site.
- Aux zooms 0,58, 1,1 et 3, le pointage retrouve Milan et le nord se situe au-dessus. L’erreur de retour écran vers simulation est inférieure à 0,001 unité.

La prochaine étape est de documenter le passage et les deux voies avant de fixer le lieu de bataille. Le test ne valide ni les tarifs du marché ni les conséquences d’une décision, d’une retraite ou d’une défaite. Pour retirer cet essai, écarter la branche de qualité. Aucun changement des pages ni du format de sauvegarde.

## Contrôle visuel

Même campagne en pause au 1er mars, même centre. Le marqueur de garnison recouvre une partie du nom de Milan au zoom rapproché. Le pointage fonctionne, la lisibilité du libellé reste à corriger. Les noms des bourgs générés ne sont pas des sources historiques.

| 0,58 | 1,1 | 3 |
|---|---|---|
| ![Région](essais-1607/milan-0.58.jpg) | ![Alpes](essais-1607/milan-1.1.jpg) | ![Milan](essais-1607/milan-3.jpg) |
