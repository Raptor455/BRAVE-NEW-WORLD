# Lieux du royaume en 1607 · V210

Le fichier `royaume210.gd` prolonge [le catalogue pilote](SOURCES180.md). Les douze régions supplémentaires sont des secteurs de commandement. Les appellations de provinces regroupent des lieux voisins pour le jeu. Elles restent approximatives, notamment pour Dinan rattachée ici au Penthièvre et les Trois-Évêchés regroupés avec la Champagne.

| Secteur | Provinces | Lieux avec chefs | Forts secondaires | Passages |
|---|---:|---:|---:|---:|
| Bretagne | 8 | 48 | 11 | 4 |
| Val de Loire | 7 | 49 | 13 | 8 |
| Poitou et Aunis | 5 | 33 | 11 | 3 |
| Champagne | 6 | 33 | 13 | 2 |
| Bourgogne | 4 | 27 | 6 | 2 |
| Auvergne et Limousin | 5 | 34 | 8 | 2 |
| Lyonnais | 4 | 23 | 3 | 3 |
| Guyenne | 5 | 39 | 11 | 4 |
| Gascogne | 5 | 29 | 6 | 2 |
| Languedoc | 7 | 46 | 14 | 3 |
| Provence | 4 | 27 | 7 | 0 |
| Dauphiné | 4 | 25 | 8 | 1 |
| **Extension** | **64** | **413** | **111** | **34** |
| **Avec le pilote** | **87** | **551** | **127** | **41** |

## Méthode et limites

- 400 sites secondaires ont été placés à la main au centième de degré, dont 151 villes, 154 bourgs, 45 villages, 34 franchissements et 16 exploitations. Les 13 autres lignes reprennent les identifiants des villes françaises du moteur situées hors du pilote. Pour ces chefs, la position du moteur fait référence.
- Le dernier champ code le niveau initial de la place. Zéro marque l’absence de fort secondaire. Les 50 places de niveau I, 52 de niveau II et 9 de niveau III ont été choisies pour l’équilibre du jeu. Le [livret des remparts de Dinan](https://www.dinan.fr/wp-content/uploads/2024/08/livret-remparts_COM.pdf) illustre l’existence d’une enceinte avant 1607. Son niveau en jeu reste une convention. L’accueil d’un fort, la catégorie de peuplement, le produit dominant et le type d’un franchissement demandent une vérification historique locale.
- Les 670 liaisons supplémentaires relient des voisins par proximité géographique, avec une préférence pour les trajets courts. Le graphe combiné est connexe depuis Paris. Une liaison peut franchir un obstacle ou une frontière. Le moteur de marche vérifie séparément les trajets praticables.
- La toponymie privilégie des noms reconnaissables. Les coordonnées indiquent les environs et peuvent différer de la position du bourg ancien. La [sélection chronologique de cartes de France de la BnF](https://gallica.bnf.fr/selections/fr/html/cartes-de-france-acces-chronologique) permet de confronter plusieurs époques. La [carte de Cassini présentée par l’IGN](https://www.ign.fr/institut/espace-presse/une-nouvelle-version-interactive-de-la-carte-de-cassini-sur-le-geoportail) est postérieure à la campagne. Aucune planche ni base de données externe n’a été reproduite dans l’extension.

## Repères frontaliers

La Bresse et le Bugey sont rattachés au secteur lyonnais dans le contexte du [traité de Lyon du 17 janvier 1601](https://francearchives.gouv.fr/facomponent/2e0b3ba65749c476628ea42e31acd5f8129c3b16). Metz, Toul et Verdun suivent le contrôle militaire français dans le contexte particulier des [Trois-Évêchés](https://www.larousse.fr/encyclopedie/ville/les_Trois-%C3%89v%C3%AAch%C3%A9s/147517). Le [Béarn, incorporé en 1620](https://www.persee.fr/doc/shmes_1261-9078_1979_act_4_1_1254), ne reçoit aucun site français supplémentaire. Les limites graphiques par proximité ignorent les enclaves et peuvent déborder sur des territoires voisins. Les provinces de jeu ne modifient pas les frontières diplomatiques de la simulation.

Pour que les ordres atteignent la terre ferme sur la grille maritime du jeu, les marqueurs du Croisic et d’Antibes sont décalés vers l’intérieur des terres. Certaines marches, en particulier en Bourgogne, dépendent des droits de passage calculés par la carte politique héritée.

En montagne, les points représentent l’accès à la vallée sur le terrain praticable de la simulation. Pontcharra et Vizille sont décalés de quelques kilomètres. Le Bourg-d’Oisans et Briançon se jouent sur leurs approches méridionales, environ 18 et 22 km des centres réels. Ce compromis évite de rendre franchissables les massifs bloqués.
