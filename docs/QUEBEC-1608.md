# Québec 1608 • Partie témoin américaine

Chantier 2.3 du plan du 12 décembre 2026. C'est le pendant de la partie témoin de Milan ([MILAN-1607.md](MILAN-1607.md)) : même format de contrôle, même sauvegarde figée, mais du côté colonial du jeu. Bloc `src/campagne/167-quebec-1608.part`, empilé sur la PR 40 (un seul système d'établissements).

## Ce que le joueur voit

L'écran de départ de la carte du monde propose en tête « Partie témoin : Québec 1608, guidée ». La carte de Cannes, qui s'y affichait encore, n'a pas de sens sur cette carte et lui cède la place ; elle reste sur la carte antique.

La partie s'ouvre le 3 juillet 1608. Champlain est à Québec avec sa compagnie, le Don-de-Dieu est au mouillage, le fleuve est reconnu de Tadoussac à Québec. Cinq pas s'affichent en tête de la liste « À faire » :

1. **Choisir Champlain.**
2. **Fonder le premier village** sur la côte de Beaupré, à deux jours de marche en aval (poste de 60 habitants, 120 or).
3. **Affréter le premier convoi** : Compagnie de l'Atlantique, de Honfleur à Québec, mission Greniers. Il met 64 à 80 jours et doit arriver avant les glaces de décembre.
4. **Sceller l'alliance avec les Innus** de Tadoussac, à portée depuis la côte de Beaupré. Des cadeaux chaque printemps suffisent.
5. **Passer l'hiver** : tenir jusqu'au 1er mars 1609 sans disette.

Les pas se valident dans n'importe quel ordre. Au printemps 1609, un bilan s'affiche et la partie continue comme une campagne française ordinaire. À la vitesse ×10, les 238 jours prennent environ sept minutes de temps réel ; avec les pauses, un quart d'heure.

| Écran de départ | 3 juillet 1608 |
|---|---|
| ![Écran de départ](essais-1607/quebec-menu.jpg) | ![Départ](essais-1607/quebec-depart.jpg) |

| Premier village | Premier convoi |
|---|---|
| ![Village](essais-1607/quebec-village.jpg) | ![Convoi](essais-1607/quebec-convoi.jpg) |

| Décembre 1608 | Printemps 1609 |
|---|---|
| ![Hiver](essais-1607/quebec-hiver.jpg) | ![Bilan](essais-1607/quebec-printemps.jpg) |

## Ce que le bloc fait, et ne fait pas

Il n'ajoute aucune règle. Il se sert des établissements (bloc 160), de l'exploration (124), des traités (087 et 141) et de la Compagnie de l'Atlantique (153) sans les modifier. Il apporte :

- **La mise en place.** Une campagne française de 1607 toute neuve, datée du 3 juillet 1608. Québec devient un lieu du réseau avec son port, par le mécanisme des villes promues (`S.colo.nd`, bloc 122). Le lieu existe dans le registre de 1607 mais n'apparaît d'ordinaire qu'après 1608.
- **Trois faits de l'hiver 1608-1609**, joués dans cette partie seulement (`S.temoin`) :
  - en décembre, les glaces ferment le Saint-Laurent (la règle des glaces est celle du commerce) ;
  - en février, le mal de terre. Vingt des vingt-huit compagnons sont morts cet hiver-là. Si le convoi a débarqué, il n'en meurt que dix ;
  - en février aussi, des Innus affamés passent le fleuve. Partager le grenier coûte 3 unités de vivres et rapporte 12 points de confiance ; refuser en coûte 8.
- **Pas de renfort avant le printemps** : tant que la partie témoin court, la compagnie de Champlain ne se refait pas sur la population de Québec.

## Limites à connaître

- **Le reste du monde est celui du printemps 1607.** Seule la date avance : Jamestown, la Flandre et les trésors sont dans leur état de départ.
- **Échelle des effectifs.** Le jeu retire tout régiment tombé sous le dixième de son effectif, soit 240 hommes pour des mousquetaires. Les 28 compagnons sont donc portés par 840 hommes de jeu (30 pour 1). Les textes de la partie comptent en compagnons, la fiche de l'armée affiche 840. À reprendre avec l'échelle historique des effectifs (chantier 2.6).
- **L'hiver se passe sans effort avec les valeurs actuelles du grenier.** Un poste de 60 habitants fondé en juillet entre dans l'hiver avec 13 unités sur 15 et en sort avec 7, convoi et don aux Innus compris. Sans convoi, le calcul à la main donne un grenier presque vide au printemps, mais toujours pas de disette (cas non joué par le contrôle). La tension vient du convoi à faire partir à temps et du mal de terre, pas du grenier. Ces valeurs sont celles du bloc 160, à régler au banc.
- **Les terres autour de Québec n'appartiennent à aucune nation** dans les données. Le traité avec les Innus ne nourrit donc pas le grenier du village ; il compte pour l'alliance.
- Solo seulement, comme la Compagnie de l'Atlantique.

## Rejouer

```sh
node outils/controle/controle.js seul=quebec
```

Le contrôle crée la partie depuis l'écran de départ avec la graine 16080703 pendant la création seulement, compare la mise en place à la [sauvegarde figée](../outils/controle/fixtures/quebec-1608.json), la repasse par le chargeur du jeu, puis joue les cinq pas depuis elle, tirages fixés, jusqu'au printemps 1609. Il vérifie : la date, Québec française avec port et piste vers Tadoussac, le village de 60 habitants payé 120 or et rattaché à Québec, le convoi affrété par la fenêtre de la Compagnie et livré avant le jour 630, le traité signé par ambassade, les glaces, 18 compagnons en vie, un grenier d'au moins 3 unités, la fin au 1er mars 1609 et la reprise de la partie finie. Il dure environ 50 secondes.

Deux créations indépendantes ont donné la même sauvegarde, SHA-256 `719cb7886fc1bb0885fe82e89e2b153694b1795ba8d8c17a3ef6669af86e637d` (Linux, Chromium du conteneur, 1 600 × 900, bibliothèques hors ligne). `QUEBEC_FIGER=1` réécrit la sauvegarde figée : à ne faire que si la mise en place change exprès.

Résultat de l'essai du 13 décembre 2026 : village Beauport fondé le 5 juillet, convoi parti le 5 juillet et arrivé le 6 septembre (7 unités de vivres distribuées, le reste en magasin), traité avec les Innus trois jours après l'ambassade, 73 habitants et 7 unités au grenier le 1er mars 1609.

Le contrôle n'est pas branché à la CI : comme Milan, il se lance à la demande. Aucun essai natif Windows, aucun essai à plusieurs.
