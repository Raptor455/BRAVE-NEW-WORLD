# V241–250 · Les neuf lieux de la province

Campagne de 1607, 1er mars. Choisir la Couronne anglaise, puis Pays, Angleterre et **9 lieux** sur la ligne Tamise. Le nom de la province conserve le raccourci vers la place prioritaire. Sélectionner Hertford dans le registre, puis **Province** dans la fiche pour revenir à la liste. Le retour **Pays** rétablit le cadrage national.

## Périmètre

- V241–244 · Angleterre, Espagne, Portugal et Provinces-Unies. 63 sites supplémentaires dans 21 provinces.
- V245–247 · Baltique, Europe centrale et Alpes, péninsule italienne. 75 sites dans 25 provinces simulées.
- V248 · Raccordement des branches aux lignes de vivres et aux appuis. Chaque province reçoit une place de niveau I, un passage et un troisième lieu. Le catalogue européen hors de France passe de 276 à 414 lieux et de 259 à 459 segments.
- V249 · Registre provincial, accès direct aux fiches, retour et cadrage automatique. La colonne de droite indique la situation du lieu ou le nombre de sites qui perdraient leur liaison si ce point était fermé.
- V250 · Reprise des parties et contrôles. Les identifiants V240 restent en place. Les lieux absents sont initialisés au détenteur de départ. L'ajout modifie les poids relatifs et peut donc changer le pourcentage de contrôle dans une province disputée au chargement.

En Tamise, Londres rejoint Hertford par Waltham Abbey ou par Romford et Chelmsford. À l'ouest, la coupure de Kingston continue à isoler Hampton et Windsor. Une boucle permet de conserver le ravitaillement après la perte d'un relais. Une liaison ne vaut pas autorisation de marche.

Les ajouts sont des données de jeu originales. Noms usuels, points géographiques approximatifs, type de lieu, fortifications, productions et voisinages schématiques. La carte et les distances du moteur restent inchangées. Aucun nouveau pays sélectionnable. Le registre concerne les 46 provinces du réseau européen hors de France. La France conserve ses propres fiches. Voir aussi [les règles européennes](EUROPE240.md).

## Contrôles

Dans Studio utiliser `bnw.cmd test lot --fichiers prototypes/campagne31/outils/essai_240.gd`. Le validateur isolé `node outils/valider-europe240.cjs --trajets` vérifie le réseau, les sauvegardes et les aperçus de marche. La reprise V240 est reproduite en omettant les nouvelles entrées dans une sauvegarde après travaux. Les essais avec occupation sont des situations préparées, la campagne démarre en paix.
