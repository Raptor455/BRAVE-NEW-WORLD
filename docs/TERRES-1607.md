# V21 · Les campagnes au fil des heures

Ouvrir la campagne de 1607 avec l’Espagne, se rapprocher d’une ville puis essayer le bouton **☼**. Le réglage modifie la lumière locale. La saison et la pluie suivent le calendrier de la partie.

## Du village à la bataille

Les arbres et les bâtiments projettent des ombres orientées selon le soleil. Les cheminées fument et les fenêtres s’allument à la tombée de la nuit. Les noms et la sélection des villages passent au-dessus du voile nocturne.

![Moulin près de Milan à 22 h, même cadrage à 111 pixels par km, V20 puis V21](terres-1607/Nuit.jpg)

Dans une bataille solo issue de la carte du monde, le jeu transmet l’heure, la luminosité, l’humidité, le couvert nuageux et le relief local. La commande de lumière permet de choisir le matin, le midi ou le soir, puis de revenir au ciel de campagne. Les batailles autonomes et les parties multijoueurs conservent leur mode habituel.

![Place du village, lumière par défaut en V20 puis aube dans la V21](terres-1607/Bataille.jpg)

![Test nocturne à 22 h, les fenêtres suivent la projection des façades](terres-1607/Clocher-V21.jpg)

Ces deux captures de bataille utilisent le terrain témoin de l’Aufide, des décors flamands et des conditions lumineuses de démonstration. La caméra est à une distance de 66, avec une inclinaison de 33°. Les deux captures de la première paire utilisent les mêmes positions et le même cadrage.

## La terre après la pluie

La brume est plus épaisse dans les creux du relief mesuré. Les ombres des nuages se déplacent sur les parcelles. Le passage des averses locales et des dépressions maritimes imprime une trace humide qui s’atténue en douze heures de jeu. L’effet est calculé à partir de la date et du lieu, sans historique ajouté à la sauvegarde.

![Bilbao, 6 h 33, zoom 30](terres-1607/Vallee-V21.jpg)

![Même pont sur la route de Crémone, après une averse puis une fois le sol sec, zoom 115](terres-1607/Chemin.jpg)

## Du semis aux chaumes

Les deux cartes partagent les textures de cultures. Les rangs de printemps se referment en été. Des gerbes apparaissent après la coupe sur certaines parcelles de la campagne. L’hiver éclaircit les sillons et dégarnit les vignes. Les rendements, les temps de déplacement et les règles de combat restent inchangés.

![Lombardie au printemps et en été à midi, zoom 75](terres-1607/Saisons.jpg)

![Même vue à l’automne, avec les gerbes groupées en bord de champs](terres-1607/Moisson-V21.jpg)

## Vérification et coût du rendu

Les images viennent des canevas de jeu. La campagne de référence commence avec l’Espagne en 1607, avec le nord en haut. Les captures comparatives fixent le lieu, le zoom et le tirage initial. Les saisons et les heures sont avancées uniquement dans la session de test.

| Vue | V20 | Première passe V21 | V21 après mise en cache |
| --- | ---: | ---: | ---: |
| Moulin de Lombardie, zoom 111 | 68,0 ms | 87,9 ms | 71,8 ms |
| Bilbao, zoom 30 | 69,3 ms | 188,8 ms | 95,9 ms |

Temps médian d’un appel de dessin complet à 6 h 33. Chaque série comprend cinq appels de préparation puis 31 mesures en avançant la date de 1/1 200 de jour par image, caméra fixe, tuiles chargées et simulation en pause. Chromium sans interface, 1 600 × 900, facteur de pixels de 1. La charge de la machine partagée peut varier. Ces temps locaux ne prédisent pas la fréquence sur un ordinateur de jeu.

Les ombres des arbres et les ornières occupent deux calques de résolution bornée. Le rendu réutilise ces calques tant que les tuiles, la vue et, pour les ombres, la direction quantifiée du soleil restent identiques. La brume et le couvert nuageux continuent d’évoluer. Les zones très boisées restent plus coûteuses que dans la V20.

Les contrôles sont exécutés localement avec Node 24.24.0 et Playwright 1.62.1. Les commandes de référence sont les suivantes.

- `python3 outils/assembler.py --verifier` vérifie la concordance entre les sources et les deux pages.
- `node outils/controle/controle.js seul=paysages` vérifie le retour à la même date, le séchage après la pluie, le relief et les quatre textures saisonnières.
- `node outils/controle/decors1607.js` vérifie la pluie, les fenêtres éclairées, le cycle des heures et la stabilité des formations.
- `node outils/controle/controle.js seul=1607` couvre une bataille et soixante jours pour chacune des cinq puissances. Cette passe a précédé les derniers ajustements de cache et des fenêtres nocturnes.

Les textures et effets de cette version sont procéduraux. Ils emploient le relief et les implantations déjà présents dans le projet. Aucun nouveau jeu de données ni actif tiers n’est ajouté.
