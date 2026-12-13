# BRAVE NEW WORLD · v233 expérimentale

Travail local sur le prototype 16c3222, base v232 937a3bc. VERSION.txt reste à v232.

## Parcours de vérification

1. Lancer une campagne 1607 puis ouvrir **N ↑**. La planche nord en haut affiche les côtes, l’ombre du relief et les graduations. Survoler une terre ou la mer, puis choisir une ville ou cliquer sur la carte. Les zones sombres hors couverture sont inactives. La carte tactique conserve sa projection et ses distances en kilomètres.
2. En solo, arrêter une armée à terre en Amérique à 35 km au moins des implantations. Reconnaître le site et consulter la diplomatie avant de fonder. Une frontière peut bloquer le projet. Sans cession, une installation en territoire revendiqué coûte six points de relations.
3. Fonder pour 120 or, accueillir 40 habitants pour 80 or puis construire un fort pour 180 or dès 100 habitants. Retrouver le site dans l’atlas. La croissance mensuelle de six habitants peut gagner six habitants par les échanges et deux par une cession. Plafond de 600. Le moulin apparaît à 300, l’atelier à 450. En guerre, un site sans fort perd jusqu’à douze habitants par mois. Le fort ami disponible le plus proche dans les 45 km en reçoit autant que possible. Le reste quitte la simulation.
4. Dans un port possédé, ouvrir **Galion 3D** au chantier. La maquette utilise des volumes projetés sur Canvas. Essayer la pause et la fermeture. Elle ne remplace pas les unités navales.
5. En bataille 2D, dézoomer puis sélectionner une formation. Sous neuf pixels, la couleur du camp et le trait de front remplacent les détails fins.

## Contrôles locaux

```sh
python3 outils/assembler.py
python3 outils/assembler.py --verifier
node outils/controle/communautes.js
# Avec Playwright, Chromium et les dépendances du jeu
node outils/controle/controle.js seul=1607
node outils/controle/controle.js seul=bataille
node outils/controle/controle.js seul=an
node outils/controle/controle.js seul=deux
```

## Mesures exploratoires

Chromium 131 sans écran, SwiftShader, 1600 × 900, autres essais simultanés.
Sur 100 intervalles requestAnimationFrame à vitesse normale, médiane et 95e centile de 50 et 166,7 ms en campagne méditerranéenne après reprise au jour 180, puis 133,4 et 233,4 ms en bataille Pike & Shot. Ces mesures incluent l’attente du navigateur. Refaire sur GPU réel et comparer à v232 à charge égale avant toute conclusion de performance.

À poursuivre sur une branche de travail dédiée avec la projection de la vue détaillée, la synchronisation des communautés et des essais d’équilibrage sur plusieurs années.
