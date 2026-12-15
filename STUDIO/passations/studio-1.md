# studio-1

2026-12-15T22:16:41+00:00
Branche studio/bnw-1-0 · HEAD 46bafff
Périmètre réservé .agents, .github/workflows, .gitignore, agents.md, bnw.cmd, outils/studio, studio
État Git à la clôture (avant ajout de cette fiche)
~~~
A  .agents/skills/bnw-studio/SKILL.md
M  .github/workflows/controle.yml
M  .github/workflows/essai-windows.yml
M  .github/workflows/installeur.yml
A  .github/workflows/studio.yml
M  .gitignore
M  AGENTS.md
A  STUDIO/ARCHITECTURE.md
A  STUDIO/BUGS-CONNUS.md
A  STUDIO/DIRECTION-ARTISTIQUE.md
A  STUDIO/ETAT-DU-PROJET.md
A  STUDIO/FEUILLE-DE-ROUTE.md
A  STUDIO/HISTORIQUE.md
A  STUDIO/MECANIQUES.md
A  STUDIO/PROTOCOLE.md
A  STUDIO/PUBLICATION.md
A  bnw.cmd
A  outils/studio/atelier.py
A  outils/studio/bnw.py
A  outils/studio/controles.py
A  outils/studio/execution.py
A  outils/studio/test_atelier.py
A  outils/studio/test_controles.py
A  outils/studio/test_execution.py
~~~

## Fait
Studio BNW 1.0, compétence, commandes, registre partagé, documentation et CI de validation.

## Reste
Contrôles GitHub sur la branche puis arbitrage de la fusion.

## Decision
Godot V110 reste la base. Séparer le canal de développement et la stable. Réserver par chemins dans les copies liées.

## Tests
13 contrôles rapides réussis dont 27 tests Python et 22 tests Node. Collision refusée entre deux copies liées, 411 fichiers restaurés après correction des fins de ligne. Deux séries de sept vues au même cadrage. France 360 jours et 13 relevés. Portable hors ligne V110 ouverte directement en profil isolé, contrôle complet réussi et ZIP de 3959 entrées vérifié.

## Limite
Deux essais initiaux interrompus à la compression après création du marqueur Chromium. Le ZIP est désormais vérifié avant démarrage et validé après essai. Catalogue intégral et VM Windows de CI non exécutés localement.

## Suite
Examiner les contrôles de la PR et les durées du cache. Actualiser la référence stable uniquement après une livraison du jeu.

## Exécutions locales pendant la réservation

Les contrôles enregistrés peuvent précéder les dernières modifications.
- 2026-12-15T22:04:49+00:00 · 46bafffd · 1 réussis sur 1 enregistrés · 46.4 s
- 2026-12-15T22:06:14+00:00 · 46bafffd · 1 réussis sur 1 enregistrés · 62.4 s
- 2026-12-15T22:07:18+00:00 · 46bafffd · 0 réussis sur 1 enregistrés · 116.8 s
- 2026-12-15T22:09:16+00:00 · 46bafffd · 0 réussis sur 1 enregistrés · 104.7 s
- 2026-12-15T22:10:32+00:00 · 46bafffd · 13 réussis sur 13 enregistrés · 14.7 s
- 2026-12-15T22:11:15+00:00 · 46bafffd · 1 réussis sur 1 enregistrés · 179.1 s
- 2026-12-15T22:13:26+00:00 · 46bafffd · 13 réussis sur 13 enregistrés · 14.6 s
- 2026-12-15T22:15:10+00:00 · 46bafffd · 13 réussis sur 13 enregistrés · 10.4 s
