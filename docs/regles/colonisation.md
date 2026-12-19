# Colonisation : établissements, grenier, forts et zones de contrôle

Cahier du fil COL (vague 3 Godot). Règles pures dans `jeu/simulation/colonisation_regles.gd`, branchées dans la partie par `jeu/simulation/colonisation.gd`, prouvées par `jeu/tests/test_colonisation.gd` sur `jeu/tests/references/colonisation.json` (9 règles, 149 cas, `node outils/regles/colonisation.cjs [--verifier]`). Sources : blocs 121 (villages), 123 (forts), 160 (établissements unifiés) de `src/campagne`, gelés. Le modèle de zones est nouveau (décision du 16 décembre) : il n'a pas de référence et se prouve par ses propres cas.

## Le nouveau modèle : des zones de contrôle, pas de régions fixes outre-mer

Outre-mer, la carte n'est plus découpée d'avance. Chaque lieu tenu par une puissance européenne projette une **zone** autour de lui ; la colonie, c'est la somme de ces zones.

- **Rayon** d'un établissement : 10 km + 0,5 × √habitants. Une ferme de 200 colons tient 17 km, un village de 400 en tient 20, un bourg de 1 000 en tient 26, une ville de 2 000 en tient 32, une ville de 10 000 en tient 60. La zone **grandit donc d'elle-même** avec la population, sans palier brutal.
- **Forts** : blockhaus 12 km, palissade 16 km, fort bastionné 24 km. Un fort étend la zone là où personne n'habite : un gué, un portage, un détroit.
- **Influence** d'une source en un point : rayon − distance. La plus forte l'emporte. Chaque source est rattachée à un **chef-lieu** (la ville dont elle dépend) : la zone d'une ville est l'union de son disque et de ceux de ses villages et forts.
- **Chevauchement** : entre deux sources de la même puissance, le point va au chef-lieu le plus influent (pas de conflit). Entre deux puissances, la plus influente tient le point ; si l'écart est de moins de 5 km, la zone est **contestée** : personne n'y fonde, et elle sera montrée hachurée.
- **Fonder** : hors de toute zone, on peut fonder (une compagnie qui a les moyens achète un navire, traverse et fonde) : l'établissement ouvre sa propre zone et devient son propre chef-lieu jusqu'à ce qu'une ville de sa puissance l'englobe. Dans sa propre zone, l'établissement est rattaché au chef-lieu. Dans la zone d'une autre puissance européenne ou dans une zone contestée : refusé.
- Restent valables les règles de terrain de l'ancien jeu : 15 km de tout lieu ou village (5 km d'un lieu bâti sur le site favorable lui-même), ni eau, ni marais, ni plus de 1 500 m.

Ce modèle remplace deux règles de l'ancien jeu : « pas sur les terres d'une autre puissance » (qui lisait les régions fixes du bloc 011) et « à moins de 900 km d'une de vos villes » (qui interdisait de traverser et fonder ailleurs).

**Adopté par Baptiste le 17 décembre.** Recommandation d'origine : adopter ce modèle tel quel. Il est calculable sans grille (quelques dizaines de sources par point), donc rapide et identique sur le serveur et chez chaque joueur, et il donne à Baptiste le comportement demandé : une ville crée sa zone, les villages, petites villes et forts l'étendent. Le fil continue sur lui en attendant son avis. Les terres des nations amérindiennes (fil NAT) se superposeront : une zone européenne sur des terres non cédées produit la tension par étapes.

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

## Branchement dans la partie (temps 2)

- **État** : `etat.colonisation = {etablissements, forts, chantiers, avis}` (voir l'en-tête de `colonisation.gd`).
- **Chaque jour** : chantiers de forts (arrêtés si l'armée bouge, suspendus si un ennemi est à 8 km), un jour de chaque fort (vivres des établissements amis à 40 km, siège par les armées ennemies arrêtées à 2 km), croissance de chaque établissement (menace : armée ennemie à 15 km).
- **Chaque mois** : grenier, disette ; revenu de chaque établissement versé à son camp (ferme 0,4, village 0,8, bourg 2, ville 4 et 2 de plus si port).
- **Zones** : sources = lieux de 1607 en Amérique tenus par quelqu'un (rayon selon la taille : 300, 1 000, 4 000, 10 000 habitants supposés), établissements, forts.
- **Commandes** (`commandes/colonisation/`) : `fonder {armee, site}` (armée arrêtée en Amérique, site de 1607 libre à 40 km au plus, 120 or), `livrer_vivres`, `accueillir`, `palissade {etablissement}`, `batir_fort {armee}` (blockhaus, puis palissade, puis bastion ; le matériel manquant ajoute un jour par unité).
- **Nations** : chaque établissement demande au domaine « nations » s'il est sur leurs terres (`nation_pour_colonie`) : guerre, cession, traité de commerce et pression entrent dans la croissance ; la guerre bloque vivres, accueil et palissade, et chaque mois chasse des habitants vers un village gardé par un fort à 45 km au plus. Une fondation sur leurs terres les fâche tout de suite (`signaler_fondation`).
- **Limites** : on ne fonde que sur les 79 sites de 1607 (la carte ne sait pas encore dire terre, eau, terrain en un point quelconque) ; terrain supposé « plaine » ; pas de colons ni de traversée tant que la mer n'est pas branchée ;  pas d'écran (les établissements se lisent par `Colonisation.etablissements`, l'affichage viendra avec l'écran Colonies).

## Décidé par Baptiste

Le 17 décembre 2026 à 13 h 57 : « c'est très bien, adopte ». Le modèle de zones ci-dessus (rayon 10 km + 0,5 √habitants, forts 12/16/24 km, zone contestée à moins de 5 km d'écart) et la fondation hors de toute zone sont adoptés.

## Colons, explorateurs, découvertes (parité V250, chantier X1)

- **Lever** (`lever {lieu, type}`) : une couronne lève dans un de ses ports des **colons** (200 hommes, 60 or) ou des **explorateurs** (40 hommes, 40 or, ports d'Amérique seulement). Ce sont des troupes sans combat (`TroupesRegles.SANS_COMBAT`).
- **Fonder** (`fonder_colons {armee}`) : un régiment de colons devient une ferme de ses hommes, sur le site de 1607 libre à 4 km (+150 habitants), sinon là où il se tient (mêmes règles de terrain et de zone que le poste). Nom pris dans la liste de la puissance (bloc 121, `donnees/colonisation/colonisation.json`).
- **Rejoindre** (`rejoindre {armee}`) : des colons à 3 km d'un village de leur camp s'y installent.
- **Surprise** : une troupe sans combat ne livre jamais bataille ; quand la marche signale une rencontre (6 km) avec une vraie troupe ennemie, elle se disperse ; deux troupes sans combat s’ignorent.
- **Explorer** (`explorer {armee, oui}`) : les explorateurs voient à 60 km (25 pour une armée) et marchent seuls, d'étape en étape, vers l'inconnu le plus proche (60 à 230 km) ; ils s'arrêtent quand il n'y en a plus.
- **Découvertes nommées** : 27 lieux du bloc 124 (Niagara, Grand Canyon…) ; la première couronne qui les voit reçoit 25 or et un avis. État : `etat.colonisation.decouvertes`, `explorateurs`.
- **Écran Colonies** : « Lever des colons ou des explorateurs » (les quatre plus grands ports d’Amérique, puis ceux d’Europe pour les colons), gestes des troupes sans combat, liste des découvertes.

## Mandats, forts, IA, possessions (parité V250, chantier X1)

- **Mandats du gouverneur** (`mandat {etablissement, mode}`) : « secours » achète des vivres quand la réserve passe sous deux mois, en gardant 100 or ; « export » vend un mois de vivres dès trois en réserve, sans déficit ; rien pendant un conflit local.
- **Chantier** : `abandonner_chantier {armee}` (l'or payé n'est pas rendu).
- **Forts** : chaque jour un fort voit autour de lui (12, 14, 18 km) et ravitaille les armées amies à 4 km (dépôt). `fort_qui_controle` (8 km) et `defense_fort` (× 1,25 à × 2) sont prêts pour la marche et la bataille, qui ne les lisent pas encore.
- **IA de colonisation** (`colonisation_ia.gd`, au mois, couronnes de l'ordinateur) : colons qui fondent, rejoignent ou marchent vers un site libre à 120 km, levée dans le plus grand port d'Amérique s'il a un site à portée, secours du village affamé, blockhaus près des établissements. Ses explorateurs sont coupés tant que la marche recalcule les rencontres à chaque pas.
- **Possessions d'Amérique** (`possessions.gd`, couronnes jouées) : institution (Gouverneur, Assemblée locale, Compagnie à privilège), contestation de 0 à 100, soulèvement à 85, trois mois avant la sécession (la ville cesse ses envois et perd sa garnison ; la carte n'a pas encore de maître « indépendant », la ville reste dessinée à la couronne). Actes `possession {lieu, acte}` : institution, foire franche, amnistie. La part exportable (0,8, 1,2, × 1,15 pendant une foire, 0 pendant un soulèvement) multiplie la production de la ville ; une ville prise repart de l’institution ordinaire chez son nouveau maître ; on ne lève plus dans un port indépendant. Écran Colonies, « Vos villes d'Amérique ».
