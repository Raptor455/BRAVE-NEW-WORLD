# Juridictions et aires d’influence vers 1607

Le bouton **1607** près du zoom bascule entre le contrôle militaire courant et une lecture historique partielle. La liste permet de rejoindre un lieu. Un survol donne les noms et les notices. Les terres sans teinte sont hors du périmètre documenté. Les points de repère comme Berlin, Turin ou Rome ne créent aucune ville jouable supplémentaire.

## Méthode

- 26 emprises européennes originales et schématiques dans `src/campagne/150-juridictions.part`. Les limites sont dessinées à la main en degrés puis projetées et découpées au trait de côte du jeu. Elles ne conviennent pas à une lecture cadastrale. La carte n’épouse pas toutes les crêtes, rivières ou possessions discontinues. Les espaces intermédiaires tels que le Montferrat et les micro-États non représentés demandent un travail complémentaire. La couverture des rivages dépend des données locales du jeu.
- La liste distingue le nom historique, un identifiant stable et un repère. Le champ facultatif `lieu` renvoie à une ville du bloc 110 dans l’emprise. En Savoie le repère est Turin et la ville de jeu est Nice. Un rattachement territorial historique n’attribue aucun propriétaire actuel.
- En Amérique, les zones pointillées peuvent se recouvrir. Elles reprennent les aires approximatives et les repères du bloc 111, avec les sources du dépôt dans `outils/lieux/nations.json`. Les établissements coloniaux restent les villes du jeu. Aucun domaine colonial continu n’est déduit de la présence d’un comptoir.
- Les tracés sont peu certains. Le statut politique des entités est mieux documenté. Le contrôle militaire, les provinces du bloc 011, les coûts, les ordres, les villes créées et les sauvegardes gardent le modèle existant. L’affichage est calculé localement, sans aléa ni donnée transmise en réseau.

## Repères bibliographiques

Aucun fond d’atlas ou vecteur externe n’est incorporé. Les références servent à identifier les entités et vérifier des jalons politiques.

- [Cambridge Modern History Atlas, Italie vers 1600, USF](https://etc.usf.edu/maps/pages/7400/7402/7402.htm). Vérifications chronologiques dans Treccani pour [le traité de Lyon en 1601](https://www.treccani.it/enciclopedia/lione/), [Ferrare en 1598](https://www.treccani.it/enciclopedia/ferrara_%28Dizionario-di-Storia%29/) et [Urbin en 1631](https://www.treccani.it/enciclopedia/papa-urbano-viii_%28Dizionario-Biografico%29/). Ferrare est donc pontificale en 1607 et Urbin reste distinct.
- [Empire en 1618, USF](https://etc.usf.edu/maps/pages/300/369/369.htm), repère régional postérieur, sans report exact au printemps 1607. Huit noyaux seulement. La Bavière est encore un duché d’après le [Historisches Lexikon Bayerns](https://www.historisches-lexikon-bayerns.de/Lexikon/Kurf%C3%BCrsten).
- [UK Parliament, Union des Couronnes](https://www.parliament.uk/about/living-heritage/evolutionofparliament/legislativescrutiny/act-of-union-1707/key-dates/). L’Angleterre et l’Écosse ont un souverain commun depuis 1603 et restent deux royaumes.

## Vérification

`node outils/controle/juridictions.js` contrôle les identifiants, les repères intérieurs, la relation avec les villes jouables et les croisements de segments des croquis européens. Ce contrôle géométrique ne valide pas la fidélité historique des contours.

## Provinces de la carte (ticket 20, lot 2)

Depuis le lot 2 des lieux d'Europe, les provinces affichées autour des villes s'arrêtent aux limites de ces croquis là où ils existent
(bloc 011, section TERR-RASTER) : une ville ne déborde de sa juridiction que sur une terre qu'aucune ville légitime n'atteint. Les croquis
réduits à un noyau urbain (Hambourg, Lübeck, Brême) ne contraignent pas les provinces. Le champ `lieu` d'une zone désigne maintenant sa
capitale quand elle est un lieu jouable (Turin, Gênes, Florence, Rome, Berlin, Munich…). Les croquis ne sont toujours pas convertis en `S.own`.
