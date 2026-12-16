# V211–V220 · Les fronts et les vivres

## Jouer en Couronne solo

Choisir la France le 1er mars 1607. Dans **Fronts**, examiner les relais classés selon le nombre de lieux qu'une prise isolerait. Cliquer sur un relais pour afficher sa fiche. Chercher Cherbourg avec la loupe et choisir **Ligne** pour suivre ses approvisionnements depuis Saint-Malo. La vue reste centrée sur la carte.

- **V211 et V212** · Les 20 villes principales françaises de l'atlas alimentent les localités accessibles par les 870 liaisons. Un siège ou une occupation interrompt le passage. Le moteur cherche automatiquement un autre chemin.
- **V213 et V214** · Une flèche turquoise indique le sens de la liaison retenue. Un trait rouge barré marque une coupure et les cercles ambrés signalent les lieux isolés. Le nombre en aval correspond aux autres lieux qui perdraient leur dernière liaison en cas de perte du relais.
- **V215 et V216** · Un lieu isolé ne fournit plus son bonus local de vivres aux troupes françaises. Une place française isolée avant le début d'un siège perd deux jours de résistance. La durée est fixée au début du siège. Une réserve ou des travaux préalables conservent leur effet.
- **V217 et V218** · Le volet Fronts classe les coupures selon le nombre de lieux reconnectés par une reprise. Sélectionner un général puis W, Lignes, région et Rétablir les lignes. En présence d'une coupure prioritaire, le volet propose aussi de préparer l'ordre. Le général choisit une cible accessible et veille lorsqu'il n'y a plus de coupure à lever. L'IA tient compte de l'impact des relais. Une marche manuelle confirmée rend le contrôle au joueur.
- **V219 et V220** · La phase de chaque province dépend du contrôle pondéré des chefs-lieux (6), forts (4), passages (2) et autres sites (1). La fiscalité tient compte des pertes de lieux puis de la phase. Les sauvegardes conservent les missions et la durée des sièges. Les lignes sont recalculées à la reprise.

| Phase | Condition | Surcoût mensuel pour la France |
|---|---|---:|
| Sûre | Contrôle français complet sans siège | 0 |
| Contestée | Siège ou contrôle partagé sans majorité étrangère stricte | 0 |
| Occupée | Une puissance étrangère dépasse 50 % sans remplir les conditions de conquête | 1 or |
| Conquise | Au moins 75 % pour une même puissance étrangère, tous les forts et villes principales à elle, aucun siège | 2 or |

La phase décrit l'occupation militaire. Elle ne cède pas le territoire diplomatiquement. Les lignes suivent le voisinage de l'atlas, y compris des liaisons côtières schématiques. Une armée continue d'utiliser les règles de marche, d'accès et de terrain. Ce cycle ne simule ni convois individuels ni blocus maritime. La mission de réouverture est réservée à la France. Les villes principales restent soumises aux sièges de campagne.

## Exercice du Cotentin

Le banc isolé place Valognes sous contrôle anglais le 1er mars. Ce dispositif n'est pas activé dans une partie ordinaire. Cherbourg, le bois de Brix et Barfleur perdent leur liaison. Le joueur peut renforcer Cherbourg avant une attaque ou envoyer Sully reprendre Valognes. Dans l'essai Godot, la marche commence depuis Paris le 1er mars et la ligne est rétablie le 24 avril. Le test de six jours de siège est un exercice indépendant avec une armée ennemie placée à Cherbourg.

Depuis la racine du dépôt avec les dépendances de Studio BNW, sur un profil de test isolé, exécuter les commandes suivantes.

```powershell
.\bnw.cmd test rapide
.\bnw.cmd test lot --fichiers prototypes/campagne31/fronts220.gd
```

Le validateur compare l'impact des 531 localités secondaires à une recherche indépendante qui retire chaque relais à tour de rôle. Le scénario Godot enregistre les captures et les dates dans le dossier de rapport. Une édition portable s'ouvre après extraction complète avec `BNW-Godot/Jouer.cmd`.
