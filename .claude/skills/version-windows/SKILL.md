---
name: version-windows
description: Faire tester une version Windows du jeu sans la publier. À utiliser avant une livraison à Baptiste ou quand l'installeur change.
---

Pas de Windows dans les sessions cloud : on passe par GitHub.

1. Le flux « Essai Windows sans publication » se lance seul sur une PR qui touche `installeur/`, `prototypes/campagne31/outils/portable.py`, `outils/controle/windows.js` ou le flux lui-même.
2. Pour un essai sans changer ces fichiers, demander à Baptiste avant de lancer quoi que ce soit à la main.
3. Lire le résultat : `gh api repos/Raptor455/BRAVE-NEW-WORLD/actions/runs?branch=<branche>` puis les artefacts du run.
4. Ne jamais publier une version (`installeur.yml`, canal stable) sans l'accord explicite de Baptiste. Lire `STUDIO/PUBLICATION.md` avant.
