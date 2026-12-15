# Travailler avec Studio BNW 1.0

## Reprendre un chantier

Depuis la racine Git, utiliser Python 3.11 ou plus récent et Git avec `python3 -B outils/studio/bnw.py etat`. Sous Windows employer `.\bnw.cmd etat`. La variable BNW_PYTHON permet de préciser un chemin absolu vers Python si nécessaire. Le raccourci reconnaît également l’environnement Python de validation déjà présent à côté de cette copie. Toutes les commandes acceptent `--help`. Les sept outils dev, test, capture, balance, build, release et audit acceptent aussi le préfixe `bnw-`.

1. Lire [l’état](ETAT-DU-PROJET.md), la dernière fiche pertinente et les réservations. Contrôler les modifications locales. Vérifier la base distante avant de partir sur une branche attribuée.
2. Pour deux fils simultanés, utiliser deux branches dans des worktrees Git liés au même dépôt. Suivre les consignes de l’environnement pour leur emplacement et leur rattachement au fil. Ne jamais changer la branche sous les pieds d’un autre fil.
3. Réserver les fichiers ou dossiers relatifs à la racine. Exemple pour une tâche fictive de documentation, à adapter au périmètre réel.

```powershell
.\bnw.cmd etat
.\bnw.cmd reserver note-carte STUDIO/ARCHITECTURE.md
.\bnw.cmd test rapide --plan
.\bnw.cmd test rapide
```

Les réservations sont coopératives. Un verrou SQLite refuse les collisions de chemin, de sous-dossier et de nom sur les copies liées. Le registre et les cartes sont dans `.bnw-studio` de la copie principale. Un second verrou limite les lots lourds à un à la fois. Si occupé, différer l’essai. Les verrous d’exécution se libèrent à la fermeture du processus. Les réservations durent jusqu’à `fin` ou `liberer note-carte` sur la branche et la copie d’origine. Après une interruption, vérifier avec le fil concerné avant de reprendre une réservation. Deux clones indépendants ou deux PC ont des registres distincts. Dans ce cas, annoncer le périmètre dans les PR et consulter celles qui sont ouvertes. Git ne bloque pas une édition manuelle.

## Préparer et réutiliser la carte

`dev` affiche les chemins et vérifie les prérequis locaux. Pour les tests de jeu, configurer les chemins absolus GODOT (4.7.2), BNW_NODE (Node 22), NODE_PATH (dossier node_modules avec Playwright 1.63.0), PLAYWRIGHT_BROWSERS_PATH (Chromium associé), CONTROLE_LIB (bibliothèques web) et BNW_MONDE (campagne hors ligne de la même révision). Les variables explicites ont priorité sur les dossiers voisins de validation reconnus. Garder les dépendances hors Git. Pour les essais web Windows, rendre aussi python3 disponible dans le PATH.

Pour la première génération, suivre [le guide de la campagne](../prototypes/campagne31/README.md), section des exports par hors-ligne.py, geographie.cjs et terroirs.cjs. Refaire ces exports après une modification de leurs entrées, dans une copie de travail dédiée. Éviter de partager un monde en cours d’écriture.

- Après un export vérifié, `dev --cache sauver` conserve une copie locale identifiée par les sources et le manifeste du monde. Le contrôle des empreintes vérifie l’intégrité des ressources. Il faut aussi vérifier la provenance de l’export.
- Dans une nouvelle copie liée, `dev --cache restaurer` vérifie les empreintes et copie les fichiers absents si le dossier donnees n’existe pas. Un dossier existant différent est conservé et signalé. Une clé introuvable exige de préparer la carte.
- Les profils de test et rapports locaux sont conservés par exécution dans `.bnw-studio/rapports` de chaque copie. Ne pas les ajouter au dépôt. Contrôler l’espace libre avant plusieurs fabrications.

## Choisir la vérification

Sous Windows, si le chargement hors ligne expire alors que les processus de test reçoivent très peu de temps processeur, attendre la fin des autres lots et relancer avec `$env:BNW_STUDIO_PRIORITE='normale'` pour ce terminal. Les fenêtres restent hors écran et les profils isolés. Par défaut Studio garde une priorité inférieure à la normale.

`test` sélectionne les chemins modifiés depuis l’ancêtre commun avec origin/main ou main, y compris les modifications locales et les nouveaux fichiers non ignorés. Sans référence disponible, seuls les changements locaux sont détectés. Sur main déjà synchronisée, indiquer la base antérieure avec `--base`. Pour isoler un essai, `--fichiers` remplace la détection automatique. Vérifier le plan, compléter manuellement les dépendances indirectes.

| Moment | Commande | Portée |
|---|---|---|
| Chaque itération | `test rapide` | Audit, syntaxe et règles ciblées. Pour une modification GDScript, passer au lot pour l’exécution. |
| Fonctionnalité | `test lot --plan` puis `test lot` | Parcours navigateur, pont et scènes Godot sélectionnés par nom de source. |
| Intégration | `test complet` | Catalogue local autonome. Les essais d’installation, la reprise depuis V100 et les contrôles CI restent séparés. |
| Équilibrage | `balance --pays fra --ans 1` | Une campagne isolée. Ajouter `--temoin` pour le témoin du scénario économique, conserver les deux JSON avec les mêmes paramètres. |
| Interface | `capture` puis `capture --avant chemin/du/premier/rapport/1` | Sept PNG à 1600 × 900, mesures et galerie HTML locale. Le comparatif exige une date, un jour, un chef, un centre, un zoom et des dimensions identiques. |
| Portable Windows | `build` | Vérifie et archive le lot neuf avant que Godot crée ses fichiers locaux. Ouvre Jouer.cmd en contrôle complet hors écran et valide le ZIP uniquement après succès. |
| Avant PR | `audit` et `release` | Liens, scripts, version, puis propreté Git et SHA. Aucun envoi. Consulter [la publication](PUBLICATION.md). |

Les rapports JSON indiquent révision, commandes, durées et résultats. Inspecter les journaux et les images, en particulier les dates, pays et décisions. Ne pas présenter une répétition du même code comme une évolution graphique. Le niveau rapide ne suffit pas pour valider une diffusion.

## Clore et transmettre

Utiliser un identifiant unique par tâche. La clôture écrit une fiche sans écraser une fiche existante, relève la branche, HEAD et l’état Git, puis libère les chemins. Exemple de syntaxe à remplacer par les résultats réels.

```powershell
.\bnw.cmd fin note-carte --fait "Documentation relue" --reste "Export à vérifier" --decision "Carte inchangée" --tests "Indiquer commandes et résultats" --limite "Aucun essai visuel" --suite "Reprendre l’export"
```

Relire la fiche et retirer les informations privées avant de l’inclure dans le commit. Ouvrir une PR en brouillon vers main. Après une livraison validée, mettre à jour les références stables et l’historique. Les fils déjà ouverts doivent relire ces fichiers. Un autre clone récupère les consignes et les fiches par Git.
