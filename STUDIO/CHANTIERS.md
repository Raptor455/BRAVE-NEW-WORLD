# Chantiers en cours

Ce tableau dit qui travaille sur quoi. Chaque session, Claude ou Codex, le lit **sur main** avant de commencer (`git show origin/main:STUDIO/CHANTIERS.md`) et met sa ligne à jour dans sa propre PR.

| Chantier | Domaine et fichiers tenus | Branche | Qui | État |
|---|---|---|---|---|
| A1 · Architecture : renommage en `jeu/` | tout `jeu/` (seul chantier dans le code Godot), chemins dans `.github/`, `outils/`, `installeur/`, `.claude/` | `claude/project-thread-ujfljs` | Claude | en cours |
| A2 · Architecture : squelette de simulation | `jeu/simulation/`, `jeu/commandes/`, `jeu/tests/test_*.gd`, `project.godot` | à créer après A1 | Claude | à faire |
| B · Inventaire des mécaniques | `STUDIO/INVENTAIRE.md` | `claude/*` | Claude | à faire |
| C · Données 1607 lisibles | `outils/donnees/`, `jeu/donnees/1607/` | `claude/*` | Claude | à faire |
| D · Règles du socle : cahier et références | `docs/regles/`, `outils/regles/`, `jeu/tests/references/` (sauf `bataille*`) | `claude/*` | Claude | à faire |
| E · Bataille Pike & Shot : cahier et références | `docs/regles/bataille*`, `outils/regles/bataille*`, `jeu/tests/references/bataille*` | `claude/*` | Claude | à faire |
| F · Écrans simples (carte, gouvernement, diplomatie) | `docs/interface/` | `claude/*` | Claude | à faire |
| G · Briefs des retouches graphiques | `STUDIO/briefs-graphiques/` | `claude/*` | Claude | à faire |

États possibles : à faire, en cours, en relecture, en fusion, fini (la ligne est alors retirée).

## Règles pour travailler à plusieurs en même temps

1. **Une tâche, une branche, une PR, une session.** Une PR fait moins de 400 lignes. Au-delà, découper.
2. **Un domaine par session.** Deux sessions ne tiennent jamais les mêmes fichiers. Si un fichier voulu est déjà tenu, attendre ou demander à Baptiste.
3. **L'étape « architecture » passe seule.** Le renommage vers `jeu/` et le découpage simulation, commandes, données, affichage, tests se font avant tout travail en parallèle, sans autre chantier ouvert.
4. **Fichiers partagés tenus par la session d'intégration seulement** : `project.godot`, la scène principale, le schéma de l'état du jeu, la liste des commandes. Une autre session qui en a besoin le dit dans sa PR, et l'intégration fait le changement.
5. **Se mettre à jour souvent** : `git fetch origin` puis rebaser sa branche sur `origin/main` avant de pousser.
6. **Fusionner dans l'ordre d'arrivée**, une PR à la fois, quand le contrôle `controle` et le flux `Godot` sont verts.
7. **Codex** prend les détails graphiques sur une branche à lui, avec un brief écrit (skill `brief-codex`).

Les réservations locales de `outils/studio/bnw.py reserver` restent utiles sur une même machine. Ce tableau sert entre machines et entre sessions cloud.
