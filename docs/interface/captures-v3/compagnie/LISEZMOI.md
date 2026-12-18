# Captures de l'écran Compagnie

Captures réelles de `jeu/affichage/partie.tscn` avec l'écran `affichage/ecrans/compagnie.tscn` ouvert (Godot 4.7.2, rendu Compatibility, 1600 × 900, sans écran sous xvfb). Ce ne sont pas des maquettes.

- `1-creation.jpg` : départ. Le joueur n'a pas de compagnie : l'écran s'ouvre sur la création (nom, couleur du fond, couleur du filet, lieu de départ parmi les villes d'Europe de `lieux.json`).
- `2-troupe.jpg` : la « Compagnie du Dauphin » levée à Lyon (commande `creer_compagnie`). Rubrique Troupe : le lieu est lu ; hommes, moral, vivres et officiers sont grisés tant que leurs domaines ne fournissent pas `vue_compagnie`.
- `3-contrats.jpg` : rubrique Contrats, offres du lieu où se trouve la compagnie.
- `4-renom-faveur.jpg` : rubrique Renom, la faveur des sept couronnes lue dans `Diplomatie.vue_compagnie` (PR 129) ; le renom attend encore le domaine compagnie.

Les refaire : préparer `jeu/donnees` (voir `jeu/README.md`), ouvrir `res://affichage/partie.tscn` sous `xvfb-run`, remplir le formulaire de l'écran puis appeler `choisir("contrats")`.
