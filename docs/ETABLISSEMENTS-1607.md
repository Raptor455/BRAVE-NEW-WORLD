# Établissements de 1607 : un seul système (ticket #15)

État au 12 décembre 2026, bloc `src/campagne/160-etablissements.part`.

## Ce qui change

Avant, deux systèmes coexistaient : les villages fondés par des colons (`S.colo.v`, blocs 120 à 126, joués par l'ordinateur et en partie à plusieurs) et les communautés (`S.communautes`, bloc 148, en solo seulement). Il n'y a plus qu'une liste, `S.colo.v`. Le bloc 148 est retiré ; le bloc 160 apporte aux villages ce que les communautés avaient en propre.

| Sujet | Communautés (bloc 148) | Maintenant (villages + bloc 160) |
|---|---|---|
| Fondation | Armée à terre, 120 or, 60 habitants, à 35 km de tout | Colons (200 habitants) ou armée à terre (120 or, poste de 60 habitants), mêmes règles pour les deux : 15 km de tout lieu, ni marais ni haute montagne, terres et traités respectés |
| Appartenance | Au fondateur | À la ville de rattachement, comme tout village (il change de maître avec elle) |
| Taille | 600 habitants au plus | Ferme, village à 400, bourg à 1 000, ville à 2 000 |
| Croissance | 6 à 14 habitants par mois | Taux annuel de `coRate` (terrain, climat, site, voisins, cession, traité de commerce), nul en disette |
| Grenier | Récolte selon terrain et saison, 3 unités par traité de commerce, 1 par voisin, réserve de 5 mois | Mêmes formules ; les apports suivent la taille (au moins 3 et 1, sinon 15 % et 5 % de la consommation) |
| Disette | 2 départs par unité manquante, abandon à 0 habitant | 2 départs par unité manquante, jamais sous 50 habitants, plus aucune arrivée tant que le grenier est vide |
| Secours | 35 or pour 2 mois de vivres | 35 or jusqu'à 400 habitants, puis 2,2 or par unité de consommation |
| Guerre avec la nation voisine | 12 départs par mois sans fort, refuge dans une communauté fortifiée à 45 km (600 habitants au plus) | 4 % des habitants par mois (12 au moins) sans fort, refuge dans un village gardé par un fort à 45 km ; places du mois : 60, 150 ou 400 selon le fort |
| Fort | Case à cocher, 180 or, 100 habitants | Fort à palissade du bloc 123 posé au village (180 or, 100 habitants), ou tout fort bâti par une armée à moins de 3 km |
| Ravitaillement des armées | 45 km autour d'une communauté fortifiée | 4 km autour du fort, comme tous les forts |
| Recettes | 1 or par 50 habitants, au trésor | Revenu du village versé à sa ville (0,4, 0,8 ou 2 par mois) |
| Ordinateur | Jamais | Mêmes greniers ; il secourt ses villages affamés s'il garde 200 or |
| Partie à plusieurs | Interdit | Mêmes règles pour tous ; l'hôte tient les bilans mensuels |

Une unité de vivres nourrit 25 habitants un mois. Ces valeurs sont des hypothèses de jeu, à régler au banc d'équilibrage.

## Anciennes sauvegardes

À la reprise, `etMigrate` (appelé par `coRestore`, bloc 120) change chaque communauté en village : même nom, mêmes habitants, même grenier, même date, même nation voisine. Une communauté fortifiée reçoit un fort à palissade au même endroit. `S.communautes` disparaît de la partie. Une communauté dont la puissance n'a plus aucune ville reste en attente dans `S.communautes`, sans être effacée.

Écarts assumés : le rayon de ravitaillement des armées passe de 45 à 4 km, les recettes passent par la ville, et un village ne disparaît plus (plancher de 50 habitants).

## Défaut corrigé en chemin

En partie à plusieurs, l'hôte recevait bien les villages fondés par un invité dans l'état de la partie, mais ne les posait pas sur sa carte. Dès qu'un autre village était fondé ensuite, les numéros se décalaient et des villages changeaient de maître chez l'hôte. `coSync` (bloc 120) remet la carte d'accord avec `S.colo` avant chaque calcul.

## Contrôles

```sh
node outils/controle/communautes.js      # règles du bloc 160, sans navigateur
node outils/controle/atlantique.js       # Compagnie de l'Atlantique, sans navigateur
node outils/controle/etablissements.js   # en jeu : reprise d'une sauvegarde ancienne, liste unique, règles, 90 jours, partie à deux
node outils/controle/controle.js seul=colonie
```

`outils/controle/fixtures/sauvegarde-communautes-v233.json` est une sauvegarde enregistrée par `main` à `7f5170f` : France 1607, jour 120, quatre communautés autour de Port-Royal, dont une fortifiée et une en disette.

## Limites

- La Compagnie de l'Atlantique (bloc 153) reste réservée au solo ; ses convois de secours servent maintenant les greniers des villages.
- L'ordinateur ne fonde pas de poste avec ses armées et n'élève pas de palissade payée : il garde ses colons et ses forts du génie (bloc 125, non modifié).
- Les valeurs du grenier n'ont pas été passées au banc d'équilibrage sur plusieurs années.
- Essais à deux sur le transport local seulement, pas sur réseau distant.
