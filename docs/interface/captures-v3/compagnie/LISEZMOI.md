# Captures de l'écran Compagnie

Ce sont des captures réelles de `jeu/affichage/partie.tscn`, avec l'écran `affichage/ecrans/compagnie.tscn` ouvert. Elles ont été prises sous Godot 4.7.2 (rendu Compatibility), en 1600 × 900, sans écran sous xvfb. Ce ne sont pas des maquettes. Tous les domaines sont branchés : troupes, ravitaillement, économie, compagnie et diplomatie.

- `1-creation.jpg` : le départ. Le joueur n'a pas encore de compagnie, donc l'écran s'ouvre sur la création : nom, couleur du fond, couleur du filet et lieu de départ.
- `2-offres-amiens.jpg` : la « Compagnie du Dauphin » vient d'être levée à Amiens. La rubrique Contrats montre les offres de la ville, chacune avec son bouton Signer.
- `3-contrat-signe.jpg` : le convoi de grain vers Dieppe est signé avec la commande `signer_contrat`. Pendant un contrat, il n'y a plus d'offre.
- `4-troupe-10-jours.jpg`, `5-caisse-10-jours.jpg` : dix jours plus tard. On y voit les hommes, le moral et les vivres, puis la solde payée (85 → 79 or) et la prochaine paie.
- `6-renom.jpg` : le renom et la faveur des sept couronnes.

Pour les refaire : préparer `jeu/donnees` (voir `jeu/README.md`), ouvrir `res://affichage/partie.tscn` sous `xvfb-run`, remplir le formulaire, signer la première offre, puis jouer 640 pas (dix jours).
