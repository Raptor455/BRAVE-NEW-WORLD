# Briefs des retouches graphiques

Rédigés le 17 décembre 2026 sur main `794f588` (V250). Le style actuel est gardé : atlas ancien, figurines peintes, petits carrés. Neuf retouches sont décidées. Six sont graphiques et ont chacune un brief ici. Les trois autres sont des écrans (carte à 11 boutons, gouvernement à 4, diplomatie à 6) et sont préparées à part (cahier d'écrans prévu dans `docs/interface/ecrans.md`, pas encore sur main).

Chaque brief suffit seul : but, fichiers, état actuel, résultat attendu, références, contraintes, vérification, branche.

| N° | Retouche | Brief | Qui | Dépend de |
|---|---|---|---|---|
| 1 | Figurines plus nettes | [figurines-nettes.md](figurines-nettes.md) | Codex | architecture fusionnée |
| 2 | Nouveaux gestes | [nouveaux-gestes.md](nouveaux-gestes.md) | Codex | 1 |
| 3 | Uniformes par nation | [uniformes-par-nation.md](uniformes-par-nation.md) | Codex, après le oui de Baptiste sur le tableau des signes | 1 et 2 |
| 4 | Compagnie au feu | [compagnie-au-feu.md](compagnie-au-feu.md) | Claude pour le branchement sur l'état de bataille, Codex pour la fumée et les lueurs | 2, et le portage de la bataille |
| 5 | Carte avec relief | [carte-relief.md](carte-relief.md) | Claude (shader, mesure de fluidité), Codex pour le réglage fin des teintes | architecture fusionnée |
| 6 | Côte fine et vagues | [cote-et-vagues.md](cote-et-vagues.md) | Codex | 5 (même shader) |

## Ordre proposé

Deux files indépendantes, une PR à la fois dans chacune, car les retouches d'une même file tiennent les mêmes fichiers.

- **File figurines** : 1 (netteté), 2 (gestes), 3 (uniformes), 4 (feu). Les trois premières régénèrent les mêmes planches : dessiner les gestes une fois sur la France avant de décliner neuf puissances évite de tout refaire. Elles portent sur la revue et le tableau des Deux-Ponts. La 4 attend que la bataille tourne dans la simulation Godot, et c'est elle qui amène figurines, gestes et habillages en bataille.
- **File carte** : 5, puis 6. Les deux modifient `relief.gdshader`.

Aucune ne démarre avant la fusion du renommage en `jeu/` et du squelette de simulation. Les chemins des briefs sont écrits avec `jeu/` ; avant cette fusion, le même dossier s'appelle `prototypes/campagne31/`. Les scripts numérotés (`regiment04.gd`, `champ07.gd`) seront fusionnés sous des noms stables : retrouver le fichier par le nom de fonction cité (`grep -rn "func habiller" jeu/`).

## Consignes communes aux six briefs

- Lire `AGENTS.md`. Une branche à soi partie de `origin/main`, une PR en brouillon, moins de 400 lignes de code. Inscrire sa ligne dans `STUDIO/CHANTIERS.md`. Pas de fusion sans le oui écrit de Baptiste.
- Ne pas toucher à la simulation, aux commandes, à `project.godot`, à la scène principale, ni au jeu navigateur (`src/`, pages `*.html`). L'affichage lit l'état et ne le modifie jamais.
- Rendu Compatibility (OpenGL 3) : pas d'effet réservé à Forward+ (pas de SDFGI, pas de volumétrie, pas de lecture de profondeur de l'écran). Tester avec `--rendering-driver opengl3`.
- Lisible à faible zoom : au plus loin, une unité reste un petit carré de couleur franche. Nord en haut.
- Aucun fichier de plus de 1 Mo dans Git. Planches en PNG ou WebP compressés ; originaux hors dépôt. Pour chaque image nouvelle : auteur, licence, provenance, dans le bilan de la PR.
- Rien de l'Antiquité.
- Tests : `godot --headless --path jeu -s res://tests/lancer.gd` doit rester vert.
- Captures : skill `capture-en-jeu`, 1 600 × 900, avant et après avec le même cadrage, jointes à la PR (jamais dans le dépôt). Dire ce qui est maquette et ce qui est le jeu.

## Constats faits en préparant ces briefs

1. `art_militaire/` pèse 229 Mo et 18 de ses 30 fichiers dépassent 1 Mo (les fonds de siège font 20 à 30 Mo chacun, les planches de cavalerie 1,5 Mo). C'est contraire à la règle du dépôt. La retouche 1 remet les planches de figurines sous 1 Mo. Les fonds de revue (`val07`, `plaine11`, `cite11`…) demandent une décision à part : les sortir du dépôt ou les découper en tuiles compressées.
2. Les planches viennent du jeu navigateur : `outils/figurines04.cjs` appelle `miniature1607` de `src/commun/figurines-1607.part` par Chromium. Tant que ce dessin n'est pas porté ou figé, régénérer une planche demande Node et Chromium.
3. La bataille et les colonnes de la carte n'utilisent pas `art_militaire/` : leurs planches arrivent du jeu navigateur en base64. Les retouches 1 à 3 ne se voient donc que dans la revue tant que la bataille n'est pas portée.
4. Les captures « état actuel » n'ont pas pu être prises dans cette session (les données de carte ne se téléchargent pas ici). Chaque brief commence donc par la capture « avant ».
