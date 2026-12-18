# Captures de la nouvelle scène de partie

Captures réelles de `jeu/affichage/partie.tscn` (Godot 4.7.2, rendu Compatibility, 1600 × 900, sans écran sous xvfb). Ce ne sont pas des maquettes.

- `depart-amiens.jpg` : lancement. La compagnie du joueur est levée à Amiens par la commande `creer_compagnie`, la partie est en pause au 1er mars 1607.
- `europe-40-jours.jpg` : après 40 jours de jeu à la vitesse la plus rapide, vue large, couleurs politiques de 1607.
- `amiens-zoom-fort.jpg` : zoom fort sur Amiens, le pion de la compagnie au centre.

Les refaire : préparer `jeu/donnees` (voir `jeu/README.md`), puis
`xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path jeu --resolution 1600x900 -s res://tests/capture.gd -- --scene=res://affichage/partie.tscn --sortie=/tmp/depart.png --attente=4`.

Ajoutées le 18 décembre 2026 (noms, or, armées, écrans Armées et Journal) :

- `europe-noms-armees.jpg` : vue large ; noms des capitales, armées de 1607 aux couleurs de leur pays, or dans la barre.
- `picardie-noms-armees.jpg` : zoom moyen sur Amiens ; villes et bourgs nommés au-dessus de leur point, étiquettes des pions dégagées.
- `ecran-armees.jpg` et `ecran-journal.jpg` : les deux écrans ouverts depuis la barre, après un mois de jeu.
