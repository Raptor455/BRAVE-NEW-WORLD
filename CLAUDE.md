@AGENTS.md

## Propre à Claude Code

- Ne jamais ouvrir `index.html`, `bataille.html`, `naval.html` (plus d’un million de tokens) ni les images : chercher avec grep dans `src/`, et confier les recherches larges à l’agent `explorateur`.
- Dans le cloud, Godot 4.7.2, xvfb et Mesa sont installés au démarrage par `outils/claude/preparer-session.sh` ; la commande est `godot`.
- Recettes : `reprendre` au début, `porter-une-regle` pour passer une règle dans Godot, `capture-en-jeu` pour montrer un rendu, `livrer` en fin de tâche.
- Chaque PR passe par l’agent `relecteur`, et par `verificateur-rendu` si elle change l’image.
- Une session par tâche. La suite se note dans la PR, en dix lignes au plus.
- Écrire à Baptiste en français, en le tutoyant, le résultat d’abord.
