# Ancien jeu navigateur (gelé)

- Référence des règles à porter dans Godot. Ne rien y ajouter.
- Chercher bloc par bloc avec grep (`grep -rn "motcle" src/campagne`), ne jamais lire les pages assemblées.
- Une correction indispensable passe par les blocs `.part`, puis `python3 outils/assembler.py` et `python3 outils/assembler.py --verifier`.
- Les blocs 000 à 099 viennent de l’ancien jeu antique : rien à porter de là.
