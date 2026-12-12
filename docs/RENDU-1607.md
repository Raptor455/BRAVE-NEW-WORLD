# Rendu de campagne et essai Godot • 12 décembre 2026

**Décision proposée** — Conserver la simulation JavaScript et les batailles actuelles. Le compositeur WebGL 2 est disponible à l’essai dans le menu Partie de la carte nord en haut. Le garder facultatif jusqu’aux essais sur PC Windows. Le démonstrateur Godot est indépendant du jeu livré.

## Essayer le rendu de campagne

Ouvrir une partie sur la branche de la PR #25. Dans **Partie → Projection de la carte**, cliquer sur **WebGL 2 · essai** puis fermer le menu. Revenir au même endroit pour sélectionner **Canvas**. On peut aussi ouvrir `index.html?carte=monde&rendu=webgl`. Le choix du menu est local à la session et ne change pas la sauvegarde. La vue de comparaison `?projection=laea` garde son rendu natif.

Les tuiles, cartouches, unités et brouillard sont toujours composés dans le tampon de campagne. Le bloc 024b projette ce tampon sur un maillage en une commande de dessin. L’écran WebGL laisse passer les clics vers la carte. Les sommets restent en mémoire tant que la vue est fixe. Les changements de caméra réutilisent le même tampon GPU. Canvas reprend la main si le navigateur refuse le contexte, si les textures dépassent la limite ou si le contexte est perdu.

| Canvas | WebGL 2 |
|---|---|
| ![Alpes avec Canvas](essais-1607/alpes-canvas.jpg) | ![Alpes avec WebGL](essais-1607/alpes-webgl.jpg) |

Alpes à 8,4° E, 46° N, zoom 3. La différence absolue moyenne par canal RVB, sur deux rendus successifs réduits à 400 × 225, vaut 0,48 sur 255 pour les Alpes et 0,34 pour l’Italie à 12° E, 42° N, zoom 0,58. Le chevauchement des triangles de Canvas et les animations peuvent expliquer une partie des différences.

### Mesures de campagne

France en pause, centre 1° E, 47° N, zoom 1,1, 1 600 × 900. Une même partie en quatre passages. Chaque cellule donne la médiane basse et le 95e centile en millisecondes sur 60 intervalles entre rappels d’animation. Pour le panoramique, 30 déplacements de trois pixels puis retour. Plus bas est préférable.

| Passage | Vue fixe, médiane / p95 | Panoramique, médiane / p95 |
|---|---:|---:|
| Canvas 1 | 83,3 / 100,0 | 83,3 / 100,0 |
| WebGL 1 | 33,4 / 116,6 | 33,4 / 50,1 |
| WebGL 2 | 33,4 / 83,3 | 33,4 / 50,1 |
| Canvas 2 | 66,7 / 116,6 | 66,6 / 83,3 |

L’amélioration médiane est reproductible sur ces passages. Des images lentes subsistent, en particulier à vue fixe. Les mesures ont été faites sous Linux, Chromium 131, SwiftShader et Canvas 2D logiciel. Elles incluent la charge variable du navigateur. Elles ne mesurent ni les performances d’une carte graphique physique ni le coût isolé des shaders.

## Essai de bataille à 13 régiments

| Jeu actuel | [Démonstrateur Godot](../prototypes/godot1607/README.md) |
|---|---|
| ![Plaine du Pô dans le navigateur](essais-1607/plaine-js.jpg) | ![Plaine du Pô dans Godot](essais-1607/plaine-godot.png) |

Les deux essais utilisent les mêmes 6 930 Français et 6 035 Espagnols en 1 440 × 900. Le navigateur utilise le terrain du Pô du banc d’essai. Godot génère un champ original et simplifie les règles, les ordres et les formations. Les captures montrent le début de la rencontre dans le navigateur et le déploiement en pause dans Godot. Les deux **mesures** portent sur une rencontre active, après 10 images de chauffe.

| 60 intervalles | Médiane | p95 |
|---|---:|---:|
| Navigateur, requestAnimationFrame | 50,0 ms | 66,7 ms |
| Godot 4.4.1, frame_post_draw, Mesa llvmpipe | 131,7 ms | 187,7 ms |

Les scènes, les mécanismes de présentation et les pilotes logiciels diffèrent. Ces mesures ne permettent pas de départager les moteurs sur Windows. L’initialisation de la session graphique Wayland a émis des signalements de plantage natif (signal 11) malgré une capture et une mesure obtenues. Aucun export Windows du prototype.

### Essai de retour vers la campagne

Une partie temporaire française rapproche artificiellement deux armées près de Paris au printemps 1607. Le test intercepte la charge v2 de la campagne et conserve son état dans le navigateur. Godot reçoit un identifiant de test et 20 régiments, 8 français et 12 espagnols. Le test valide les effectifs retournés avant d’appeler le traitement de retour du jeu. Le camp français a perdu et ses huit régiments ont conservé des survivants. Ce parcours a révélé une couleur de faction héritée, corrigée dans le bloc 058 et vérifiée pour les cinq puissances dans les deux rôles.

Cette passerelle est réservée aux tests. Le jeu n’exécute pas Godot et n’accepte pas de résultat provenant d’un fichier externe. Le prototype manque encore de règles par type de troupe, d’une reproduction du terrain de campagne et d’une gestion complète des collisions.

## Reproduire

Depuis la racine avec Playwright et Chromium installés comme pour le contrôle du dépôt, et le chemin de Godot défini pour le dernier essai uniquement.

```sh
python3 outils/assembler.py --verifier
node outils/controle/couleurs1607.js
node outils/controle/controle.js seul=projection
node outils/controle/controle.js seul=plaine
GODOT=/chemin/vers/godot node outils/controle/controle.js seul=godot
godot --path prototypes/godot1607 -- --benchmark
```

Exécution locale avec Node 24 et une copie du lanceur adaptée au binaire Chromium disponible, au chargement hors ligne des dépendances et aux délais. Les modules de test sont ceux du dépôt. La sélection des villes, le redimensionnement, le zoom et la perte du contexte ont été vérifiés. Le paquet de `installeur/preparer_jeu.py` a aussi été ouvert sous Chromium en refusant volontairement WebGL 2 pour la projection. Retour sur Canvas vérifié avec 312 lieux. La CI standard et le programme Windows restent à valider.
