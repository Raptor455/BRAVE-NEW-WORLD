# Retouche 6 · Côte fine et vagues

**But pour le joueur.** Le trait de côte est fin et précis à tous les zooms : il reconnaît un cap, un estuaire, une rade. La mer vit doucement, avec de petites vagues près du rivage, sans jamais distraire de la carte.

## État actuel

- La côte et la mer de la carte de campagne sont dans `jeu/relief.gdshader` :
  - la terre vient de la texture `littoral` au loin et de `masque` (tuiles fines) de près ;
  - `cote = smoothstep(.5-flou, .5+flou, terre)` avec un `flou` entre 0,047 et 0,47 selon le zoom : au loin, la côte est une bande estompée ;
  - deux filets suivent le rivage : encre marine autour de `terre = .38`, liseré de sable autour de `.61`, chacun large d'environ 0,2 en valeur de masque, donc épais et mous quand le masque est grossier ;
  - la fonction `mer` dessine le fond selon la profondeur, des isobathes hachurées, des stries de houle **immobiles** et un reflet. Il n'y a pas d'uniforme de temps : rien ne bouge.
- En bataille navale, `bataille.gd` a déjà une mer animée (constante `MER_ANIMEE`) et `littoral` dessine la rive et de petites vagues qui oscillent ; `jeu/outils/cotes.gd` et `jeu/outils/valider-cotes.cjs` contrôlent les côtes.
- L'écran Atlas (touche J) et la haute mer utilisent un autre shader, `atlas.gdshader`, qui trace la limite terre et mer par la différence du canal bleu de `provinces`, sans filet.

## Résultat attendu

1. **Côte fine.** Un trait d'encre net d'environ 1 px écran à tous les zooms (largeur calculée avec `fwidth` du masque et non en valeur fixe), doublé côté terre d'un liseré de sable de 1 à 2 px. Plus de bande floue au loin.
2. **Hachures de rivage** côté mer, comme sur les cartes gravées : deux ou trois traits fins parallèles à la côte, de plus en plus espacés et pâles, sur 3 à 6 px, à partir du zoom 2.
3. **Vagues.** De courtes crêtes claires qui avancent lentement vers le rivage sur une bande étroite, et une houle très discrète au large (les stries actuelles, mises en mouvement). Amplitude faible : à l'arrêt sur image, la carte ressemble à l'actuelle. Les vagues suivent le temps réel, ralenti, et se figent en pause.
4. **Estuaires et îles.** Les petites îles et les bouches de fleuve ne disparaissent pas et ne font pas de pâtés au dézoom.
5. **Raccords.** Aucune couture visible entre tuile fine et grille mondiale, ni à la limite est (`monde.x >= 11300`, texture `orient`).
6. L'écran Atlas (J) et la haute mer reçoivent le même trait de côte fin.

## Fichiers

- À toucher : `jeu/relief.gdshader` (fonction `mer`, fin de `fragment` : `flou`, `cote`, les deux filets), `jeu/atlas.gdshader` (bord terre et mer). Pour le temps : un uniforme `temps` publié par `geographie.gd`. Ce script ne connaît pas la pause (`avancer(dt, zoom)`) : l'appelant (`terrain.gd` ou `campagne.gd`) lui transmet un temps qui s'arrête en pause ; ces quelques lignes sont les seules permises dans ces fichiers.
- À ne pas toucher : l'ombrage et les teintes de terre (retouche 5, à fusionner avant), la projection (`vertex`), les données de côte et leur fabrication (`carte/`, `outils/carte/`), la bataille navale, la simulation, `project.godot`, la scène principale.

## Contraintes

Rendu Compatibility. Pas de texture nouvelle au-delà de 200 Ko ; le bruit existant (`grain`) suffit. Vagues arrimées au monde, pas à l'écran. Pas d'animation qui force un redessin coûteux à l'arrêt : mesurer le temps d'image caméra immobile, avant et après, et ne pas dépasser 0,5 ms de plus à 1 600 × 900 ; prévoir un réglage pour couper l'animation. Noms de mers, routes maritimes, flottes et voile d'exploration restent lisibles. Nord en haut. Style : `STUDIO/DIRECTION-ARTISTIQUE.md`. Teintes d'estampe : pas de bleu saturé, pas d'écume blanche pure.

## Références

Cartes marines et atlas gravés vers 1600 (Waghenaer, *Spieghel der Zeevaerdt*, 1584 ; Hondius, 1606 ; Blaeu) : côte au trait, hachures de rivage, mer pointillée ou ondée. Trait de côte du projet : sources et licences dans `outils/carte/FORMAT.md`, à ne pas remplacer.

## Vérifier

- Tests rapides verts ; `jeu/outils/valider-cotes.cjs` et `jeu/outils/cotes.gd` toujours verts ; compilation du shader sans avertissement en `--rendering-driver opengl3`.
- Captures avant et après, même cadrage, France au 1er mars 1607 : Europe entière ; Bretagne et Manche au zoom 2,2 (Brest) ; bouches de l'Escaut et Zélande au zoom 5 ; Antilles ; Saint-Laurent et Québec ; un raccord de tuile en mer ; l'écran Atlas (J).
- Trois images successives à deux secondes d'écart sur la Bretagne, pour juger le mouvement, et une image en pause.
- Mesure du temps d'image caméra immobile.

## Branche

`codex/cote-et-vagues`, PR en brouillon vers main, après la fusion de la retouche 5.
