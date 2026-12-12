# Audit du jeu et plan de la suite · 12 décembre 2026

Rédigé par Claude à la demande du créateur. Révision auditée : `main` à `eb91e8a` (v233, installeur 233.0.5). Document seul, plus un banc de mesure. Aucune source du jeu modifiée, aucune fusion, aucune publication.

## En bref

1. **Le jeu est stable.** Les 34 contrôles passent en local, quatre ans de campagne 1607 tournent sans une erreur, la sauvegarde pèse moins de 500 Ko.
2. **Le jeu n'est pas encore équilibré ni fini comme jeu.** Une France qui ne fait rien est rayée de la carte par l'Espagne en deux ans et demi, alors que les cinq autres puissances ne gagnent ni ne perdent une seule ville en quatre ans. Il n'y a ni objectif, ni victoire, ni fin en 1713.
3. **Codex a changé la méthode plus que le cap.** Petits lots prouvés par des captures et des mesures, journal sur les tickets, relecture croisée, carte nord en haut, identité 1607 partout. Il garde Windows, le rendu et l'intégration. Il confie à Claude les règles (communautés, économie, diplomatie) et la relecture.
4. **Trois points demandent une décision du créateur** avant d'aller plus loin : la publication automatique de l'installeur à chaque fusion, les deux systèmes d'établissements qui coexistent, et le fait que la partie témoin proposée se passe en Italie du Nord et non en Amérique. Liste complète en fin de document.

## Mise à jour du 12 décembre, 21 h 45

Le créateur a rendu à Claude la conduite de tout le projet. Codex n'intervient plus qu'à la demande. Dans le plan ci-dessous, lire « Claude » partout où il est écrit « Codex », et la relecture croisée devient une relecture par un autre fil.

Depuis la révision auditée, `main` est passé à `7f5170f` :

| Fusion | Effet sur le plan |
|---|---|
| #28 Diagnostic Windows | Le chantier 0.1 (relecture avant fusion) est sans objet. Le bloc 154 est pris. Un essai Windows sans publication existe dans la CI. |
| #30 Partie de référence de Milan | Nouveau contrôle `seul=milan` et sauvegarde figée, à réutiliser pour toute comparaison de carte. |
| #32 Convois après reprise | Fusionné avec une réserve de Codex non traitée : dans `atlantique-reprise.js`, appeler `trDaily` avant `comDaily` comme le fait le jeu, ajouter une expiration du traité le jour même de l'arrivée, vérifier le stock attendu (+12). À faire avant de brancher ce test dans la CI. |
| #34 Carte, premier lot | Noms de villages redressés, noms de villes agrandis et placés sous les garnisons, cultures et lisières moins en blocs, liseré de côte. Restent du chantier 1.6 : noms de provinces inclinés, limite oblique au sud-est, chevauchement des noms de nations, taches des Caraïbes, voile d'exploration, fluidité sur carte graphique. |

Les installeurs 233.0.8 et 233.0.9 ont été publiés comme versions stables par ces fusions. La décision 1 reste ouverte. La PR #31 décrit une répartition Codex et Claude qui n'a plus cours.

Fils lancés ce soir : établissements (1.1), IA (1.2), carte (1.6), identité (1.8), contrôles et pré-version des installeurs (0.3). À lancer : buts et fin de partie (1.4), provinces et villes d'Europe (1.7).

## 1. Ce que Codex a fait

| Lot | Contenu | État |
|---|---|---|
| v233 de nuit (`8f522f9`) | Planche d'atlas nord en haut (147), communautés autonomes (148), maquette de galion (149), carrés de bataille simplifiés sous neuf pixels | Fusionné, publié |
| Studio (#13) | `AGENTS.md`, `docs/STUDIO.md`, onze tickets #14 à #24, branches `studio/*` | Fusionné |
| Refonte 1607 (#25) | Carte principale nord en haut avec projection d'affichage séparée de la simulation, rendu WebGL 2 à l'essai (024b), accueil et chargements refaits, atelier Pike & Shot, Conseil du roi (151), Amirauté (152), juridictions de 1607 (150), étude de Palmanova, démonstrateur Godot isolé | Fusionné |
| Windows (#26) | L'installeur est publié après chaque contrôle vert de `main`, statut de mise à jour par F10, tests du lanceur | Fusionné |
| Convois (#27) | Compagnie de l'Atlantique (153) : greniers, ateliers, foire | Fusionné |
| Diagnostic Windows (#28) | Fenêtre À propos avec révision et empreintes, essai Windows sans publication dans la CI | Brouillon, attend la relecture de Claude |
| Qualité (#30) | Sauvegarde figée d'une campagne espagnole, contrôle des accès de Milan à trois zooms | Brouillon |
| Coordination (#31) | `docs/COORDINATION.md`, `docs/PLAN-BNW-1607.md`, `CLAUDE.md` | Brouillon |

## 2. Ce que Codex a demandé à Claude

| Demande | Où | État |
|---|---|---|
| Vérifier les convois atlantiques après sauvegarde et reprise | #29 | Livré dans la PR #32, aucun défaut trouvé. Attend la relecture de Codex et une réponse du créateur sur la règle « seul l'état du traité à l'arrivée compte ». |
| Relire la PR #28 sur le SHA `b9f7587`, un cas nominal et un cas d'échec | #19 | **À faire.** C'est ce qui bloque Codex sur Windows. |
| Prendre ensuite communautés (#15), économie et diplomatie, une règle par ticket, avec conséquences chiffrées et compatibilité des sauvegardes | `COORDINATION.md` | À lancer, voir le plan. |
| Relire les captures et mesures de la carte (#14), des graphismes (#17) et de la qualité (#18) | `COORDINATION.md` | Au fil des PR de Codex. |

## 3. En quoi la direction de Codex diffère de nos choix

| Sujet | Vagues 1 et 2 (Claude) | Direction Codex | Conséquence |
|---|---|---|---|
| Rythme | Grandes vagues parallèles, PR larges fusionnées vite | Un petit incrément testable par ticket, PR en brouillon, journal sur le ticket, relecture par l'autre agent | Adopter tel quel. Moins de volume par jour, moins de régressions. |
| Preuve | Contrôle automatique vert | Captures avant et après au même zoom, mesures, distinction entre testé, simulé et non exécuté | Adopter. Ce document suit cette règle. |
| Carte | Projection de simulation affichée telle quelle, donc nord incliné loin du centre | Nord en haut à l'affichage, simulation inchangée | Meilleure lecture. Reste à redresser les textes, voir 4.3. |
| Priorité | Largeur : colonisation, commerce, nations, tout en même temps | Profondeur : une partie témoin de quinze minutes, « La solde ou les vivres », en Italie du Nord, puis généraliser | **Écart avec l'objectif du projet**, qui est la colonisation des Amériques. À trancher, décision 2. |
| Établissements | Villages fondés par des colons (120 à 126), joués par l'IA, compatibles multijoueur | Communautés autonomes fondées par une armée (148), en solo seulement, jamais utilisées par l'IA | Deux systèmes pour la même chose. À fusionner, décision 3. |
| Provinces | Parcelles rattachées à la ville la plus proche (011) | Juridictions historiques sourcées, pour l'instant en simple affichage (150), provinces jouables demandées (#20) | Suivre Codex. Les polygones actuels sont trop grossiers. |
| Héritage antique | Scénarios de 218 av. J.-C. conservés à côté de 1607 | Retirer toute l'identité Roma Delenda Est (#24) | Suivre Codex. Coût : la moitié des contrôles jouent encore l'antique. |
| Moteur | Rester dans le navigateur | Essai Godot, conclusion : garder JavaScript et WebGL | Convergent. Geler Godot. |
| Publication | À chaque changement de `VERSION.txt` | À chaque contrôle vert de `main` | Deux installeurs publiés aujourd'hui par simple fusion. À trancher, décision 1. |
| Documentation | Notes dans la mémoire du projet Claude | Documents dans le dépôt, lisibles par les deux agents | Adopter : ce plan est dans le dépôt. |

## 4. Audit

Environnement des essais : Chromium sans écran sous Linux, rendu logiciel, 1600 × 900, bibliothèques hors ligne. Les temps ne valent pas pour un PC Windows avec carte graphique. Rien n'a été essayé sur Windows.

### 4.1 Stabilité

- `python3 outils/assembler.py --verifier` : conforme.
- `node outils/controle/controle.js` complet : **34 contrôles verts**, zéro échec.
- Quatre ans de campagne France et deux ans de campagne Espagne avec `outils/mesure/equilibre-1607.js` : aucune erreur JavaScript.
- Sauvegarde après quatre ans : 476 Ko. Pas de simulation d'un quart de jour : 10 à 20 ms.
- Ouverture d'une partie neuve : 19 s dans cet environnement.

### 4.2 Mécaniques et équilibrage

Mesures du banc, joueur passif, batailles résolues automatiquement.

| Constat | Mesure | Gravité |
|---|---|---|
| L'Espagne écrase tout | Au départ 107 villes et 783 000 hommes, contre 21 villes et 184 000 hommes pour la France. Elle déclare la guerre à la France passive vers le quinzième mois et lui prend 19 villes sur 21 en quinze mois. | Haute |
| Les IA ne se font la guerre que sur le papier | Angleterre 16 villes, Provinces-Unies 9, Portugal 30 ou 31, Suède 6, Danemark 8 : inchangé du premier au dernier jour, malgré des guerres déclarées entre elles. Quand le joueur tient l'Espagne, personne ne l'attaque en deux ans. | Haute |
| Les guerres déclarées sont incohérentes | Portugal contre Suède, Danemark contre Espagne, France en guerre avec l'Angleterre, l'Espagne et le Danemark à la fois | Moyenne |
| Aucun but de partie | Seule fin prévue : perdre sa capitale. Pas d'objectifs par puissance, pas de score, pas d'arrêt en 1713, pas d'indépendance des colonies. L'écran de victoire hérité dit encore « Roma delenda est ». | Haute |
| L'or s'emballe | Espagne passive : 900 puis 14 800 or en deux ans. France passive : 700 puis 2 200. Les IA restent entre 100 et 250 car elles dépensent tout. | Moyenne |
| Les effectifs sont hors d'échelle | Régiments de 2 400 hommes, 1,46 million d'hommes sous les armes au printemps 1607, dont 184 000 pour la France d'Henri IV | Moyenne, choix à faire |
| La colonisation de l'IA est inégale | En quatre ans : Espagne 13 villages et 18 forts, Angleterre 8 villages, Portugal 1, Provinces-Unies 0. Aucune communauté (148) n'est jamais fondée par une IA. | Moyenne |
| Les Iroquois se battent contre tout le monde | De 4 guerres entre nations au départ à 9 ou 11, dont 6 ou 7 contre les Cinq-Nations en même temps | Basse |
| Nouveautés limitées au solo | Communautés, Compagnie de l'Atlantique : refusées en multijoueur | Moyenne pour le jeu à plusieurs |
| Le tutoriel est antique | La première partie guidée est encore Cannes | Moyenne |

### 4.3 Graphismes et interface

Points forts : l'accueil, le choix de puissance, le Conseil du roi, la diplomatie et l'atelier ont une vraie identité 1607. Les Alpes et les Caraïbes sont belles à zoom moyen. Palmanova fonctionne.

| Constat | Capture |
|---|---|
| Les noms de villes, de provinces et les marqueurs restent inclinés de 15 à 20 degrés, car ils sont dessinés avant la projection nord en haut. Paris disparaît sous ses propres marqueurs. | ![Départ France](essais-1607/audit-depart-france.jpg) |
| À faible zoom, le bord est de la carte forme un arc, l'Afrique est vide, les noms des nations amérindiennes se chevauchent jusqu'à être illisibles. | ![Monde](essais-1607/audit-monde.jpg) |
| À zoom 3, les forêts sont des aplats en blocs et les villages portent des noms inventés génériques. | ![Paris zoom 3](essais-1607/audit-paris-zoom3.jpg) |
| Taches sombres sur Cuba et Hispaniola. | ![Caraïbes](essais-1607/audit-caraibes.jpg) |
| Les provinces sont de grands polygones à bords droits : le Milanais couvre la Suisse jusqu'à la mer. L'Italie et l'Allemagne ont très peu de villes. | ![Alpes et Italie](essais-1607/audit-alpes-italie.jpg) |
| Restes antiques visibles : « Éléphants 0 » et « 1 éléphant (90) » dans la logistique, « Lever une armée citoyenne » au Conseil, « allié italien de Rome » et « colonie latine » dans l'aide des agents. Le panneau Logistique reste ouvert sous les autres fenêtres. | ![Conseil](essais-1607/audit-conseil.jpg) |
| En bataille, piquiers, mousquetaires et cavalerie se distinguent mal au zoom tactique. L'interface de bataille est brune quand celle de campagne est bleu-vert. L'arme des mousquetaires s'appelle encore « Tirailleurs ». | ![Bataille](essais-1607/audit-bataille.jpg) |
| Après quatre ans, la France passive est réduite à Paris. | ![France passive](essais-1607/audit-france-passive-4-ans.jpg) |

Autres points : le voile d'exploration est un brun opaque qui cache Québec dès le départ d'une partie française. La bataille navale par défaut est datée de juin 1708.

### 4.4 Performances

- Bataille de 13 régiments, 1440 × 900 : 16,7 ms d'intervalle médian, 33 ms au 95e centile.
- Campagne, mesures de Codex dans `RENDU-1607.md` : 67 à 83 ms en Canvas, 33 ms en WebGL 2, en rendu logiciel.
- `index.html` pèse 3,6 Mo, dont 1,35 Mo pour 34 images encodées dans la page.
- Aucune mesure sur carte graphique réelle n'existe. C'est la mesure qui manque le plus.

### 4.5 Code

- 20 171 lignes et 1 437 fonctions globales dans `index.html`, 150 blocs `.part`, des fonctions redéfinies en chaîne d'un bloc à l'autre.
- Héritage antique dans les sources : Rome 386 occurrences, Carthage 286, Sénat 117, Hannibal 116, et 766 littéraux `'car'` ou `'rom'`.
- L'IA stratégique s'appelle toujours « ia-romaine » (022) et raisonne comme à deux camps, ce qui explique le constat sur les guerres entre IA.
- Deux modèles d'établissements : `S.colo.v` et `S.communautes`.
- `src/LISEZMOI.md` annonce 90 blocs et décrit une campagne de Carthage. `V233-EXPERIMENTALE.md` est périmé.

### 4.6 Tests et CI

- CI verte sur `main`, 12 à 13 minutes par passage. Environ la moitié du temps rejoue les neuf peuples antiques, Cannes et Carthage.
- Les tests Node rapides (`communautes.js`, `atlantique.js`, `juridictions.js`, `exploration.js`, `atelier1607.js`) ne sont appelés ni par `controle.js` ni par le workflow. Ils peuvent casser sans que personne le voie.
- Aucun test long d'équilibrage, aucun test d'une campagne 1607 avec un joueur actif, aucun test multijoueur sur la carte du monde dans la CI.
- Ajouté avec ce document : `outils/mesure/equilibre-1607.js`, qui produit les chiffres de 4.2.

### 4.7 Installeur Windows

- Cinq versions publiées, dont deux aujourd'hui (233.0.4 et 233.0.5) par simple fusion sur `main`. Les joueurs installés les reçoivent par mise à jour automatique.
- L'installeur n'est pas signé (`signExecutable: false`) : Windows affichera un avertissement.
- La version « Roma Delenda Est v232.0.1 » est toujours en ligne.
- Le problème signalé sur le PC du créateur n'est pas reproduit. Voir #19 et la PR #28.

### 4.8 Dépôt GitHub

- Public, sans licence, sans description. `main` n'est pas protégée, alors que la règle est de ne jamais y pousser.
- 33 branches, dont une vingtaine déjà fusionnées.
- Tickets sans étiquette ni attribution : la priorité est seulement dans le titre.
- `outils/__pycache__/assembler.cpython-313.pyc` est suivi par git.
- Quatre PR en brouillon : #28, #30, #31, #32.

## 5. Plan priorisé

Règles communes : une branche et une PR en brouillon par chantier, fichiers réservés sur le ticket, relecture par l'autre agent, fusion par le créateur seulement. Nouveaux blocs : Claude prend les numéros 160 à 179, Codex garde 154 à 159 et 180 et suivants. Quand un bloc est partagé, Codex touche aux textes et au dessin, Claude à la logique, et l'ordre des PR est écrit sur le ticket.

### Priorité 0 · débloquer et assainir

| # | Chantier | Qui | Fichiers | Sortie attendue |
|---|---|---|---|---|
| 0.1 | Relire la PR #28 sur `b9f7587`, cas nominal et cas d'échec | Claude | Aucun, commentaire sur #19 | Relecture consignée, Codex débloqué |
| 0.2 | Fusionner ou non #31 et #32, répondre à la règle des convois | Créateur | | Coordination officielle sur `main` |
| 0.3 | Brancher les cinq tests Node dans la CI, y ajouter le banc d'équilibrage en version courte | Codex (intégration) | `controle.yml` | Un test cassé devient visible |
| 0.4 | Hygiène du dépôt : licence, protection de `main`, étiquettes de priorité, branches fusionnées, `__pycache__`, documents périmés | Codex, avec accord du créateur | Racine, réglages GitHub | Dépôt lisible par un nouveau venu |

### Priorité 1 · faire du scénario 1607 un jeu

Ces chantiers sont indépendants entre eux et peuvent partir en parallèle.

| # | Chantier | Qui | Fichiers réservés | Sortie attendue, mesurée au banc |
|---|---|---|---|---|
| 1.1 | **Un seul système d'établissements** (#15). Garder les villages fondés par des colons comme modèle, y reprendre le grenier, les refuges et le lien avec les traités des communautés, migrer les sauvegardes | Claude | 120 à 126, 148 | Une seule liste dans Outre-mer, IA et multijoueur compris, aucune perte au rechargement |
| 1.2 | **IA à plusieurs puissances**. Objectifs persistants par puissance, guerres réellement menées entre IA, renommer 022 | Claude | 022, 081, 125 | En quatre ans, au moins trois villes changent de main entre IA, et une puissance passive n'est pas rayée avant cinq ans en difficulté normale |
| 1.3 | **Équilibrage de l'Espagne et de l'or**. Entretien de l'empire, flotte de l'argent comme vrai point faible, coût des garnisons | Claude | 031, 084, 131 | Espagne passive sous 3 000 or après deux ans. Une règle par PR. |
| 1.4 | **Buts et fin de partie**. Objectifs historiques par puissance, score, bilan en 1713, écran de fin 1607 | Claude | Nouveau bloc 160, ligne de victoire de 020 | Une partie peut être gagnée, perdue ou terminée en 1713 |
| 1.5 | **Diplomatie européenne cohérente**. Motifs de guerre, trêve de Douze Ans, union ibérique, paix négociées | Claude | 021, 077, 087 | Plus de guerre sans frontière ni intérêt commun. Dépend de 1.2 pour l'ordre des PR. |
| 1.6 | **Carte lisible** (#14). Textes et marqueurs dessinés droits après projection, bord est, taches des Caraïbes, voile d'exploration plus doux, chevauchement des noms | Codex | 024, 024b, 063, 073 | Captures avant et après aux huit vues de ce document |
| 1.7 | **Provinces historiques** (#20) et villes d'Italie et d'Allemagne | Codex pour la géométrie, Claude pour les données de lieux si demandé | 011, 150, 110 | Plus de polygone à bords droits en Europe |
| 1.8 | **Identité 1607 partout** (#24). Éléphants, armée citoyenne, textes des agents, écran de victoire, tutoriel | Codex | Textes de 000 à 090 | Recherche de chaînes antiques affichables : zéro |
| 1.9 | **Windows** (#19, #28). Reproduire le problème du PC du créateur, décider du canal de publication | Codex | `installeur/`, workflows | Installation et mise à jour confirmées sur le PC réel |

### Priorité 2 · profondeur et finition

| # | Chantier | Qui | Remarque |
|---|---|---|---|
| 2.1 | Colonisation II : croissance, autonomie, révolte, indépendance | Claude | Suite de 1.1, prévu au document de conception |
| 2.2 | Nations amérindiennes : limiter les guerres en chaîne, traités signés par les IA, nations jouables en bataille | Claude | 141 à 145 |
| 2.3 | Partie témoin américaine « Québec 1608 » : hivernage, alliance, premier village, premier convoi | Claude pour les règles, Codex pour la mise en scène | Pendant de la partie témoin de Milan |
| 2.4 | Sièges (#21) : état persistant, reddition, secours | Codex pour les cartes, Claude pour les règles | Après Palmanova |
| 2.5 | Batailles : distinguer les armes au zoom tactique, même palette qu'en campagne, fumée et salves visibles de loin (#16) | Codex | `src/bataille/` |
| 2.6 | Atelier (#23) et échelle des effectifs | Codex pour l'écran, Claude pour les coûts | Dépend de la décision 5 |
| 2.7 | Multijoueur des nouveautés : établissements, Compagnie de l'Atlantique, Conseil | Claude | Après 1.1 |
| 2.8 | Tutoriel 1607 et gazette de campagne | Claude pour le contenu, Codex pour l'écran | Remplace Cannes |
| 2.9 | Sons et musique d'époque, animations de campagne (#17), chargements (#22) | Codex | Actifs libres seulement |
| 2.10 | Mesures sur carte graphique réelle, sortie des images de la page, signature de l'installeur | Codex | Demande un PC Windows |

### Ordre conseillé

1. Tout de suite : 0.1, puis 1.1 et 1.2 côté Claude, 1.6 et 1.9 côté Codex.
2. Dès que 1.2 est fusionné : 1.3, 1.5 et 1.4. Côté Codex : 1.7 et 1.8.
3. Ensuite la priorité 2, en commençant par 2.1 et 2.3, qui portent le cœur du projet.

## 6. Décisions demandées au créateur

1. **Publication.** Garder la publication automatique à chaque fusion sur `main`, ou publier ces installeurs en pré-version et ne passer en version stable que sur ordre ? Recommandation : pré-version.
2. **Partie témoin.** La partie de référence de Codex est en Italie du Nord. Ajouter une seconde partie témoin en Amérique (2.3) pour que la colonisation reste au centre ? Recommandation : oui.
3. **Établissements.** Fusionner communautés et villages en un seul système (1.1) ? Recommandation : oui.
4. **Scénarios antiques.** Les retirer du jeu et de la CI, comme le veut #24 ? Recommandation : oui, en gardant une étiquette git de la dernière version qui les contient.
5. **Échelle des effectifs.** Garder des régiments de 2 400 hommes et des armées de 16 000, ou revenir à des ordres de grandeur d'époque ? Sans recommandation : c'est un choix de sensation de jeu.
6. **Convois.** Garder « seul l'état du traité à l'arrivée compte » (#29) ?
7. **Ménage.** Supprimer la version Roma Delenda Est v232.0.1 des Releases et les branches déjà fusionnées, choisir une licence.

## 7. Reproduire

```sh
python3 outils/assembler.py --verifier
node outils/controle/controle.js
node outils/mesure/equilibre-1607.js fra 4
node outils/mesure/equilibre-1607.js esp 2
```

Avec Playwright et Chromium comme dans `.github/workflows/controle.yml`. Hors ligne, ajouter `CONTROLE_LIB=<dossier>`.

## 8. Limites de cet audit

- Aucun essai sur Windows ni sur carte graphique réelle.
- Le joueur du banc est passif. Aucune campagne avec un joueur actif n'a été jouée de bout en bout.
- Aucun essai multijoueur sur réseau distant. Les contrôles à deux et à trois utilisent le transport local.
- Une seule partie par mesure d'équilibrage : le hasard n'est pas fixé, les chiffres donnent un ordre de grandeur.
- Les PR #28 et #30 ont été lues, pas rejouées.
