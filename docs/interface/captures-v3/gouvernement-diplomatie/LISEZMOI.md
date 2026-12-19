# Gouvernement et Diplomatie : captures réelles

Captures en jeu (Godot 4.7.2, 1600 × 900, scène de partie de la PR 108, compagnie levée à Amiens, 1er mars 1607). Ce ne sont pas des maquettes. L'écran est ouvert par `tests/capture_ecran.gd` (qui demande la scène de la PR 108) : en jeu, le blason n'ouvre le Gouvernement qu'en mode couronne ; en mode compagnie il ouvre l'écran Compagnie. Les captures du Gouvernement montrent donc la lecture « compagnie » du royaume, qui servira tant que le domaine de la couronne n'existe pas.

- `gouvernement-tresor.jpg` (refaite le 18 décembre en mode couronne : or, solde et impôt lus dans l'économie), `gouvernement-royaume.jpg`, `gouvernement-outre-mer.jpg` : les trois onglets (4 boutons avec ✕).
- `diplomatie-liste.jpg`, `diplomatie-espagne.jpg`, `diplomatie-nations.jpg` : cours d'Europe, détail d'une cour, nations amérindiennes (6 boutons).

Refaire : données de carte prêtes (voir la skill `capture-en-jeu`), puis
`xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path jeu --resolution 1600x900 -s res://tests/capture_ecran.gd -- --ecran=diplomatie --geste=cour:esp --sortie=/tmp/d.png --attente=12`
(gestes : `onglet:tresor|marches|etats|royaume`, `edit:<cle>`, `ville:<id>`, `cour:<id>`, `nations`, `nation:<id>`), puis JPEG qualité 80.

- `diplomatie-avec-domaine.jpg` : même écran avec le domaine de la diplomatie de la PR 121 fusionné en local (avec les PR 108 et 109). La guerre de Kalmar et les faveurs (+4 France, −3 Espagne) ont été posées par le script de capture pour l'image : le temps 1 du domaine ne fait pas encore avancer les guerres.

Temps 2 (diplomatie branchée, PR 129) :
- `diplomatie-couronne-declarer-guerre.jpg` : le joueur tient la France (`--couronne=fra`), choisit l'Espagne puis « Guerre » : motif et coût en réputation, puis « ✒ Signer ».
- `diplomatie-couronne-apres-signature.jpg` : après la signature et un pas de jeu, la guerre est déclarée (le Portugal, même roi, suit l'Espagne), et la réponse de l'Angleterre à une alliance s'affiche.
Gestes : `--couronne=fra --geste=cour:esp,acte:guerre,signer,cour:ang,acte:alliance,signer`. En attendant le mode couronne, le script de capture inscrit lui-même le joueur dans `monde.etat.diplomatie.maitres`.
