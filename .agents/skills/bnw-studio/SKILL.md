---
name: bnw-studio
description: Reprendre un chantier BRAVE NEW WORLD, coordonner les fils Git, choisir les contrôles Godot, comparer les captures ou préparer une livraison BNW. À utiliser dans le dépôt du jeu.
---

Lire AGENTS.md et STUDIO/ETAT-DU-PROJET.md depuis la copie active. Exécuter `python -B outils/studio/bnw.py etat` ou `.\bnw.cmd etat`. Contrôler la branche et lire la fiche pertinente dans STUDIO/passations. Si le chantier concerne la carte ou le moteur, distinguer les données générées des sources via STUDIO/ARCHITECTURE.md.

Suivre STUDIO/PROTOCOLE.md pour réserver les chemins, isoler les essais et consigner la passation. Examiner le plan de test avant un lot coûteux. Vérifier les images et le cadrage avant de conclure. Indiquer toute couverture manquante.

Pour un paquet, lire STUDIO/PUBLICATION.md et vérifier le canal. Conserver les profils installés intacts. Une préparation locale ne donne aucune autorisation de publication ou de fusion.

Les consignes communes à Claude et Codex sont dans AGENTS.md. Claude Code dispose en plus de skills dans `.claude/skills/` (reprendre, porter-une-regle, capture-en-jeu, ecran-simple, ajouter-contenu, livrer, version-windows, brief-codex) et d'agents dans `.claude/agents/`. Codex peut lire ces fichiers comme des fiches de méthode.
