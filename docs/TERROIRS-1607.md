# Paysages des batailles rangées de 1607

## Jouer

Ouvrir `Batailles.html` dans le dossier de l’édition hors ligne. Les cinq exercices du 16 mars 1607 sont des rencontres fictives. La France aligne 5 900 hommes face aux 4 945 Espagnols. La composition et la date sont constantes pour isoler l’effet du terrain.

La touche **P** et le bouton **P** ouvrent la reconnaissance. Le survol donne le terrain et l’altitude. Les boutons de repère déplacent la caméra, sans donner d’ordre. **Échap** revient au cadrage enregistré à l’ouverture. **×** ou **P** ferme le panneau en conservant le cadrage. Un saut de caméra interrompt le suivi de régiment. La reconnaissance ne met pas le jeu en pause. **Espace** commande la marche du temps.

| Exercice | Latitude, longitude | Détail à repérer | Effet des nouvelles parcelles |
| --- | --- | --- | --- |
| Pays de Gand | 51,05° N, 3,71° E | Moulin, talus, fossés et prés humides | Pré drainé −12 % |
| Bocage de Caen | 49,17° N, 0,40° O | Ferme, chemin bordé de haies et pommiers | Verger −12 % |
| Plaine de Milan | 45,42° N, 9,08° E | Brique, cyprès et diguettes | Rizière −20 %, vignoble −12 % |
| Guadalquivir | 37,88° N, 4,80° O | Sol sec, rochers et arbres en lignes | Oliveraie et vignoble −12 % |
| Bohême | 49,92° N, 14,35° E | Colombages et clairières | Parcelle de résineux −20 % |

Les valeurs de marche sont des choix d’équilibrage. Elles portent sur la vitesse et concernent les deux camps. Un tronçon de 80 m en rizière demande le même temps qu’un trajet libre de 100 m à vitesse constante, toutes choses égales par ailleurs. Le joueur peut donc préférer un chemin légèrement plus long. Le jeu conserve les autres facteurs de déplacement et le choix des passages de rivière. L’IA ne calcule pas un nouveau détour au seul motif des cultures.

## Origine et fonctionnement

Les terrains de `outils/banc/terroirs-1607.json` proviennent de la carte du projet, via `prj` et `battleTerrain` de la campagne 1607, au jour 15, sans armées pour imposer une autre orientation. Chaque relevé utilise les coordonnées du tableau, les listes d’attaquants et de défenseurs vides et `attMine=true`. La composition est reprise de `prototypes/godot1607/exercice.json`. Les courbes de niveau, les bois, le réseau de routes, les rivières et leurs passages sont issus du jeu. Les maisons, moulins, fossés, cultures et arbres ajoutés sont des dessins procéduraux originaux réalisés avec Canvas et les matériaux existants de `src/commun/terroirs-1607.part`. Aucun relevé cadastral historique n’est revendiqué.

- `022-terroirs-1607.part` choisit une famille visuelle selon les coordonnées et complète les parcelles autour des fermes. Les limites sont approximatives et peuvent déborder sur les régions voisines. La pente oriente les champs. La rizière requiert une pente locale inférieure à 2,4 %, une altitude inférieure à 330 m et une saison autre que l’hiver.
- `022-cultures-1607.part` et `012-decors-1607.part` dessinent les motifs, les rangées, les chemins et les ailes des moulins. Les haies de taille intermédiaire sont intégrées aux tuiles en cache. Les gros plans rétablissent les éléments en volume.
- `023-batailles-rangees-champ-genere-fil-conce.part` indexe les parcelles et contrôle le dégagement des routes et des berges. Le test de marche utilise le centre de chaque carré après le pas et tient compte de l’échelle. L’eau et les marais gardent la priorité. Les sillons et les fossés secondaires restent traversables. Un chemin agricole est un repère visuel, sans bonus supplémentaire.
- `022-reconnaissance-1607.part` interroge le même index. Le tracé jaune plein indique −12 % et les pointillés corail −20 %. Les repères dépendent des éléments effectivement générés. Le panneau ne lit pas les unités ennemies.
- `outils/hors-ligne.py` inclut les relevés dans le menu, embarque la carte et copie aussi l’illustration du port fournie dans le dépôt.

La campagne transmet déjà le site lors d’une rencontre en rase campagne. Les cinq familles s’appliquent aux terrains reconnus de 1607 hors cartes urbaines dédiées et hors bataille à deux. Le format des sauvegardes, les coordonnées tactiques et les effectifs ne changent pas. Les exercices ne renvoient aucun résultat à une campagne. Les sièges et les batailles navales conservent leurs générateurs.

## Contrôles reproductibles

Depuis la racine du dépôt, avec Python 3, Node, Playwright et les dépendances du projet disponibles, utiliser un dossier de sortie neuf.

```sh
python3 outils/assembler.py
python3 outils/assembler.py --verifier
python3 outils/hors-ligne.py DOSSIER_VENDOR DOSSIER_JEU
node outils/controle/terroirs1607.js DOSSIER_JEU
node outils/controle/batailles-hors-ligne.js DOSSIER_JEU
node outils/controle/hors-ligne.js DOSSIER_JEU
node outils/controle/decors1607.js
node outils/controle/controle.js seul=bataille
```

Le contrôle des terroirs ouvre chaque exercice directement en navigateur hors ligne, visite les repères, vérifie le sol sous le pointeur, le retour de caméra, la stabilité des unités en pause, la reproduction des fermes après rechargement et la lecture du temps. Il contrôle également la fonction de déplacement assemblée aux échelles 1 et 2, pour les deux camps, avec priorité aux marais et à l’eau.
