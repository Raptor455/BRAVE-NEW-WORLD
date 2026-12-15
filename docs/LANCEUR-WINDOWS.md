# Lanceur Windows de Brave New World

Ouvrir le raccourci **Brave New World**. Le lanceur consulte la [dernière version stable](https://github.com/Raptor455/BRAVE-NEW-WORLD/releases/latest) et applique les mises à jour du jeu avant de proposer **Jouer**. La campagne ne s’ouvre que sur demande. Il n’y a plus de redémarrage programmé pendant la partie ou d’installation à la fermeture.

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
