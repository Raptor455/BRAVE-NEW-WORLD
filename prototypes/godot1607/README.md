# Plaine du Pô • Exercice isolé pour Godot 4.4.1

Ouvrir `project.godot` et lancer avec F5. Espace démarre ou suspend la rencontre. Cliquer sur un carré bleu puis faire un clic droit au sol pour lui donner une destination. Les flèches déplacent la caméra, la molette change le zoom. Les deux groupes rejoignent automatiquement leur adversaire le plus proche en l’absence d’ordre.

## Essai reproductible

Depuis ce répertoire, avec le binaire Godot disponible sous le nom `godot` et des chemins de sortie absolus encore libres, exécuter sous un shell POSIX

```sh
godot --headless --path . -- --test --input="$PWD/exercice.json" --output="$PWD/retour.json"
godot --path . -- --capture="$PWD/plaine.png"
```

Le premier essai simule la rencontre à pas fixe de 1/30 s. L’exercice fourni doit rendre les effectifs bleus [409, 796, 647, 384, 256, 650, 657] et rouges [203, 287, 603, 541, 269, 14]. Le second exige un affichage graphique et produit une capture de la scène en pause.

## Contrat expérimental

- Entrée JSON du bloc campagne 027, versions 1 et 2, objet `st` et deux listes `b.p` et `b.e` de 1 à 15 régiments chacune. Chaque régiment porte un type `t` connu du prototype et un entier `men` de 1 à 100 000. Le libellé `label` est facultatif.
- Sortie JSON du bloc bataille 011 sous forme `{st,res:{win,p,e}}`. Les effectifs correspondent aux indices d’entrée. Les nombres de la charge doivent être représentables en double précision. Les fichiers ne sont écrits que si leur destination est demandée. Aucun accès aux sauvegardes du jeu ni branchement au navigateur. Réserver ces fichiers à des parties d’essai.
- Les couleurs désignent les camps. La carte est une composition procédurale originale et indépendante des données `t`. Les petits carrés emploient des instances 3D dont le nombre suit la proportion d’hommes présents. La comparaison des effectifs actifs tranche après 180 secondes simulées ou dès le retrait d’un camp. Un régiment se retire à 32 % de son effectif initial ou moins et conserve ses survivants.
- Les types et équipements ne changent pas encore la résolution simplifiée. Les formations peuvent se chevaucher. Pas de sièges, de multijoueur ni de fidélité garantie aux résultats de la simulation JavaScript. Ce projet ne fait pas partie de la version Windows et aucun gain de performance n’est établi.

## Mesure graphique

`godot --path . -- --benchmark` lance l’exercice, laisse passer dix images et mesure 60 intervalles entre les signaux `frame_post_draw`. La médiane basse et le 95e centile sont les 30e et 57e valeurs triées. Ce sont des temps constatés par le moteur, pas des mesures isolées de calcul GPU.

Sous Linux avec Godot 4.4.1, Weston, Mesa llvmpipe et OpenGL 4.5 en 1 440 × 900, l’essai à 13 régiments après ajustement du contraste et regroupement des arbres a donné 131,731 ms et 187,713 ms. L’initialisation graphique de cet environnement a produit des signalements de plantage (signal 11) malgré une capture et une mesure abouties. Ne pas extrapoler à Windows ou comparer directement à la carte en pause du navigateur. Le test sans affichage a validé les effectifs attendus, la conservation de l’objet `st` et le rejet d’un effectif négatif sans fichier de sortie.
