---
name: livrer
description: Livrer un chantier terminé : vérifier, pousser la branche, ouvrir la PR en brouillon et préparer la fusion. À utiliser à la fin de chaque tâche.
---

1. Tests : `godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd` doit afficher `TESTS OK`. Faire relire le diff par l'agent `relecteur`.
2. Si un écran a changé : captures avec `capture-en-jeu`.
3. Commit en français, petit et clair. Jamais de fichier de plus de 1 Mo, jamais les pages assemblées, jamais `donnees/`.
4. `git push -u origin <branche>` (jamais sur main) puis ouvrir la PR en brouillon vers main avec `gh api repos/Raptor455/BRAVE-NEW-WORLD/pulls -f draft=true ...`. Corps : un paragraphe « Avant : », un paragraphe « Après : », puis « Comment ».
5. Attendre le contrôle obligatoire `controle` et le flux `Godot`. Corriger tout échec, ne jamais désactiver un test.
6. Mettre à jour la ligne du chantier dans `STUDIO/CHANTIERS.md` (dans la même PR).
7. La fusion se fait seulement quand Baptiste l'a validée ou l'a déléguée pour ce chantier, et que tout est vert.
