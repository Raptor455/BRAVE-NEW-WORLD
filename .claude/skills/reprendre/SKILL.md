---
name: reprendre
description: Reprendre un chantier BRAVE NEW WORLD en début de session ou après une pause. À utiliser dès qu'on revient sur une branche, une PR ou une tâche commencée.
---

1. `git fetch origin` puis `git status` et `git log --oneline -5` : savoir sur quelle branche on est et ce qui a changé.
2. Lire le tableau des chantiers sur main, pas la copie locale : `git show origin/main:STUDIO/CHANTIERS.md` (s'il existe). Vérifier qu'aucun autre chantier ne tient les mêmes fichiers.
3. Si une PR existe pour la branche : `gh api repos/Raptor455/BRAVE-NEW-WORLD/pulls?head=Raptor455:<branche>` puis lire son corps et les derniers commentaires.
4. Lancer les tests rapides : `godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd`. Noter ce qui échoue avant de toucher au code.
5. Résumer en trois lignes : où en est le chantier, ce qui reste, la prochaine étape. Puis continuer.

Ne pas relire tout le dépôt : `AGENTS.md` et le fichier du chantier suffisent. Pour chercher, préférer l'agent `explorateur`.
