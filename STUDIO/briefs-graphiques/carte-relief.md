# Retouche 5 · Carte avec relief

**But pour le joueur.** Il lit le terrain sans activer de mode : les Alpes et les Pyrénées se dressent, les vallées se creusent, un col se repère, et il comprend pourquoi son armée ralentit avant même de regarder le coût de l'ordre.

## État actuel

- Le sol de la carte de campagne est dessiné par `jeu/relief.gdshader`, chargé par `geographie.gd` (qui publie les textures `globale`, `altitude`, `masque`, `couvert`, `exploration`…).
- Altitude : fonction `h`, qui mêle la grille mondiale (`globale`, bathymétrie comprise) et les tuiles fines (`altitude`, 1 152 km de côté, poids `finesse`).
- Ombrage : dans `fragment`, la pente est mesurée sur un pas de 4,5 km (1,35 km avec les tuiles fines), puis `ombre = clamp(-dot(pente, vec2(.00088,.00122)), -.27, .26)`. Lumière fixe venant du nord-ouest, une seule échelle, ombrage plafonné bas : le relief est discret.
- Teintes d'altitude : vert sombre vers 320 à 1 050 m, brun de 880 à 1 850 m, clair au-dessus de 1 690 m. Hachures sépia dans les pentes à l'ombre, qui apparaissent entre les zooms 1,4 et 2,6 et restent ensuite.
- Mode « Relief » (touche K, `campagne.gd` : `courbes`) : feuille topographique avec courbes de 100 m et maîtresses de 500 m. C'est un mode à part, que la refonte d'interface veut ranger un clic plus loin.
- La carte de campagne garde `relief.gdshader` à tous les zooms (0,38 à 64). `atlas.gdshader` sert à deux autres écrans, l'Atlas (touche J, `atlas.gd`) et la haute mer (`haute_mer.gd`), et n'a qu'une pente très légère. En vue politique (`politique` proche de 1), le coefficient d'ombrage passe de 1,20 à 0,63, soit environ la moitié.

## Résultat attendu

1. **Relief lisible par défaut**, à trois échelles : au loin (zoom inférieur à 2) les grands massifs se détachent ; en vue régionale (2 à 8) vallées, crêtes et cols ; de près (plus de 8) les versants, sans écraser champs et bois.
2. **Ombrage d'estampe à plusieurs échelles** : combiner une pente large (15 à 20 km) pour les massifs et une pente fine pour les versants ; lumière du nord-ouest comme sur les cartes anciennes ; versants éclairés légèrement réchauffés, versants à l'ombre refroidis et hachurés. Les plaines restent plates et claires : pas de bruit pris pour du relief.
3. **Hautes terres** : roche et neige mieux séparées au-dessus de 2 000 m (Alpes, Pyrénées, Andes), limite de neige qui suit la latitude si le coût reste faible.
4. **Vue politique** : le relief reste perceptible sous les couleurs des puissances (essayer un coefficient de 0,9 à 1,0 au lieu de 0,63), sans salir les teintes.
5. **Écran Atlas (J) et haute mer** : `atlas.gdshader` reçoit le même traitement en plus simple, pour que les montagnes ne disparaissent pas en changeant d'écran.
6. Le mode courbes (K) continue de marcher tel quel.

## Fichiers

- À toucher : `jeu/relief.gdshader` (fonctions `h`, `fragment`, partie ombrage et teintes d'altitude), `jeu/atlas.gdshader`. Si un uniforme nouveau est nécessaire, `geographie.gd` pour le publier, et rien d'autre dans ce fichier.
- À ne pas toucher : la partie mer et côte du shader (fonction `mer`, filets côtiers : retouche 6), `paysage.gd`, les données de carte (`carte/`, `jeu/donnees/`), la projection (fonction `vertex`), la simulation, `project.godot`, la scène principale.

## Partage du travail

Claude écrit l'ombrage et mesure la fluidité ; Codex règle ensuite teintes et hachures sur captures, dans une seconde PR courte.

## Contraintes

Rendu Compatibility (GLSL ES 3.0) : `fwidth` est permis, pas de boucle longue ni de lecture d'écran. Pas plus de six lectures de texture en plus par pixel ; aucune texture nouvelle de plus de 1 Mo ; rien de précalculé qui gonfle le dépôt. Le relief est arrimé au monde : il ne bouge ni ne scintille quand la caméra glisse. Nord en haut. Style : `STUDIO/DIRECTION-ARTISTIQUE.md`, dont le parcours comparatif Paris ×3, Brest ×2,2, Madrid ×3. Les noms, routes, villes et armées restent lisibles sur les versants sombres : contraste à vérifier sur les Alpes. Fluidité : pas plus de 1 ms par image en plus à 1 600 × 900 sur une carte graphique intégrée ; donner la mesure avant et après.

## Références

Cartes gravées du début du XVIIe siècle (Mercator et Hondius, *Atlas*, édition de 1606 ; Blaeu) pour l'esprit : montagnes ombrées à l'est, lumière venant de l'ouest. L'ombrage continu est une liberté moderne assumée : le dire dans la PR. Données d'altitude déjà dans le projet (sources et licences dans `outils/carte/FORMAT.md`).

## Vérifier

- Tests rapides verts ; le shader se compile sans avertissement en `--rendering-driver opengl3`.
- Captures avant et après, même date (1er mars 1607), même pays (France), même cadrage : Europe entière ; Alpes et Italie du Nord au zoom 3 ; Pyrénées au zoom 3 ; Paris au zoom 3 (plaine : rien ne doit s'assombrir) ; un col alpin au zoom 10 ; Andes et Québec ; les mêmes Alpes en vue politique ; le mode courbes ; l'écran Atlas (J).
- Mesure du temps d'image sur les mêmes vues.

## Branche

`claude/carte-relief`, puis `codex/carte-relief-teintes`, PR en brouillon vers main.
