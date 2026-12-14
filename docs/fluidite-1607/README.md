# V30.1 · La carte en mouvement

**Campagne 1607, Espagne, 1er mars 1607.** Les images de ce dossier proviennent de deux parties de test ouvertes sous Chromium à 1 600 × 900, sur le même hôte GitHub Actions. La projection garde le nord en haut et la résolution est sur Auto. Le scénario est initialisé avec le même tirage. La carte, les règles de déplacement et la durée d’un jour restent celles de la V30.

## Milan et la route de Crémone

À Milan, choisir le comte de Fuentes puis donner un ordre de marche vers Crémone par clic droit. Les deux vues montrent les huit régiments après une demi-journée, au zoom maximal. La partie est mise en pause pour la prise de vue. Les silhouettes sont représentatives de la colonne. Chaque figurine ne compte pas pour un homme.

| V30 | V30.1 |
| --- | --- |
| ![Route en V30](V301-RouteAvant.jpg) | ![Route en V30.1](V301-RouteApres.jpg) |

La colonne s’allonge au départ, suit la route parcourue et respecte les corps de troupe. Cliquer sur les rangs ou l’enseigne sélectionne l’armée. Une armée mal identifiée garde son marqueur incertain. Les garnisons conservent leurs fanions. Le mode tactique de bataille par carrés reste disponible.

## Lire le terrain

Les murs, les bourgs, les fermes et leurs moulins suivent l’échelle de la carte. À rang inchangé, tripler le zoom triple le rayon dessiné d’une ville. De loin, un point et le nom conservent une taille lisible. La superficie représentée reste une convention graphique du jeu.

| Milan | V30 | V30.1 |
| --- | --- | --- |
| 40 | ![Milan à 40](V301-Milan40Avant.jpg) | ![Milan à 40](V301-Milan40Apres.jpg) |
| 120 | ![Milan à 120](V301-Milan120Avant.jpg) | ![Milan à 120](V301-Milan120Apres.jpg) |

[Vue régionale de la Lombardie, après la marche](V301-LombardieApres.jpg)

## Créer une unité

Dans **Armées → Atelier des unités** (accessible aussi en règles simples), ouvrir la bibliothèque, choisir l’Espagne puis les Compagnies de Tolède. Dans **Livrées**, choisir Paon. Les couleurs, la coiffe et le motif d’enseigne sont repris dans le modèle enregistré. Les patrons sont des créations graphiques libres inspirées du XVIIᵉ siècle, sans prétention de reconstitution historique.

| Bibliothèque | Livrées | Héraldique |
| --- | --- | --- |
| ![Patrons](V301-BibliothequeApres.jpg) | ![Nuancier](V301-AtelierApres.jpg) | ![Enseignes](V301-HeraldiqueApres.jpg) |

On peut choisir parmi 56 patrons pour sept puissances, 12 palettes, 12 champs et 12 options d’emblème. Les patrons étrangers sont adaptés aux corps recrutables par la nation. **Autre composition** modifie l’apparence en conservant l’instruction, le type et le nom. Le recrutement futur utilise la création enregistrée. Les anciens régiments gardent leur tenue. Le coût, les délais et le moral dépendent toujours du corps et de son instruction.

## Mesures sur navigateur de test

[Comparaison sur GitHub Actions](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49255199312/job/151535175257) avec la V30 du commit `e2055c5`. Les intervalles ci-dessous sont mesurés entre rappels successifs de `requestAnimationFrame`, en millisecondes. Plus le nombre est bas, plus vite le navigateur reprend la main. Le 95ᵉ centile permet de lire les à-coups.

| Situation | Médiane V30 → V30.1 | 95ᵉ centile V30 → V30.1 |
| --- | --- | --- |
| Pause, Milan à 120 | 65,6 → 16,6 | 112,2 → 16,8 |
| 12 impulsions de molette, départ à 40 | 107,4 → 24,8 | 191,3 → 73,7 |
| Marche à vitesse normale, zoom 120 | 76,9 → 32,4 | 123,3 → 72,4 |

La carte en pause est redessinée 2 fois sur 48 rappels, contre 48 en V30. Cette économie laisse le navigateur disponible pour les commandes. Elle ne représente pas une animation continue à 60 images par seconde. En marche, la scène évolue avec le temps du jeu. Les mesures incluent les tuiles encore en construction, varient avec le matériel et ne constituent pas un relevé sur l’exécutable Windows.

Un essai complémentaire de zoom en marche a donné une médiane de 32,3 ms. Des pointes restent mesurables, notamment un intervalle de 272,6 ms sur la séquence de zoom en pause.

Les tuiles du terrain et la projection utilisent des résolutions distinctes. La caméra réutilise la vue déjà peinte si elle couvre le nouveau cadre en pause. En mouvement, certains effets comme les ombres et la brume détaillée attendent la stabilisation de la caméra. Les décors sont rafraîchis moins souvent que les troupes. Un déplacement très rapide vers une région encore jamais vue peut demander du temps pour charger les détails.

Pour reproduire la mesure, utiliser Node 22, Chromium et Playwright 1.63.0 avec `node outils/controle/controle.js seul=fluidite`. Le test de l’atelier s’exécute avec `node outils/controle/atelier1607.js`. Le profil de test est jetable. Toutes les illustrations de cette mise à jour réutilisent les tracés du projet ou des formes originales dessinées dans le code.

## Livraison

Les livraisons validées du jeu sont identifiées par le préfixe `[F10] ` dans le titre du commit de fusion. L’installeur Windows ne les diffuse qu’après la réussite des contrôles de main. Il vérifie l’empreinte SHA-512, le manifeste et le fichier de mise à jour différentielle. Les autres changements conservent la préversion, avec choix manuel du canal toujours disponible.
