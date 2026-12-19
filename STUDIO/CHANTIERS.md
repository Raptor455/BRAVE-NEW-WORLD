# Chantiers en cours

Ce tableau dit qui travaille sur quoi. Chaque session, Claude ou Codex, le lit **sur main** avant de commencer (`git show origin/main:STUDIO/CHANTIERS.md`) et met sa ligne à jour dans sa propre PR.

| Chantier | Domaine et fichiers tenus | Branche | Qui | État |
|---|---|---|---|---|
| T13 · Performance de la simulation (parité V250) | accélérations sans changer les résultats dans `jeu/simulation/*` (petites retouches), `jeu/tests/cadence.gd` | `claude/project-thread-t0fb9k` | Claude | fini (PR 257) |
| T10 · Compagnie louée et passation (parité V250) | `jeu/simulation/libres.gd`, `jeu/commandes/libres*`, `jeu/affichage/ecrans/compagnies.*`, `textes_libres.gd` | `claude/project-thread-ybcpit` | Claude | fini |
| T1 · Toutes les touches et la barre (parité V250) | `raccourcis.gd`, `panneau_armees.gd` (barre de flotte), `calques/86_prevision.gd`, `test_affichage_barre.gd` ; retouches dans `interface.gd`, `scene_partie.gd` (P1 fini, PR 209), `60_ordres.gd`, `ecrans/menu.gd`, `ecrans/armees.gd`, textes | `claude/project-thread-w245bd` | Claude | en cours |
| P1 · Départ, mode pays, barres d'outils (parité V250) | `jeu/affichage/ecrans/depart.*`, `textes_depart.gd`, `simulation/depart.gd` ; tient `pilote.gd`, `interface.gd`, `scene_partie.gd`, `simulation/monde.gd`, `project.godot` pendant la vague Parité | `claude/project-thread-x7hkqw` | Claude | en cours |
| T8 · Règles absentes du royaume (parité V250) | `jeu/simulation/couronne_provinces.gd`, `couronne_maison.gd`, `couronne_tresor.gd` (nouveaux), branchement dans `couronne.gd`, `jeu/commandes/couronne/`, cahier et références `royaume`, onglets du Gouvernement après G1 | `claude/project-thread-7c5qcy` | Claude | en cours |
| B · Inventaire des mécaniques | `STUDIO/INVENTAIRE.md` | `claude/*` | Claude | à faire |
| C · Données 1607 lisibles | `outils/donnees/`, `jeu/donnees/1607/` | `claude/*` | Claude | à faire |
| D · Règles du socle : cahier et références | `docs/regles/`, `outils/regles/`, `jeu/tests/references/` (sauf `bataille*`) | `claude/*` | Claude | à faire |
| E · Bataille Pike & Shot : cahier et références | `docs/regles/bataille*`, `outils/regles/bataille*`, `jeu/tests/references/bataille*` | `claude/*` | Claude | à faire |
| F · Écrans simples (carte, gouvernement, diplomatie) | `docs/interface/` | `claude/*` | Claude | à faire |
| G · Briefs des retouches graphiques | `STUDIO/briefs-graphiques/` | `claude/*` | Claude | à faire |
| V2-T · Temps et calendrier | `jeu/simulation/temps.gd`, `horloge.gd`, `jeu/commandes/temps.gd`, `jeu/tests/test_temps.gd` | `claude/*` | Claude | à faire |
| V2-K · Carte et données | `jeu/simulation/carte.gd`, `donnees.gd`, `jeu/commandes/carte.gd`, `jeu/tests/test_carte.gd` | `claude/*` | Claude | à faire |
| V2-Tr · Troupes | `jeu/simulation/troupes.gd`, `jeu/commandes/troupes.gd`, `jeu/tests/test_troupes.gd`, `outils/regles/troupes.cjs` | `claude/*` | Claude | à faire |
| V2-M · Marche | `jeu/simulation/marche.gd`, `jeu/commandes/marche.gd`, `jeu/tests/test_marche.gd` | `claude/*` | Claude | à faire |
| V2-R · Ravitaillement | `jeu/simulation/ravitaillement.gd`, `jeu/commandes/ravitaillement.gd`, `jeu/tests/test_ravitaillement.gd` | `claude/*` | Claude | à faire |
| V2-E · Économie | `jeu/simulation/economie.gd`, `jeu/commandes/economie.gd`, `jeu/tests/test_economie.gd` | `claude/*` | Claude | à faire |
| V2-C · Compagnie | `jeu/simulation/compagnie.gd`, `jeu/commandes/compagnie.gd`, `creer_compagnie.gd`, `jeu/tests/test_compagnie.gd`, `docs/regles/compagnie.md`, `outils/regles/compagnie.cjs` | `claude/*` | Claude | à faire |
| V2-B · Bataille Pike | B · Bataille Pike & Shot | Shot | `jeu/simulation/bataille*.gd`, `jeu/commandes/bataille.gd`, `jeu/tests/test_bataille.gd` | `claude/*` | Claude | à faire |
| V2-V · Affichage, nouvelle scène de partie | `jeu/affichage/`, `jeu/tests/test_affichage.gd`, `docs/interface/captures-v2/` | `claude/*` | Claude | à faire |
| V3-0 · Intégration de la vague 3 | domaines réservés de la vague 3, fichiers d'intégration | `claude/project-thread-ujfljs` | Claude | en cours |
| V3-D · Diplomatie et guerres des couronnes | `jeu/simulation/diplomatie.gd`, `jeu/commandes/diplomatie.gd`, `test_diplomatie.gd`, cahier et références `diplomatie` | `claude/*` | Claude | à faire |
| V3-S · Sièges et contrôle des provinces | `sieges.gd` (simulation, commandes), `test_sieges.gd`, cahier et références `sieges` | `claude/*` | Claude | à faire |
| V3-L · Lignes et convois terrestres | `lignes.gd` (simulation, commandes), `test_lignes.gd`, cahier et références `lignes` | `claude/*` | Claude | à faire |
| V3-IA · IA des couronnes et missions | `ia.gd`, `ia_*.gd` (simulation), `commandes/ia.gd`, `test_ia.gd`, cahier et références `ia` | `claude/*` | Claude | à faire |
| V3-CA · Camp, famille, héritier | `camp.gd` (simulation, commandes), `test_camp.gd`, `docs/regles/camp.md` | `claude/*` | Claude | à faire |
| V3-EC · Écran Compagnie | `jeu/affichage/ecrans/compagnie.*`, `test_ecran_compagnie.gd`, `docs/interface/captures-v3/compagnie/` | `claude/*` | Claude | à faire |
| V3-EG · Écrans gouvernement et diplomatie | `jeu/affichage/ecrans/gouvernement.*`, `diplomatie.*`, leurs tests et captures | `claude/*` | Claude | à faire |
| V3-BS · Bascule et rangement de l'ancien code | scripts à la racine de `jeu/`, `jeu/outils/`, `installeur/` | `claude/*` | Claude | à faire |
| V3-MER · Flottes et navigation | `mer.gd` (simulation, commandes), `test_mer.gd`, cahier et références `mer` | `claude/*` | Claude | à faire |
| V3-COL · Colonisation par zones | `colonisation.gd` (simulation, commandes), `test_colonisation.gd`, cahier et références | `claude/*` | Claude | à faire |
| AF-8 · Bataille commandée | `jeu/affichage/ecrans/bataille*.gd`, `textes_bataille.gd`, `jeu/affichage/lecture_bataille.gd`, `jeu/commandes/bataille*.gd`, `jeu/simulation/bataille.gd` et `bataille_ordres.gd`, `test_ecran_bataille.gd` | `claude/project-thread-57auga` | Claude | en cours |
| B2 · Bataille dans la campagne (parité V250) | `jeu/simulation/bataille.gd` (rencontre, suites, repli), `bataille_regles.gd`/`bataille_pas.gd` (multiplicateurs `mod`), `jeu/commandes/trancher_bataille.gd`, `test_bataille_campagne.gd`, puis le conseil et le registre des combats | `claude/project-thread-t6a73n` | Claude | en cours |
| V3-COM · Commerce, zones et routes | `commerce.gd` (simulation, commandes), `test_commerce.gd`, cahier et références | `claude/*` | Claude | à faire |
| V3-NAT · Nations amérindiennes | `nations.gd` (simulation, commandes), `test_nations.gd`, cahier et références | `claude/*` | Claude | à faire |
| V3-CO · Mode pays | `couronne.gd` (simulation, commandes), `test_couronne.gd`, cahier et références | `claude/*` | Claude | à faire |
| AF-10 · Ambiance de la carte | `jeu/affichage/calques/35_ambiance.gd`, `lecture_ambiance.gd`, `jeu/simulation/exploration.gd`, `test_exploration.gd`, `test_affichage_ambiance.gd` | `claude/project-thread-w61b31` | Claude | en relecture |
| Parité E1 · État-major, généraux, missions | `jeu/simulation/generaux.gd`, `jeu/donnees/etat_major/`, généraux et corps dans `troupes.gd`, `commandes/ia.gd` (missions), `affichage/ecrans/etat_major.*`, `affichage/portraits.gd`, calque des fronts | `claude/project-thread-9tx9uj` | Claude | en cours |
| AF-4 suite · Clic droit vers un point libre (avec AF-3) | `jeu/affichage/lecture_ordres.gd`, `calques/60_ordres.gd`, `panneau_armees.gd`, `textes_ordres.gd`, `jeu/tests/test_affichage_ordres.gd` | `claude/project-thread-ovaz2o` | Claude | en cours |
| B1 · Bataille : vue, commandes, formations (parité V250) | `jeu/affichage/ecrans/bataille*.gd`, `textes_bataille.gd`, `jeu/simulation/bataille_ordres.gd`, `bataille_pas.gd`, `test_ecran_bataille.gd`, `test_bataille_ordres.gd`, `capture_bataille.gd` | `claude/project-thread-mynir3` | Claude | en cours |
| Parité V2 · Villes fidèles et survol | `jeu/affichage/calques/20_villes.gd`, `jeu/affichage/lecture_lieux.gd`, `jeu/tests/test_affichage_villes.gd` | `claude/project-thread-o6hao4` | Claude | en fusion |
| G1 · Gouvernement, marchés et édits (parité V250) | `jeu/affichage/ecrans/gouvernement*.gd`, `couronnes_lecture.gd`, `textes_couronnes.gd`, `jeu/simulation/couronne*.gd`, `jeu/commandes/couronne/` | `claude/project-thread-rbpmf0` | Claude | en cours |
| P2 · Temps, pauses et sauvegardes (parité V250) | `jeu/affichage/archives.gd`, `calques/85_temps.gd`, `ecrans/menu.*`, `reglages.gd`, `textes_menu.gd`, `textes_temps.gd`, `jeu/simulation/sauvegarde.gd`, textes du lanceur | `claude/project-thread-ttwews` | Claude | en relecture |
| X1 · Parité V250 : colonies, convois, nations pour les couronnes | `nations.gd`, `commerce.gd`, `colonisation.gd` (simulation, commandes), `ecrans/nations.*`, `commerce.*`, `colonies.*`, leurs tests | `claude/project-thread-syvouh` | Claude | en cours |
| O1 · Ordres d'armée complets (parité V250) | `simulation/troupes.gd` (commande_par, congés, avec V2-Tr), `calques/60_ordres.gd`, `lecture_ordres.gd`, `panneau_armees.gd`, `textes_ordres.gd`, `lecture_lieu.gd`, `ecrans/lieu.gd`, `ecrans/armees.*`, `revue_regiments.gd` | `claude/project-thread-64osxo` | Claude | en cours |
| K1 · Compagnie qui agit, camp et famille | `jeu/affichage/ecrans/compagnie*.gd`, `jeu/simulation/compagnie.gd`, `camp.gd`, leurs commandes et tests | `claude/project-thread-lmyuc9` | Claude | en cours |
| J1 · Journal, livre, buts et fin de partie (parité V250) | `jeu/simulation/buts.gd`, `jeu/commandes/buts*`, `jeu/affichage/ecrans/buts*`, `journal.*`, `lecture_buts.gd`, `lecture_depeches.gd`, `textes_buts.gd`, `textes_aide.gd`, `calques/9*.gd`, `ecrans/livre.*` | `claude/project-thread-a47u3c` | Claude | en cours |
| M2 · Combat naval, pirates, chantiers | `jeu/simulation/mer_combat*.gd`, `pirates.gd`, `calques/84_pirates.gd`, `lecture_pirates.gd`, `mer.gd` (usure, chantiers), `commandes/mer/`, `affichage/calques/85_mer_combat.gd`, `lecture_mer_combat.gd`, `textes_mer_combat.gd`, `test_mer_combat*.gd`, cahier et références `mer_combat` | `claude/project-thread-pyr3vd` | Claude | en cours |
| A3 · Camp et ordres de marche (parité V250) | `jeu/simulation/marche_ordres.gd`, `jeu/commandes/camper.gd`, `ordre_de_marche.gd`, `embuscade.gd`, `refuser_bataille.gd`, `test_marche_ordres.gd` ; touches légères dans `simulation/marche.gd` | `claude/project-thread-xaiy2m` | Claude | en cours |
| Parité R2 · Contrôle des provinces, puis modes de carte (C2) | `jeu/simulation/controle*.gd`, `commandes/controle.gd`, `place_ordre.gd`, `province_secours.gd`, `test_controle*.gd`, cahier et références `controle` | `claude/project-thread-dsdnfe` | Claude | en cours |
| Parité T4 · Garnisons, patrouilles, génie, intendance des armées, bilan des vivres | `jeu/simulation/garnison.gd`, `genie.gd`, `commandes/garnison.gd`, onglet Service de `ecrans/etat_major.gd`, `test_garnison.gd` | `claude/project-thread-1dj30w` | Claude | en relecture |
| T9 · Québec guidé 1608 (parité V250) | `jeu/simulation/quebec.gd`, `jeu/commandes/quebec*`, `test_quebec.gd`, puis `affichage/ecrans/guide.*`, `lecture_quebec.gd`, `textes_quebec.gd`, `calques/96_guide.gd`, mode Québec de `ecrans/depart.gd` ; ajout léger dans `colonisation.gd` (`fonder_poste`, `raison_ici`) | `claude/project-thread-m1xte5` | Claude | en cours |
| T11 · Finitions de carte et de pions (parité V250) | `calques/48_reperes.gd`, `lecture_reperes.gd`, vision des armées dans `lecture_armees.gd`/`40_armees.gd`, clic droit sur un lieu dans `60_ordres.gd`, chantiers dans `20_villes.gd`/`lecture_lieux.gd`, `test_affichage_reperes.gd` | `claude/project-thread-di1tzg` | Claude | en cours |
| T12 · Colonies : restes (parité V250) | comptoirs de l'IA (`commerce.gd`), bourg promu lieu (`carte.gd` : lieux nés en cours de partie), forts lus par `marche.gd` et `bataille.gd`, éclaireurs de l'IA (`colonisation_ia.gd`), `test_colonies_restes.gd` | `claude/project-thread-f4673f` | Claude | en relecture |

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
