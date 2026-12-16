# Atlas du royaume · V201 à V210

Campagne de 1607, France, Couronne solo. Le 1er mars, laissez le jeu en pause pour comparer les options.

## Décisions sur la carte

1. Ouvrez **Provinces** avec Z. Sélectionnez la Bretagne, puis une province dans la colonne de gauche. La flèche des provinces et la suite des alertes sont indépendantes. Le bouton Royaume retrouve la vue nationale.
2. Cherchez **Dinan** avec la loupe. Ouvrez **Province** pour lire le profil, puis revenez au lieu. Regardez aussi les voisins et le trajet proposé avant de donner un ordre.
3. Gardez 10 or pour une réserve mobile ou engagez 40 or pour passer au niveau II puis 70 or pour le III. La confirmation des travaux peut être annulée. L'amélioration subsiste même si la place tombe. Elle profite alors au nouveau maître. Une réserve ajoute 100 hommes et quatre jours, avec trois affectations simultanées au maximum.
4. Sélectionnez Sully puis W, choisissez la défense de la Bretagne et confirmez. Un second général cherche une autre cible si la première est assez défendue. Une menace supérieure à la garnison et aux effectifs déjà affectés peut justifier un regroupement. Un ordre manuel reprend la main.

| Fort sans réserve | Garnison | Durée de siège | Coût du passage à ce niveau |
|---|---:|---:|---:|
| I | 150 | 8 jours | initial |
| II | 250 | 12 jours | 40 or |
| III | 350 | 16 jours | 70 or |

## Repères de version

- **V201–203** — Douze régions supplémentaires. Le réseau passe de 151 à 551 lieux, répartis entre 87 provinces et 15 régions, avec 870 liaisons. Les 20 chefs-lieux natifs gardent leur fonctionnement de campagne. Le catalogue comporte 127 forts secondaires et 41 passages.
- **V204–205** — Atlas national et régional, sélecteur commun avec les missions, fiches de province. Les étiquettes s'effacent en cas de manque de place. Les quinze secteurs restent accessibles dans le volet.
- **V206–207** — L'occupation d'un bourg coûte 2 or par mois en Textile, Échanges ou Littoral et 1 ailleurs. Un pont coûte 2 et un fort 3. La portée du ravitaillement local est de 12 km en Bastions, 10 en Passages et 8 en Milices. Les Milices apportent aussi une aide réduite autour des lieux ouverts. Les travaux des places sont sauvegardés.
- **V208–209** — Répartition des missions, vérification d'approches indirectes par relais, index géographique pour les requêtes de voisinage et les éléments à dessiner, détection des collisions de textes par bandes.
- **V210** — Essai jouable de Dinan, vérification des anciennes sauvegardes, des coûts et des affectations. Le test de charge à 4 096 points ne concerne que l'index de proximité.

## Limites et reproduction

Voir [les conventions du catalogue](SOURCES210.md). Les limites de province sont approximatives. Une liaison locale décrit le voisinage. Le calcul de marche contrôle encore le terrain et les accès au moment de partir. Par exemple, la carte diplomatique héritée peut exiger une confirmation vers Dijon. La vue administrative ne modifie aucun droit de passage. Les gains de temps dépendent du zoom et de la machine. La première ouverture du calque comporte un coût de génération.

Depuis la racine du dépôt, utiliser Studio pour les essais isolés.

```powershell
.\bnw.cmd test rapide
.\bnw.cmd test lot --fichiers prototypes/campagne31/places190.gd prototypes/campagne31/outils/essai_200.gd prototypes/campagne31/outils/essai_210.gd
```

Dans l'environnement de simulation isolé du Studio, lancer aussi les validateurs Node de contrôle, de missions et de royaume dans le dossier outils de la campagne. Les scénarios de guerre et de pression utilisent des états préparés pour l'essai. La campagne ordinaire débute en paix.

L'option `node valider-royaume210.cjs --trajets` dans ce même environnement ajoute les 400 aperçus de marche depuis Paris au premier jour et enregistre les confirmations diplomatiques dans `trajets210.json`. La vérification ne fait pas marcher les troupes jusqu'à destination.
