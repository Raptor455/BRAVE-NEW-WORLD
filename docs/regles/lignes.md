# Lignes d'approvisionnement, convois terrestres, relais

Références : `jeu/tests/references/lignes.json` (66 cas) et `lignes-reseau.json` (réseau de 551 lieux), produites par `node outils/regles/lignes.cjs` (`--verifier` pour contrôler). Règles Godot : `jeu/simulation/lignes.gd`, test `jeu/tests/test_lignes.gd`. Toutes les règles sont en mode `code` : le texte d'origine a tourné.

## Ce que la règle calcule

Loin de chez elle, une armée vit de ce qu'elle porte (domaine « ravitaillement »). Une **ligne** ouverte vers une ville amie la nourrit en partie chaque jour et lui rend une part de ses pertes. Une ville qui a un **dépôt** nourrit pleinement, et peut envoyer des **convois** de chariots. Une ligne coupée laisse l'armée sur ses réserves : elle finit affamée. À l'échelle du royaume, le **réseau des relais** dit quels lieux restent reliés à un chef-lieu, lesquels sont isolés, et quels verrous il faut tenir.

## 1. Ligne d'une armée

- **Origine** : `lineOf` (bloc 032) et `dijkstra` (bloc 017).

```
chez soi ou ravitaillée par mer : pas de ligne à chercher
embarquée, en garnison ou en renfort : aucune ligne (ni apport)
sinon :
  chemin le plus court EN JOURS de marche depuis les points d'entrée de l'armée
  villes candidates : à soi, pas coloniales, pas assiégées par un autre,
                      atteignables, à moins de 260 km à vol d'oiseau ;
                      les 6 plus proches en jours, dans l'ordre
  pour chacune, le chemin vers l'armée est refusé si :
     une étape (hors la ville source) est une ville hostile,
     une étape (source comprise) est à moins de 8 km d'une armée ennemie,
     il fait plus de 260 km de route
  la première qui passe donne la ligne ; aucune : ligne coupée
recalculée un jour sur deux
```

Il n'y a pas de détour : si le chemin le plus court passe par une ville hostile, la ligne est coupée même s'il existe un autre chemin (cas de référence « coupée, pas de détour »).

## 2. Un jour de ligne ouverte

- **Origine** : enveloppe de `daily`, bloc 032.

```
dépôt à la source avec au moins 1 ration par régiment :
    le dépôt perd 1 ration par régiment, l'armée en gagne autant
sinon : l'armée gagne 0,5 ration par régiment
borné à la capacité de l'armée
puis 40 % des pertes du jour de chaque régiment lui sont rendues
```

## 3. Convois de chariots

- **Origine** : `sendConvoy`, `depotsDaily`, `moveConvoys`, enveloppe de `legSpeed` (blocs 032 et 016).

| Élément | Valeur |
|---|---|
| Charge | le moins de : stock, demande, 250 ; aucun départ sous 10 rations ou sans route |
| Envoi d'office | manque ≥ 40 rations (ou 35 % de la capacité si moins), stock ≥ 30, armée à plus de 3,5 km, aucun convoi de ce dépôt déjà en route vers elle |
| Vitesse | 18 km par jour × facteur du tronçon (route, boue de la saison), celui du domaine « marche » |
| Livraison | l'armée prend ce qu'elle peut porter ; un reste de 10 rations et plus rentre au dépôt (dans sa capacité) |

### Seule l'arrivée compte (décision du 12 décembre)

Règle nouvelle, sans équivalent dans l'ancien jeu. Le convoi ne se promène pas sur la carte : il part avec sa charge, sa date d'arrivée est fixée par la durée du trajet, et il est **jugé à cette date** :

- l'armée est chez elle, ravitaillée par mer, ou sa ligne part de ce dépôt : livraison ;
- sa ligne est coupée, ou part d'une autre ville : les chariots sont pris, la charge est perdue ;
- l'armée est embarquée : le convoi attend qu'elle débarque ;
- l'armée a disparu : la charge rentre au dépôt (s'il existe encore).

L'ancienne interception à 5 km (armée ennemie sans escorte amie) disparaît : la coupure de la ligne en tient lieu.

## 4. Réseau des relais, lieux isolés, verrous

- **Origine** : `reseau` et `liaison`, `jeu/outils/controle190.cjs` (règles V190 à V230). Affichage d'origine : `fronts220.gd`, `ligne230.gd`.

```
fermés  : lieux occupés ou assiégés, chefs-lieux pris ou assiégés
sources : chefs-lieux ouverts (racine commune, aucun n'est privilégié)
relié   : atteint depuis une source sans passer par un lieu fermé ;
          sa ligne est le chemin le plus court en relais depuis la source
isolé   : ni relié ni fermé
front   : fermé, ou voisin d'un lieu fermé
impact  : nombre de lieux qui perdraient toute voie vers une source si ce lieu tombait
priorité d'un lieu fermé : taille des poches isolées qu'il rouvrirait (chaque poche comptée
          une fois), s'il est un chef-lieu ou touche un lieu relié
rempart d'un fort relié : chemin vers le fort voisin le plus proche par les relais, 3 étapes au plus
```

Les références jouent six situations sur le vrai réseau de l'ancien jeu (Normandie, Picardie, Île-de-France, et quelques lieux du royaume) : calme, Valognes occupée (Cherbourg isolée), Bretteville occupée, Caen assiégée, Rouen prise et Amiens assiégée, front de Picardie.

## Choix faits

- **Un seul moyen loin de chez soi** : la ligne vers une ville amie, avec ou sans dépôt (proposé par le cahier du ravitaillement). Les hubs du bloc 080 ne sont pas portés.
- **Convoi dont l'armée a disparu** : la charge rentre au dépôt (l'ancien jeu la perdait au retour). Petit choix réversible.
- **Égalités** : à coût égal, la ville placée la première dans la liste des lieux l'emporte (le tri de l'ancien jeu était stable).
- **Dijkstra par tas** : même ordre de traitement que l'ancien balayage (coût, puis rang du lieu), sans parcourir tous les lieux à chaque étape.
- **Verrous sans récursion** : le parcours en profondeur est écrit avec une pile, pour les grands réseaux.

## Écarté

- Réseau de hubs à trois niveaux (bloc 080), interception au contact (bloc 032), armées de l'IA qui foncent sur un convoi proche (à reprendre par le fil IA comme mission « couper les lignes »).
- Vivres rendus aux armées près des lieux reliés selon le profil de la province (`controle190`, fin de `jour`) : il dépend des provinces et revient au fil des sièges.

## Temps 2 (branchement)

- État dans `monde.etat["lignes"]` : dépôts `{ville: {vivres, auto}}`, convois `{id: {depot, armee, charge, arrivee}}`, ligne de chaque armée. Nombres et chaînes seulement.
- Graphe : `Carte.voisins` et les coûts en jours du domaine « marche » ; capacité et production des dépôts : `Ravitaillement.depot_capacite` et `depot_production`.
- Commandes : créer un dépôt (30 or, 50 rations), acheter 100 rations (10 or), envoyer un convoi, envois d'office vers une armée. Entretien 2 or par mois.
- Sources et lieux fermés du réseau des relais : domaine « sièges ».
