# Refonte BRAVE NEW WORLD — direction artistique et historique 1607

Demande du directeur : refonte majeure de la campagne, des cartes tactiques, des sièges, des animations, des chargements, du créateur d'armée, des provinces et suppression de l'identité antique. Cette feuille de route remplace les priorités graphiques antérieures, sans promettre une version jouable avant tests.

## 1. Campagne : carte principale nord en haut (#14)
**Direction proposée :** atlas peint réaliste, relief lisible et couleurs naturelles plutôt que surface uniforme ; forêts aux lisières irrégulières, terres cultivées, montagnes ombrées, rivières continues, mer aux profondeurs nuancées. Limiter le bruit graphique aux niveaux de zoom proches. Pas de photo satellite moderne ou de routes contemporaines.
- Garder LAEA comme espace de simulation (km) et introduire une projection d'affichage cylindrique à échelles x/y réglables, nord en haut. Le compromis de proportions visuelles est explicitement accepté ; la vitesse, la distance et le pathfinding ne doivent pas changer silencieusement.
- Un seul adaptateur de conversion monde/écran et écran/monde : clics, survol, sélection, déplacement, routes, villes, provinces, unités, brouillard et caméra. L'atlas 147 est un point de départ, pas la carte principale.
- Le raster existant est généré par outils/carte (ETOPO, Natural Earth, biomes). Vérifier droits, résolution et couverture ; pré-calculer des tuiles visuelles multi-zoom ; cache borné, pas de recalcul complet à chaque frame.
- Audit numérique : avec projection.py (MW=11300), Hambourg x≈9908, Berlin x≈10167, Milan x≈10396, Venise x≈10600, Rome x≈10837, Naples x≈11022, Palerme x≈11125. Ces points sont dans le rectangle théorique ; la Sicile orientale (15,3°E, 37,5°N) atteint x≈11299. Les données 110 contiennent déjà plusieurs villes allemandes et italiennes. Il faut contrôler les tuiles et la jouabilité, pas supposer que l'Europe est absente ou intégralement disponible. Prévoir marge à l'est, couverture de toute l'Allemagne historique visée et péninsule italienne avec Sicile, sans rogner les Amériques. Toute extension des dimensions exige un contrôle des métadonnées, des index de tuiles, des sauvegardes et de la navigation.
- Test d'acceptation : projection aller-retour, cohérence clic/cible à plusieurs zooms, routes terrestres et maritimes, villes aux bords, captures réelles, comparaison de temps de frame et mémoire sur même machine.

## 2. Provinces et frontières (#20)
Le bloc 011 attribue actuellement les parcelles à la ville la plus proche par voie terrestre, avec bruit. Ce n'est pas un atlas politique de 1607.
- Séparer territoires historiques (juridictions, souveraineté) des provinces jouables (administration, recrutement, contrôle). Définir identifiants stables et correspondance vers les villes et propriétaires.
- Géométrie sourcée, adaptée aux côtes et au relief lorsque justifié. Enclaves et territoires discontinus autorisés ; pas de frontière moderne plaquée. Saint-Empire et péninsule italienne : plusieurs États, principautés et villes, pas deux États-nations modernes. Reconstituer également les territoires de l'Atlantique, les implantations coloniales et les zones d'influence autochtones, sans présenter leurs limites incertaines comme des frontières fixes.
- Les sources de 1600 ne prouvent pas l'état exact de 1607. Documenter corrections datées et niveau de confiance. Euratlas (https://www.euratlas.net/history/europe/index.html) et catalogue NYU (https://geo.nyu.edu/catalog/harvard-euratlas-1st-level-div-1600) sont des pistes de référence, pas une autorisation de redistribuer des vecteurs propriétaires. Aucun achat ni import sous licence incompatible.
- Contrôles : géométries valides, absence de chevauchements non intentionnels, cohérence ville/province/propriétaire, migration des sauvegardes et contrôle militaire dynamique.

## 3. Cartes tactiques (#16)
Un contrat versionné transmet un échantillon local du relief de campagne, type de sol, eau, routes, végétation, agglomérations, saison si disponible, et graine déterministe. Les détails inventés à l'échelle tactique doivent être cohérents avec ces données, pas présentés comme une reconstitution exacte. Même palette et éclairage que la campagne ; terrain lisible et formations carrées conservées.
Premier lot : prairie/forêt et rivière ; puis montagne, littoral, villes et forts. Tester passages, collisions, zones de déploiement, sélection, IA, multijoueur et résultat retourné à la campagne. Coordonner la PR #12.

## 4. Sièges (#21)
Cartes spécifiques selon lieu et période : remparts médiévaux encore en service, forteresses bastionnées, forts en terre ou bois. Définir portes, fossés, ouvrages, bâtiments et accès ; différencier fortifications historiques et génération générique. Représenter le siège en campagne et en bataille avec état persistant, garnison, ravitaillement, progression, reddition et secours. Prototype d'un site documenté avant généralisation. Ne pas fusionner avec #12 sans examen des recouvrements.

## 5. Animations de campagne (#17)
Inventaire des sprites, symboles et scènes antiques, notamment camps et sièges. Nouvelle grammaire visuelle : piques, mousquets, cavaliers, pièces d'artillerie et attelages, navires à voiles, convois, tentes, fumée, villages et villes adaptés aux cultures. Variantes de tenue et d'équipement selon région et date. L'animation ne modifie pas les règles. Contrôler rendu à zoom proche et éloigné, coût CPU/GPU et cohérence avec bataille.

## 6. Chargements (#22) et atelier (#23)
Chargements : abandon des fresques à figures noires, anecdotes puniques et images antiques ; peintures/gravures d'inspiration début XVIIe siècle, texte et crédits exacts. Référence artistique : catalogue du Rijksmuseum (https://www.rijksmuseum.nl/en/research/collection-catalogues/dutch-paintings-of-the-seventeenth-century), notamment Le siège de Jülich 1621–22 (https://www.rijksmuseum.nl/en/collection/object/The-Siege-of-Julich-1621-22--c6bcd1164a9697907f30e89688c04ce5), œuvre du domaine public ; une scène postérieure à 1607 doit être datée ou utilisée comme inspiration seulement. Pas de téléchargement d'actif sans vérification des droits.
Atelier : construire des régiments de piquiers, arquebusiers, mousquetaires, cavaliers et batteries, plus unités culturellement spécifiques. Aperçu, armes, armures, bannières, effectifs, coût et recrutement issus du contrat Pike & Shot. Pas de légionnaires/vélites comme options actives du scénario. Tester création, sauvegarde et passage en bataille.

## 7. Identité exclusive BNW (#24)
Le titre de campagne 000, LISEZ-MOI.md, atelier 003, écrans 001/083 et d'autres modules contiennent encore l'identité romaine/punique. Inventorier chaînes affichables et parcours antiques dans tous les modes, y compris naval, interface et application Windows. Supprimer leur exposition au joueur, migrer les mécanismes actifs si nécessaire, puis retirer le code mort après tests. Ne pas supprimer Rome (toponyme italien) ni Carthagène des Indes. Ne pas renommer des clés de sauvegarde/réseau au hasard. Le README de cette PR est une première correction, pas une migration achevée.

## Séquence de livraison
1. P0 : référence de qualité #18, adaptateur cartographique #14, schéma provinces #20, inventaire identité #24.
2. P1 : prototype de carte détaillée, premiers territoires documentés, contrat terrain #16 ; en parallèle chargements #22 et atelier #23 sur fichiers distincts.
3. P1 : animations #17, sièges #21, intégration tactique, suppression finale des parcours antiques.
4. Validation intégrée : assemblage, tests navigateur et sauvegarde, multijoueur, performances, captures, validation Windows #19. Aucun changement de VERSION.txt ni publication avant validation.
Les choix esthétiques précis sont des propositions ; captures de prototypes à valider. Aucun agent n'est démarré par la création des tickets et branches.
