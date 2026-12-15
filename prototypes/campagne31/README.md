# V31 · Campagne Godot 4

Branche de travail isolée pour la migration de BRAVE NEW WORLD. La campagne de référence
est celle de main à 774dfb09fd1e63f4fbdc2c27f1a1a9657a8accd7. France, 1er mars 1607.
Les pages de jeu, le lanceur, les clés de sauvegarde et le prototype de bataille
de la plaine du Pô restent inchangés. Aucune publication Windows.

## Parcours jouable

Voir [JOUER.txt](JOUER.txt). Le joueur commence en pause à Paris. Il peut parcourir
l'Europe, suivre un général, comparer des destinations avant de s'engager, détourner
une colonne, engager une compagnie à solde fixe, enregistrer et reprendre son essai.
Deux armées françaises, 20 villes de destination françaises au départ, 40 jours au
maximum. Une bataille ou une fin de partie interrompt l'expérience.

## Partage des responsabilités

- Godot 4.7.2 standard exécute la scène 2D, le déplacement au bouton central,
  le zoom continu de 0,38 à 64, la sélection, les couches de terrain, le voile,
  les localités, les colonnes et les commandes. La caméra travaille en coordonnées
  nord relatives à Paris. Les kilomètres LAEA restent du côté de la simulation.
- Le processus enfant Node ouvre l'édition hors ligne dans un Chromium isolé
  sans réseau. Seule cette page en mémoire reçoit l'accès de test. La liaison
  échange du JSON version 1 sur les flux standard privés. Aucun port en écoute.
  Les requêtes de marche ne transmettent que des identifiants. Le jeu contrôle
  le général, la destination et le trajet, puis appelle plan, order et tick.
  Pas de double horloge. Une journée vaut 18 s à ×1, découpée en 64 pas.
- Les vues précalculées sont des couches du jeu de référence, exportées avec
  atlas.cjs sans interface, troupes, pluie, noms de villes ni brouillard. Les noms
  des pays sont intégrés au niveau politique. Les bâtiments et le relief restent
  des images 2D. Le navigateur peut préparer d'autres secteurs à la demande.
  Le cache additionnel garde huit cadres au plus. Il peut rester du flou aux
  raccords ou le temps de préparer le nouveau secteur. L'éclairage est fixé à 9 h.
- Les empreintes du champ de vision viennent de vsMask et les contacts de visOfArmy.
  Le rendu du masque utilise une approximation affine locale. Les garnisons,
  les flottes, la diplomatie et les batailles ne disposent pas encore de leur
  interface native. Pas de multijoueur Godot ni d'import de sauvegardes personnelles.
- Le marché n'est initialisé qu'à son ouverture, comme en campagne. Les engagements
  utilisent libres.signer. Le point de reprise local de l'essai contient le JSON du
  jeu, la caméra, le général et le journal. F5 remplace ce point. F9 le recharge.
  Les données d'essai livrées ont été créées sur des profils vierges.

## Reproduire depuis la racine du dépôt

Installer Playwright 1.63.0 dans outils/controle et son Chromium headless shell,
avec Node 22. Préparer le répertoire de dépendances décrit par installeur/preparer_jeu.py.
Définir NODE_PATH vers outils/controle/node_modules, BNW_NODE vers le binaire Node,
BNW_MONDE vers une édition **de test** hors ligne et BNW_MESURES vers un dossier neuf.
Godot utilise le mode de compatibilité OpenGL. Pour les essais, isoler aussi APPDATA
et LOCALAPPDATA. Les tests graphiques demandent une surface de rendu hors écran.

```sh
python3 outils/assembler.py --verifier
python3 outils/hors-ligne.py "$VENDOR" "$BNW_MONDE"
node prototypes/campagne31/outils/reference.cjs
# Facultatif, recrée les couches de terrain et les captures de référence
node prototypes/campagne31/outils/atlas.cjs
"$GODOT" --path prototypes/campagne31 --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy -- --controle
node prototypes/campagne31/outils/valider.cjs
"$GODOT" --path prototypes/campagne31 --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy -- --mesure
node prototypes/campagne31/outils/bilan.cjs
```

Pour le paquet de développement Windows, utiliser outils/portable.py --help
dans ce répertoire. Fournir le moteur Godot standard, Node avec sa licence,
les deux paquets Playwright, le répertoire des navigateurs Playwright et les
fichiers Godot-LICENSE.txt et Godot-Tiers.txt (licence et avis du moteur).
La copie de travail n'embarque pas les exécutables dans Git.

## Première comparaison locale

Windows, Core i9-13900HK, RTX 4090 Laptop, OpenGL 3.3, pilote 621.40.
Trois séquences composites de 60 s par moteur, 1 600 × 900. Le fichier parcours.json
indique le temps en millisecondes, la cible de zoom puis la vitesse. Les deux
marches commencent à 31 s. La pluie est injectée au départ. Les captures sont
réalisées à part. Les séries brutes et le calcul sont dans mesures et outils/bilan.cjs.

| Intervalle observé à vitesse ×1, deux colonnes | Chromium 153 | Godot 4.7.2 |
| --- | ---: | ---: |
| Médiane | 16,8 ms | 16,7 ms |
| 95e centile | 47,1 ms | 18,5 ms |
| 99e centile | 76,4 ms | 20,2 ms |
| Maximum | 160 ms | 21,7 ms |
| Au-delà de 33,4 ms | 108 / 1 447 | 0 / 1 800 |

Le navigateur est mesuré au rappel suivant un dessin et Godot en fin de rendu,
avec une limite de 60 images/s. Ces sondes internes ne mesurent pas la présentation
physique à l'écran. Le navigateur recompose le décor, tandis que Godot utilise un atlas
résident et moins de couches animées. Les moteurs ont été mesurés successivement.
L'intervalle entre envoi et lecture de la réponse d'un ordre inclut l'attente
de la trame suivante. La séquence chronométrée et le contrôle de l'arrivée sont
distincts. L'arrivée de Sully a été rejouée au pas exact avec les deux généraux.

## Contrôles complémentaires

Les mesures ci-dessus concernent la première série. Le déplacement des deux
colonnes est ensuite interpolé entre les deux derniers relevés reçus, sans prédire
le pas suivant. Une pause aligne immédiatement les silhouettes sur le relevé exact.
Dans l'édition portable, à ×64 et vitesse ×1 sur 2,5 s, 136 intervalles sur 152
montrent une avancée supérieure à 0,001 pixel. Le déplacement maximal mesuré est
de 0,712 pixel. Le test de pause a réussi. Voir mesures/verification.json.

Le test de référence à trois étend deux-monde.js à un second invité espagnol
par la liaison locale de test. Les trois pages de campagne ont la même date au
jour 32 et l'hôte a reçu les ordres anglais et espagnol. Ce contrôle concerne
le jeu Web. Le résultat figure dans mesures/trois-monde.json.

La priorité suivante est d'importer les secteurs géographiques et les couches
manquantes, de vérifier les raccords en mouvement puis de mesurer à détail égal.
La stabilité du jeu complet et les sauvegardes historiques restent à qualifier.
