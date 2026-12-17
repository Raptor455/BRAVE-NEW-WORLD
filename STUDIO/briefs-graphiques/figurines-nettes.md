# Retouche 1 · Figurines plus nettes

**But pour le joueur.** Quand il zoome sur une compagnie, chaque soldat a un contour franc et se détache du sol ; quand il dézoome, la compagnie redevient un carré net sans bouillie de pixels entre les deux.

## État actuel

Il y a aujourd'hui deux familles de planches, et c'est la première chose à savoir.

- **Planches de la revue**, dans `jeu/art_militaire/` : `infanterie.png`, `piquiers.png`, `livrees.png` (640 px de haut, 4 lignes), `cuirassiers.png`, `legers.png` (800 px, 5 lignes), plus les jeux préfixés `esp-`, `ang-`, `emp-`. Case de 160 × 160 px ; 17 colonnes : 16 phases de marche et le repos. Elles sont fabriquées par `jeu/outils/figurines04.cjs`, qui redessine `miniature1607` (jeu navigateur, `src/commun/figurines-1607.part`) et ajoute un halo sombre de 1,3 px et un mousquet repeint.
- Elles sont dessinées par la revue de 1 000 hommes (`regiment04.gd` : `texture`, `habiller`, `dessiner`, `empreinte` pour l'ombre) et par le tableau des Deux-Ponts à 6 000 figurines et plus (`champ07.gd`, qui redéfinit `pose`, `dessiner`, `interface_revue` et dessine dans `dessiner_lot` avec ses propres tailles). `texture` lit l'image avec `Image.load_from_file` et fabrique déjà les paliers de réduction : les fichiers `.import` n'ont aucun effet sur ces planches.
- Taille à l'écran dans la revue : la figurine fait 40 × 39 unités de scène (32 × 35 pour un cavalier), multipliées par l'échelle et par un facteur de 0,78 à 1. Cela donne environ 40 px vers l'échelle 1,3, 62 px à l'échelle 2 et 160 px à l'échelle 4. Le fondu carrés puis figurines se fait entre les échelles 1,12 et 1,82 : c'est là que la case de 160 px est réduite par trois ou quatre et que le halo disparaît.
- **Planches de la bataille et de la carte** : elles n'utilisent pas `art_militaire/`. Elles arrivent du jeu navigateur en base64 (`bataille.gd` : `texture_png`, `recevoir` ; `armees.gd` : `texture`, `lire_planche`), puis `bataille.gd` (`carre`, `rangs`) dessine de 6 à 15 figurines par carré dès que le carré dépasse 18 px, et `armees.gd` (`colonne`, `silhouette`) dessine les colonnes en marche. `armees.gd` ne fabrique pas de palier de réduction.
- Poids : les planches de cavalerie font 1,5 Mo chacune, au-dessus de la règle du dépôt.

## Résultat attendu

Cette retouche porte sur **la revue et le tableau des Deux-Ponts**. La bataille et les colonnes de la carte recevront les mêmes planches quand la bataille sera portée dans la simulation Godot ; le dire dans la PR, sans le faire ici.

1. Entre les échelles 1,3 et 2 (figurine de 40 à 60 px), la silhouette se lit d'un coup d'œil : contour sombre continu d'au moins 1 px écran, tête, arme et jambes séparées du sol. Aucun scintillement pendant la marche ni pendant un déplacement de caméra.
2. Entre les échelles 1,1 et 1,8, pas d'état flou : soit le carré, soit la figurine nette.
3. Chaque planche pèse moins de 1 Mo, sans perte visible à l'échelle 4.
4. Le dessin des figurines ne change pas (mêmes poses, mêmes habits) : seule la netteté change.

Pistes, au choix de l'exécutant : fabriquer une seconde planche à 80 px par case dessinée pour cette taille (contour épaissi avant réduction) et choisir la planche selon l'échelle ; caler les figurines sur le pixel entier quand la caméra est immobile ; compresser en PNG à palette ou en WebP sans perte.

## Fichiers

- À toucher : `jeu/art_militaire/` (planches de figurines seulement), `jeu/outils/figurines04.cjs`, `regiment04.gd` (`texture`, `habiller`, `dessiner`), `champ07.gd` (`charger`, `dessiner_lot`).
- À ne pas toucher : `bataille.gd`, `armees.gd`, les fonds (`prairie`, `val07`, `plaine11`, sites de siège), la simulation, `project.godot`, la scène principale.

## Contraintes

Rendu Compatibility. 6 000 figurines à l'écran en moins de 16,7 ms par image dans le tableau des Deux-Ponts (mesure actuelle avec `outils/essai_champ07.gd` : 9,5 ms à 6 000, 15,3 ms à 24 000, voir `STUDIO/passations/da-m12-cites.md`) : ne pas dépasser ces valeurs de plus de 10 %. Petits carrés inchangés au plus loin. Style : `STUDIO/DIRECTION-ARTISTIQUE.md`. Images de moins de 1 Mo, créations du projet (dire l'outil et la source dans la PR).

## Vérifier

- `godot --headless --path jeu -s res://tests/lancer.gd`.
- Revue de 1 000 hommes (touche B puis « Revue des troupes · 1 000 hommes », France, 1er mars 1607) : essais `outils/essai_regiment04.gd` et `outils/essai_champ07.gd` sur profil isolé.
- Captures avant et après, même cadrage : vue d'ensemble (échelle 1), échelle 2, échelle 4, échelle 7 ; le tableau des Deux-Ponts en vue d'ensemble et à l'échelle 5.
- Un film court ou trois images successives en marche, pour montrer l'absence de scintillement.
- Tableau des poids de fichiers avant et après.

## Branche

`codex/figurines-nettes`, PR en brouillon vers main, consignes de `AGENTS.md`.
