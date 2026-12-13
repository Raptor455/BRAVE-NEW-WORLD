# Campagne 1607 · Lumière et atmosphère

Sur la carte du monde, rapprocher la caméra d’un port et ouvrir **☼** près du zoom. Choisir **Aube**, **Midi**, **Crépuscule** ou **Nuit** pour conserver un éclairage fixe. **Horloge du jeu** retrouve le cycle automatique. Le réglage reste local à la session. Il ne change ni la date, ni le vent simulé, ni la visibilité stratégique.

![Menu de lumière dans la campagne espagnole de mars 1607](littoral-1607/commande.jpg)

## Naples du matin au soir

La longitude décale l’heure locale. La latitude et la saison modulent la hauteur apparente du soleil. Les ombres se refroidissent quand le jour baisse, les reflets se déplacent sur la rade et les fenêtres s’allument. Le cycle automatique s’atténue aux vitesses élevées pour éviter les alternances brusques. La carte stratégique conserve son rendu à faible zoom.

![Naples à l’aube et de nuit au zoom 110](littoral-1607/naples.jpg)

## Le large et les quais

Le vent de la carte et les tempêtes existantes font varier la houle, le roulis et la pluie. Une brume graphique se forme le matin. Des pêcheurs travaillent à quai, des portefaix transportent des caisses et de petites embarcations circulent entre les voiliers. Des oiseaux survolent les ports et des bancs de poissons apparaissent près de la surface. Les barques de pêche se mettent à l’abri dans le gros temps.

Les flûtes, les voiles latines et les pavillons des cinq puissances sont stylisés pour rester lisibles. Les reliefs de sable, les rochers et les salines illustrent les paysages du littoral. L’emplacement des bassins de Sanlúcar est une composition visuelle. Les éléments graphiques n’ajoutent ni produit commercial, ni obstacle à la navigation.

![Quai de Naples à midi, de la V19 à la V20](littoral-1607/quai.jpg)

![Tempête de démonstration à Barcelone au zoom 110](littoral-1607/barcelone.jpg)

Ces images proviennent du canevas de campagne en mars 1607, scénario Espagne, écran de 1 600 × 900, nord en haut. Les plans de Naples sont au zoom 110 avec un recadrage sur les quais pour la troisième image. Une tempête identique est placée dans les deux sessions de test à Barcelone. Les vues jouables suivent la météo de la partie.

## Mise en œuvre et vérifications

- Le bloc 183 produit l’éclairage, la météo visuelle, les détails des rives et des ports et le réglage de la caméra. Les blocs 181 et 182 fournissent les bâtiments, les coques et le dessin côtier. Les reflets utilisent le contour lissé des terres du jeu.
- Les blocs 024 et 025 placent l’éclairage sous les noms des villes. Le bloc 064 garde les symboles des tempêtes sur la carte stratégique et dessine les caboteurs à grande échelle. Les règles de navigation et les données sauvegardées sont conservées.
- Les dessins sont procéduraux. Les captures viennent du jeu. Aucun nouveau paquet graphique externe.
- Vérifier les pages avec `python3 outils/assembler.py --verifier`. Le scénario `node outils/controle/controle.js seul=paysages` contrôle les heures fixes, la stabilité à l’arrêt, les variations de pluie et l’intégrité des données. Le contrôle `seul=1607` couvre les cinq départs, soixante jours par nation et une bataille.

Une mesure locale sur canevas logiciel de 1 600 × 900 donne 13,6 ms à midi, 18,5 ms à l’aube et 13,5 ms la nuit pour les seules couches d’atmosphère en mouvement à Naples. Il s’agit des médianes de vingt dessins après quatre passages de préparation, avec lecture d’un pixel. La fréquence du jeu complet dépend aussi des tuiles, des unités, de la projection et du matériel.
