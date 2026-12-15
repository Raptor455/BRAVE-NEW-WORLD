# France 1607 · Bilan de la V40 candidate

Édition contrôlée à partir de [598f222](https://github.com/Raptor455/BRAVE-NEW-WORLD/commit/598f2226f839ef567380a1c9628a997e7f6ba5f6), sur la base de main `774dfb0`.
Après les mesures de fluidité, seule la lecture du trésor au Conseil a changé
pour afficher les pièces entières, comme sur la carte. Le ZIP Windows
comprend les deux lanceurs, la carte, le moteur et ses licences. Aucune
installation système, fusion ou diffusion par F10. Les captures et le carnet
interactif sont livrés à part avec le jeu. Ils ne sont pas nécessaires pour jouer.

- 3 721 fichiers vérifiés, plus le manifeste. Le moteur hors ligne de référence
  en recense 3 011. ZIP de 365 160 172 octets.
- SHA-256 du ZIP livré
  `1165c53a8dc2057684b89eff0bf00b1533fff3f0d6bad54ac47b9c0eeaebd71c`.
- [Guide et raccourcis](JOUER.txt) · [Procédure de contrôle](README.md) ·
  [Mise à jour isolée et retour arrière](outils/VERSIONS.md).

## Décisions vérifiées en jeu

Toutes les parties commencent en France au 1er mars 1607, sauf mention
contraire. Les rencontres, les dépenses et les levées appartiennent à
plusieurs parties distinctes. Les interventions de l’ordinateur et les
résultats observés ne prédisent pas ceux d’une nouvelle partie.

### Le calendrier de Sully

Paris et Rouen sont à 116,6 km en ligne droite sur la projection du jeu.
L’itinéraire direct emprunte environ 119,9 km. Le détour par Amiens
porte le trajet à 220,8 km. Les trois trajets ont été contrôlés au même
pas de 1/64 de jour dans la simulation d’origine.

| Choix | Arrivée | Jours écoulés | Fatigue |
| --- | --- | ---: | ---: |
| Direct, allure normale | 11 mars | 10,234375 | 40 |
| Direct, marche forcée | 9 mars | 8,21875 | 72 |
| Par Amiens, allure normale | 19 mars | 18,984375 | 72 |

La marche forcée a préservé les 6 548 hommes sur le trajet direct de cet
essai, en les faisant arriver fatigués. Le détour a pris 3 h 47 de plus
que prévu après le franchissement du seuil de fatigue. Le parcours passe
à moins de 66 mètres du repère d’Amiens dans la simulation de référence. Une halte après quatre journées de marche forcée et un jour de
construction d’un camp ont ramené la fatigue de 36 à 21. La reprise pendant
les travaux a conservé la position, l’allure et le camp.

### Lesdiguières devant Chambéry

Sélectionner le général à Lyon, préparer l’ordre vers Chambéry, confirmer
le risque et lancer le temps. La place est atteinte le 6 mars avec 4 700
Français face à 720 Savoyards. La touche B ouvre le siège.

| Décision observée | Contrôle français | Hommes de retour | Régiments | Vivres | Trésor |
| --- | --- | ---: | ---: | ---: | ---: |
| Assaut délégué, victoire | 6 mars | 2 562 | 4 | 35 j | 720 |
| Attendre la reddition | 26 mars | 4 656 | 5 | 15 j | 700 |

La garnison rationne ses vivres et prolonge le délai initial de quinze jours
à vingt jours. La seconde partie conserve 2 094 hommes de plus. Un autre
assaut a échoué. Le rapport tactique et le retour en campagne constituent deux
relevés distincts. Après la victoire, l’export puis la reprise dans les trois
moteurs testés ont conservé le contrôle de la ville, la guerre contre la
Savoie, le trésor et les 2 562 hommes.

### Gouvernement, finances et diplomatie

- Quatorze relevés de gestion et cinq étapes diplomatiques concordent avec
  les actions dans les fenêtres Web. Le parcours dans l’interface Godot
  comporte également 18 relevés de gestion, dont des situations provoquées.
- Les moulins de Paris coûtent 60 or et portent la prévision de production
  de 3,3 à 5,1 lots. La hausse de l’offre fait passer le prix prévu de
  1,99 à 1,75.
- La crise et la régence du 1er mai sont provoquées sur une copie de test.
  La stabilité passe de 0 à 24 avec un trésor de 650 puis 520 or.
- Sur un autre parcours, la guerre contre le Portugal entraîne l’Espagne.
  La réputation passe de 50 à 35. Offrir 100 or fait accepter la paix,
  puis la rupture de trêve coûte 25 points de réputation supplémentaires.
- Dans l’essai de continuité avec Sully, le Conseil retrouve 784, 872 et
  956 or aux trois relevés mensuels. La reprise au 1er juin après plus
  de 90 jours restitue le trésor, les troupes, leurs positions et leurs ordres.
- Une campagne distincte a duré une année du jeu, soit 360 jours du
  1er mars 1607 au 1er mars 1608. Après deux ordres initiaux vers Rouen
  et Paris, aucun nouvel ordre n’a été donné. La carte et le Conseil
  conservent les mêmes finances aux treize relevés mensuels. Le graphique
  indique les pièces entières disponibles, la simulation conserve les fractions.
  Les reprises après un jour supplémentaire les 1er juin, 1er septembre,
  1er janvier et 1er mars ont rétabli les positions, les effectifs, les ordres
  et le trésor. [Contrôle annuel](outils/controle_annee.gd).

### Création, compagnies et mer

L’atelier reprend 56 modèles, 7 corps et 12 livrées. Deux levées ont permis
de conduire trois marches en parallèle. Les contrats de 30 et 90 jours,
l’engagement, la rupture et la reprise ont été vérifiés.

Le 1er mars à Brest, trois flûtes se détachent des deux frégates. Le suivi
est actif le lendemain à 35,7 km. Les cinq bâtiments sont réunis le 6 mars
à La Rochelle. Les essais ont aussi couvert cinq escadres et le débarquement
des 1 200 hommes du Ponant à Brest le 22 mars. En mer, le suivi d’une autre
flotte et le suivi de caméra sont deux commandes séparées.

Dans la partie de Gibraltar, le contact du 8 avril a conduit au combat
le 9 avril. Cinq sloops français rencontrent onze corsaires. Le combat
délégué se termine avec un navire français et quinze navires adverses,
dont quatre prises. Les exercices sont isolés de la campagne.

## Contrôles techniques

- 186 villes contrôlées sur la projection. Écart maximal inférieur à 0,001 km
  et dérive du point visé inférieure à 0,002 pixel lors des inversions.
  Aucun désaccord terre/mer sur 19 208 points autour de huit ports.
- Décor alimenté par 567 secteurs agricoles, 224 920 écarts et 669 ponts.
  Les positions viennent des règles et des tracés de la carte de référence.
  Les motifs graphiques sont réutilisés. Les plans des villes et la carte
  des découvertes de l’atlas sont ceux de l’ouverture de la campagne.
- Quatre copies importées, dont v233.0.36 et deux variantes V31. Vingt
  cas invalides refusés. Réexport puis reprise des deux campagnes Web dans
  leurs moteurs d’origine. Refus d’une copie modifiée après inspection.
- Deux fenêtres sur un PC, une France partagée. Les deux postes ont retrouvé
  les mêmes positions, effectifs et finances le 3 mars. Au départ de l’invité,
  la partie se suspend et l’hôte peut enregistrer pour reprendre seul.
  La synchronisation entre la France et l’Angleterre sur 32 jours utilise
  le protocole local du jeu Web.
- Double ouverture directe des commandes Jouer et Coop en arrière-plan,
  depuis le dossier assemblé puis son ZIP extrait ailleurs. Les tests
  utilisent des profils isolés et des options de contrôle hors écran.
  Mise à jour V31 → V40 → V31 en trois lancements, profils et archives
  préservés, manifeste inattendu et retour altéré refusés. Les captures
  V31 aux trois échelles ont les mêmes empreintes avant et après le retour.
- `python outils/assembler.py` et `python outils/assembler.py --verifier`
  ont confirmé les pages. `node outils/controle/controle.js seul=1607`
  a réussi les sept contrôles de la campagne Web, dont les cinq départs
  à 60 jours. Ces cinq pays restent distincts du seul parcours Godot français.

## Mesures de fluidité
Banc de l’édition `598f222` extraite de son ZIP, avant la correction de
l’affichage du trésor. Windows, i9-13900HK,
RTX 4090 Laptop, OpenGL 3.3, pilote 621.40, fréquence déclarée par Windows
240 Hz. Vue 1 600 × 900, rendu Godot 4.7.2 limité à 60 images/s et
Chromium 153.0.8010.12 sans fenêtre. Paris, France, le 1er mars 1607.
Trois passages de soixante secondes pour chacune des quatre situations,
avec inversion de l’ordre des moteurs au deuxième passage. Les captures
ont été prises à part.

| Deux marches, vitesse normale | Web | Godot |
| --- | ---: | ---: |
| Intervalles | 4 294 | 5 392 |
| Médiane | 16,9 ms | 16,7 ms |
| 95ᵉ centile | 46,1 ms | 19,6 ms |
| 99ᵉ centile | 75,0 ms | 21,7 ms |
| Plus long intervalle | 182,2 ms | 50,8 ms |
| Au-delà de 33,4 ms | 309 | 4 |
| Au-delà de 50 ms | 169 | 1 |
| Au-delà de 100 ms | 30 | 0 |
| Au moins 250 ms | 0 | 0 |

Les 95ᵉ centiles des trois passages à ×1 sont 46,1 / 46,2 / 46,0 ms sur le
Web et 19,9 / 19,7 / 19,3 ms dans Godot. À ×4, les valeurs agrégées sont
49,1 et 19,9 ms. Dans la séquence accélérée, à ×10, elles sont de 36,7 et
20,3 ms. En pause, la boucle interne affiche un 95ᵉ centile de 27,0 et
19,7 ms. Les inversions brusques donnent 27,3 et 19,6 ms. Les pauses
volontaires du dessin Web sont exclues de ces deux derniers calculs.

Le premier mouvement du zoom pendant la séquence des deux armées
arrive en médiane après 15,2 ms sur le Web et 22,4 ms dans Godot.
La régularité augmente sans améliorer systématiquement le premier retour
visuel. En pause, le zoom se stabilise en médiane après 583 ms sur le Web
et 317 ms dans Godot. Les critères diffèrent. Le Web signale la fin de
son travail de détail, Godot l’arrivée de la caméra à l’échelle demandée.
Dix-huit gestes sur 87 dans Godot et 27 sur 87 sur le Web sont interrompus
dans la séquence d’inversions avant de se stabiliser.

La médiane d’un calcul de pas est de 0,3 ms. Son aller-retour prend
17,0 ms, y compris l’attente du rendu suivant. Les six ordres de la
séquence des deux marches prennent 26,9 ms en médiane. Un jour à
vitesse normale représente environ 18,0 s sur le Web et 18,1 s dans Godot.
Dans la V40, les trois démarrages du contrôle prennent 15,9, 13,4 et
13,2 s jusqu’à la disponibilité des ordres. Les ensembles de travail des
processus observés après 30 s ont une médiane de 1 947 Mio sur le Web et
1 633 Mio pour la V40. Des pages partagées peuvent être comptées plusieurs
fois. Il ne s’agit pas de la mémoire vidéo.

Les valeurs de marche reposent sur les rappels suivant un dessin sur le Web
et sur les fins de rendu dans Godot. Un intervalle à cheval sur deux vitesses
est écarté. Ces sondes ne mesurent ni la présentation physique des images,
ni la latence de la souris, ni la parité complète du détail graphique.
Le 95ᵉ centile à ×1 respecte le repère de 33,4 ms dans ce test. Cette
machine seule ne permet pas de prédire la fluidité sur d’autres PC.

[Données agrégées](mesures/v40-cadences.json) · [Séquences de contrôle](parcours-cadences.json)
· [Calcul](outils/bilan-cadences.cjs). Les relevés bruts sont dans
le dossier mesures du carnet hors ligne.

Les [contrôles GitHub du code du jeu](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49535858641)
ont réussi. L’essai Web facultatif comparant forêt et plaine a échoué
au premier passage puis réussi à la réexécution sur le même commit. Le
choix de positions utilise un tirage aléatoire. Le script de cet essai
et les pages du jeu stable sont inchangés.

## Limites et décision

Conserver le jeu stable disponible. Les décisions courantes de la France de
1607 sont jouables dans Godot sur le secteur européen. Le moteur de gestion
est toujours celui de la campagne JavaScript, en arrière-plan dans Chromium.
Les autres scénarios, le capitaine libre, les salons Internet, la navigation
mondiale complète et certaines commandes restent dans la version stable.

Les compositions territoriales des traités et la répartition individuelle
des navires ne sont pas disponibles. La sortie d’une garnison française,
la totalité des anciennes sauvegardes, les très longues campagnes et les
configurations graphiques plus modestes restent à éprouver. La diffusion
requiert une validation séparée du joueur.
