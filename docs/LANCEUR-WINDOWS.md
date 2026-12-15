# Lanceur Windows de Brave New World

## Lanceur V41 · deux jeux au choix

La V41 est la version du lanceur. La campagne d’essai Godot reste en V40.
L’édition portable utilise Classique depuis main `4087844`. Cette révision
évite un recul de calendrier observé lors de la reprise d’une partie avec
le contenu 233.0.36. Le lanceur 233.0.36 garde ce numéro comme seuil pour
les mises à jour stables. Le badge « v233 · main » identifie le contenu inclus.
Après mise à jour, le lanceur indique le numéro reçu depuis le canal stable.

- **Godot** ouvre la France du 1er mars 1607. Choisir le solo ou la
  coopération à deux fenêtres sur un PC. La fermeture de Godot réaffiche
  le lanceur. Un échec de vérification laisse Classique accessible.
- **Classique** ouvre la campagne habituelle, avec ses scénarios, ses
  sauvegardes et le multijoueur. Une installation précédente du lanceur
  reçoit du contenu classique par F10. Elle doit être remplacée séparément
  pour proposer les nouveaux boutons.
- **Sauvegardes et installation** ouvre le dossier des copies Godot et
  permet d’installer le module depuis son ZIP. Le lanceur conserve le profil
  Godot de la V40 pour F5 et F9. Le répertoire des exports du lanceur
  est `Archives Godot` dans le profil Brave New World. Les exports d’une
  édition autonome restent dans son répertoire Archives. Pour transférer
  une partie compatible, utiliser une copie de confiance nommée
  `Importer.json`, puis F2 dans Godot. France solo 1607 hors bataille
  et avant la fin de campagne. Aucun transfert automatique entre moteurs.

### Préparer et contrôler une édition

Le paquet Windows peut rester léger. En l’absence de module il propose
Classique, la sélection d’un ZIP local et le téléchargement facultatif.
Pour préparer le contenu de la copie portable, utiliser
`installeur/preparer_jeu.py` avec `BNW_CANAL=portable`, `BUILD_SHA` égal
à la révision des pages et `BNW_VERSION` égal au numéro du lanceur hôte.
La publication automatique conserve son canal habituel. Le canal portable
ne sert jamais de source pour la mise à jour d’une autre installation.

Pour distribuer une édition complète hors ligne, placer le répertoire
`BNW-V40-Godot` extrait de l’archive de référence sous `resources`,
à côté de `app.asar` dans une copie du lanceur V41. Ne pas copier les
parties d’un joueur. Le fichier `empreintes.json` doit être à la racine
de ce répertoire. Après compilation Windows, vérifier cette copie depuis
son propre répertoire avec `"Brave New World.exe" --verifier-lanceur`.
Ce contrôle hors écran crée un profil temporaire et vérifie les boutons,
les pages de Classique et le paquet Godot livré. Le code de sortie vaut 0
en cas de succès, 1 si le lot est incomplet et 2 en cas de délai dépassé.

Le bouton Télécharger recherche uniquement `BNW-V40-Godot.zip` parmi les
fichiers de la dernière publication stable. Le fichier doit y être joint
séparément. Le workflow habituel ne le publie pas. Sans ce fichier, utiliser
le ZIP local ou l’édition complète. Une reconstruction du ZIP peut changer
son empreinte, même si les sources sont identiques.

Le module `installeur/godot.js` fixe la taille et le SHA-256 de l’archive
ainsi que le SHA-256 du manifeste de cette édition. L’extraction par tar.exe
de Windows suit le contrôle de la copie privée du ZIP. Le lanceur contrôle
ensuite les 3 721 fichiers avant d’activer le module et à chaque lancement.
Le menu ne choisit ni les chemins exécutables ni les arguments. Une
interruption avant activation laisse la version précédente en place.
Le répertoire intégré sert de secours si le lot du profil est illisible.
Prévoir environ 1,1 Go libres pour importer le ZIP. Pour changer d’édition,
il faut mettre à jour les empreintes de référence dans le lanceur.

Les captures ci-dessous documentent le lanceur précédent et ses vérifications.


![Lanceur sur la version stable 233.0.36](lanceur/accueil.jpg)

- Pour commencer sans attendre le réseau, sélectionner **Annuler et rester hors ligne**, puis **Jouer hors ligne**. Le multijoueur requiert toujours une connexion.
- Pour relancer la recherche, utiliser **Vérifier les mises à jour** ou **F10** dans le lanceur. En jeu, F10 rappelle la version et le fonctionnement du lanceur.
- Le menu **À propos** distingue le lanceur installé et le contenu actif. Les numéros peuvent différer. Le contrôle porte sur les pages effectivement livrées.
- Si le transfert échoue ou si le fichier est refusé, le dernier jeu valide reste disponible. Reprendre la recherche retélécharge le paquet.

## Distribution et reprise

Le workflow Windows conserve l’installeur, le fichier latest.yml et la blockmap pour les anciennes applications. Il ajoute **BNW-jeu-v1.asar** à partir du dossier jeu préparé pour la même révision. Cette archive contient la campagne, les batailles, la carte et les dépendances hors ligne. Les préversions ne sont pas proposées. Une version du lanceur ou du moteur Electron lui-même nécessite encore une nouvelle installation.

Pour une ancienne publication sans paquet de contenu, le lanceur peut lire l’archive de l’installeur avec 7-Zip installé dans Program Files. Il télécharge alors l’EXE complet et extrait uniquement son app.asar sans exécuter l’EXE. Seul le répertoire jeu de cette archive est servi. Cette compatibilité a été essayée avec la publication 233.0.36. En l’absence de 7-Zip ou de paquet compatible, la version locale reste jouable.

Le lanceur vérifie la taille et le SHA-256 fourni par GitHub, puis la version, le canal, la révision, les empreintes des trois pages et la présence des ressources essentielles. La source de confiance est le dépôt GitHub. Il n’y a pas de signature indépendante. Le téléchargement n’écrit jamais dans le répertoire d’installation et ne remplace pas le code du lanceur.

Le fichier actif.json dans le sous-dossier contenus-v1 du profil est remplacé à la fin des contrôles. Au démarrage, le lanceur vérifie l’archive active, puis l’archive précédente si nécessaire et conserve en dernier recours le jeu embarqué. Les transferts abandonnés et les archives inutilisées sont nettoyés au démarrage suivant. Le profil et l’origine jeu://app restent identiques. Ne pas supprimer le profil pour réparer le jeu.

## Vérifications sur Windows

Essais sur des copies d’Electron masquées et des profils isolés. La vérification sur GitHub et le téléchargement de la publication 233.0.36 depuis la 233.0.35 ont fonctionné. Le format de contenu seul a été testé séparément avec une réponse locale, une archive réelle d’environ 54,3 Mio et un numéro de test 233.0.37. Ce test ne publie aucune version.

Le premier rendu hors écran pouvait précéder l’horodatage de lecture de la sauvegarde. Le calcul du temps écoulé interdit désormais une durée négative. La comparaison montre la France le 3 mars 1607, vue Stratégie, 1 600 × 900, avec 700 au trésor, 11 368 hommes et 16 200 en réserve.

| Avant la mise à jour de test | Après reprise avec le correctif |
| --- | --- |
| ![France au 3 mars dans la version 233.0.36](lanceur/avant.jpg) | ![Même sauvegarde avec le paquet de test](lanceur/apres.jpg) |

Pour reproduire les contrôles automatisés, lancer les commandes suivantes depuis la racine avec les dépendances du projet. Le workflow d’essai Windows vérifie aussi le passage par **Jouer** avant le menu de campagne.

```sh
python3 outils/assembler.py --verifier
node --test outils/controle/maj.test.js outils/controle/diagnostic.test.js
node outils/controle/controle.js seul=1607
```

Pour vérifier la distribution sur une machine de test, lancer une campagne avec la version précédente, attendre une sauvegarde quotidienne puis quitter. Ouvrir le lanceur et vérifier le numéro obtenu, la reprise et le diagnostic. Relancer sans connexion, interrompre un autre transfert puis contrôler la disponibilité de la copie locale. Tester une publication stable avec le nouveau fichier dès sa première diffusion. Ce dernier essai dépend de la publication.
