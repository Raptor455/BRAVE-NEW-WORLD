# Retouche 4 · Compagnie au feu

**But pour le joueur.** Quand une compagnie tire, il le voit de près comme de loin : les rangs épaulent, une ligne de lueurs court sur le front, la fumée blanche monte et dérive avec le vent, et une troupe qui tire depuis longtemps disparaît peu à peu dans sa propre fumée.

## État actuel

- En bataille (`bataille.gd`), un carré qui tire ne montre rien : `carre` dessine le carré, sa marque de type et un point orange selon l’état de l’unité (`p[8]`) ; `rangs` dessine quelques figurines. Aucune fumée, aucune lueur, aucun bruit visuel de tir.
- La revue (`regiment04.gd`, `champ07.gd`) ne montre que la marche et le repos. `champ07.gd` a déjà trois ciels (`CIEL` : aurore, clair, pluie) et une fonction `ambiance`.
- Les ordres de feu existent (feu roulant, salve, feu retenu). Le vent (`etat.angleVent`) n'est donné qu'en bataille navale : l'état d'une bataille terrestre ne contient aujourd'hui ni vent ni instant de tir. Les deux sont à demander à la simulation lors du portage de la bataille.
- Le jeu navigateur dessinait fumée et canons dans `src/bataille/031` à `035-pike-shot-*.part` : à lire par grep pour les proportions, sans rien recopier d'antique.

## Résultat attendu

1. **De près (figurines visibles).** Le rang qui tire prend le geste de tir de la retouche 2 (nouveaux gestes). Une lueur jaune orangé brève (un à deux dixièmes de seconde) au bout de chaque mousquet, puis une bouffée blanc gris par tireur, qui grossit, se mêle aux voisines et dérive dans le sens du vent en s'effaçant en 6 à 10 secondes de jeu. Salve : toutes les lueurs dans le même dixième de seconde. Feu roulant : la lueur court d'un bout à l'autre du front, rang après rang (contremarche).
2. **De loin (petits carrés).** Un trait clair bref sur la face avant du carré, puis un voile de fumée devant lui, plus épais si le feu dure. Le carré reste lisible : la fumée ne cache jamais sa couleur ni sa marque de type à plus de 40 %.
3. **Canons.** Lueur plus large, panache trois fois plus gros, recul de la pièce.
4. **Mèches.** À l'aube et sous la pluie, un point rouge par mousquetaire prêt à tirer, visible à l'échelle 4 ; sous la pluie, fumée plus basse et plus lourde.
5. La quantité de fumée est une donnée d'affichage calculée à partir des tirs lus dans l'état ; elle ne change aucune règle. Si la simulation veut un jour que la fumée gêne le tir, ce sera une règle à part.

## Fichiers

- À toucher : un script d'affichage neuf au nom stable, `jeu/affichage/fumee.gd` (bouffées, lueurs, dérive), appelé depuis `bataille.gd` (`formations`, `carre`, `rangs`) et depuis la revue ; une petite texture de bouffée (moins de 100 Ko) ou un bruit procédural.
- À ne pas toucher : calcul du tir, des pertes et du moral ; `project.godot` ; scène principale. L'affichage a besoin de savoir, pour chaque unité, l'instant de son dernier tir, son mode de feu et le nombre de tireurs, et pour le champ de bataille la direction du vent : c'est à ajouter à l'état par la session d'intégration, pas par cette retouche.

## Partage du travail

Claude fait le branchement : lecture des tirs dans l'état, test sans écran, budget de performance. Codex fait le dessin : forme, teinte et durée des bouffées, lueurs, réglage par ciel.

## Contraintes

Rendu Compatibility : pas de particules calculées sur la carte graphique réservées à Forward+ ; préférer des sprites regroupés (`MultiMesh` ou `CPUParticles2D`) avec un plafond global, par exemple 2 000 bouffées à l'écran, les plus vieilles s'effaçant d'abord. Une bataille de 6 000 figurines en plein feu reste sous 16,7 ms par image sur la machine de référence. Fumée arrimée au terrain : elle ne glisse pas quand la caméra bouge. En pause, tout se fige. Même graine, même fumée (pas de hasard hors graine, pour les reprises et le multijoueur). Teintes d'estampe : blancs cassés et gris chauds, pas de noir pur (`STUDIO/DIRECTION-ARTISTIQUE.md`).

## Références

Fumée de poudre noire : blanche, dense, lente à se dissiper par temps calme. Tableaux de bataille de Pieter Snayers et de Sebastiaen Vrancx ; Jacques Callot, *Le Siège de Breda* (1628). Feu par rangs et contremarche : Jacob de Gheyn (1607) et Wallhausen, *Kriegskunst zu Fuß* (1615).

## Vérifier

- Tests rapides verts, plus un test sans écran : même graine et mêmes tirs donnent les mêmes bouffées ; le plafond est respecté.
- Captures avant et après, même cadrage : une compagnie de mousquetaires en salve à l'échelle 4 ; la même en feu roulant, trois images successives ; une bataille au plus loin après une minute de feu ; un canon ; la même scène sous la pluie.
- Mesure du temps d'image en plein feu, donnée dans la PR.

## Branche

`claude/compagnie-au-feu` pour le branchement, puis `codex/compagnie-au-feu` pour le dessin, chacune en PR en brouillon vers main. Après la retouche 2 (nouveaux gestes) et après le portage de la bataille dans la simulation.
