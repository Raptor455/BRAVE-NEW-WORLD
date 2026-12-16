# BRAVE NEW WORLD : consignes communes (Claude et Codex)

Jeu de stratégie historique, de 1607 à 1815, sous Godot 4.7.2 (rendu Compatibility). On joue une compagnie (mode principal, esprit Mount & Blade) ou un pays, en temps réel avec pause. Baptiste est le directeur du jeu : il valide la vision et tout changement visible. Décidé le 16 décembre 2026 : tout passe dans Godot, règles comprises, en retravaillant la V250. L’ancien jeu navigateur ne sert plus que de référence.

## Principes de jeu

- Profond mais simple : peu de boutons, l’essentiel d’abord, le détail un clic plus loin. EU4 en modèle.
- Tout changement visible (carte, interface, unités) est montré rendu en jeu, avec des captures réelles. Distinguer les maquettes du jeu livré.
- Rigueur historique, sans juger les époques. Nord en haut. Batailles en petits carrés lisibles à faible zoom.

## Où est quoi

- [prototypes/campagne31](prototypes/campagne31/) : le projet Godot, base jouable. Son [guide](prototypes/campagne31/README.md) et l’[architecture](STUDIO/ARCHITECTURE.md).
- `prototypes/campagne31/tests` : tests rapides sans écran et script de capture.
- [src](src/) et les pages `*.html` : ancien jeu navigateur, gelé. Il calcule encore les règles via Node et Chromium, jusqu’à leur portage dans Godot.
- [carte](carte/) : données et fabrication de la carte.
- [STUDIO](STUDIO/) et [outils/studio](outils/studio/) : état du projet, protocole, commandes `bnw.py`.

## Architecture cible (étape « architecture » du plan)

Le dossier Godot sera renommé `jeu/`, dans une PR à part, avec :
- `simulation/` : règles pures, sans nœud de scène ni interface, temps à pas fixes, hasard avec graine. Elle tourne sans affichage (serveur qui fait foi, 16 joueurs à terme).
- `commandes/` : chaque ordre, du joueur ou de l’IA, est une commande sérialisable.
- `donnees/` : données lisibles (JSON, .tres).
- `affichage/` : carte et interface. Lit l’état, envoie des commandes, ne modifie jamais l’état.
- `tests/` : tests sans écran.

D’ici là, tout nouveau code suit déjà cette séparation.

## Règles de code

- Un script par sujet, nom stable, sans numéro de version (plus de nouveaux `atlas240.gd`).
- L’état complet se sauvegarde et se recharge. Préserver les sauvegardes et le multijoueur existants.
- Textes du jeu en français, regroupés pour la traduction.
- Aucun fichier de plus de 1 Mo dans Git. Les originaux d’images restent hors dépôt.
- Dépôt public : ni secret, ni pack propriétaire, ni donnée personnelle. Conserver les licences et documenter les sources.
- Ne pas modifier `index.html`, `bataille.html` ni `naval.html` à la main. Si `src` doit changer, modifier les blocs `.part` puis `python3 outils/assembler.py` et `--verifier`.

## Travailler

- Une tâche = une branche = une PR en brouillon vers main, petite (moins de 400 lignes visées). Jamais de push direct sur main.
- Avant de commencer : lire `STUDIO/CHANTIERS.md` sur origin/main et y inscrire son domaine.
- Essais en arrière-plan, profil isolé. Laisser au joueur l’ouverture de son installation.
- Avant de livrer : tests verts, captures pour tout changement visible, bilan court en français (ce qui change pour le joueur, comment l’essayer, tests lancés, limites).
- Le passage « controle » de la CI est exigé avant toute fusion.
- Ne jamais dire qu’un test est passé sans l’avoir lancé.

## Commandes

- Tests rapides (secondes) : `godot --headless --path prototypes/campagne31 -s res://tests/lancer.gd`
- Syntaxe d’un script : `godot --headless --path prototypes/campagne31 --check-only --script res://campagne.gd`
- Captures sans écran : voir la skill `capture-en-jeu` (Linux, `xvfb-run`).
- Version Windows à essayer : flux GitHub « Essai Windows ».
- Outils du Studio : `python3 -B outils/studio/bnw.py etat|audit|test`, décrits dans le [protocole](STUDIO/PROTOCOLE.md).
