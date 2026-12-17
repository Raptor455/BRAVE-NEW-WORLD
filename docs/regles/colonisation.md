# Colonisation : établissements, grenier, forts et zones de contrôle

Cahier du fil COL (vague 3 Godot). Règles pures dans `jeu/simulation/colonisation.gd`, prouvées par `jeu/tests/test_colonisation.gd` sur `jeu/tests/references/colonisation.json` (9 règles, 149 cas, `node outils/regles/colonisation.cjs [--verifier]`). Sources : blocs 121 (villages), 123 (forts), 160 (établissements unifiés) de `src/campagne`, gelés. Le modèle de zones est nouveau (décision du 16 décembre) : il n'a pas de référence et se prouve par ses propres cas.

## Le nouveau modèle : des zones de contrôle, pas de régions fixes outre-mer

Outre-mer, la carte n'est plus découpée d'avance. Chaque lieu tenu par une puissance européenne projette une **zone** autour de lui ; la colonie, c'est la somme de ces zones.

- **Rayon** d'un établissement : 10 km + 0,5 × √habitants. Une ferme de 200 colons tient 17 km, un village de 400 en tient 20, un bourg de 1 000 en tient 26, une ville de 2 000 en tient 32, une ville de 10 000 en tient 60. La zone **grandit donc d'elle-même** avec la population, sans palier brutal.
- **Forts** : blockhaus 12 km, palissade 16 km, fort bastionné 24 km. Un fort étend la zone là où personne n'habite : un gué, un portage, un détroit.
- **Influence** d'une source en un point : rayon − distance. La plus forte l'emporte. Chaque source est rattachée à un **chef-lieu** (la ville dont elle dépend) : la zone d'une ville est l'union de son disque et de ceux de ses villages et forts.
- **Chevauchement** : entre deux sources de la même puissance, le point va au chef-lieu le plus influent (pas de conflit). Entre deux puissances, la plus influente tient le point ; si l'écart est de moins de 5 km, la zone est **contestée** : personne n'y fonde, et elle sera montrée hachurée.
- **Fonder** : hors de toute zone, on peut fonder (une compagnie qui a les moyens achète un navire, traverse et fonde) : l'établissement ouvre sa propre zone et devient son propre chef-lieu jusqu'à ce qu'une ville de sa puissance l'englobe. Dans sa propre zone, l'établissement est rattaché au chef-lieu. Dans la zone d'une autre puissance européenne ou dans une zone contestée : refusé.
- Restent valables les règles de terrain de l'ancien jeu : 15 km de tout lieu ou village (5 km d'un lieu bâti sur le site favorable lui-même), ni eau, ni marais, ni plus de 1 500 m.

Ce modèle remplace deux règles de l'ancien jeu : « pas sur les terres d'une autre puissance » (qui lisait les régions fixes du bloc 011) et « à moins de 900 km d'une de vos villes » (qui interdisait de traverser et fonder ailleurs).

**Recommandation** : adopter ce modèle tel quel. Il est calculable sans grille (quelques dizaines de sources par point), donc rapide et identique sur le serveur et chez chaque joueur, et il donne à Baptiste le comportement demandé : une ville crée sa zone, les villages, petites villes et forts l'étendent. Le fil continue sur lui en attendant son avis. Les terres des nations amérindiennes (fil NAT) se superposeront : une zone européenne sur des terres non cédées produit la tension par étapes.

## Règles portées de l'ancien jeu

| Règle | Fonction | Source | Cas |
|---|---|---|---|
| Palier : ferme, village (400), bourg (1 000) ; ville à 2 000 | `palier` | 121 coKOf | 9 |
| Taux annuel de croissance : terrain, latitude, site, côte, voisins, nation, atelier, disette | `taux_croissance` | 121 coRate | 36 |
| Un jour de croissance, plancher de 50, menace, pillage, promotion | `croissance_jour` | 121 coGrowth | 14 |
| Grenier du mois : récolte, apports, consommation, réserve de 5 mois | `grenier` | 160 etBudget | 17 |
| Clôture du mois : disette, exode de guerre, refuges à 45 km | `bilan_mois`, `choisir_refuge`, `places_refuge` | 160 etMonth | 13 |
| Gestes : livrer des vivres, accueillir 40 habitants (80 or), palissade (180 or, 100 habitants) | `livrer_vivres`, `peut_accueillir`, `raison_palissade` | 160 | 17 |
| Coût d'un chantier de fort, avec élévation et ingénieur | `cout_chantier` | 123 ftCost, 075 genDays | 20 |
| Un jour de fort : vivres, garnison, siège, prise ou incendie | `apport_fort`, `jour_fort` | 123 ftDaily | 11 |
| Conditions de terrain et de distance | `raison_terrain` | 121 coCheck | 12 |

Constantes gardées : colons 200 hommes pour 60 or ; poste fondé par une armée 60 habitants pour 120 or ; +150 habitants sur un site favorable ; revenu mensuel à la ville de rattachement 0,4 (ferme), 0,8 (village), 2 (bourg).

## Choix faits

- L'état ne garde que des nombres et des textes : `etat.colonisation = {etablissements: {id: {...}}, forts: {id: {...}}}`, identifiants pris par `monde.nouvel_id()`. Le grenier inconnu de l'ancien jeu (`grain` absent) est rempli à la fondation (deux mois), il n'y a donc jamais de vide dans l'état.
- Les règles prennent ce qu'elles voient (distances, guerre, fort voisin) et rendent un résultat ; c'est le branchement qui interroge la carte, les nations et les armées.
- La raison « à 15 km de … » arrondit la distance comme l'ancien jeu (14,9 km s'affiche « 15 km »). Gardé pour rester identique ; à reformuler au branchement si cela gêne.
- Les réfugiés qui ne trouvent aucune place sont perdus, comme dans l'ancien jeu.
- Le siège d'un fort se décide sur la présence d'ennemis arrêtés (`ennemis`), pas sur leur nombre : une troupe vide suffit à l'assiéger, comme avant.
- Le site favorable est reconnu par l'identifiant du lieu, pas par son nom.

## Écarté

- Les noms de villages et de forts par puissance (listes du bloc 121 et 123) : ce sont des données, ils iront dans `donnees/` au temps 2.
- La promotion en ville du réseau avec recalcul des routes et du territoire (bloc 122) : le modèle de zones la rend inutile ; la ville promue garde sa zone, et le fil K l'ajoutera au graphe des routes.
- Le voile d'exploration (bloc 124) et l'IA coloniale (bloc 125) : au temps 2, avec MER et IA.
- La reprise des anciennes communautés (etMigrate) : pas de reprise des anciennes sauvegardes (décision du 17 décembre).

## Temps 2 (après MER et K)

Commandes `fonder`, `lever_colons`, `livrer_vivres`, `accueillir`, `palissade`, `batir_fort` ; croissance au relevé quotidien et bilan au premier du mois ; zones lues par la carte (dessin) et par les nations ; navire acheté par la compagnie pour traverser (fil MER).

## À trancher par Baptiste

1. **Le modèle de zones ci-dessus** (rayon 10 km + 0,5 √habitants, forts 12/16/24 km, zone contestée à moins de 5 km d'écart). Recommandé : oui.
2. **Fonder hors de toute zone, n'importe où sur la côte américaine.** Recommandé : oui, c'est ce qui permet à une compagnie de traverser et fonder. Limite possible plus tard : un navire et des colons, rien d'autre.
